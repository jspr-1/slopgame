"""Geometry helpers for the residential kit.

All coordinates are written in Godot space (x right along the facade, y up, z out towards
the street; 1 unit = 1 m) and converted to Blender's Z-up space only when a mesh is made.
UVs are in metres, so the 1 m tileable textures line up across modules on the 1 m grid.

A Geo collects faces per material slot. Slots are names, not materials: Godot assigns the
real finish to each slot per building ("wall" gets the building's finish, "roof" the
family's roof, and so on), so one mesh serves every finish.
"""
import math
from mathutils import Vector

# Material slots shared by every module. Godot maps them to materials (see res_kit.gd).
SLOTS = ["wall", "plinth", "trim", "timber", "frame", "door", "glass", "roof", "metal",
         "glow", "leaf", "bark", "grass", "paving", "soil", "brickg", "fabric", "pot", "flower",
         "flowerw", "hay", "membrane"]

T = 0.3          # outer wall thickness
EPS = 1e-6


def V(x, y, z):
    return Vector((float(x), float(y), float(z)))


class Frame:
    """A local wall frame: u runs along the wall, v up, n out of the wall."""

    def __init__(self, origin, right, up=(0, 1, 0)):
        self.o = V(*origin)
        self.r = V(*right).normalized()
        self.up = V(*up).normalized()
        self.n = self.r.cross(self.up).normalized()

    def p(self, u, v, n=0.0):
        return self.o + self.r * u + self.up * v + self.n * n


FRONT = Frame((0, 0, 0), (1, 0, 0))


def front_at(z):
    return Frame((0, 0, z), (1, 0, 0))


def back_at(z):
    return Frame((0, 0, z), (-1, 0, 0))


def left_at(x):      # wall on the -x side, facing -x
    return Frame((x, 0, 0), (0, 0, 1))


def right_at(x):     # wall on the +x side, facing +x
    return Frame((x, 0, 0), (0, 0, -1))


