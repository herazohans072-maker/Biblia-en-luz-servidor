#!/bin/bash
mkdir -p /root/prueba_blender; cat > /root/jesus2.py <<'PY'
import bpy, bmesh, math, random, time
from mathutils import Vector
from mathutils.bvhtree import BVHTree
random.seed(3); U = random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene; COL = S.collection

def mat(name, color, rough=0.6, **extra):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    for k, v in extra.items():
        k = k.replace("_", " ")
        if k in b.inputs: b.inputs[k].default_value = v
    return m
def cloth(name, color, scale=90):
    m = mat(name, color, 0.85, Sheen_Weight=0.4)
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord"); n = nt.nodes.new("ShaderNodeTexNoise"); bump = nt.nodes.new("ShaderNodeBump")
    n.inputs["Scale"].default_value = scale; bump.inputs["Strength"].default_value = 0.22; bump.inputs["Distance"].default_value = 0.02
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"]); nt.links.new(n.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    return m

skin = mat("piel", (0.56, 0.27, 0.15), 0.48, Subsurface_Weight=0.35, Subsurface_Scale=0.05)
lipm = mat("labio", (0.42, 0.13, 0.10), 0.35, Subsurface_Weight=0.3, Subsurface_Scale=0.03)
hairs = [mat("pelo%d" % i, c, 0.36) for i, c in enumerate([(0.040, 0.014, 0.006), (0.085, 0.032, 0.012), (0.16, 0.07, 0.025)])]
dark = mat("oscuro", (0.012, 0.005, 0.003), 0.5)
white = mat("blanco", (0.80, 0.76, 0.72), 0.12)
irism = mat("iris", (0.16, 0.055, 0.012), 0.08, Coat_Weight=1.0)
pupil = mat("pupila", (0.002, 0.001, 0.001), 0.03)
glint = mat("brillo", (1, 1, 1), 0.3, Emission_Color=(1, 1, 1, 1), Emission_Strength=3.0)
robe = cloth("tunica", (0.72, 0.62, 0.45)); red = cloth("manto", (0.30, 0.012, 0.022), 70)
gold = mat("oro", (0.75, 0.45, 0.08), 0.3, Metallic=0.8)

def obj(name, verts, faces, material, smooth=True):
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.update()
    if smooth:
        for p in me.polygons: p.use_smooth = True
    me.materials.append(material)
    o = bpy.data.objects.new(name, me); COL.objects.link(o); return o
def grid(name, f, nu, nv, material, keep=None):
    verts = [f(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)]
    faces = []
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i; q = (a, a + 1, a + nu + 2, a + nu + 1)
            if keep is None or keep(sum((Vector(verts[k]) for k in q), Vector()) / 4): faces.append(q)
    return obj(name, verts, faces, material)
def ell(c, r, material, name="e"):
    def f(u, v):
        a = u * 2 * math.pi; e = (v - 0.5) * math.pi
        return (c[0] + r[0] * math.cos(e) * math.cos(a), c[1] + r[1] * math.cos(e) * math.sin(a), c[2] + r[2] * math.sin(e))
    return grid(name, f, 48, 32, material)

# ---------- cabeza: volumenes fundidos ----------
parts = [((0, 0, .08), (.47, .48, .52)), ((0, -.06, -.17), (.39, .39, .34)), ((0, -.29, -.37), (.17, .15, .13)),
         ((-.2, -.27, -.09), (.17, .17, .16)), ((.2, -.27, -.09), (.17, .17, .16)),
         ((0, -.44, .05), (.045, .05, .09)), ((0, -.475, -.02), (.048, .055, .08)), ((0, -.505, -.085), (.072, .068, .062)),
         ((-.052, -.48, -.1), (.045, .045, .038)), ((.052, -.48, -.1), (.045, .045, .038)),
         ((-.15, -.385, .17), (.15, .07, .05)), ((.15, -.385, .17), (.15, .07, .05)),
         ((-.465, .02, -.01), (.06, .09, .13)), ((.465, .02, -.01), (.06, .09, .13)), ((0, .02, -.52), (.2, .2, .3))]
