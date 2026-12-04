"""Build the residential kit in Blender and export it for Godot.

    python blender/residential/build.py            # (pip bpy) or
    blender -b -P blender/residential/build.py     # (Blender 4.2+ / 5.x)

Writes, next to the game's assets:
  assets/buildings/residential/res_<family>.glb   one glb per family + res_props.glb
  assets/buildings/residential/kit.json           tags, sizes, sockets, envelopes
  blender/residential/residential_kit.blend       the Blender source, every module on its own
                                                  object, grouped in one collection per family
and checks every socket part (fills the opening, stays in its envelope) before exporting.
"""
import os
import sys
import json
import math

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import lib
import kit

ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "buildings", "residential")

# Preview colours for the slots (Godot replaces them with the real finishes).
SLOT_COLORS = {
    "wall": (0.75, 0.45, 0.32), "plinth": (0.55, 0.52, 0.48), "trim": (0.85, 0.8, 0.7),
    "timber": (0.6, 0.4, 0.2), "frame": (0.12, 0.12, 0.12), "door": (0.25, 0.3, 0.22),
    "glass": (0.35, 0.45, 0.5), "roof": (0.6, 0.25, 0.15), "metal": (0.15, 0.15, 0.16),
    "glow": (1.0, 0.85, 0.5), "leaf": (0.3, 0.45, 0.18), "bark": (0.35, 0.25, 0.18),
    "grass": (0.4, 0.55, 0.25), "paving": (0.7, 0.68, 0.63), "soil": (0.4, 0.3, 0.2),
    "brickg": (0.62, 0.33, 0.24), "fabric": (0.93, 0.9, 0.82), "pot": (0.7, 0.4, 0.25),
    "flower": (0.8, 0.55, 0.85), "flowerw": (0.95, 0.95, 0.9), "hay": (0.85, 0.7, 0.35),
    "membrane": (0.3, 0.31, 0.32),
}


def to_blender(p):
    """Godot (x, y up, z front) -> Blender (x, y back, z up)."""
    return Vector((p.x, -p.z, p.y))


def material(slot):
    m = bpy.data.materials.get(slot)
    if m is None:
        m = bpy.data.materials.new(slot)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        c = SLOT_COLORS.get(slot, (0.8, 0.8, 0.8))
        bsdf.inputs["Base Color"].default_value = (c[0], c[1], c[2], 1.0)
        bsdf.inputs["Roughness"].default_value = 0.8
        if slot == "glow":
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.8, 0.5, 1.0)
            bsdf.inputs["Emission Strength"].default_value = 2.0
        m.diffuse_color = (c[0], c[1], c[2], 1.0)
    return m


def make_object(name, geo, coll):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    slots = [s for s in lib.SLOTS if s in geo.faces] + [s for s in geo.faces if s not in lib.SLOTS]
    vcache = {}

    def vert(p):
        k = (round(p.x, 5), round(p.y, 5), round(p.z, 5))
        v = vcache.get(k)
        if v is None:
            v = bm.verts.new(to_blender(p))
            vcache[k] = v
        return v

    for si, slot in enumerate(slots):
        for pts, uvs in geo.faces[slot]:
            vs = [vert(p) for p in pts]
            if len(set(vs)) < 3 or len(set(vs)) != len(vs):
                continue
            try:
                f = bm.faces.new(vs)
            except ValueError:
                # the same face twice (coplanar duplicate): skip it, it would z-fight anyway
                continue
            f.material_index = si
            f.smooth = name.startswith("tree_gc_") and slot == "leaf"
            for loop, (u, v) in zip(f.loops, uvs):
                loop[uv].uv = (u, v)
    if name.startswith("gc_"):
        bm.normal_update()
        hardware = {"trim", "door", "metal", "frame", "pot", "fabric", "timber"}
        edges = [edge for edge in bm.edges if edge.is_manifold and
                 all(slots[f.material_index] in hardware for f in edge.link_faces)
                 and edge.calc_face_angle(0.0) > math.radians(50)]
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=0.008, segments=3,
                            affect="EDGES", clamp_overlap=True, harden_normals=True)
        for face in bm.faces:
            if slots[face.material_index] in {"leaf", "flower", "flowerw"}:
                face.smooth = True
    bm.to_mesh(me)
    bm.free()
    for slot in slots:
        me.materials.append(material(slot))
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def bounds(geo):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for fl in geo.faces.values():
        for pts, _ in fl:
            for p in pts:
                lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
                hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


# ------------------------------------------------------------------ checks

