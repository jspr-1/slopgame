"""Geometry kit for the modular Village Mayors characters.

Blender coordinates throughout: X = the character's left, -Y = forward (the way the character faces),
Z = up, metres. The glTF exporter turns this into Godot's Y-up with the character facing +Z.

Every part is built from lofted rings (tubes, shells, lips) and conformal decals (things that sit on
the skin surface: eyes, brows, mouth, hair). Each piece carries the bones it may follow; weights come
from the distance to those bones in the rest pose, so a garment and the skin under it deform alike.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

V = Vector
TAU = 2.0 * math.pi


# ------------------------------------------------------------------ small maths

def lerp(a, b, t):
    return a + (b - a) * t


def clamp(x, a=0.0, b=1.0):
    return a if x < a else b if x > b else x


def smooth(a, b, x):
    t = clamp((x - a) / (b - a)) if b != a else (1.0 if x >= b else 0.0)
    return t * t * (3.0 - 2.0 * t)


def pchip(pts):
    """Monotone cubic through [(x, y), ...] sorted by x; returns f(x). Flat outside the range."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    n = len(pts)
    if n == 1:
        return lambda x: ys[0]
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    m = [0.0] * n
    m[0], m[-1] = d[0], d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            m[i] = 0.0
        else:
            w1 = 2 * (xs[i + 1] - xs[i]) + (xs[i] - xs[i - 1])
            w2 = (xs[i + 1] - xs[i]) + 2 * (xs[i] - xs[i - 1])
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])

    def f(x):
        if x <= xs[0]:
            return ys[0]
        if x >= xs[-1]:
            return ys[-1]
        i = 0
        while xs[i + 1] < x:
            i += 1
        h = xs[i + 1] - xs[i]
        t = (x - xs[i]) / h
        t2, t3 = t * t, t * t * t
        return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h * m[i]
                + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h * m[i + 1])
    return f


def catmull(pts, samples):
    """Smooth path through control points (Vectors); returns `samples` points, evenly in parameter."""
    P = [V(p) for p in pts]
    if len(P) == 2:
        return [P[0].lerp(P[1], i / (samples - 1)) for i in range(samples)]
    ext = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    segs = len(P) - 1
    # parameter by chord length so uneven spans stay even
    lens = [(P[i + 1] - P[i]).length for i in range(segs)]
    tot = sum(lens)
    out = []
    for k in range(samples):
        u = tot * k / (samples - 1)
        i = 0
        while i < segs - 1 and u > lens[i]:
            u -= lens[i]
            i += 1
        t = clamp(u / lens[i] if lens[i] > 0 else 0.0)
        p0, p1, p2, p3 = ext[i], ext[i + 1], ext[i + 2], ext[i + 3]
        t2, t3 = t * t, t * t * t
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    return out


def perp_frame(t, ref):
    """Frame (ex, ey) perpendicular to tangent t, ex as close to ref as possible, ex x ey = t."""
    t = t.normalized()
    ex = ref - t * ref.dot(t)
    if ex.length < 1e-6:
        ex = V((0, 0, 1)) - t * t.z
        if ex.length < 1e-6:
            ex = V((1, 0, 0))
    ex.normalize()
    ey = t.cross(ex)
    return ex, ey


def se(c, n):
    """Superellipse component."""
    return math.copysign(abs(c) ** (2.0 / n), c) if c != 0 else 0.0


# ------------------------------------------------------------------ skeleton (rest pose)

def mirror_name(n):
    if n.endswith('.L'):
        return n[:-2] + '.R'
    if n.endswith('.R'):
        return n[:-2] + '.L'
    return n


BONES = {}   # name -> (head, tail, parent)
ARM_DX = -0.03   # the arms sit this much closer in than the first draft
FOOT_X = 0.09
ORDER = []


def _b(name, h, t, parent):
    BONES[name] = (V(h), V(t), parent)
    ORDER.append(name)


