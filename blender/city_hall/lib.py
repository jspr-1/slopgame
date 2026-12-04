"""Small geometry kit for building game architecture with Blender headless.

All coordinates handed to this kit are GODOT coordinates (x right, y up, z toward the viewer /
"front"). They are converted to Blender's Z-up space on the way in, so the glTF export (+Y up)
lands back in Godot exactly where they were written.

Geometry is collected per output object (stage group, collision class, shading). Every face keeps
its own material, so one object can carry several materials. UVs are world-space box projections
(1 texture tile = the material's `tile` in metres), so textures keep the same scale everywhere.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Vector

# ------------------------------------------------------------------ colours / materials


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hexcol(h, a=1.0):
    h = h.lstrip('#')
    return tuple(srgb_to_lin(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (a,)


MAT_DEFS = {}
_mats = {}
TEXDIR = ''


def define_materials(defs, texdir):
    global TEXDIR
    TEXDIR = texdir
    MAT_DEFS.update(defs)


def get_mat(name):
    if name in _mats:
        return _mats[name]
    d = MAT_DEFS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = d.get('rough', 0.6)
    bsdf.inputs['Metallic'].default_value = d.get('metal', 0.0)
    if 'tex' in d:
        img = bpy.data.images.load(os.path.join(TEXDIR, d['tex']), check_existing=True)
        tn = nt.nodes.new('ShaderNodeTexImage')
        tn.image = img
        nt.links.new(tn.outputs['Color'], bsdf.inputs['Base Color'])
    else:
        bsdf.inputs['Base Color'].default_value = hexcol(d.get('col', '#ff00ff'))
    if 'alpha' in d:
        bsdf.inputs['Alpha'].default_value = d['alpha']
        try:
            m.surface_render_method = 'BLENDED'
        except Exception:
            m.blend_method = 'BLEND'
    if 'emit' in d:
        bsdf.inputs['Emission Color'].default_value = hexcol(d['emit'])
        bsdf.inputs['Emission Strength'].default_value = d.get('strength', 1.0)
    _mats[name] = m
    return m


# ------------------------------------------------------------------ accumulation

def B(p):
    """Godot -> Blender coordinates."""
    return (p[0], -p[2], p[1])


def rot_y(x, z, a):
    """Godot yaw: positive a turns +x toward -z (Basis(Vector3.UP, a))."""
    c, s = math.cos(a), math.sin(a)
    return x * c + z * s, -x * s + z * c


class Acc:
    def __init__(self, name, grp, sh):
        self.name = name
        self.grp = grp
        self.sh = sh
        self.verts = []
        self.faces = []
        self.fmat = []
        self.mats = []
        self.uv = []   # per face: list of uv per loop (or None -> box project)

    def mat_index(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def add(self, verts_g, faces, mat, uvs=None):
        base = len(self.verts)
        self.verts.extend(verts_g)
        mi = self.mat_index(mat)
        for i, f in enumerate(faces):
            self.faces.append(tuple(base + j for j in f))
            self.fmat.append(mi)
            self.uv.append(uvs[i] if uvs else None)


ACCS = {}
GROUPS = ('S123', 'S1', 'S12', 'S2', 'S23', 'S3')
CUR = {'grp': 'T12345'}


def group(g):
    CUR['grp'] = g


def acc(cls='col', sh=0.02, grp=None, name=None):
    grp = grp or CUR['grp']
    if name is None:
        tag = 'flat' if sh == 0 else ('smooth' if sh == 'smooth' else 'b%03d' % int(round(sh * 1000)))
        name = '%s__%s__%s' % (grp, cls, tag)
    key = name
    if key not in ACCS:
        ACCS[key] = Acc(name, grp, sh)
    return ACCS[key]


# ------------------------------------------------------------------ primitives (Godot coords)

def _xf(pts, c, yaw):
    out = []
    for (x, y, z) in pts:
        if yaw:
            x, z = rot_y(x, z, yaw)
        out.append((x + c[0], y + c[1], z + c[2]))
    return out


BOX_FACES = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]


def box(c, s, mat, cls='col', sh=0.02, yaw=0.0, grp=None, a=None):
    """Axis-aligned (then yawed) box. c = centre, s = full size (Godot coords)."""
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    pts = [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz),
           (-hx, hy, -hz), (hx, hy, -hz), (hx, hy, hz), (-hx, hy, hz)]
    (a or acc(cls, sh, grp)).add(_xf(pts, c, yaw), BOX_FACES, mat)


def bx(x0, x1, y0, y1, z0, z1, mat, cls='col', sh=0.02, grp=None, a=None):
    """Box from min/max extents."""
    box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), mat, cls, sh, 0.0, grp, a)


def loft(rings, mat, cls='col', sh=0.02, grp=None, closed=True, caps=True, a=None):
    """rings: list of rings, each a list of Godot points (same length). Connects them with quads."""
    n = len(rings[0])
    verts = [p for r in rings for p in r]
    faces = []
    m = n if closed else n - 1
    for i in range(len(rings) - 1):
        for j in range(m):
            j2 = (j + 1) % n
            faces.append((i * n + j, i * n + j2, (i + 1) * n + j2, (i + 1) * n + j))
    if caps and closed:
        faces.append(tuple(reversed(range(n))))
        last = (len(rings) - 1) * n
        faces.append(tuple(last + j for j in range(n)))
    (a or acc(cls, sh, grp)).add(verts, faces, mat)


def prism(poly, y0, y1, mat, cls='col', sh=0.02, grp=None, a=None):
    """Extrude a 2D polygon [(x, z), ...] from y0 to y1."""
    rings = [[(x, y0, z) for (x, z) in poly], [(x, y1, z) for (x, z) in poly]]
    loft(rings, mat, cls, sh, grp, a=a)


def arc_pts(cx, cz, r, a0, a1, n):
    """Points on a horizontal arc; angle 0 = +z (toward the front), positive toward +x."""
    return [(cx + r * math.sin(a0 + (a1 - a0) * i / n), cz + r * math.cos(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def sector(cx, cz, r0, r1, a0, a1, y0, y1, mat, n=24, cls='col', sh=0.02, grp=None, a=None):
    """Annular sector slab (curved desks, steps, rings)."""
    if r0 > 0 and a1 - a0 >= 2 * math.pi - 1e-6:
        # a full ring would close into a disc as one polygon: build it from two halves
        m = (a0 + a1) / 2
        sector(cx, cz, r0, r1, a0, m, y0, y1, mat, max(4, n // 2), cls, sh, grp, a)
        sector(cx, cz, r0, r1, m, a1, y0, y1, mat, max(4, n // 2), cls, sh, grp, a)
        return
    outer = arc_pts(cx, cz, r1, a0, a1, n)
    inner = arc_pts(cx, cz, r0, a0, a1, n)
    poly = outer + list(reversed(inner))
    prism(poly, y0, y1, mat, cls, sh, grp, a)


def cyl(c, r, h, mat, n=24, r_top=None, cls='col', sh=0.0, grp=None, a=None):
    """Vertical cylinder / cone frustum, c = centre of the bottom."""
    rt = r if r_top is None else r_top
    ring0 = [(c[0] + r * math.cos(2 * math.pi * i / n), c[1], c[2] + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
    ring1 = [(c[0] + rt * math.cos(2 * math.pi * i / n), c[1] + h, c[2] + rt * math.sin(2 * math.pi * i / n)) for i in range(n)]
    loft([ring0, ring1], mat, cls, sh, grp, a=a)


def rod(p0, p1, r, mat, n=12, cls='nc', sh=0.0, grp=None, a=None):
    """Cylinder between two points (any direction)."""
    p0 = Vector(p0); p1 = Vector(p1)
    d = (p1 - p0).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
    s1 = d.cross(up).normalized()
    s2 = d.cross(s1).normalized()
    rings = []
    for p in (p0, p1):
        rings.append([tuple(p + (s1 * math.cos(2 * math.pi * i / n) + s2 * math.sin(2 * math.pi * i / n)) * r) for i in range(n)])
    loft(rings, mat, cls, sh, grp, a=a)


def blob(c, radii, mat, subdiv=2, seed=0, wobble=0.12, cls='nc', grp=None, a=None):
    """Soft stylized blob (tree canopy, shrub): a noisy icosphere."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
    rnd = random.Random(seed)
    ph = [rnd.random() * 6.28 for _ in range(6)]
    verts = []
    for v in bm.verts:
        x, y, z = v.co.x, v.co.z, -v.co.y
        k = 1.0 + wobble * (math.sin(3.1 * x + ph[0]) * math.sin(2.7 * y + ph[1]) + 0.6 * math.sin(4.3 * z + ph[2] + 2 * x))
        verts.append((c[0] + x * radii[0] * k, c[1] + y * radii[1] * k, c[2] + z * radii[2] * k))
    faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    (a or acc(cls, 'smooth', grp)).add(verts, faces, mat)