class Geo:
    def __init__(self):
        self.faces = {}   # slot -> list of (pts, uvs)

    # -------------------------------------------------------------- raw faces

    def poly(self, slot, pts, uv=None):
        pts = [V(*p) if not isinstance(p, Vector) else p.copy() for p in pts]
        if len(pts) < 3:
            return
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if n.length < 1e-9 and len(pts) > 3:
            n = (pts[2] - pts[0]).cross(pts[3] - pts[0])
        if n.length < 1e-9:
            return
        n.normalize()
        if uv is None:
            uv = auto_axes(n)
        U, Vv = uv
        uvs = [(p.dot(U), p.dot(Vv)) for p in pts]
        self.faces.setdefault(slot, []).append((pts, uvs))

    def quad(self, slot, a, b, c, d, uv=None):
        self.poly(slot, [a, b, c, d], uv)

    def merge(self, other, xform=None):
        for slot, fl in other.faces.items():
            for pts, uvs in fl:
                if xform is not None:
                    pts = [xform(p) for p in pts]
                self.faces.setdefault(slot, []).append((pts, uvs))

    # -------------------------------------------------------------- boxes

    def box(self, slot, x0, x1, y0, y1, z0, z1, skip=(), uvs_world=True):
        """Axis-aligned box. skip may hold any of +x -x +y -y +z -z."""
        x0, x1 = min(x0, x1), max(x0, x1)
        y0, y1 = min(y0, y1), max(y0, y1)
        z0, z1 = min(z0, z1), max(z0, z1)
        if x1 - x0 < EPS or y1 - y0 < EPS or z1 - z0 < EPS:
            return
        P = lambda x, y, z: V(x, y, z)
        if "+z" not in skip:
            self.quad(slot, P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1))
        if "-z" not in skip:
            self.quad(slot, P(x1, y0, z0), P(x0, y0, z0), P(x0, y1, z0), P(x1, y1, z0))
        if "+x" not in skip:
            self.quad(slot, P(x1, y0, z1), P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1))
        if "-x" not in skip:
            self.quad(slot, P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1), P(x0, y1, z0))
        if "+y" not in skip:
            self.quad(slot, P(x0, y1, z1), P(x1, y1, z1), P(x1, y1, z0), P(x0, y1, z0))
        if "-y" not in skip:
            self.quad(slot, P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1))

    def fbox(self, slot, F, u0, u1, v0, v1, n0, n1, skip=()):
        """Box in a wall frame (u along, v up, n out)."""
        u0, u1 = min(u0, u1), max(u0, u1)
        v0, v1 = min(v0, v1), max(v0, v1)
        n0, n1 = min(n0, n1), max(n0, n1)
        if u1 - u0 < EPS or v1 - v0 < EPS or n1 - n0 < EPS:
            return
        p = F.p
        if "+n" not in skip:
            self.quad(slot, p(u0, v0, n1), p(u1, v0, n1), p(u1, v1, n1), p(u0, v1, n1))
        if "-n" not in skip:
            self.quad(slot, p(u1, v0, n0), p(u0, v0, n0), p(u0, v1, n0), p(u1, v1, n0))
        if "+u" not in skip:
            self.quad(slot, p(u1, v0, n1), p(u1, v0, n0), p(u1, v1, n0), p(u1, v1, n1))
        if "-u" not in skip:
            self.quad(slot, p(u0, v0, n0), p(u0, v0, n1), p(u0, v1, n1), p(u0, v1, n0))
        if "+v" not in skip:
            self.quad(slot, p(u0, v1, n1), p(u1, v1, n1), p(u1, v1, n0), p(u0, v1, n0))
        if "-v" not in skip:
            self.quad(slot, p(u0, v0, n0), p(u1, v0, n0), p(u1, v0, n1), p(u0, v0, n1))

    def cyl(self, slot, cx, cz, y0, y1, r, seg=8, r1=None, cap=True):
        r1 = r if r1 is None else r1
        pts0 = [V(cx + r * math.cos(a), y0, cz + r * math.sin(a)) for a in [i * 2 * math.pi / seg for i in range(seg)]]
        pts1 = [V(cx + r1 * math.cos(a), y1, cz + r1 * math.sin(a)) for a in [i * 2 * math.pi / seg for i in range(seg)]]
        for i in range(seg):
            j = (i + 1) % seg
            self.quad(slot, pts0[j], pts0[i], pts1[i], pts1[j])
        if cap:
            self.poly(slot, pts1[::-1])
            self.poly(slot, pts0)

    def blob(self, slot, cx, cy, cz, rx, ry, rz, seg=7, rings=5, jitter=0.0, seed=0):
        """Faceted ellipsoid (foliage, shrubs)."""
        import random
        rnd = random.Random(seed)
        rows = []
        for i in range(rings + 1):
            t = math.pi * i / rings
            row = []
            for k in range(seg):
                a = 2 * math.pi * k / seg + (0.5 if i % 2 else 0) * 2 * math.pi / seg
                j = 1 + (rnd.uniform(-jitter, jitter) if 0 < i < rings else 0)
                row.append(V(cx + rx * math.sin(t) * math.cos(a) * j, cy - ry * math.cos(t) * j, cz + rz * math.sin(t) * math.sin(a) * j))
            rows.append(row)
        for i in range(rings):
            for k in range(seg):
                k2 = (k + 1) % seg
                a, b, c, d = rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k]
                if i == 0:
                    self.poly(slot, [d, c, a])
                elif i == rings - 1:
                    self.poly(slot, [d, b, a])
                else:
                    self.quad(slot, d, c, b, a)

    # -------------------------------------------------------------- walls

    def wall(self, slot, F, u0, u1, v0, v1, holes=(), n=0.0):
        """Flat wall face in frame F with rectangular holes [(u0,u1,v0,v1), ...]."""
        us = sorted({u0, u1} | {h[0] for h in holes} | {h[1] for h in holes})
        vs = sorted({v0, v1} | {h[2] for h in holes} | {h[3] for h in holes})
        us = [u for u in us if u0 - EPS <= u <= u1 + EPS]
        vs = [v for v in vs if v0 - EPS <= v <= v1 + EPS]
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                cu = (us[i] + us[i + 1]) / 2
                cv = (vs[j] + vs[j + 1]) / 2
                if any(h[0] < cu < h[1] and h[2] < cv < h[3] for h in holes):
                    continue
                self.quad(slot, F.p(us[i], vs[j], n), F.p(us[i + 1], vs[j], n), F.p(us[i + 1], vs[j + 1], n), F.p(us[i], vs[j + 1], n))

    def reveal(self, slot, F, u0, u1, v0, v1, depth, n0=0.0, sides="lrtb"):
        """Lining faces of an opening, from n0 back by depth (facing into the hole)."""
        a, b = n0, n0 - depth
        p = F.p
        if "l" in sides:
            self.quad(slot, p(u0, v1, b), p(u0, v1, a), p(u0, v0, a), p(u0, v0, b))
        if "r" in sides:
            self.quad(slot, p(u1, v1, a), p(u1, v1, b), p(u1, v0, b), p(u1, v0, a))
        if "t" in sides:
            self.quad(slot, p(u0, v1, b), p(u1, v1, b), p(u1, v1, a), p(u0, v1, a))
        if "b" in sides:
            self.quad(slot, p(u0, v0, a), p(u1, v0, a), p(u1, v0, b), p(u0, v0, b))


