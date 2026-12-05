"""Geometry helpers for the cargo company kit.

Everything is written in Godot space (x right along the street, y up, z out toward the
street; 1 unit = 1 m) and converted to Blender's Z-up space only when a mesh is made:
Godot (x, y, z) -> Blender (x, -z, y). glTF export turns it back, so a part written here
lands in Godot exactly where it was written.

A Geo collects faces per material name. Small parts (buckles, handles, thin frames) can go
in the "detail" layer, which becomes a separate mesh that Godot hides at distance.
UVs are planar in metres (scaled per material), so tiling textures line up across parts.
"""
import math
import bmesh
import bpy
from mathutils import Matrix, Vector


def gv(x, y, z):
    """Godot -> Blender."""
    return Vector((x, -z, y))


class Xf:
    """A 2D-ish transform stack: translation plus rotation about Y (and optional X/Z)."""

    def __init__(self):
        self.stack = [Matrix.Identity(4)]

    @property
    def m(self):
        return self.stack[-1]

    def push(self, pos=(0, 0, 0), ry=0.0, rx=0.0, rz=0.0):
        t = Matrix.Translation(Vector(pos))
        r = Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")
        self.stack.append(self.m @ t @ r)

    def pop(self):
        self.stack.pop()


class Geo:
    def __init__(self, name):
        self.name = name
        self.layers = {"main": {}, "detail": {}}   # layer -> mat -> [(pts, uvs)]
        self.xf = Xf()
        self.layer = "main"
        self.uv_scale = {}

    # ------------------------------------------------------------------ raw

    def _tp(self, p):
        v = self.xf.m @ Vector((p[0], p[1], p[2], 1.0))
        return Vector((v[0], v[1], v[2]))

    def poly(self, mat, pts, flip=False):
        pts = [self._tp(p) for p in pts]
        if flip:
            pts = pts[::-1]
        if len(pts) < 3:
            return
        n = Vector((0, 0, 0))
        for i in range(len(pts)):   # Newell normal (works for concave polygons)
            a, b = pts[i], pts[(i + 1) % len(pts)]
            n.x += (a.y - b.y) * (a.z + b.z)
            n.y += (a.z - b.z) * (a.x + b.x)
            n.z += (a.x - b.x) * (a.y + b.y)
        if n.length < 1e-9:
            return
        n.normalize()
        ax = max(range(3), key=lambda i: abs(n[i]))
        s = self.uv_scale.get(mat, 1.0)
        if ax == 0:
            uvs = [(-p.z * math.copysign(1, n.x) * s, p.y * s) for p in pts]
        elif ax == 1:
            uvs = [(p.x * s, -p.z * math.copysign(1, n.y) * s) for p in pts]
        else:
            uvs = [(p.x * math.copysign(1, n.z) * s, p.y * s) for p in pts]
        self.layers[self.layer].setdefault(mat, []).append((pts, uvs))

    def quad(self, mat, a, b, c, d):
        self.poly(mat, [a, b, c, d])

    # ------------------------------------------------------------------ solids

    def hull(self, mat, pts):
        """Convex hull of points (local space) as a closed solid."""
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(Vector(p))
        res = bmesh.ops.convex_hull(bm, input=bm.verts)
        for g in res.get("geom_interior", []) + res.get("geom_unused", []):
            if isinstance(g, bmesh.types.BMVert) and g.is_valid:
                bm.verts.remove(g)
        bmesh.ops.dissolve_limit(bm, angle_limit=0.01, verts=bm.verts, edges=bm.edges)
        bm.normal_update()
        for f in bm.faces:
            self.poly(mat, [tuple(v.co) for v in f.verts])
        bm.free()

    def box(self, mat, c, size, bevel=0.0, ry=0.0, skip=()):
        """Box centred at c. bevel > 0 chamfers every edge (soft highlight on corners)."""
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        self.xf.push(c, ry)
        if bevel > 0:
            b = min(bevel, hx * 0.9, hy * 0.9, hz * 0.9)
            pts = []
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        pts.append((sx * hx, sy * (hy - b), sz * (hz - b)))
                        pts.append((sx * (hx - b), sy * hy, sz * (hz - b)))
                        pts.append((sx * (hx - b), sy * (hy - b), sz * hz))
            self.hull(mat, pts)
        else:
            P = lambda x, y, z: (x, y, z)
            x0, x1, y0, y1, z0, z1 = -hx, hx, -hy, hy, -hz, hz
            if "+z" not in skip:
                self.quad(mat, P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1))
            if "-z" not in skip:
                self.quad(mat, P(x1, y0, z0), P(x0, y0, z0), P(x0, y1, z0), P(x1, y1, z0))
            if "+x" not in skip:
                self.quad(mat, P(x1, y0, z1), P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1))
            if "-x" not in skip:
                self.quad(mat, P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1), P(x0, y1, z0))
            if "+y" not in skip:
                self.quad(mat, P(x0, y1, z1), P(x1, y1, z1), P(x1, y1, z0), P(x0, y1, z0))
            if "-y" not in skip:
                self.quad(mat, P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1))
        self.xf.pop()

    def box_ab(self, mat, a, b, bevel=0.0, skip=()):
        c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
        s = (abs(b[0] - a[0]), abs(b[1] - a[1]), abs(b[2] - a[2]))
        self.box(mat, c, s, bevel, skip=skip)

    def prism(self, mat, profile, z0, z1, axis="z", caps=True):
        """Extrude a 2D profile. axis z: profile in (x, y), from z0 to z1.
        axis x: profile in (z, y) from x0=z0 to x1=z1. Profile counter-clockwise seen from +axis."""
        def P(u, v, w):
            if axis == "z":
                return (u, v, w)
            return (w, v, -u) if False else (w, v, u)
        n = len(profile)
        # orientation: make sure side faces point outwards
        area = sum(profile[i][0] * profile[(i + 1) % n][1] - profile[(i + 1) % n][0] * profile[i][1] for i in range(n))
        pr = profile if area > 0 else profile[::-1]
        for i in range(n):
            a, b = pr[i], pr[(i + 1) % n]
            if axis == "z":
                self.quad(mat, (a[0], a[1], z1), (a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1))
            else:
                self.quad(mat, (z0, a[1], a[0]), (z1, a[1], a[0]), (z1, b[1], b[0]), (z0, b[1], b[0]))
        if caps:
            if axis == "z":
                self.poly(mat, [(p[0], p[1], z1) for p in pr])
                self.poly(mat, [(p[0], p[1], z0) for p in pr[::-1]])
            else:
                self.poly(mat, [(z1, p[1], p[0]) for p in pr[::-1]])
                self.poly(mat, [(z0, p[1], p[0]) for p in pr])

    def cyl(self, mat, c, r, h, axis="y", seg=12, r2=None, caps=True):
        r2 = r if r2 is None else r2
        ring0, ring1 = [], []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            ca, sa = math.cos(a), math.sin(a)
            if axis == "y":
                ring0.append((c[0] + r * ca, c[1] - h / 2, c[2] + r * sa))
                ring1.append((c[0] + r2 * ca, c[1] + h / 2, c[2] + r2 * sa))
            elif axis == "x":
                ring0.append((c[0] - h / 2, c[1] + r * ca, c[2] + r * sa))
                ring1.append((c[0] + h / 2, c[1] + r2 * ca, c[2] + r2 * sa))
            else:
                ring0.append((c[0] + r * ca, c[1] + r * sa, c[2] - h / 2))
                ring1.append((c[0] + r2 * ca, c[1] + r2 * sa, c[2] + h / 2))
        flip = axis == "y"
        for i in range(seg):
            j = (i + 1) % seg
            self.poly(mat, [ring0[i], ring0[j], ring1[j], ring1[i]], flip)
        if caps:
            self.poly(mat, ring1, flip)
            self.poly(mat, ring0[::-1], flip)
        # fix orientation per axis: hull-like check done by Newell normal in poly()

    def beam(self, mat, a, b, w, h=None, bevel=0.0):
        """A square-section member from a to b (any direction)."""
        h = w if h is None else h
        a, b = Vector(a), Vector(b)
        d = b - a
        L = d.length
        if L < 1e-6:
            return
        f = d.normalized()
        up = Vector((0, 1, 0)) if abs(f.y) < 0.95 else Vector((1, 0, 0))
        r = up.cross(f).normalized()
        u = f.cross(r).normalized()
        m = Matrix(((r.x, u.x, f.x, (a.x + b.x) / 2), (r.y, u.y, f.y, (a.y + b.y) / 2),
                    (r.z, u.z, f.z, (a.z + b.z) / 2), (0, 0, 0, 1)))
        self.xf.stack.append(self.xf.m @ m)
        self.box(mat, (0, 0, 0), (w, h, L), bevel)
        self.xf.pop()

    # ------------------------------------------------------------------ output

    def to_objects(self, mats, collection, parent=None, name=None):
        out = []
        for layer, by_mat in self.layers.items():
            if not by_mat:
                continue
            nm = (name or self.name) + ("" if layer == "main" else "_detail")
            me = bpy.data.meshes.new(nm)
            verts, faces, uvs, mat_idx = [], [], [], []
            order = sorted(by_mat.keys())
            for mi, mat in enumerate(order):
                for pts, uv in by_mat[mat]:
                    base = len(verts)
                    verts.extend(gv(p.x, p.y, p.z) for p in pts)
                    faces.append(list(range(base, base + len(pts))))
                    uvs.append(uv)
                    mat_idx.append(mi)
            me.from_pydata([tuple(v) for v in verts], [], faces)
            me.validate(clean_customdata=False)
            uvl = me.uv_layers.new(name="UVMap")
            li = 0
            for pi, poly in enumerate(me.polygons):
                for k, loop in enumerate(poly.loop_indices):
                    uvl.data[loop].uv = uvs[pi][k]
            for mat in order:
                me.materials.append(mats[mat])
            for pi, poly in enumerate(me.polygons):
                poly.material_index = mat_idx[pi]
                poly.use_smooth = False
            ob = bpy.data.objects.new(nm, me)
            collection.objects.link(ob)
            if parent is not None:
                ob.parent = parent
            # merge coincident vertices per material so the mesh is light, keep flat shading
            bm = bmesh.new()
            bm.from_mesh(me)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
            bm.to_mesh(me)
            bm.free()
            out.append(ob)
        return out


