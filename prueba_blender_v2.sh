#!/bin/bash
# Prueba de Blender en el servidor. Uso: sudo bash prueba.sh
set -e
D=/root/prueba_blender; mkdir -p $D
command -v apt-get >/dev/null || { echo "Este servidor no usa apt. Mandame esta captura."; exit 1; }
echo "== Servidor =="; grep PRETTY /etc/os-release; echo "Nucleos: $(nproc)"; free -h | head -2; df -h / | tail -1
LIBRE=$(df --output=avail -k / | tail -1)
if [ "$LIBRE" -lt 3000000 ]; then echo "Hay menos de 3 GB libres. No instalo nada; mandame esta captura."; exit 1; fi
command -v blender >/dev/null || snap install blender --classic
export PATH=$PATH:/snap/bin
blender --version | head -1
cat > /tmp/prueba.py <<'PY'
import bpy, math, time
bpy.ops.wm.read_factory_settings(use_empty=True)
s = bpy.context.scene
def mat(color, rough=0.6):
    m = bpy.data.materials.new("m"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rough
    return m
def bola(pos, esc, m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, location=pos)
    o = bpy.context.object; o.scale = esc; o.data.materials.append(m); bpy.ops.object.shade_smooth()
piel, pelo = mat((0.65, 0.33, 0.18)), mat((0.05, 0.018, 0.007), 0.4)
blanco, iris = mat((0.85, 0.82, 0.78), 0.15), mat((0.06, 0.02, 0.005), 0.1)
bola((0, 0, 1.7), (0.5, 0.48, 0.58), piel)
bola((0, 0.12, 1.8), (0.58, 0.52, 0.62), pelo)
bola((0, -0.25, 1.35), (0.36, 0.28, 0.3), pelo)
bola((0, -0.5, 1.64), (0.08, 0.09, 0.09), piel)
for x in (-0.18, 0.18):
    bola((x, -0.4, 1.8), (0.12, 0.1, 0.11), blanco)
    bola((x, -0.49, 1.8), (0.055, 0.03, 0.055), iris)
bola((0, 0, 0.45), (0.75, 0.5, 0.8), mat((0.75, 0.66, 0.5), 0.9))
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -0.35))
bpy.context.object.data.materials.append(mat((0.35, 0.2, 0.1), 0.9))
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.22, 0.3, 1)
for rot, col, e in (((55, 0, 30), (1, 0.85, 0.65), 3.5), ((65, 0, 190), (1, 0.55, 0.25), 5)):
    l = bpy.data.lights.new("sol", "SUN"); l.color = col; l.energy = e; l.angle = 0.1
    o = bpy.data.objects.new("sol", l); s.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in rot]
c = bpy.data.cameras.new("c"); c.lens = 70; cam = bpy.data.objects.new("c", c); s.collection.objects.link(cam)
cam.location = (0, -6, 1.6); cam.rotation_euler = (math.radians(89), 0, 0); s.camera = cam
c.dof.use_dof = True; c.dof.focus_distance = 5.5; c.dof.aperture_fstop = 0.8
s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = 64; s.cycles.use_denoising = False
s.render.resolution_x, s.render.resolution_y = 540, 960
s.render.filepath = "/root/prueba_blender/prueba.png"
t = time.time(); bpy.ops.render.render(write_still=True)
print("TIEMPO_POR_IMAGEN: %.1f segundos" % (time.time() - t))
PY
blender -b --python-exit-code 1 -P /tmp/prueba.py
IP=$(hostname -I | awk '{print $1}')
echo "Listo. Abre en tu celular: http://$IP:8000/prueba.png"
echo "El enlace dura 10 minutos. Ctrl+C para cerrarlo antes."
cd $D && timeout 600 python3 -m http.server 8000 || true