def cloth(p_top_left, width, height, mat, yaw=0.0, waves=2.0, amp=0.05, thick=0.012, nx=14, ny=8, cls='nc', grp=None, a=None):
    """A hanging fabric panel (flag, banner) with soft vertical folds, facing +z before yaw."""
    rings = []
    for j in range(ny + 1):
        y = -height * j / ny
        row_f, row_b = [], []
        for i in range(nx + 1):
            x = width * i / nx
            w = amp * math.sin(i / nx * math.pi * 2 * waves) * (0.6 + 0.4 * j / ny)
            row_f.append((x, y, w + thick / 2))
            row_b.append((x, y, w - thick / 2))
        rings.append((row_f, row_b))
    verts = []
    faces = []
    W = nx + 1
    for j in range(ny + 1):
        verts.extend(_xf(rings[j][0], p_top_left, yaw))
    for j in range(ny + 1):
        verts.extend(_xf(rings[j][1], p_top_left, yaw))
    off = (ny + 1) * W
    for j in range(ny):
        for i in range(nx):
            a0 = j * W + i
            faces.append((a0, a0 + 1, a0 + W + 1, a0 + W))
            faces.append((off + a0, off + a0 + W, off + a0 + W + 1, off + a0 + 1))
    # rims
    for j in range(ny):
        for i in (0, nx):
            a0 = j * W + i
            faces.append((a0, a0 + W, off + a0 + W, off + a0))
    for i in range(nx):
        for j in (0, ny):
            a0 = j * W + i
            faces.append((a0, off + a0, off + a0 + 1, a0 + 1))
    (a or acc(cls, 'smooth', grp)).add(verts, faces, mat)


