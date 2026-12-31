#!/bin/bash
mkdir -p /root/prueba_blender; cat > /root/jesus_cine.py <<'PY'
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
         ((-.2, -.27, -.09), (.14, .15, .14)), ((.2, -.27, -.09), (.14, .15, .14)),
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
        r = math.hypot((v.co.x - c.x) / .112, (v.co.z - c.z) / .08)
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
locks = [Hair("melena%d" % i, hairs[i], .0027) for i in range(3)]
short = [Hair("barba%d" % i, hairs[i], .0023) for i in range(3)]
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
    for a in (0.02, .22, .42, .63, .85, 1.05, 1.25, 1.45, 1.62):
        guide.append(Vector((s * (.475 * f * math.sin(a) * lift - .006), y0 + .10 * (a / 1.6) ** 2, .08 + .525 * f * math.cos(a) * lift)))
    back = max(0, y0)
    end = -.78 - U(0, .2) - back * .25; side = s * (.475 * max(f, .72) + U(-.02, .09))
    y1 = y0 + .17 if y0 < 0 else y0 * .85 + .03
    w = U(0, 6.28)
    for q in (.33, .66, 1.0):
        guide.append(Vector((side * (1 + .10 * q) + .035 * math.sin(q * 9 + w), y1 - .06 * q + .02 * math.cos(q * 8 + w), -.06 + (end + .06) * q)))
    path = catmull(guide, 34); col = pick()
    for h in range(40):
        off = Vector((U(-.022, .022), U(-.022, .022), U(-.012, .012))); ph = U(0, 6.28)
        pts = [p + off * (.25 + i / 34 * 1.1) + Vector((s * .030 * max(0, i / 34 - .25) * math.sin(i * .62 + w) + .004 * math.sin(i * .45 + ph), .014 * (i / 34) * math.cos(i * .62 + w), 0)) for i, p in enumerate(path)]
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
    for h in range(4):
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
    R = .086
    ell(tuple(c), (R, R, R), white)
    ell((c.x - s * .004, c.y - .0765, c.z), (.045, .014, .045), irism)
    ell((c.x - s * .004, c.y - .0900, c.z), (.021, .005, .021), pupil)
    ell((c.x + .016, c.y - .097, c.z + .017), (.0085, .0035, .0085), glint)
    ell((c.x - .018, c.y - .096, c.z - .012), (.0038, .0018, .0038), glint)
    up = lambda az: math.radians(23 - 13 * (az / 1.3) ** 2)
    lo = lambda az: math.radians(-31 + 15 * (az / 1.3) ** 2)
    for edge, hi in ((up, True), (lo, False)):
        def f(u, v, edge=edge, hi=hi, c=c):
            az = (u - .5) * 2.6; e0 = edge(az); e1 = math.radians(85 if hi else -85)
            return tuple(eye_pt(c, az, e0 + (e1 - e0) * v, .0978 if v < .9 else .095))
        grid("parpado", f, 36, 14, skin)
    lash.add([eye_pt(c, (i / 20 - .5) * 2.1, up((i / 20 - .5) * 2.1), .101) for i in range(21)],
             [.25 + math.sin(math.pi * i / 20) for i in range(21)])

# ---------- boca con sonrisa suave ----------
def lip(z, half, depth, lift, material):
    h = Hair("boca", material, depth)
    pts = [front((i / 24 - .5) * 2 * half, z + .046 * (i / 12 - 1) ** 2, lift) for i in range(25)]
    h.add(pts, [.25 + .75 * math.sin(math.pi * i / 24) for i in range(25)])
lip(-.217, .115, .018, .004, lipm); lip(-.252, .085, .022, .004, lipm); lip(-.235, .108, .006, .020, dark)