objs = [ell(c, r, skin) for c, r in parts]
for o in bpy.context.selected_objects: o.select_set(False)
for o in objs: o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.join()
head = objs[0]
mod = head.modifiers.new("r", "REMESH"); mod.mode = "VOXEL"; mod.voxel_size = 0.011
bpy.ops.object.modifier_apply(modifier=mod.name)
bm = bmesh.new(); bm.from_mesh(head.data)
for _ in range(6): bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
EYE = [Vector((s * .17, -.34, .045)) for s in (-1, 1)]
for v in bm.verts:
    for c in EYE:
        r = math.hypot((v.co.x - c.x) / .128, (v.co.z - c.z) / .095)
        if r < 1 and v.co.y < -.2: v.co.y += .085 * (1 - r * r) ** 1.3
bm.to_mesh(head.data); bm.free()
for p in head.data.polygons: p.use_smooth = True
head.data.materials.clear(); head.data.materials.append(skin)
bpy.context.view_layer.update()
bvh = BVHTree.FromObject(head, bpy.context.evaluated_depsgraph_get())
def front(x, z, lift=0.0):
    hit = bvh.ray_cast(Vector((x, -3, z)), Vector((0, 1, 0)))[0]
    return Vector((x, (hit.y if hit else -.4) - lift, z))

# ---------- hebras ----------
class Hair:
    def __init__(self, name, material, depth):
        self.c = bpy.data.curves.new(name, "CURVE"); self.c.dimensions = "3D"
        self.c.bevel_depth = depth; self.c.bevel_resolution = 1; self.c.use_fill_caps = True
        self.c.materials.append(material)
        COL.objects.link(bpy.data.objects.new(name, self.c))
    def add(self, pts, radii=None):
        sp = self.c.splines.new("POLY"); sp.points.add(len(pts) - 1)
        n = len(pts) - 1
        for i, p in enumerate(pts):
            sp.points[i].co = (p[0], p[1], p[2], 1)
            sp.points[i].radius = radii[i] if radii else max(.08, 1 - (i / n) ** 2)
locks = [Hair("melena%d" % i, hairs[i], .0036) for i in range(3)]
short = [Hair("barba%d" % i, hairs[i], .0030) for i in range(3)]
def pick(): return 0 if random.random() < .5 else (1 if random.random() < .72 else 2)

def catmull(P, n):
    P = [P[0]] + P + [P[-1]]; out = []; m = len(P) - 3
    for k in range(n + 1):
        t = k / n * m; i = min(int(t), m - 1); t -= i
        a, b, c, d = P[i:i + 4]
        out.append(.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t * t * t))
    return out
# melena con raya al medio
for k in range(360):
    s = 1 if k % 2 else -1
    y0 = U(-.36, .44); f = math.sqrt(max(.05, 1 - (y0 / .50) ** 2)); lift = U(1.015, 1.075)
    guide = []
    for a in (0.02, .42, .85, 1.25, 1.62):
        guide.append(Vector((s * (.475 * f * math.sin(a) * lift - .006), y0 + .10 * (a / 1.6) ** 2, .08 + .525 * f * math.cos(a) * lift)))
    back = max(0, y0)
    end = -.78 - U(0, .2) - back * .25; side = s * (.475 * max(f, .72) + U(-.02, .09))
    y1 = y0 + .17 if y0 < 0 else y0 * .85 + .03
    w = U(0, 6.28)
    for q in (.33, .66, 1.0):
        guide.append(Vector((side * (1 + .10 * q) + .035 * math.sin(q * 9 + w), y1 - .06 * q + .02 * math.cos(q * 8 + w), -.06 + (end + .06) * q)))
    path = catmull(guide, 22); col = pick()
    for h in range(26):
        off = Vector((U(-.022, .022), U(-.022, .022), U(-.012, .012))); ph = U(0, 6.28)
        pts = [p + off * (.25 + i / 22 * 1.1) + Vector((s * .030 * max(0, i / 22 - .25) * math.sin(i * .95 + w) + .004 * math.sin(i * .7 + ph), .014 * (i / 22) * math.cos(i * .95 + w), 0)) for i, p in enumerate(path)]
        locks[col if h % 5 else pick()].add(pts)