def text_geo(txt, size, depth, spacing=1.0, font=None, align='CENTER'):
    """Returns (verts, faces) of a text in Godot coords: on the XY plane, extruded toward +z (0..depth)."""
    c = bpy.data.curves.new('txt', 'FONT')
    c.body = txt
    c.size = size
    c.extrude = depth / 2
    c.space_character = spacing
    c.align_x = align
    c.align_y = 'CENTER'
    if font:
        c.font = font
    o = bpy.data.objects.new('txt', c)
    bpy.context.scene.collection.objects.link(o)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    verts = [(v.co.x, v.co.y, v.co.z + depth / 2) for v in me.vertices]
    faces = [tuple(p.vertices) for p in me.polygons]
    bpy.data.objects.remove(o)
    bpy.data.curves.remove(c)
    bpy.data.meshes.remove(me)
    return verts, faces


def text(txt, c, size, depth, mat, yaw=0.0, cls='nc', grp=None, spacing=1.0, a=None):
    v, f = text_geo(txt, size, depth, spacing)
    (a or acc(cls, 0, grp)).add(_xf(v, c, yaw), f, mat)


# ------------------------------------------------------------------ build objects

def _uv_for(vg, mat):
    tile = MAT_DEFS.get(mat, {}).get('tile', 1.0)
    return tile