# piel con poros y variacion de color
def piel_real(m):
    nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord"); n1 = nt.nodes.new("ShaderNodeTexNoise"); n2 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 7; n2.inputs["Scale"].default_value = 70
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"]); nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])
    rp = nt.nodes.new("ShaderNodeValToRGB"); cr = rp.color_ramp
    cr.elements[0].position = .35; cr.elements[0].color = (.46, .19, .11, 1)
    cr.elements[1].position = .68; cr.elements[1].color = (.57, .29, .16, 1)
    nt.links.new(n1.outputs["Fac"], rp.inputs["Fac"]); nt.links.new(rp.outputs["Color"], b.inputs["Base Color"])
    bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .25; bp.inputs["Distance"].default_value = .012
    nt.links.new(n2.outputs["Fac"], bp.inputs["Height"]); nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
piel_real(skin)
# la cabeza se alarga un poco
hg = bpy.data.objects.new("cabeza", None); COL.objects.link(hg)
for o in list(COL.objects):
    if o != hg: o.parent = hg
hg.scale = (.90, .95, 1.06)

def interp(z, prof):
    if z >= prof[0][0]: return prof[0][1]
    for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
        if z1 <= z <= z0:
            t = (z0 - z) / (z0 - z1); t2 = t * t * (3 - 2 * t); return r0 + (r1 - r0) * (t + t2) / 2
    return prof[-1][1]
prof = [(-.66, .22), (-.78, .34), (-.92, .66), (-1.08, .88), (-1.35, .90), (-1.9, .72), (-2.7, .60), (-3.2, .68), (-4.2, .78), (-5.3, .92), (-6.05, 1.02)]
def surf(a, z, extra=0.0):
    low = max(0, min(1, (-z - 2.9) / 2.2))
    fold = (.012 + .085 * low) * math.sin(a * 15 + 2.2 * math.sin(a * 4) + z * .8) + .018 * math.sin(a * 31 + z * 3) * low
    fold += .016 * math.sin(z * 11 + a * 3) * math.exp(-((z + 2.55) / .35) ** 2)
    rr = interp(z, prof) + fold + extra
    return (rr * math.sin(a), -rr * math.cos(a) * .56 + .04, z)
def lathe(name, z0, z1, extra, material, nu=360, nv=420, keep=None):
    return grid(name, lambda u, v: surf(u * 2 * math.pi, z0 + (z1 - z0) * v, extra), nu, nv, material, keep)

def banda(m):
    nt = m.node_tree; out = nt.nodes["Material Output"]; base = nt.nodes["Principled BSDF"]
    def mn(op, x, y=None):
        n = nt.nodes.new("ShaderNodeMath"); n.operation = op
        for i, v in enumerate((x, y)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: nt.links.new(v, n.inputs[i])
        return n.outputs[0]
    tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sp.inputs[0])
    d = mn("ABSOLUTE", mn("ADD", mn("SUBTRACT", sp.outputs["Z"], mn("MULTIPLY", sp.outputs["X"], .95)), 1.95))
    prev = base.outputs[0]
    for width, color, rough, metal in ((.29, (.70, .42, .07), .3, .85), (.245, (.26, .01, .018), .75, 0)):
        p = nt.nodes.new("ShaderNodeBsdfPrincipled")
        p.inputs["Base Color"].default_value = (*color, 1); p.inputs["Roughness"].default_value = rough; p.inputs["Metallic"].default_value = metal
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(mn("LESS_THAN", d, width), mix.inputs[0]); nt.links.new(prev, mix.inputs[1]); nt.links.new(p.outputs[0], mix.inputs[2])
        prev = mix.outputs[0]
    nt.links.new(prev, out.inputs["Surface"])
tunica = cloth("tunica2", (.68, .58, .42), 120); banda(tunica)
leather = mat("cuero", (.11, .045, .015), .45)
lathe("tunica", -.66, -6.05, 0, tunica)
lathe("cinto", -2.62, -2.86, .045, leather, 240, 16)
lathe("ribete", -5.90, -6.02, .02, gold, 360, 8)
# manto que cae desde el cinto
def caida(u, v):
    a = .30 + .42 * u + .05 * v * math.sin(u * 9)
    return surf(a, -2.8 - 2.45 * v, .075 + .035 * math.sin(u * 20 + v * 3) * (.3 + v))