def auto_axes(n):
    """Box-projected UV axes for a face normal, in metres, never mirrored."""
    ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
    if ay >= ax and ay >= az and ay > 0.72:
        return (V(1, 0, 0), V(0, 0, -1) if n.y > 0 else V(0, 0, 1))
    if ax >= az:
        return (V(0, 0, -1) if n.x > 0 else V(0, 0, 1), V(0, 1, 0))
    return (V(1, 0, 0) if n.z > 0 else V(-1, 0, 0), V(0, 1, 0))


def slope_axes(along, down_slope):
    """UV axes for a roof plane: u along the eave, v up the slope."""
    a = V(*along).normalized()
    s = -V(*down_slope).normalized()
    return (a, s)


# ------------------------------------------------------------------ openings

def window(g, F, cu, v0, w, h, cols=2, rows=1, sill=True, lintel=None, inset=0.12, frame_w=0.07, reveal_slot="wall", shutters=False, box=False, wall_n=0.0):
    """A punched window (the wall face must already have the hole u in [cu-w/2, cu+w/2])."""
    u0, u1 = cu - w / 2, cu + w / 2
    v1 = v0 + h
    n0 = wall_n
    g.reveal(reveal_slot, F, u0, u1, v0, v1, inset, n0, "lrt" if sill else "lrtb")
    fn0, fn1 = n0 - inset - 0.02, n0 - inset + 0.06
    fw = frame_w
    g.fbox("frame", F, u0, u1, v1 - fw, v1, fn0, fn1, skip=("-n",))
    g.fbox("frame", F, u0, u1, v0, v0 + fw, fn0, fn1, skip=("-n",))
    g.fbox("frame", F, u0, u0 + fw, v0 + fw, v1 - fw, fn0, fn1, skip=("-n",))
    g.fbox("frame", F, u1 - fw, u1, v0 + fw, v1 - fw, fn0, fn1, skip=("-n",))
    mw = 0.04
    for i in range(1, cols):
        uu = u0 + (u1 - u0) * i / cols
        g.fbox("frame", F, uu - mw / 2, uu + mw / 2, v0 + fw, v1 - fw, fn0 + 0.01, fn1 - 0.01, skip=("-n",))
    for j in range(1, rows):
        vv = v0 + (v1 - v0) * j / rows
        g.fbox("frame", F, u0 + fw, u1 - fw, vv - mw / 2, vv + mw / 2, fn0 + 0.01, fn1 - 0.01, skip=("-n",))
    gn = n0 - inset + 0.01
    g.quad("glass", F.p(u0 + fw, v0 + fw, gn), F.p(u1 - fw, v0 + fw, gn), F.p(u1 - fw, v1 - fw, gn), F.p(u0 + fw, v1 - fw, gn))
    if sill:
        g.fbox("trim", F, u0 - 0.06, u1 + 0.06, v0 - 0.07, v0, n0 - inset, n0 + 0.07)
    if lintel:
        g.fbox(lintel, F, u0 - 0.1, u1 + 0.1, v1, v1 + 0.16, n0, n0 + 0.03, skip=("-n",))
    if shutters:
        for s in (-1, 1):
            su = u0 - 0.04 - w / 2 if s < 0 else u1 + 0.04
            g.fbox("timber", F, su, su + w / 2, v0, v1, n0, n0 + 0.04, skip=("-n",))
    if box:
        g.fbox("pot", F, u0, u1, v0 - 0.27, v0 - 0.07, n0 + 0.02, n0 + 0.24)
        _box_plants(g, F, u0, u1, v0 - 0.07, n0 + 0.13)