# pelo de atras
for k in range(150):
    a = U(-1.25, 1.25); f = math.cos(a * .35)
    guide = [Vector((0.47 * math.sin(a) * .35, .12, .60)), Vector((.47 * math.sin(a) * .8, .42 * f, .40)),
             Vector((.50 * math.sin(a), .50 * math.cos(a), .06)), Vector((.50 * math.sin(a), .46 * math.cos(a), -.35)),
             Vector((.56 * math.sin(a), .34 * math.cos(a), -.82 - U(0, .2)))]
    path = catmull(guide, 18)
    for h in range(18):
        off = Vector((U(-.03, .03), U(-.015, .03), U(-.02, .02)))
        locks[pick()].add([p + off * (.3 + i / 18) for i, p in enumerate(path)])
# casquete bajo el pelo
def cap_f(u, v):
    a = u * 2 * math.pi; e = (v - .5) * math.pi
    return (.478 * math.cos(e) * math.cos(a), .488 * math.cos(e) * math.sin(a), .08 + .528 * math.sin(e))
grid("casquete", cap_f, 120, 90, hairs[0], lambda p: (p.z > .44 and p.y > -.36) or (p.y > .08 and p.z > -.3) or (p.y > -.12 and abs(p.x) > .42 and p.z > .06))

# ---------- barba B: media, dos puntas ----------
C = Vector((0, -.02, -.12)); roots = 0; tries = 0
while roots < 3600 and tries < 80000:
    tries += 1
    d = Vector((U(-1, 1), U(-1, .25), U(-1, .25))).normalized()
    hit, nor, _, _ = bvh.ray_cast(C + d * 3, -d)
    if hit is None: continue
    x, y, z = hit
    top = -.245 + .20 * min(1, max(0, (abs(x) - .17) / .25)) ** 1.6
    if z > top or y > -.06 or z < -.56 or abs(x) > .43: continue
    if abs(x) < .125 and -.285 < z < -.185: continue
    roots += 1
    chin = max(0, -z - .26); fork = math.exp(-((abs(x) - .075) / .055) ** 2)
    ln = .028 + chin * .36 + (.075 * fork if z < -.36 else 0)
    col = pick()
    for h in range(3):
        p0 = hit + Vector((U(-.008, .008), U(-.008, .008), U(-.008, .008)))
        p1 = p0 + nor * .018 + Vector((0, 0, -ln * .3))
        p2 = p0 + nor * .026 + Vector((-x * .05 * chin * 4, -.004, -ln * .7))
        p3 = p0 + nor * .018 + Vector((-x * .10 * chin * 4 + U(-.01, .01), .006, -ln * U(.9, 1.2)))
        short[col].add(catmull([p0, p1, p2, p3], 7))
# bigote
for k in range(520):
    s = 1 if k % 2 else -1; t = U(0, 1)
    x0 = s * (.008 + .075 * t); z0 = -.158 - .03 * t + U(-.012, .012)
    p0 = front(x0, z0, .004)
    p1 = front(x0 + s * .045, z0 - .022, .028)
    p2 = front(x0 + s * .085, z0 - .075 - U(0, .03), .022)
    short[pick()].add(catmull([p0, p1, p2], 8))
# cejas
for s in (-1, 1):
    for k in range(260):
        t = U(0, 1); x0 = s * (.055 + .23 * t)
        z0 = .165 + .030 * math.sin(t * 2.6) - .012 * t + U(-.016, .016) * (1 - .6 * t)
        short[0 if k % 4 else 1].add([front(x0, z0, .004), front(x0 + s * .022, z0 + .006, .012), front(x0 + s * .042, z0 + .002, .006)], [.8, .6, .1])

# ---------- ojos ----------
def eye_pt(c, az, el, r):
    return c + Vector((r * math.cos(el) * math.sin(az), -r * math.cos(el) * math.cos(az), r * math.sin(el)))