grid("caida", caida, 70, 120, red)
grid("caida_borde", lambda u, v: surf(.30 + .42 * u, -5.20 - .11 * v, .10 + .035 * math.sin(u * 20 + 3) * 1.3), 70, 6, gold)

def tubo(name, material, pts, radii):
    h = Hair(name, material, 1.0); h.c.bevel_resolution = 10
    h.add(pts, radii)
def ring(c, axis, rad, depth, material):
    axis = Vector(axis).normalized()
    a = axis.orthogonal().normalized(); b = axis.cross(a)
    h = Hair("aro", material, depth); h.c.bevel_resolution = 4
    h.add([Vector(c) + (a * math.cos(i / 64 * 6.2832) + b * math.sin(i / 64 * 6.2832)) * rad for i in range(65)], [1] * 65)
ring((0, .02, -.70), (0, .28, 1), .29, .026, gold)
ring((-.14, -.30, -2.74), (0, 1, 0), .075, .040, leather)
for dx, zz in ((-.20, -3.75), (-.07, -3.95)):
    pts = catmull([Vector((-.14, -.40, -2.78)), Vector((dx, -.48, -3.2)), Vector((dx - .02, -.52, zz))], 20)
    tubo("cordon", leather, pts, [.026] * len(pts))
    tubo("borla", gold, [pts[-1], pts[-1] + Vector((0, 0, -.06)), pts[-1] + Vector((0, 0, -.24))], [.03, .045, .085])

def brazo(sh, el, wr):
    sh, el, wr = Vector(sh), Vector(el), Vector(wr)
    pts = catmull([sh, sh.lerp(el, .55), el, el.lerp(wr, .45), wr], 48)
    rad = []
    for i in range(len(pts)):
        t = i / 48
        base = .27 - .09 * min(1, t * 2) + .045 * max(0, t - .65) / .35
        rad.append(base + .012 * math.sin(t * 46) * math.exp(-((t - .5) / .16) ** 2))
    tubo("manga", tunica, pts, rad)
    ax = (wr - el).normalized()
    ring(wr, ax, .222, .022, gold)
    tubo("muneca", skin, [wr - ax * .12, wr + ax * .05, wr + ax * .14], [.092, .085, .082])

def bola(c, rad):
    def f(u, v):
        a = u * 2 * math.pi; e = (v - .5) * math.pi
        return (c[0] + rad * math.cos(e) * math.cos(a), c[1] + rad * math.cos(e) * math.sin(a), c[2] + rad * math.sin(e))
    return grid("b", f, 14, 10, skin)
def mano(wrist, f, n, spread, curl):
    wrist, f, n = Vector(wrist), Vector(f).normalized(), Vector(n).normalized()
    n = (n - f * n.dot(f)).normalized(); side = f.cross(n).normalized()
    parts = []
    def chain(a, b, r0, r1, k=12):
        for i in range(k + 1):
            t = i / k; parts.append(bola(a.lerp(b, t), r0 + (r1 - r0) * t))
    for i, ln in enumerate((.25, .29, .30, .22)):
        o = i - 1.5
        kn = wrist + f * (.30 - .012 * abs(o)) + side * (o * .082)
        mid = kn + (f + side * o * spread).normalized() * ln * .55 + n * curl * .5
        tip = mid + (f + side * o * spread * .8 + n * curl * 3).normalized() * ln * .5
        chain(wrist + side * (o * .035), kn, .075, .052)
        chain(kn, mid, .047, .040); chain(mid, tip, .040, .032)
    base = wrist + f * .06 - side * .085
    mid = base + (f * .6 - side * .7).normalized() * .17 + n * .02
    chain(base, mid, .072, .047); chain(mid, mid + (f - side * .35 + n * curl * 2).normalized() * .15, .047, .035)
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in parts: o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    h = parts[0]
    md = h.modifiers.new("r", "REMESH"); md.mode = "VOXEL"; md.voxel_size = .011
    bpy.ops.object.modifier_apply(modifier=md.name)
    bm = bmesh.new(); bm.from_mesh(h.data)
    for _ in range(4): bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(h.data); bm.free()
    for p in h.data.polygons: p.use_smooth = True
    h.data.materials.clear(); h.data.materials.append(skin)