def define_skeleton():
    BONES.clear()
    ORDER.clear()
    _b('root', (0, 0, 0), (0, 0.12, 0), None)
    _b('hips', (0, 0, 0.95), (0, 0, 1.05), 'root')
    _b('spine', (0, 0, 1.05), (0, 0.0, 1.20), 'hips')
    _b('chest', (0, 0, 1.20), (0, 0.005, 1.43), 'spine')
    _b('neck', (0, 0.005, 1.43), (0, 0.0, 1.535), 'chest')
    _b('head', (0, 0.0, 1.535), (0, 0.0, 1.80), 'neck')
    for s, sd in ((1, 'L'), (-1, 'R')):
        def X(p, dx=ARM_DX):
            return (s * (p[0] + dx), p[1], p[2])
        _b('shoulder.' + sd, X((0.03, 0.0, 1.405), 0.0), X((0.165, 0.012, 1.40)), 'chest')
        _b('upper_arm.' + sd, X((0.17, 0.012, 1.395)), X((0.212, 0.022, 1.112)), 'shoulder.' + sd)
        _b('forearm.' + sd, X((0.212, 0.022, 1.112)), X((0.232, 0.004, 0.862)), 'upper_arm.' + sd)
        _b('hand.' + sd, X((0.232, 0.004, 0.862)), X((0.238, -0.002, 0.79)), 'forearm.' + sd)
        for f, (y, zk, l1, l2) in FINGERS.items():
            k = V(X((0.237, y, zk)))
            d1 = V(X((-0.18, 0.0, -1.0), 0.0)).normalized()
            d2 = V(X((-0.42, 0.0, -1.0), 0.0)).normalized()
            j = k + d1 * l1
            _b('f_%s1.%s' % (f, sd), k, j, 'hand.' + sd)
            _b('f_%s2.%s' % (f, sd), j, j + d2 * l2, 'f_%s1.%s' % (f, sd))
        tb = V(X((0.228, -0.022, 0.842)))
        tm = V(X((0.214, -0.043, 0.812)))
        tt = V(X((0.205, -0.05, 0.783)))
        _b('thumb1.' + sd, tb, tm, 'hand.' + sd)
        _b('thumb2.' + sd, tm, tt, 'thumb1.' + sd)
        _b('thigh.' + sd, X((0.08, 0.0, 0.935), 0.0), X((0.086, -0.006, 0.505), 0.0), 'hips')
        _b('shin.' + sd, X((0.086, -0.006, 0.505), 0.0), X((0.09, 0.012, 0.088), 0.0), 'thigh.' + sd)
        _b('foot.' + sd, X((0.09, 0.012, 0.088), 0.0), X((0.092, -0.092, 0.026), 0.0), 'shin.' + sd)
        _b('toe.' + sd, X((0.092, -0.092, 0.026), 0.0), X((0.093, -0.155, 0.022), 0.0), 'foot.' + sd)


# finger: (y of knuckle, z of knuckle, proximal length, distal length) for the left hand
FINGERS = {
    'index': (-0.0235, 0.787, 0.044, 0.036),
    'middle': (-0.0075, 0.783, 0.049, 0.039),
    'ring': (0.008, 0.785, 0.045, 0.035),
    'pinky': (0.0225, 0.791, 0.035, 0.028),
}


def bh(n):
    return BONES[n][0]


def bt(n):
    return BONES[n][1]


def seg_dist(p, a, b):
    ab = b - a
    t = clamp((p - a).dot(ab) / max(ab.length_squared, 1e-12))
    return (p - (a + ab * t)).length, t


def side_bones(names, s):
    sd = 'L' if s > 0 else 'R'
    return [n.replace('.X', '.' + sd) for n in names]


# ------------------------------------------------------------------ parts

