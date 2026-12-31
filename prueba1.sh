#!/bin/bash
# Prueba 1: 10 segundos. Uso: bash prueba1.sh
[ -f /root/jesus_cine.py ] || { echo "Falta /root/jesus_cine.py. Ejecuta antes cine.sh"; exit 1; }
command -v ffmpeg >/dev/null || { apt-get update && apt-get install -y ffmpeg fonts-dejavu-core; }
pgrep -f "blender.*anim1.py" >/dev/null && { echo "Ya se esta renderizando. Usa: tail -f /root/prueba_blender/estado.txt"; exit 1; }
mkdir -p /root/prueba_blender; rm -rf /root/prueba_blender/cuadros /root/prueba_blender/prueba1.mp4
cat > /root/anim1.py <<'PY'
import bpy, math, os, time, sys
from mathutils import Vector, Matrix
src = open("/root/jesus_cine.py").read()
src = "\n".join(l for l in src.split("\n") if not l.startswith("toma("))
m1, m2 = "brazo((.66, .04, -1.22)", "# pies y sandalias"
assert m1 in src and m2 in src
src = src.replace(m1, "_antes = set(COL.objects)\n" + m1, 1).replace(m2, "BRAZO = list(set(COL.objects) - _antes)\n" + m2, 1)
exec(compile(src, "jesus", "exec"))
bpy.context.view_layer.update()

def paso(a, b, t):
    x = max(0.0, min(1.0, (t - a) / (b - a))); return x * x * (3 - 2 * x)
def mezcla(a, b, k): return Vector(a).lerp(Vector(b), k)

# parpados
lids = []
for o in [o for o in COL.objects if o.name.startswith("parpado")]:
    base = [v.co.copy() for v in o.data.vertices]
    mid = sum(base, Vector()) / len(base)
    c = EYE[0] if mid.x < 0 else EYE[1]
    if mid.z > c.z: lids.append((o, c, base))
lash = bpy.data.objects["pestanas"]
lash_base = [[Vector(p.co[:3]) for p in sp.points] for sp in lash.data.splines]
def baja(p, c, k):
    d = p - c; r = d.length
    if r < 1e-6: return p
    el = math.asin(max(-1, min(1, d.z / r))); az = math.atan2(d.x, -d.y)
    w = max(0.0, min(1.15, (math.radians(85) - el) / math.radians(62)))
    el -= w * k * math.radians(52)
    return c + Vector((r * math.cos(el) * math.sin(az), -r * math.cos(el) * math.cos(az), r * math.sin(el)))
def parpadeo(k):
    for o, c, base in lids:
        for v, b in zip(o.data.vertices, base): v.co = baja(b, c, k)
        o.data.update()
    for sp, base, c in zip(lash.data.splines, lash_base, EYE):
        for p, b in zip(sp.points, base):
            q = baja(b, c, k); p.co = (q.x, q.y, q.z, 1)

# boca
bocas = sorted([o for o in COL.objects if o.name.startswith("boca")], key=lambda o: o.name)
assert len(bocas) == 3
boca_base = [[(Vector(p.co[:3]), p.radius) for p in o.data.splines[0].points] for o in bocas]
def habla(a):
    for idx, (o, base) in enumerate(zip(bocas, boca_base)):
        n = len(base) - 1
        for i, (p, (b, r)) in enumerate(zip(o.data.splines[0].points, base)):
            w = math.sin(math.pi * i / n)
            dz = (0, -.034, -.017)[idx] * a * w
            p.co = (b.x, b.y, b.z + dz, 1)
            p.radius = r * (1 + 3.2 * a * w) if idx == 2 else r
SILABAS = [3.45, 3.80, 4.10, 4.65, 4.95, 6.75, 7.20, 7.50, 7.95, 8.25, 8.55]
def apertura(t): return min(1.0, sum(math.exp(-((t - s) / .085) ** 2) for s in SILABAS))

# brazo extendido
PIVOTE = Vector((.66, .04, -1.22))
brazo_base = {o: o.matrix_world.copy() for o in BRAZO}
def gesto(k, t):
    R = Matrix.Rotation(-.16 * k + .012 * math.sin(t * 2.1), 4, "X") @ Matrix.Rotation(.10 * k, 4, "Z")
    M = Matrix.Translation(PIVOTE) @ R @ Matrix.Translation(-PIVOTE)
    for o, b in brazo_base.items(): o.matrix_world = M @ b

# agua en movimiento
nt = bpy.data.materials["agua"].node_tree
noise = [n for n in nt.nodes if n.type == "TEX_NOISE"][0]
mapeo = nt.nodes.new("ShaderNodeMapping")
tc = [n for n in nt.nodes if n.type == "TEX_COORD"][0]
nt.links.new(tc.outputs["Object"], mapeo.inputs["Vector"]); nt.links.new(mapeo.outputs["Vector"], noise.inputs["Vector"])