def _box_plants(g, F, u0, u1, v, n):
    k = 0
    u = u0 + 0.12
    while u < u1 - 0.08:
        c = F.p(u, v + 0.08, n)
        g.blob("leaf" if k % 3 else "flower", c.x, c.y, c.z, 0.13, 0.1, 0.12, 5, 3, 0.15, k)
        u += 0.2
        k += 1


def door(g, F, cu, v0, w, h, inset=0.12, leaf="door", glazed_top=True, double=False, reveal_slot="wall", wall_n=0.0, fanlight=0.0):
    u0, u1 = cu - w / 2, cu + w / 2
    v1 = v0 + h
    n0 = wall_n
    g.reveal(reveal_slot, F, u0, u1, v0, v1 + fanlight, inset, n0, "lrt")
    fw = 0.08
    fn0, fn1 = n0 - inset - 0.02, n0 - inset + 0.07
    g.fbox("frame", F, u0, u0 + fw, v0, v1, fn0, fn1, skip=("-n",))
    g.fbox("frame", F, u1 - fw, u1, v0, v1, fn0, fn1, skip=("-n",))
    g.fbox("frame", F, u0, u1, v1 - fw, v1, fn0, fn1, skip=("-n",))
    if fanlight > 0:
        g.fbox("frame", F, u0, u1, v1 + fanlight - fw, v1 + fanlight, fn0, fn1, skip=("-n",))
        g.fbox("frame", F, u0, u0 + fw, v1, v1 + fanlight, fn0, fn1, skip=("-n",))
        g.fbox("frame", F, u1 - fw, u1, v1, v1 + fanlight, fn0, fn1, skip=("-n",))
        gn = n0 - inset + 0.01
        g.quad("glass", F.p(u0 + fw, v1, gn), F.p(u1 - fw, v1, gn), F.p(u1 - fw, v1 + fanlight - fw, gn), F.p(u0 + fw, v1 + fanlight - fw, gn))
    ln = n0 - inset + 0.01
    leaves = [(u0 + fw, u1 - fw)] if not double else [(u0 + fw, cu - 0.01), (cu + 0.01, u1 - fw)]
    for a, b in leaves:
        g.quad(leaf, F.p(a, v0, ln), F.p(b, v0, ln), F.p(b, v1 - fw, ln), F.p(a, v1 - fw, ln))
        # raised panels
        lw = b - a
        top = v1 - fw
        if glazed_top:
            gv0 = v0 + (top - v0) * 0.62
            g.fbox("frame", F, a + 0.08, b - 0.08, gv0 - 0.03, gv0, ln, ln + 0.03, skip=("-n",))
            g.quad("glass", F.p(a + 0.1, gv0 + 0.02, ln + 0.005), F.p(b - 0.1, gv0 + 0.02, ln + 0.005), F.p(b - 0.1, top - 0.1, ln + 0.005), F.p(a + 0.1, top - 0.1, ln + 0.005))
            g.fbox(leaf, F, a + 0.1, b - 0.1, v0 + 0.15, gv0 - 0.12, ln, ln + 0.025, skip=("-n",))
        else:
            mid = (v0 + top) / 2
            g.fbox(leaf, F, a + 0.1, b - 0.1, v0 + 0.15, mid - 0.06, ln, ln + 0.025, skip=("-n",))
            g.fbox(leaf, F, a + 0.1, b - 0.1, mid + 0.06, top - 0.12, ln, ln + 0.025, skip=("-n",))
    hu = (cu - 0.08) if double else (u1 - fw - 0.12)
    g.fbox("metal", F, hu - 0.015, hu + 0.015, v0 + 1.0, v0 + 1.14, ln, ln + 0.07, skip=("-n",))


def lamp(g, F, u, v, n=0.0):
    """Wall lantern."""
    g.fbox("metal", F, u - 0.03, u + 0.03, v + 0.05, v + 0.12, n, n + 0.18, skip=("-n",))
    c = F.p(u, v, n + 0.18)
    g.box("metal", c.x - 0.09, c.x + 0.09, c.y + 0.16, c.y + 0.2, c.z - 0.09, c.z + 0.09)
    g.box("glow", c.x - 0.07, c.x + 0.07, c.y - 0.12, c.y + 0.16, c.z - 0.07, c.z + 0.07)
    g.box("metal", c.x - 0.08, c.x + 0.08, c.y - 0.15, c.y - 0.12, c.z - 0.08, c.z + 0.08)