class Part:
    """One swappable piece (one Blender object, several materials, skinned to the shared skeleton)."""

    def __init__(self, name, slot):
        self.name = name
        self.slot = slot          # body / head / hair / top / bottom / shoes / acc
        self.verts = []
        self.weights = []         # per vertex: dict bone -> w
        self.faces = []           # (vert idx tuple, mat idx, uv tuple per corner, smooth)
        self.mats = []

    def mat(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    # -- weights
    def _w(self, p, bones, sharp=4.0):
        if callable(bones):
            return bones(p)
        if isinstance(bones, dict):
            return dict(bones)
        if len(bones) == 1:
            return {bones[0]: 1.0}
        ws = {}
        for b in bones:
            d, _ = seg_dist(p, bh(b), bt(b))
            ws[b] = 1.0 / (d + 0.004) ** sharp
        tot = sum(ws.values())
        return {k: v / tot for k, v in ws.items()}

    def add_vert(self, p, bones, sharp=4.0):
        self.verts.append(V(p))
        self.weights.append(self._w(V(p), bones, sharp))
        return len(self.verts) - 1

    def grid(self, rows, mat, bones, closed=True, uv=None, smooth=True, flip=False, sharp=4.0,
             cap0=False, cap1=False, uv_scale=1.0):
        """rows: list of rings (lists of points). Quads between consecutive rings.
        UVs: u = arc length around the ring, v = distance along the rows (metres * uv_scale)."""
        mi = self.mat(mat)
        nr = len(rows)
        nc = len(rows[0])
        idx = [[self.add_vert(p, bones, sharp) for p in r] for r in rows]
        # uv grid
        if uv is None:
            uvg = []
            vacc = 0.0
            for i, r in enumerate(rows):
                if i > 0:
                    c0 = sum(rows[i - 1], V()) / nc
                    c1 = sum(r, V()) / nc
                    vacc += (c1 - c0).length
                us = [0.0]
                for j in range(1, nc + (1 if closed else 0)):
                    us.append(us[-1] + (r[j % nc] - r[j - 1]).length)
                uvg.append([(u * uv_scale, vacc * uv_scale) for u in us])
        else:
            uvg = uv
        cols = nc if closed else nc - 1
        for i in range(nr - 1):
            for j in range(cols):
                j1 = (j + 1) % nc
                q = (idx[i][j], idx[i][j1], idx[i + 1][j1], idx[i + 1][j])
                quv = (uvg[i][j], uvg[i][j + 1], uvg[i + 1][j + 1], uvg[i + 1][j])
                if flip:
                    q = q[::-1]
                    quv = quv[::-1]
                self.faces.append((q, mi, quv, smooth))
        for (cap, ri, rev) in ((cap0, 0, True), (cap1, nr - 1, False)):
            if not cap:
                continue
            ring = rows[ri]
            c = sum(ring, V()) / nc
            if isinstance(cap, (int, float)) and not isinstance(cap, bool):
                # push the cap centre out along the loft direction
                other = sum(rows[1 if ri == 0 else nr - 2], V()) / nc
                c = c + (c - other).normalized() * cap
            ci = self.add_vert(c, bones, sharp)
            for j in range(cols):
                j1 = (j + 1) % nc
                tri = (idx[ri][j], idx[ri][j1], ci)
                if rev != flip:
                    tri = tri[::-1]
                self.faces.append((tri, mi, ((0, 0), (0.01, 0), (0.005, 0.01)), smooth))
        return idx

    def tri_fan(self, pts, center, mat, bones, smooth=True):
        mi = self.mat(mat)
        ids = [self.add_vert(p, bones) for p in pts]
        ci = self.add_vert(center, bones)
        n = len(ids)
        for j in range(n):
            self.faces.append(((ids[j], ids[(j + 1) % n], ci), mi, ((0, 0), (0.01, 0), (0.005, 0.01)), smooth))

    def merge(self, other):
        off = len(self.verts)
        self.verts += other.verts
        self.weights += other.weights
        remap = [self.mat(m) for m in other.mats]
        for (q, mi, quv, sm) in other.faces:
            self.faces.append((tuple(i + off for i in q), remap[mi], quv, sm))

    # -- to Blender
    def build(self, arm_obj, collection):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(v) for v in self.verts], [], [f[0] for f in self.faces])
        me.update()
        uvl = me.uv_layers.new(name='UVMap')
        li = 0
        for pi, poly in enumerate(me.polygons):
            f = self.faces[pi]
            poly.material_index = f[1]
            poly.use_smooth = f[3]
            for k in range(poly.loop_total):
                uvl.data[poly.loop_start + k].uv = f[2][k]
        # second UV set: the rest-pose height (and side) of every vertex, so the game can cut away
        # whatever of the trousers would show through an untucked top
        rest = me.uv_layers.new(name='Rest')
        for poly in me.polygons:
            for k in range(poly.loop_total):
                li = poly.loop_start + k
                v = self.verts[me.loops[li].vertex_index]
                rest.data[li].uv = (v.z, v.x)
        # keep the garment UVs first (TEXCOORD_0 / UV); the rest heights go out as TEXCOORD_1 / UV2
        me.uv_layers.active = uvl
        uvl.active_render = True
        for m in self.mats:
            me.materials.append(get_mat(m))
        ob = bpy.data.objects.new(self.name, me)
        collection.objects.link(ob)
        # weld coincident verts of separately built pieces is not wanted (seams stay crisp); just weights
        groups = {}
        for vi, ws in enumerate(self.weights):
            top = sorted(ws.items(), key=lambda kv: -kv[1])[:4]
            tot = sum(w for _, w in top) or 1.0
            for b, w in top:
                if w / tot < 0.002:
                    continue
                g = groups.get(b)
                if g is None:
                    g = ob.vertex_groups.new(name=b)
                    groups[b] = g
                g.add([vi], w / tot, 'REPLACE')
        mod = ob.modifiers.new('Armature', 'ARMATURE')
        mod.object = arm_obj
        ob.parent = arm_obj
        return ob