def camara(t):
    if t < 3.0:
        k = paso(0, 3.0, t)
        return 70, mezcla((3.2, -17.5, -1.6), (1.6, -14.2, -2.0), k), mezcla((.12, 0, -2.8), (.12, 0, -2.4), k), (0, -.45, -1.0), 1.0
    if t < 6.2:
        k = paso(3.0, 6.2, t)
        return 80, mezcla((-1.3, -8.6, -.4), (-.7, -7.4, -.35), k), (0, 0, -.75), (0, -.42, .05), 1.2
    if t < 8.0:
        k = paso(6.2, 8.0, t)
        return 90, mezcla((.9, -6.6, -.15), (.5, -5.9, -.1), k), (0, 0, -.30), (0, -.42, .05), 1.2
    k = paso(8.0, 10.0, t)
    return 70, mezcla((1.2, -9.6, -1.0), (2.0, -13.0, -1.3), k), mezcla((.25, 0, -1.3), (.2, 0, -2.0), k), (0, -.45, -1.0), 1.1

def aplicar(t):
    parpa = max(math.exp(-((t - s) / .075) ** 2) for s in (1.6, 4.4, 6.45, 9.0))
    parpadeo(min(1.0, parpa * 1.1))
    habla(apertura(t))
    hg.rotation_euler = (.035 * math.sin(t * 1.3) - .05 * paso(3.0, 4.0, t) * (1 - paso(5.4, 6.2, t)),
                         .045 * paso(6.2, 7.4, t), .05 * math.sin(t * .8))
    gesto(paso(6.4, 8.2, t), t)
    mapeo.inputs["Location"].default_value = (t * .10, -t * .22, t * .05)
    lens, pos, target, focus, fstop = camara(t)
    cam.lens = lens; co.location = pos; look(co, target)
    cam.dof.use_dof = True; cam.dof.aperture_fstop = fstop
    cam.dof.focus_distance = (Vector(pos) - Vector(focus)).length

S.render.resolution_x, S.render.resolution_y = 720, 1280
S.cycles.samples = 48
S.render.use_persistent_data = True
D = "/root/prueba_blender/cuadros"; os.makedirs(D, exist_ok=True)
FPS, N = 24, 240
hechos = 0; inicio = time.time()
for f in range(N):
    ruta = "%s/f%04d.png" % (D, f)
    if os.path.exists(ruta): continue
    aplicar(f / FPS)
    S.render.filepath = ruta; bpy.ops.render.render(write_still=True)
    hechos += 1
    quedan = sum(1 for g in range(f + 1, N) if not os.path.exists("%s/f%04d.png" % (D, g)))
    print("CUADRO %d/%d  faltan aprox. %.0f min" % (f + 1, N, (time.time() - inicio) / hechos * quedan / 60), flush=True)
PY
cat > /root/correr1.sh <<'SH'
cd /root/prueba_blender
/snap/bin/blender -b --python-exit-code 1 -P /root/anim1.py > /root/anim1.log 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null; do grep CUADRO /root/anim1.log | tail -1 > estado.txt; sleep 10; done
if ! wait $PID; then { grep -v -e Deprecation -e use_nodes /root/anim1.log | tail -15; echo "HUBO UN ERROR. Manda captura."; } > estado.txt; exit 1; fi
F=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf
T1="drawtext=fontfile=$F:fontcolor=white:fontsize=58:borderw=5:bordercolor=black:x=(w-tw)/2:y=h*0.80"
ffmpeg -y -loglevel error -framerate 24 -i cuadros/f%04d.png -vf "$T1:text='No tengas miedo.':enable='between(t,3.3,5.8)',$T1:text='Yo estoy contigo.':enable='between(t,6.6,9.4)'" -c:v libx264 -crf 18 -pix_fmt yuv420p -movflags +faststart prueba1.mp4 || { echo "ERROR de ffmpeg. Manda captura." > estado.txt; exit 1; }
echo "TERMINADO. Abre http://187.33.147.246:8447/prueba1.mp4" > estado.txt
pkill -f "http.server"
nohup timeout 14400 python3 -m http.server 8447 >/dev/null 2>&1 &
SH
echo "Preparando..." > /root/prueba_blender/estado.txt
nohup setsid bash /root/correr1.sh >/dev/null 2>&1 &
echo "Render en marcha. Puedes cerrar Termius."
echo "Para ver el avance:  cat /root/prueba_blender/estado.txt"