def build_objects(empties):
    made = []
    for key, A in ACCS.items():
        if not A.faces:
            continue
        me = bpy.data.meshes.new(A.name)
        me.from_pydata([B(v) for v in A.verts], [], A.faces)
        me.update()
        for m in A.mats:
            me.materials.append(get_mat(m))
        for i, p in enumerate(me.polygons):
            p.material_index = A.fmat[i]
        # world-space box UVs (Godot axes)
        uvl = me.uv_layers.new(name='UVMap')
        for p in me.polygons:
            if A.uv[p.index] is not None:
                for k, li in enumerate(p.loop_indices):
                    uvl.data[li].uv = A.uv[p.index][k]
                continue
            n = p.normal  # blender
            gx, gy, gz = n.x, n.z, -n.y
            tile = MAT_DEFS.get(A.mats[A.fmat[p.index]], {}).get('tile', 1.0)
            ax = max(abs(gx), abs(gy), abs(gz))
            for li in p.loop_indices:
                v = me.vertices[me.loops[li].vertex_index].co
                X, Y, Z = v.x, v.z, -v.y
                if ax == abs(gy):
                    u, w = X, -Z
                elif ax == abs(gx):
                    u, w = (Z if gx > 0 else -Z), Y
                else:
                    u, w = (X if gz > 0 else -X), Y
                uvl.data[li].uv = (u / tile, w / tile)
        ob = bpy.data.objects.new(A.name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = get_empty(A.grp)
        # normals outward, shading
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if A.sh == 'smooth':
            for f in bm.faces:
                f.smooth = True
            for e in bm.edges:
                if e.is_manifold and len(e.link_faces) == 2:
                    if e.link_faces[0].normal.angle(e.link_faces[1].normal, 0) > math.radians(78):
                        e.smooth = False
        elif A.sh and A.sh != 0:
            for f in bm.faces:
                f.smooth = True
        bm.to_mesh(me)
        bm.free()
        if isinstance(A.sh, float) and A.sh > 0:
            md = ob.modifiers.new('bevel', 'BEVEL')
            md.width = A.sh
            md.segments = 2
            md.limit_method = 'ANGLE'
            md.angle_limit = math.radians(40)
            md.harden_normals = True
            md.miter_outer = 'MITER_ARC'
            md.use_clamp_overlap = True
        made.append(ob)
    return made


def apply_modifiers(ob):
    bpy.context.view_layer.objects.active = ob
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def engrave(target_name, cutter_verts_g, cutter_faces, mat):
    """Boolean-subtract a cutter (Godot coords) from an object; the cut faces take `mat`."""
    ob = bpy.data.objects[target_name]
    me = bpy.data.meshes.new('cutter')
    me.from_pydata([B(v) for v in cutter_verts_g], [], cutter_faces)
    me.materials.append(get_mat(mat))
    me.update()
    cut = bpy.data.objects.new('cutter', me)
    bpy.context.scene.collection.objects.link(cut)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    md = ob.modifiers.new('engrave', 'BOOLEAN')
    md.operation = 'DIFFERENCE'
    md.solver = 'EXACT'
    md.object = cut
    md.material_mode = 'TRANSFER'
    md.use_self = True
    md.use_hole_tolerant = True
    apply_modifiers(ob)
    bpy.data.objects.remove(cut)


def marker(name, p, grp):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = B(p)
    e.parent = get_empty(grp)
    return e


EMPTIES = {}


def get_empty(g):
    if 'root' not in EMPTIES:
        root = bpy.data.objects.new('CityHall', None)
        bpy.context.scene.collection.objects.link(root)
        EMPTIES['root'] = root
    if g not in EMPTIES:
        e = bpy.data.objects.new(g, None)
        bpy.context.scene.collection.objects.link(e)
        e.parent = EMPTIES['root']
        EMPTIES[g] = e
    return EMPTIES[g]


def make_group_empties():
    return EMPTIES