# ------------------------------------------------------------------ materials (preview colours; Godot replaces them)

MAT_COLORS = {}


def get_mat(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    col = MAT_COLORS.get(name.split('.')[0], (0.8, 0.8, 0.8, 1.0))
    col = tuple(((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92 for c in col[:3]) + (1.0,)
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    if bsdf:
        bsdf.inputs['Base Color'].default_value = col
        bsdf.inputs['Roughness'].default_value = 0.6
    m.diffuse_color = col
    return m


# ------------------------------------------------------------------ primitives

def ring(c, ex, ey, a, b, n=24, ex_n=2.0, phase=0.0, bulge=None):
    pts = []
    for j in range(n):
        th = phase + TAU * j / n
        x = se(math.cos(th), ex_n) * a
        y = se(math.sin(th), ex_n) * b
        if bulge:
            k = bulge(th)
            x *= k
            y *= k
        pts.append(c + ex * x + ey * y)
    return pts


def tube(part, path, radius, mat, bones, n=16, ref=V((1, 0, 0)), rb=None, ex_n=2.0, cap0=False, cap1=False,
         round0=0, round1=0, sharp=4.0, flip=False, uv_scale=1.0, twist=0.0, bulge=None):
    """Loft along a path of points. radius: f(t) or number; rb: second radius f(t) for ellipses.
    round0/round1: number of extra rings that close the end into a dome."""
    P = [V(p) for p in path]
    m = len(P)
    rows = []
    rfun = radius if callable(radius) else (lambda t, r=radius: r)
    bfun = rb if callable(rb) else (rfun if rb is None else (lambda t, r=rb: r))
    frames = []
    for i in range(m):
        t = P[min(i + 1, m - 1)] - P[max(i - 1, 0)]
        frames.append(perp_frame(t, ref))
    for i in range(m):
        tt = i / (m - 1)
        ex, ey = frames[i]
        rows.append(ring(P[i], ex, ey, rfun(tt), bfun(tt), n, ex_n, twist * tt, bulge))
    if round0:
        t = (P[1] - P[0]).normalized()
        ex, ey = frames[0]
        a, b = rfun(0), bfun(0)
        ext = []
        for k in range(1, round0 + 1):
            ang = (math.pi / 2) * k / (round0 + 0.6)
            ext.append(ring(P[0] - t * math.sin(ang) * min(a, b) * 0.9, ex, ey, a * math.cos(ang), b * math.cos(ang), n, ex_n, 0.0, bulge))
        rows = ext[::-1] + rows
        cap0 = cap0 or True
    if round1:
        t = (P[-1] - P[-2]).normalized()
        ex, ey = frames[-1]
        a, b = rfun(1), bfun(1)
        for k in range(1, round1 + 1):
            ang = (math.pi / 2) * k / (round1 + 0.6)
            rows.append(ring(P[-1] + t * math.sin(ang) * min(a, b) * 0.9, ex, ey, a * math.cos(ang), b * math.cos(ang), n, ex_n, twist, bulge))
        cap1 = cap1 or True
    return part.grid(rows, mat, bones, closed=True, cap0=cap0, cap1=cap1, sharp=sharp, flip=flip, uv_scale=uv_scale)


def ellipsoid(part, c, radii, mat, bones, n=20, m=12, rot=None, sharp=4.0):
    """UV ellipsoid; rot is a 3x3 Matrix (local axes as columns) or None."""
    R = rot or Matrix.Identity(3)
    rows = []
    for i in range(1, m):
        ph = -math.pi / 2 + math.pi * i / m
        cz, sz = math.cos(ph), math.sin(ph)
        r = []
        for j in range(n):
            th = TAU * j / n
            loc = V((radii[0] * cz * math.cos(th), radii[1] * cz * math.sin(th), radii[2] * sz))
            r.append(V(c) + R @ loc)
        rows.append(r)
    return part.grid(rows, mat, bones, closed=True, cap0=True, cap1=True, sharp=sharp)


def basis_from(z_axis, x_hint):
    z = V(z_axis).normalized()
    x = V(x_hint) - z * V(x_hint).dot(z)
    x.normalize()
    y = z.cross(x)
    return Matrix((x, y, z)).transposed()


# ------------------------------------------------------------------ surface helpers (raycast onto a mesh)

class Surface:
    def __init__(self, verts, faces):
        self.verts = [V(v) for v in verts]
        self.tree = BVHTree.FromPolygons(self.verts, faces, all_triangles=False, epsilon=0.0)

    def cast(self, origin, direction, far=2.0):
        loc, nor, _, _ = self.tree.ray_cast(V(origin), V(direction).normalized(), far)
        return loc, nor

    def nearest(self, p):
        loc, nor, _, d = self.tree.find_nearest(V(p))
        return loc, nor

    def front(self, x, z, off=0.0, y0=-0.5):
        loc, nor = self.cast((x, y0, z), (0, 1, 0))
        if loc is None:
            return None, None
        if nor.y > 0:
            nor = -nor
        return loc + nor * off, nor


def part_surface(part):
    return Surface(part.verts, [f[0] for f in part.faces])


# ------------------------------------------------------------------ armature

def make_armature(name='Rig'):
    arm = bpy.data.armatures.new(name)
    ob = bpy.data.objects.new(name, arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    for n in ORDER:
        h, t, par = BONES[n]
        eb = arm.edit_bones.new(n)
        eb.head = h
        eb.tail = t
        # roll: local Z toward the back for limbs, toward -Y for the spine, so mirrored sides match
        if n.endswith('.R'):
            eb.align_roll(V((0, 1, 0)) if abs((t - h).normalized().y) < 0.9 else V((0, 0, 1)))
        else:
            eb.align_roll(V((0, 1, 0)) if abs((t - h).normalized().y) < 0.9 else V((0, 0, 1)))
        if par:
            eb.parent = arm.edit_bones[par]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob
