import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
import charlib as L
import parts_body as PB
import studio
from mathutils import Vector as V
L.define_skeleton()
L.MAT_COLORS.update({'skin': (0.80, 0.50, 0.33, 1), 'eye': (0.01, 0.01, 0.01, 1), 'eye_hl': (1, 1, 1, 1),
    'brow': (0.05, 0.03, 0.02, 1), 'mouth': (0.18, 0.04, 0.03, 1), 'teeth': (0.95, 0.95, 0.92, 1), 'tongue': (0.75, 0.3, 0.28, 1)})
studio.setup((1500, 700), 32)
col = bpy.context.scene.collection
out = sys.argv[sys.argv.index('--') + 1]
xs = [-0.5, -0.25, 0, 0.25, 0.5]
heads = [('A', 'open'), ('A', 'open'), ('B', 'open'), ('C', 'closed'), ('B', 'closed')]
for (v, m), x in zip(heads, xs):
    p, s = PB.build_head(v, m)
    ob = p.build(None, col) if False else None
    me = bpy.data.meshes.new(p.name); me.from_pydata([tuple(q) for q in p.verts], [], [f[0] for f in p.faces]); me.update()
    for pi, poly in enumerate(me.polygons):
        poly.material_index = p.faces[pi][1]; poly.use_smooth = p.faces[pi][3]
    for mn in p.mats: me.materials.append(L.get_mat(mn))
    ob = bpy.data.objects.new(p.name, me); col.objects.link(ob)
    ob.location = (x, 0, 0)
    ob.rotation_euler = (0, 0, math.radians({-0.5: 90, -0.25: 35, 0: 0, 0.25: -30, 0.5: -90}[x]))
    n = L.Part('neck', 'body')
    bp = PB.build_body('m')['body_neck']
    me = bpy.data.meshes.new('n'); me.from_pydata([tuple(q) for q in bp.verts], [], [f[0] for f in bp.faces]); me.update()
    for poly in me.polygons: poly.use_smooth = True
    me.materials.append(L.get_mat('skin'))
    o2 = bpy.data.objects.new('n', me); col.objects.link(o2); o2.location = (x, 0, 0); o2.rotation_euler = ob.rotation_euler
studio.camera((0, -2.2, 1.66), (0, 0, 1.64), lens=70)
studio.render(out)