lash = Hair("pestanas", dark, .0075)
for s, c in zip((-1, 1), EYE):
    R = .100
    ell(tuple(c), (R, R, R), white)
    ell((c.x - s * .004, c.y - .089, c.z), (.052, .016, .052), irism)
    ell((c.x - s * .004, c.y - .1045, c.z), (.026, .006, .026), pupil)
    ell((c.x + .016, c.y - .113, c.z + .020), (.010, .004, .010), glint)
    ell((c.x - .018, c.y - .112, c.z - .014), (.0045, .002, .0045), glint)
    up = lambda az: math.radians(18 - 11 * (az / 1.3) ** 2)
    lo = lambda az: math.radians(-31 + 15 * (az / 1.3) ** 2)
    for edge, hi in ((up, True), (lo, False)):
        def f(u, v, edge=edge, hi=hi, c=c):
            az = (u - .5) * 2.6; e0 = edge(az); e1 = math.radians(85 if hi else -85)
            return tuple(eye_pt(c, az, e0 + (e1 - e0) * v, .1135 if v < .9 else .11))
        grid("parpado", f, 36, 14, skin)
    lash.add([eye_pt(c, (i / 20 - .5) * 2.1, up((i / 20 - .5) * 2.1), .117) for i in range(21)],
             [.25 + math.sin(math.pi * i / 20) for i in range(21)])

# ---------- boca con sonrisa suave ----------
def lip(z, half, depth, lift, material):
    h = Hair("boca", material, depth)
    pts = [front((i / 24 - .5) * 2 * half, z + .046 * (i / 12 - 1) ** 2, lift) for i in range(25)]
    h.add(pts, [.25 + .75 * math.sin(math.pi * i / 24) for i in range(25)])
lip(-.217, .115, .018, .004, lipm); lip(-.252, .085, .022, .004, lipm); lip(-.235, .108, .006, .020, dark)

# ---------- tunica y manto ----------
prof = [(-.55, .17), (-.64, .24), (-.72, .38), (-.80, .51), (-.90, .61), (-1.02, .67), (-1.18, .68), (-1.45, .60), (-2.0, .70), (-2.6, .82)]
def radius(z):
    for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
        if z1 <= z <= z0:
            t = (z0 - z) / (z0 - z1); return r0 + (r1 - r0) * t
    return prof[-1][1]
def body(extra):
    def f(u, v):
        a = u * 2 * math.pi; z = -.55 - 2.05 * v
        fold = .024 * min(1, v * 4) * math.sin(a * 17 + 2 * math.sin(a * 5) + v * 4)
        r = radius(z) + fold + extra
        return (r * math.sin(a), -r * math.cos(a) * .60 + .02, z)
    return f
diag = lambda p: p.z - (-1.18 + .80 * p.x)
def banda(m):
    nt = m.node_tree; out = nt.nodes["Material Output"]; base = nt.nodes["Principled BSDF"]
    def math_node(op, x, y=None):
        n = nt.nodes.new("ShaderNodeMath"); n.operation = op
        for i, v in enumerate((x, y)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: nt.links.new(v, n.inputs[i])
        return n.outputs[0]
    tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sp.inputs[0])
    d = math_node("ABSOLUTE", math_node("ADD", math_node("SUBTRACT", sp.outputs["Z"], math_node("MULTIPLY", sp.outputs["X"], .8)), 1.18))
    prev = base.outputs[0]
    for width, color, rough, metal in ((.185, (.75, .45, .08), .3, .8), (.155, (.30, .012, .022), .8, 0)):
        p = nt.nodes.new("ShaderNodeBsdfPrincipled")
        p.inputs["Base Color"].default_value = (*color, 1); p.inputs["Roughness"].default_value = rough; p.inputs["Metallic"].default_value = metal
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(math_node("LESS_THAN", d, width), mix.inputs[0]); nt.links.new(prev, mix.inputs[1]); nt.links.new(p.outputs[0], mix.inputs[2])
        prev = mix.outputs[0]
    nt.links.new(prev, out.inputs["Surface"])