def check_part(m):
    """A socket part must close its whole opening and stay inside the socket envelope."""
    s = kit.SOCKETS[m["socket"]]
    errs = []
    lo, hi = bounds(m["geo"])
    e = s["env"]
    tol = 1e-3
    if lo.x < e[0] - tol or hi.x > e[1] + tol or lo.y < e[2] - tol or hi.y > e[3] + tol or lo.z < e[4] - tol or hi.z > e[5] + tol:
        errs.append("outside envelope: %s..%s vs %s" % (tuple(round(c, 3) for c in lo), tuple(round(c, 3) for c in hi), e))
    # ray grid through the opening, from outside, must hit the part before the back of the envelope
    verts, polys = [], []
    for fl in m["geo"].faces.values():
        for pts, _ in fl:
            i0 = len(verts)
            verts.extend(pts)
            polys.append(list(range(i0, i0 + len(pts))))
    bvh = BVHTree.FromPolygons(verts, polys, all_triangles=False)
    misses = 0
    n = 24
    for i in range(n):
        for j in range(n):
            x = -s["w"] / 2 + s["w"] * (i + 0.5) / n
            y = s["h"] * (j + 0.5) / n
            # cast from just behind the facade plane backwards: whatever closes the hole
            # (a door, a panel, a recess back wall) must be there, within the envelope depth
            hit_front = bvh.ray_cast(Vector((x, y, e[5] + 1.0)), Vector((0, 0, -1)), e[5] + 1.0 - e[4] + 0.01)
            if hit_front[0] is None:
                misses += 1
    # a part for upper floors must keep clear of the socket below it (the ground floor's
    # stoops may reach down, nothing on an upper floor may)
    if "upper" in m["placement"] and lo.y < -0.36:
        errs.append("upper part reaches %.2f below its socket" % lo.y)
    if misses:
        errs.append("%d of %d rays pass through the opening" % (misses, n * n))
    return errs


def check_seams(mods):
    """Neighbouring bay shells must meet with the same wall profile at x = +-W/2."""
    errs = []
    by = {m["name"]: m for m in mods}
    for m in mods:
        if m["kind"] not in ("shell",) or not m.get("size"):
            continue
        W = m["size"][0]
        for side in (-1, 1):
            xs = side * W / 2
            prof = set()
            for fl in m["geo"].faces.values():
                for pts, _ in fl:
                    for p in pts:
                        if abs(p.x - xs) < 1e-4:
                            prof.add((round(p.y, 3), round(p.z, 3)))
            m.setdefault("profile", {})[side] = prof
    groups = {}
    for m in mods:
        if "profile" in m:
            groups.setdefault(m.get("seam", m["name"]), []).append(m)
    for key, ms in groups.items():
        ref = None
        for m in ms:
            for side in (-1, 1):
                outline = {p for p in m["profile"][side] if p[1] > -0.001 or True}
                ext = (min(p[0] for p in outline), max(p[0] for p in outline)) if outline else None
                if ref is None:
                    ref = (m["name"], ext)
                elif ext != ref[1]:
                    errs.append("seam %s: %s side %d spans %s, %s spans %s" % (key, m["name"], side, ext, ref[0], ref[1]))
    return errs


# ------------------------------------------------------------------ main

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    kit.build_all()
    problems = []
    for m in kit.MODULES:
        if m["kind"] == "part":
            for e in check_part(m):
                problems.append("%s: %s" % (m["name"], e))
    problems += check_seams(kit.MODULES)
    for p in problems:
        print("CHECK", p)
    print("CHECK %d modules, %d problems" % (len(kit.MODULES), len(problems)))
    if problems and "--force" not in sys.argv:
        sys.exit(1)

    os.makedirs(OUT, exist_ok=True)
    scene = bpy.context.scene
    fam_colls = {}
    manifest = {"version": 1, "units": "m", "front": "+z", "sockets": kit.SOCKETS, "families": kit.FAMILIES, "modules": {}}
    for m in kit.MODULES:
        fam = m["family"]
        if fam not in fam_colls:
            c = bpy.data.collections.new("res_" + fam)
            scene.collection.children.link(c)
            fam_colls[fam] = c
        ob = make_object(m["name"], m["geo"], fam_colls[fam])
        lo, hi = bounds(m["geo"])
        tags = {"family": fam, "kind": m["kind"], "placement": m["placement"]}
        if m["socket"]:
            tags["socket"] = m["socket"]
        for k, v in tags.items():
            ob[k] = v if not isinstance(v, list) else ",".join(v)
        entry = dict(tags)
        entry["aabb"] = [round(lo.x, 3), round(lo.y, 3), round(lo.z, 3), round(hi.x, 3), round(hi.y, 3), round(hi.z, 3)]
        if m.get("size"):
            entry["size"] = m["size"]
        if m["sockets"]:
            entry["sockets"] = m["sockets"]
        for k in ("tiers", "note", "anchors"):
            if k in m:
                entry[k] = m[k]
        entry["file"] = "res_%s.glb" % fam
        manifest["modules"][m["name"]] = entry

    for fam, c in fam_colls.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in c.objects:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = c.objects[0]
        path = os.path.join(OUT, "res_%s.glb" % fam)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                                  export_apply=True, export_extras=True, export_normals=True,
                                  export_texcoords=True, export_materials="EXPORT", export_cameras=False,
                                  export_lights=False, export_animations=False)
        print("EXPORT", path, len(c.objects))
    with open(os.path.join(OUT, "kit.json"), "w") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "residential_kit.blend"), compress=True)
    print("DONE", len(kit.MODULES), "modules")


if __name__ == "__main__":
    main()