brazo((-.66, .04, -1.22), (-1.12, -.12, -2.30), (-.46, -.52, -2.10))
mano((-.34, -.53, -2.02), (.80, -.02, .60), (0, 1, 0), .06, .02)
brazo((.66, .04, -1.22), (1.08, -.08, -2.35), (1.30, -.72, -2.22))
mano((1.36, -.83, -2.21), (.50, -.85, .06), (0, 0, 1), .14, .10)

# pies y sandalias
for s_ in (-1, 1):
    x = s_ * .34
    ell((x, -.42, -6.28), (.16, .36, .10), skin)
    for i in range(5):
        ell((x + (i - 2) * .058, -.75 + abs(i - 1.5) * .014, -6.31), (.031, .065, .034), skin)
    ell((x, -.45, -6.39), (.20, .45, .035), leather)
    for yy in (-.62, -.36):
        ring((x, yy, -6.29), (0, 1, 0), .145, .022, leather)

# ---------- escenario ----------
def ruido_mat(name, c0, c1, scale, rough, bump, dist, metal=0.0):
    m = mat(name, c0, rough, Metallic=metal); nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord"); n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = 8
    rp = nt.nodes.new("ShaderNodeValToRGB"); cr = rp.color_ramp
    cr.elements[0].position = .35; cr.elements[0].color = (*c0, 1); cr.elements[1].position = .7; cr.elements[1].color = (*c1, 1)
    bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = dist
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"]); nt.links.new(n.outputs["Fac"], rp.inputs["Fac"])
    nt.links.new(rp.outputs["Color"], b.inputs["Base Color"]); nt.links.new(n.outputs["Fac"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m
arena = ruido_mat("arena", (.14, .075, .040), (.36, .21, .11), 2.4, .9, .9, .09)
agua = ruido_mat("agua", (.012, .030, .055), (.022, .050, .080), .7, .06, .55, .35, .25)
roca = ruido_mat("roca", (.08, .055, .05), (.24, .17, .13), 3.0, .8, .8, .06)
monte = mat("monte", (.075, .045, .095), 1.0)
def plano(name, x0, x1, y0, y1, z, m):
    obj(name, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [(0, 1, 2, 3)], m, False)
plano("arena", -80, 80, -40, 9, -6.43, arena)
plano("agua", -600, 600, 9, 600, -6.45, agua)
piedra = ell((0, 0, 0), (1, .9, .55), roca); piedra.location = (0, 0, -60)
for i in range(900):
    o = bpy.data.objects.new("p", piedra.data); COL.objects.link(o)
    x, y = U(-12, 12), U(-9, 10)
    if abs(x) < 1.1 and -1.4 < y < .6: y -= 2.5
    k = U(.02, .09) if random.random() < .95 else U(.15, .42)
    o.location = (x, y, -6.43 + k * .15); o.scale = (k * U(.8, 1.5), k, k); o.rotation_euler = (0, 0, U(0, 6.28))
for x, y, rx, rz in ((-90, 260, 80, 16), (20, 300, 110, 24), (130, 250, 70, 13)):
    ell((x, y, -7), (rx, 25, rz), monte)

w = bpy.data.worlds.new("cielo"); S.world = w; w.use_nodes = True
nt = w.node_tree; bg = nt.nodes["Background"]
tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); mr = nt.nodes.new("ShaderNodeMapRange"); ramp = nt.nodes.new("ShaderNodeValToRGB")
mr.inputs["From Min"].default_value = -.1; mr.inputs["From Max"].default_value = .45
nt.links.new(tc.outputs["Generated"], sep.inputs[0]); nt.links.new(sep.outputs["Z"], mr.inputs["Value"]); nt.links.new(mr.outputs[0], ramp.inputs["Fac"])
cr = ramp.color_ramp
cr.elements[0].position = 0; cr.elements[0].color = (.20, .09, .08, 1)
cr.elements[1].position = 1; cr.elements[1].color = (.025, .06, .18, 1)
for pos, col in ((.19, (1.2, .55, .17, 1)), (.33, (.85, .28, .20, 1)), (.58, (.22, .15, .32, 1))):
    e = cr.elements.new(pos); e.color = col
nt.links.new(ramp.outputs["Color"], bg.inputs["Color"]); bg.inputs["Strength"].default_value = .8

def look(o, target): o.rotation_euler = (Vector(target) - o.location).to_track_quat("-Z", "Y").to_euler()
def sun(direction, color, energy, angle):
    l = bpy.data.lights.new("sol", "SUN"); l.color = color; l.energy = energy; l.angle = angle
    o = bpy.data.objects.new("sol", l); COL.objects.link(o); o.rotation_euler = (-Vector(direction)).to_track_quat("-Z", "Y").to_euler()
sun((-.62, -.60, .50), (1.0, .76, .50), 2.8, .06)
sun((.55, .75, .28), (1.0, .46, .16), 5.0, .03)
sun((-.70, .65, .30), (1.0, .60, .35), 2.0, .03)
def area(pos, color, power, size):
    l = bpy.data.lights.new("l", "AREA"); l.color = color; l.energy = power; l.size = size
    o = bpy.data.objects.new("l", l); COL.objects.link(o); o.location = pos; look(o, (0, 0, -1))
area((3.5, -4.0, -.5), (.55, .68, 1.0), 90, 4)

cam = bpy.data.cameras.new("cam"); co = bpy.data.objects.new("cam", cam); COL.objects.link(co); S.camera = co
S.render.engine = "CYCLES"; S.cycles.device = "CPU"
try: S.cycles.use_denoising = True
except Exception as ex: print("sin denoise", ex)
try: S.view_settings.look = "AgX - Medium High Contrast"
except Exception as ex: print("sin look", ex)
S.render.resolution_x, S.render.resolution_y = 1080, 1920
def toma(nombre, lens, pos, target, focus, fstop, samples):
    cam.lens = lens; co.location = pos; look(co, target)
    cam.dof.use_dof = True; cam.dof.aperture_fstop = fstop
    cam.dof.focus_distance = (Vector(pos) - Vector(focus)).length
    S.cycles.samples = samples
    S.render.filepath = "/root/prueba_blender/" + nombre
    t = time.time(); bpy.ops.render.render(write_still=True)
    print("LISTO %s en %.0f segundos" % (nombre, time.time() - t), flush=True)
toma("completo.png", 70, (2.2, -15.6, -2.1), (.12, 0, -2.85), (0, -.45, -1.0), .7, 160)
toma("cara.png", 85, (.75, -6.4, -.25), (0, 0, -.40), (0, -.42, .05), 1.2, 192)
PY
cd /root/prueba_blender && rm -f completo.png cara.png
pkill -f http.server
nohup timeout 3600 python3 -m http.server 8447 >/dev/null 2>&1 &
echo "Renderizando 2 imagenes. No cierres la sesion."
/snap/bin/blender -b --python-exit-code 1 -P /root/jesus_cine.py > /root/jesus_cine.log 2>&1
grep LISTO /root/jesus_cine.log
if [ ! -f cara.png ] || [ ! -f completo.png ]; then grep -v -e Deprecation -e use_nodes /root/jesus_cine.log | tail -15; echo "HUBO UN ERROR. Manda captura."; exit 1; fi
echo "Abre: http://187.33.147.246:8447/completo.png"
echo "Abre: http://187.33.147.246:8447/cara.png"
