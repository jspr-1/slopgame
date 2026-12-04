"""Quick Cycles preview of hand-placed kit modules (for working on the kit, not the game).

    python blender/residential/preview.py ng out.png
"""
import os
import sys
import math

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
from mathutils import Vector, Matrix
import kit
import build


def place(name, x=0.0, y=0.0, z=0.0, rot=0.0, coll=None):
    m = next(mm for mm in kit.MODULES if mm["name"] == name)
    g = m["geo"]
    ob = build.make_object(name, g, coll)
    # Godot rotation about +y by rot == Blender rotation about +z by rot
    ob.matrix_world = Matrix.Translation(Vector((x, -z, y))) @ Matrix.Rotation(rot, 4, "Z")
    return ob


def scene_setup(cam_from, cam_to, out, lens=35):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.device = "CPU"
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    sc.render.filepath = out
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.82, 0.9, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = lens
    a = Vector((cam_from[0], -cam_from[2], cam_from[1]))
    b = Vector((cam_to[0], -cam_to[2], cam_to[1]))
    cam.location = a
    cam.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    ground = bpy.data.meshes.new("g")
    ground.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
    gob = bpy.data.objects.new("ground", ground)
    gob.data.materials.append(build.material("grass"))
    sc.collection.objects.link(gob)


def run(layout, cam_from, cam_to, out, lens=35):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    kit.build_all()
    coll = bpy.context.scene.collection
    for item in layout:
        place(*item, coll=coll) if isinstance(item, tuple) else None
    scene_setup(cam_from, cam_to, out, lens)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    import preview_layouts
    which = sys.argv[-2]
    out = os.path.abspath(sys.argv[-1])
    lay, cf, ct = preview_layouts.LAYOUTS[which]()
    run(lay, cf, ct, out)