def railing(g, F, u0, u1, v, n, h=1.0, spacing=0.12, slot="metal", post=0.025, top=0.05):
    """Balustrade along u at height v (bottom) and depth n."""
    g.fbox(slot, F, u0, u1, v + h - top, v + h, n - top / 2, n + top / 2)
    g.fbox(slot, F, u0, u1, v + 0.06, v + 0.1, n - 0.015, n + 0.015)
    k = max(1, int(round((u1 - u0) / spacing)))
    for i in range(k + 1):
        uu = u0 + (u1 - u0) * i / k
        g.fbox(slot, F, uu - post / 2, uu + post / 2, v, v + h - top, n - post / 2, n + post / 2, skip=("+v", "-v"))


def pot_plant(g, x, y, z, s=1.0, seed=0, flower=True):
    g.cyl("pot", x, z, y, y + 0.3 * s, 0.14 * s, 7, r1=0.18 * s)
    g.blob("leaf", x, y + 0.48 * s, z, 0.22 * s, 0.2 * s, 0.22 * s, 6, 4, 0.18, seed)
    if flower:
        g.blob("flower", x + 0.05 * s, y + 0.62 * s, z + 0.04, 0.1 * s, 0.08 * s, 0.1 * s, 5, 3, 0.1, seed + 1)


def shrub(g, x, y, z, r=0.5, seed=0, flowers=0, slot_f="flowerw"):
    import random
    rnd = random.Random(seed)
    g.blob("leaf", x, y + r * 0.75, z, r, r * 0.8, r, 7, 4, 0.2, seed)
    for i in range(flowers):
        a = rnd.uniform(0, 6.28)
        g.blob(slot_f, x + math.cos(a) * r * 0.75, y + r * rnd.uniform(0.9, 1.35), z + math.sin(a) * r * 0.75, 0.12, 0.1, 0.12, 5, 3, 0.1, seed + i + 9)


# ------------------------------------------------------------------ polygons

def clip_poly(poly, u0, u1, v0, v1):
    """Clip a 2D polygon (list of (u, v)) to a rectangle (Sutherland-Hodgman)."""
    def clip(pts, inside, inter):
        out = []
        for i in range(len(pts)):
            a, b = pts[i - 1], pts[i]
            ia, ib = inside(a), inside(b)
            if ib:
                if not ia:
                    out.append(inter(a, b))
                out.append(b)
            elif ia:
                out.append(inter(a, b))
        return out

    def lerp_u(a, b, u):
        t = (u - a[0]) / (b[0] - a[0])
        return (u, a[1] + (b[1] - a[1]) * t)

    def lerp_v(a, b, v):
        t = (v - a[1]) / (b[1] - a[1])
        return (a[0] + (b[0] - a[0]) * t, v)

    p = list(poly)
    for inside, inter in (
        (lambda q: q[0] >= u0 - EPS, lambda a, b: lerp_u(a, b, u0)),
        (lambda q: q[0] <= u1 + EPS, lambda a, b: lerp_u(a, b, u1)),
        (lambda q: q[1] >= v0 - EPS, lambda a, b: lerp_v(a, b, v0)),
        (lambda q: q[1] <= v1 + EPS, lambda a, b: lerp_v(a, b, v1)),
    ):
        if not p:
            return []
        p = clip(p, inside, inter)
    # drop duplicate points
    out = []
    for q in p:
        if not out or abs(out[-1][0] - q[0]) + abs(out[-1][1] - q[1]) > 1e-7:
            out.append(q)
    if len(out) > 1 and abs(out[0][0] - out[-1][0]) + abs(out[0][1] - out[-1][1]) < 1e-7:
        out.pop()
    return out


def poly_wall(g, slot, F, poly, holes=(), n=0.0):
    """A flat face shaped like a convex 2D polygon in frame F, with rectangular holes."""
    us = sorted({q[0] for q in poly} | {h[0] for h in holes} | {h[1] for h in holes})
    vs = sorted({q[1] for q in poly} | {h[2] for h in holes} | {h[3] for h in holes})
    for i in range(len(us) - 1):
        for j in range(len(vs) - 1):
            cu, cv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
            if any(h[0] < cu < h[1] and h[2] < cv < h[3] for h in holes):
                continue
            c = clip_poly(poly, us[i], us[i + 1], vs[j], vs[j + 1])
            if len(c) >= 3:
                g.poly(slot, [F.p(a, b, n) for a, b in c])