def empty(name, pos, collection, parent=None, ry=0.0, size=0.5, kind="ARROWS"):
    """A named marker. pos and ry in Godot space; the empty's local -Y (Blender) = Godot +Z forward."""
    ob = bpy.data.objects.new(name, None)
    ob.empty_display_type = kind
    ob.empty_display_size = size
    collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    ob.location = gv(*pos)
    ob.rotation_euler = (0, 0, ry)   # Godot yaw about +Y == Blender rotation about +Z
    return ob


def col_box(name, c, size, collection, parent=None, ry=0.0):
    """Collision-only convex box (Godot -convcolonly import hint)."""
    g = Geo(name)
    g.box("col", c, size, 0.0, ry)
    return _col_mesh(name, g, collection, parent)


def col_hull(name, pts, collection, parent=None):
    """Collision-only convex hull of points (ramps)."""
    g = Geo(name)
    g.hull("col", pts)
    return _col_mesh(name, g, collection, parent)


def _col_mesh(name, g, collection, parent):
    me = bpy.data.meshes.new(name + "-convcolonly")
    verts, faces = [], []
    for pts, _ in g.layers["main"]["col"]:
        base = len(verts)
        verts.extend(gv(p.x, p.y, p.z) for p in pts)
        faces.append(list(range(base, base + len(pts))))
    me.from_pydata([tuple(v) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name + "-convcolonly", me)
    collection.objects.link(ob)
    if parent is not None:
        ob.parent = parent
    return ob