banda(robe)
grid("tunica", body(0), 320, 240, robe)
neck = Hair("cuello", gold, .016)
neck.add([Vector((radius(-.66) * 1.03 * math.sin(a), -radius(-.66) * .63 * math.cos(a) + .02, -.66 - .07 * max(0, math.cos(a)) ** 6))
          for a in [i / 80 * 2 * math.pi for i in range(81)]], [1] * 81)

# ---------- fondo, luces, camara ----------
w = bpy.data.worlds.new("cielo"); S.world = w; w.use_nodes = True
nt = w.node_tree; bg = nt.nodes["Background"]
tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); mr = nt.nodes.new("ShaderNodeMapRange"); ramp = nt.nodes.new("ShaderNodeValToRGB")
mr.inputs["From Min"].default_value = -.3; mr.inputs["From Max"].default_value = .35
nt.links.new(tc.outputs["Generated"], sep.inputs[0]); nt.links.new(sep.outputs["Z"], mr.inputs["Value"]); nt.links.new(mr.outputs[0], ramp.inputs["Fac"])
cr = ramp.color_ramp
cr.elements[0].position = 0; cr.elements[0].color = (.03, .045, .09, 1)
cr.elements[1].position = 1; cr.elements[1].color = (.05, .08, .22, 1)
for pos, col in ((.34, (.09, .08, .15, 1)), (.41, (.95, .42, .16, 1)), (.55, (.85, .28, .20, 1)), (.75, (.27, .16, .30, 1))):
    e = cr.elements.new(pos); e.color = col
nt.links.new(ramp.outputs["Color"], bg.inputs["Color"]); bg.inputs["Strength"].default_value = .75
def look(o, target): o.rotation_euler = (Vector(target) - o.location).to_track_quat("-Z", "Y").to_euler()
def area(pos, color, power, size):
    l = bpy.data.lights.new("l", "AREA"); l.color = color; l.energy = power; l.size = size
    o = bpy.data.objects.new("l", l); COL.objects.link(o); o.location = pos; look(o, (0, 0, -.2))
area((-2.0, -2.6, 1.4), (1.0, .83, .64), 170, 1.6)
area((2.6, -2.0, .2), (.55, .68, 1.0), 30, 2.5)
area((1.6, 1.7, 1.2), (1.0, .55, .22), 150, .7)
area((-1.7, 1.6, .7), (1.0, .65, .35), 90, .7)
cam = bpy.data.cameras.new("cam"); cam.lens = 85
co = bpy.data.objects.new("cam", cam); COL.objects.link(co); S.camera = co
co.location = (.55, -5.7, .02); look(co, (0, 0, -.27))
cam.dof.use_dof = True; cam.dof.focus_distance = (co.location - Vector((0, -.42, .05))).length; cam.dof.aperture_fstop = 1.4
S.render.engine = "CYCLES"; S.cycles.device = "CPU"; S.cycles.samples = 160
try: S.cycles.use_denoising = True
except Exception as ex: print("sin denoise", ex)
S.render.resolution_x, S.render.resolution_y = 1080, 1920
S.render.filepath = "/root/prueba_blender/jesus2.png"
t = time.time(); bpy.ops.render.render(write_still=True)
print("LISTO en %.0f segundos" % (time.time() - t))
PY
rm -f /root/prueba_blender/jesus2.png
echo "Renderizando. No cierres; espera hasta que diga Abre."
/snap/bin/blender -b --python-exit-code 1 -P /root/jesus2.py > /root/jesus2.log 2>&1
if [ ! -f /root/prueba_blender/jesus2.png ]; then grep -v -e Deprecation -e use_nodes /root/jesus2.log | tail -15; echo "HUBO UN ERROR. Manda captura."; exit 1; fi
grep LISTO /root/jesus2.log
pkill -f http.server
cd /root/prueba_blender && nohup timeout 1800 python3 -m http.server 8447 >/dev/null 2>&1 &
echo "Abre: http://187.33.147.246:8447/jesus2.png"
