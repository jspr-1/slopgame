"""The residential swap kit: family shells, roofs, ends, swap parts and garden props.

Conventions (Godot space, 1 unit = 1 m):
  * A bay module spans x in [-W/2, W/2]; its street facade is the plane z = 0 and the
    building runs back to z = -D. Pivot: bottom of the module, centre of the facade.
  * End modules have their pivot on the building's edge at the facade (x = 0 is the edge).
  * A socket is a rectangular hole in a shell's facade. Its frame: origin at the bottom
    centre of the opening on the facade plane, +z out of the wall. Parts are modelled in
    socket space and always fill the whole opening, so any part fits any socket of its type.
  * Floor datum: y = 0 is the ground at the facade; each family lists its floor levels.
Every module is tagged with family, kind, placement (ground / upper / roof / site) and, for
parts, the socket type. kit.json carries the tags, socket positions and envelopes.
"""
import math
import random
from lib import (Geo, Frame, FRONT, V, T, front_at, back_at, left_at, right_at, window, door, lamp,
                 railing, pot_plant, shrub, poly_wall, slope_axes)

MODULES = []


def reg(name, geo, family, kind, placement, socket=None, sockets=(), size=None, extra=None):
    m = {"name": name, "geo": geo, "family": family, "kind": kind, "placement": placement,
         "socket": socket, "sockets": list(sockets), "size": size}
    if extra:
        m.update(extra)
    MODULES.append(m)
    return m


# Socket types: opening (w, h) and the envelope every part must stay inside, in socket
# space: [x0, x1, y0, y1, z0, z1]. The envelope keeps parts clear of neighbouring sockets,
# windows and bays, so swapping never makes parts collide.
SOCKETS = {
    "ng_entry": {"w": 1.4, "h": 2.4, "env": [-1.25, 1.25, -0.35, 3.65, -0.95, 1.7]},
    "gc_front": {"w": 3.0, "h": 2.4, "env": [-2.0, 2.0, -0.35, 2.7, -1.6, 2.0]},
    "bm_bay": {"w": 3.2, "h": 2.4, "env": [-1.95, 1.95, -0.95, 2.62, -1.0, 1.8]},
    "vf_bay": {"w": 3.0, "h": 2.3, "env": [-1.95, 1.95, -0.35, 2.32, -0.7, 1.3]},
    "vf_barn": {"w": 3.2, "h": 2.8, "env": [-2.3, 2.3, -0.2, 3.3, -0.8, 0.7]},
    "dt_bay": {"w": 3.6, "h": 2.7, "env": [-2.0, 2.0, -0.2, 2.8, -1.6, 1.45]},
}

TAN = math.tan


def sock(stype, x, y, placement, z=0.0):
    return {"type": stype, "pos": [x, y, z], "placement": placement}


def hole(stype, x, y):
    s = SOCKETS[stype]
    return (x - s["w"] / 2, x + s["w"] / 2, y, y + s["h"])


def plinth_strip(g, F, u0, u1, h, out=0.04, slot="plinth"):
    # no end faces: the next bay or the end module continues the strip
    g.fbox(slot, F, u0, u1, 0, h, -0.02, out, skip=("+u", "-u"))


def band(g, F, u0, u1, v0, v1, out=0.05, slot="trim"):
    g.fbox(slot, F, u0, u1, v0, v1, -0.02, out, skip=("+u", "-u"))


def chimney(g, x, z, y0, y1, w=0.55, d=0.55, slot="brickg"):
    g.box(slot, x - w / 2, x + w / 2, y0, y1, z - d / 2, z + d / 2)
    g.box("trim", x - w / 2 - 0.05, x + w / 2 + 0.05, y1, y1 + 0.1, z - d / 2 - 0.05, z + d / 2 + 0.05)
    g.cyl("pot", x - 0.1, z, y1 + 0.1, y1 + 0.35, 0.08, 6)
    g.cyl("pot", x + 0.12, z, y1 + 0.1, y1 + 0.3, 0.08, 6)


def gable_roof_x(g, W, D, t, pitch, oh_front, oh_back, slot="roof", fascia="trim", x0=None, x1=None):
    """Slab of a roof whose ridge runs along x (eaves front and back). Local y = 0 is the
    wall top at the facade; the slab's underside sits on it. x0/x1 default to +-W/2."""
    x0 = -W / 2 if x0 is None else x0
    x1 = W / 2 if x1 is None else x1
    k = TAN(pitch)
    zr = -D / 2
    yr = (D / 2) * k
    zf, zb = oh_front, -D - oh_back
    yf, yb = -oh_front * k, -oh_back * k
    up_f = slope_axes((1, 0, 0), (0, -k, 1))
    up_b = slope_axes((-1, 0, 0), (0, -k, -1))
    P = V
    # top
    g.quad(slot, P(x0, yf + t, zf), P(x1, yf + t, zf), P(x1, yr + t, zr), P(x0, yr + t, zr), up_f)
    g.quad(slot, P(x1, yb + t, zb), P(x0, yb + t, zb), P(x0, yr + t, zr), P(x1, yr + t, zr), up_b)
    # underside
    g.quad(fascia, P(x1, yf, zf), P(x0, yf, zf), P(x0, yr, zr), P(x1, yr, zr))
    g.quad(fascia, P(x0, yb, zb), P(x1, yb, zb), P(x1, yr, zr), P(x0, yr, zr))
    # fascia boards
    g.quad(fascia, P(x0, yf, zf), P(x1, yf, zf), P(x1, yf + t, zf), P(x0, yf + t, zf))
    g.quad(fascia, P(x1, yb, zb), P(x0, yb, zb), P(x0, yb + t, zb), P(x1, yb + t, zb))
    return yr + t


def roof_end_x(g, D, t, pitch, oh_front, oh_back, side, verge=0.3, slot="roof", barge="timber"):
    """Verge overhang that closes a ridge-along-x roof at a building end (side -1 left, +1 right)."""
    a, b = (0.0, verge) if side > 0 else (-verge, 0.0)
    gable_roof_x(g, 0, D, t, pitch, oh_front, oh_back, slot, "trim", a, b)
    # the outer end face as a barge board following the roof
    k = TAN(pitch)
    x = b if side > 0 else a
    zr, yr = -D / 2, (D / 2) * k
    zf, zb = oh_front, -D - oh_back
    yf, yb = -oh_front * k, -oh_back * k
    pts = [V(x, yf - 0.05, zf), V(x, yr - 0.05, zr), V(x, yb - 0.05, zb), V(x, yb + t + 0.03, zb), V(x, yr + t + 0.03, zr), V(x, yf + t + 0.03, zf)]
    # split into two quads (concave outline)
    g.poly(barge, [pts[0], pts[1], pts[4], pts[5]] if side > 0 else [pts[5], pts[4], pts[1], pts[0]])
    g.poly(barge, [pts[1], pts[2], pts[3], pts[4]] if side > 0 else [pts[4], pts[3], pts[2], pts[1]])


def gable_wall_front(g, slot, F, W, ye, yr, holes=()):
    """Triangular gable face from the wall top ye up to the ridge underside yr."""
    poly_wall(g, slot, F, [(-W / 2, ye), (W / 2, ye), (0, yr)], holes)


def roof_gable_z(g, W, D, ye, t, pitch, oh, slot="roof", barge="timber"):
    """Front-facing gable roof slice: ridge along z at x = 0, eaves at x = +-W/2 meeting the
    next bay's eaves in a valley. Overhangs oh at front and back."""
    k = TAN(pitch)
    yr = ye + (W / 2) * k
    zf, zb = oh, -D - oh
    P = V
    L = slope_axes((0, 0, -1), (-1, -k, 0))
    R = slope_axes((0, 0, 1), (1, -k, 0))
    g.quad(slot, P(-W / 2, ye + t, zb), P(-W / 2, ye + t, zf), P(0, yr + t, zf), P(0, yr + t, zb), L)
    g.quad(slot, P(W / 2, ye + t, zf), P(W / 2, ye + t, zb), P(0, yr + t, zb), P(0, yr + t, zf), R)
    g.quad(barge, P(-W / 2, ye, zf), P(-W / 2, ye, zb), P(0, yr, zb), P(0, yr, zf))
    g.quad(barge, P(W / 2, ye, zb), P(W / 2, ye, zf), P(0, yr, zf), P(0, yr, zb))
    for z, sgn in ((zf, 1), (zb, -1)):
        # barge boards on the gable edges
        pts = [P(-W / 2, ye - 0.06, z), P(0, yr - 0.06, z), P(0, yr + t + 0.02, z), P(-W / 2, ye + t + 0.02, z)]
        pts2 = [P(0, yr - 0.06, z), P(W / 2, ye - 0.06, z), P(W / 2, ye + t + 0.02, z), P(0, yr + t + 0.02, z)]
        if sgn < 0:
            pts, pts2 = pts[::-1], pts2[::-1]
        g.poly(barge, pts)
        g.poly(barge, pts2)
    return yr


def roof_gable_z_eave(g, D, ye, t, pitch, oh, side, ext=0.4, slot="roof"):
    """Eave overhang that continues a roof_gable_z slope past the building's outer edge."""
    k = TAN(pitch)
    zf, zb = oh, -D - oh
    x1 = side * ext
    y1 = ye - ext * k
    P = V
    if side < 0:
        L = slope_axes((0, 0, -1), (-1, -k, 0))
        g.quad(slot, P(x1, y1 + t, zb), P(x1, y1 + t, zf), P(0, ye + t, zf), P(0, ye + t, zb), L)
        g.quad("timber", P(x1, y1, zf), P(x1, y1, zb), P(0, ye, zb), P(0, ye, zf))
        g.quad("trim", P(x1, y1, zb), P(x1, y1, zf), P(x1, y1 + t, zf), P(x1, y1 + t, zb))
    else:
        R = slope_axes((0, 0, 1), (1, -k, 0))
        g.quad(slot, P(0, ye + t, zb), P(0, ye + t, zf), P(x1, y1 + t, zf), P(x1, y1 + t, zb), R)
        g.quad("timber", P(0, ye, zf), P(0, ye, zb), P(x1, y1, zb), P(x1, y1, zf))
        g.quad("trim", P(x1, y1, zf), P(x1, y1, zb), P(x1, y1 + t, zb), P(x1, y1 + t, zf))
    # triangle closers at front and back
    for z, sgn in ((zf, 1), (zb, -1)):
        tri = [P(0, ye, z), P(x1, y1, z), P(x1, y1 + t, z), P(0, ye + t, z)]
        if (side > 0) == (sgn > 0):
            tri = tri[::-1]
        g.poly("trim", tri[::-1])
    # gutter
    g.box("metal", x1 - 0.06 if side > 0 else x1 - 0.06, x1 + 0.06, y1 - 0.08, y1 + 0.04, zb, zf)


# ======================================================================== Nordic Gables
NG_D, NG_YE, NG_P, NG_PITCH, NG_T, NG_OH = 7.0, 3.6, 0.3, math.radians(50), 0.16, 0.35


def ng_shell(W, wing=False):
    g = Geo()
    F, B = FRONT, back_at(-NG_D)
    if not wing:
        sx = -0.8 if W == 4 else -1.3
        holes = [hole("ng_entry", sx, NG_P)]
        wins = [(1.1, 1.2)] if W == 4 else [(0.55, 1.1), (2.0, 1.1)]
        for cx, w in wins:
            holes.append((cx - w / 2, cx + w / 2, 1.1, 2.5))
        g.wall("wall", F, -W / 2, W / 2, NG_P, NG_YE, holes)
        for cx, w in wins:
            window(g, F, cx, 1.1, w, 1.4, 2, 2, box=True)
        sockets = [sock("ng_entry", sx, NG_P, "ground")]
        top = NG_YE
    else:
        # garden wing: low walls, a wide glazed garden front
        top = 3.0
        g.wall("wall", F, -W / 2, W / 2, NG_P, top, [(-1.6, 1.6, NG_P, 2.65)])
        window(g, F, 0, NG_P, 3.2, 2.35, 4, 1, sill=False, frame_w=0.09)
        sockets = []
    plinth_strip(g, F, -W / 2, W / 2, NG_P)
    bh = [(-W / 4 - 0.5, -W / 4 + 0.5, 1.1, 2.4), (W / 4 - 0.5, W / 4 + 0.5, 1.1, 2.4)]
    g.wall("wall", B, -W / 2, W / 2, NG_P, top, bh)
    for h in bh:
        window(g, B, (h[0] + h[1]) / 2, 1.1, 1.0, 1.3, 2, 1)
    plinth_strip(g, B, -W / 2, W / 2, NG_P)
    return g, sockets, top


def ng_roof(W, ye=NG_YE, pitch=NG_PITCH, chim=True, d=NG_D):
    g = Geo()
    yr = roof_gable_z(g, W, d, ye, NG_T, pitch, NG_OH)
    gwin = 1.0 if W == 4 else 1.6
    for F in (FRONT, back_at(-d)):
        gh = [(-gwin / 2, gwin / 2, ye + 0.35, ye + 1.45)] if yr - ye > 2.0 else []
        gable_wall_front(g, "wall", F, W, ye, yr, gh)
        if gh:
            window(g, F, 0, ye + 0.35, gwin, 1.1, 2 if W == 4 else 3, 1, sill=True)
    if chim:
        chimney(g, 0, -d * 0.62, yr - 0.6, yr + 0.9)
    return g


def ng_end(side, top=NG_YE, d=NG_D):
    g = Geo()
    F = left_at(0) if side < 0 else right_at(0)
    # left_at runs u along +z, right_at along -z: map z range [-d, 0]
    u0, u1 = (-d, 0) if side < 0 else (0, d)
    wc = (u0 + u1) / 2
    h = (wc - 0.5, wc + 0.5, 1.1, 2.4)
    g.wall("wall", F, u0, u1, NG_P, top, [h])
    window(g, F, wc, 1.1, 1.0, 1.3, 2, 1)
    g.fbox("plinth", F, u0 - 0.04, u1 + 0.04, 0, NG_P, -0.02, 0.04)
    return g


def build_ng():
    for W, nm in ((4, "ng_shell"), (6, "ng_shell_wide")):
        g, s, top = ng_shell(W)
        reg(nm, g, "ng", "shell", "ground", sockets=s, size=[W, NG_YE, NG_D])
        reg(nm.replace("shell", "roof"), ng_roof(W), "ng", "roof", "roof", size=[W, 0, NG_D])
    g, s, top = ng_shell(4, wing=True)
    reg("ng_wing", g, "ng", "shell", "ground", size=[4, 3.0, 6.0])
    reg("ng_wing_roof", ng_roof(4, 3.0, math.radians(35), False), "ng", "roof", "roof", size=[4, 0, NG_D])
    for side, sfx in ((-1, "L"), (1, "R")):
        reg("ng_end_" + sfx, ng_end(side), "ng", "end", "ground", size=[0, NG_YE, NG_D])
        reg("ng_wing_end_" + sfx, ng_end(side, 3.0), "ng", "end", "ground", size=[0, 3.0, NG_D])
        g = Geo()
        roof_gable_z_eave(g, NG_D, NG_YE, NG_T, NG_PITCH, NG_OH, side)
        reg("ng_eave_" + sfx, g, "ng", "roofend", "roof")
        g = Geo()
        roof_gable_z_eave(g, NG_D, 3.0, NG_T, math.radians(35), NG_OH, side)
        reg("ng_wing_eave_" + sfx, g, "ng", "roofend", "roof")

    # --- entry parts (socket ng_entry: 1.4 x 2.4)
    S = SOCKETS["ng_entry"]
    w, h = S["w"], S["h"]

    def base(g, inset=0.12, recess=False):
        door(g, FRONT, 0, 0, w - 0.3, h - 0.1, inset=inset)
        # infill around the door leaf so the opening is closed
        g.wall("wall", FRONT, -w / 2, w / 2, 0, h, [(-(w - 0.3) / 2, (w - 0.3) / 2, 0, h - 0.1)])
        g.box("trim", -w / 2 - 0.15, w / 2 + 0.15, -NG_P, 0, 0.04, 0.6)    # door step

    g = Geo()
    base(g)
    # lean-to canopy on brackets
    k = TAN(math.radians(18))
    y0, dz = 2.75, 1.05
    g.quad("roof", V(-1.05, y0 - dz * k + 0.08, dz), V(1.05, y0 - dz * k + 0.08, dz), V(1.05, y0 + 0.08, 0.0), V(-1.05, y0 + 0.08, 0.0))
    g.quad("timber", V(1.05, y0 - dz * k, dz), V(-1.05, y0 - dz * k, dz), V(-1.05, y0, 0.0), V(1.05, y0, 0.0))
    g.box("timber", -1.05, 1.05, y0 - dz * k - 0.12, y0 - dz * k + 0.08, dz - 0.06, dz)
    for x in (-0.95, 0.95):
        g.box("timber", x - 0.06, x + 0.06, y0 - 0.9, y0, 0.0, 0.12)
        g.quad("timber", V(x, y0 - 0.9, 0.12), V(x, y0 - 0.06, dz - 0.06), V(x, y0 - 0.2, dz - 0.06), V(x, y0 - 0.9, 0.02))
        g.quad("timber", V(x, y0 - 0.9, 0.02), V(x, y0 - 0.2, dz - 0.06), V(x, y0 - 0.06, dz - 0.06), V(x, y0 - 0.9, 0.12))
    lamp(g, FRONT, 0.95, 1.9, 0.0)
    pot_plant(g, -0.95, -NG_P, 0.45, 1.0, 3)
    reg("ng_entry_canopy", g, "ng", "part", ["ground"], socket="ng_entry")

    g = Geo()
    base(g)
    # gabled timber porch on two posts
    pz = 1.3
    for x in (-0.95, 0.95):
        g.box("timber", x - 0.08, x + 0.08, 0, 2.55, pz - 0.16, pz)
        g.box("plinth", x - 0.14, x + 0.14, -NG_P, 0.0, pz - 0.22, pz + 0.06)
        g.box("timber", x - 0.07, x + 0.07, 2.55, 2.71, 0.0, pz)
    g.box("timber", -1.05, 1.05, 2.55, 2.71, pz - 0.16, pz)
    pk = TAN(math.radians(36))
    ye, yr = 2.71, 2.71 + 1.12 * pk
    g.merge(_porch_roof(1.12, pz + 0.15, ye, pk))
    # truss in the gable
    g.poly("timber", [V(-1.0, ye, pz - 0.02), V(1.0, ye, pz - 0.02), V(0, yr - 0.05, pz - 0.02)])
    g.box("timber", -0.05, 0.05, ye, yr - 0.1, pz - 0.1, pz - 0.02)
    lamp(g, FRONT, 0.6, 2.0, 0.0)
    g.box("paving", -1.05, 1.05, -NG_P, -0.02, 0.6, pz + 0.05)
    pot_plant(g, 0.55, -0.02, pz - 0.35, 0.9, 5)
    reg("ng_entry_gable", g, "ng", "part", ["ground"], socket="ng_entry")

    g = Geo()
    # recessed, timber-lined entry
    rd = 0.85
    door(g, front_at(-rd), 0, 0, w - 0.35, h - 0.12, inset=0.02, reveal_slot="timber")
    g.wall("timber", front_at(-rd), -w / 2, w / 2, 0, h, [(-(w - 0.35) / 2, (w - 0.35) / 2, 0, h - 0.12)])
    g.reveal("timber", FRONT, -w / 2, w / 2, 0, h, rd, 0.0, "lrt")
    g.box("paving", -w / 2, w / 2, -0.04, 0.0, -rd, 0.0)
    g.box("trim", -w / 2 - 0.15, w / 2 + 0.15, -NG_P, 0, -0.02, 0.5)
    # timber surround frame
    fw = 0.16
    g.fbox("timber", FRONT, -w / 2 - fw, -w / 2, 0, h + fw, -0.02, 0.1)
    g.fbox("timber", FRONT, w / 2, w / 2 + fw, 0, h + fw, -0.02, 0.1)
    g.fbox("timber", FRONT, -w / 2 - fw, w / 2 + fw, h, h + fw, -0.02, 0.1)
    g.box("glow", -0.15, 0.15, h - 0.08, h - 0.04, -rd / 2 - 0.15, -rd / 2 + 0.15)
    pot_plant(g, -w / 2 - 0.05, -NG_P, 0.4, 0.9, 7, False)
    pot_plant(g, w / 2 + 0.05, -NG_P, 0.4, 0.9, 8, False)
    reg("ng_entry_recess", g, "ng", "part", ["ground"], socket="ng_entry")


def _porch_roof(half, depth, ye, k, slot="roof", z0=0.0):
    """Small gable roof, ridge along z from the wall (z0) out to depth."""
    g = Geo()
    yr = ye + half * k
    t = 0.1
    P = V
    L = slope_axes((0, 0, -1), (-1, -k, 0))
    R = slope_axes((0, 0, 1), (1, -k, 0))
    g.quad(slot, P(-half - 0.1, ye + t - 0.1 * k, z0), P(-half - 0.1, ye + t - 0.1 * k, depth), P(0, yr + t, depth), P(0, yr + t, z0), L)
    g.quad(slot, P(half + 0.1, ye + t - 0.1 * k, depth), P(half + 0.1, ye + t - 0.1 * k, z0), P(0, yr + t, z0), P(0, yr + t, depth), R)
    g.quad("timber", P(-half - 0.1, ye - 0.1 * k, depth), P(-half - 0.1, ye - 0.1 * k, z0), P(0, yr, z0), P(0, yr, depth))
    g.quad("timber", P(half + 0.1, ye - 0.1 * k, z0), P(half + 0.1, ye - 0.1 * k, depth), P(0, yr, depth), P(0, yr, z0))
    g.poly("timber", [P(-half - 0.1, ye - 0.1 * k, depth), P(half + 0.1, ye - 0.1 * k, depth), P(half + 0.1, ye + t - 0.1 * k, depth), P(0, yr + t, depth), P(-half - 0.1, ye + t - 0.1 * k, depth)])
    return g



def build_all():
    MODULES.clear()
    for fn in BUILDERS:
        fn()




# ======================================================================== Garden Courts
# Bays face the courtyard. Floors: ground level 0.3, floor k at 0.3 + 3k. Ground shells
# span y 0..3.3, upper shells 0..3.0 placed at 0.3 + 3k. Roof slices sit on the wall top.
GC_D, GC_P, GC_FH, GC_PITCH, GC_T, GC_OH = 6.5, 0.3, 3.0, math.radians(38), 0.16, 0.4


def gc_shell(W, ground, socket=True):
    g = Geo()
    F, B = FRONT, back_at(-GC_D)
    y0 = GC_P if ground else 0.0
    y1 = y0 + GC_FH
    holes = []
    sockets = []
    if socket:
        holes.append(hole("gc_front", 0, y0))
        sockets.append(sock("gc_front", 0, y0, "ground" if ground else "upper"))
    else:
        holes.append((-0.45, 0.45, y0 + 0.9, y0 + 2.2))
    g.wall("wall", F, -W / 2, W / 2, y0, y1, holes)
    if not socket:
        window(g, F, 0, y0 + 0.9, 0.9, 1.3, 1, 2)
    nb = 2 if W >= 4 else 1
    bh = []
    for i in range(nb):
        cx = -W / 2 + W * (i + 0.5) / nb
        bh.append((cx - 0.55, cx + 0.55, y0 + 0.8, y0 + 2.25))
    g.wall("wall", B, -W / 2, W / 2, y0, y1, bh)
    for h in bh:
        window(g, B, (h[0] + h[1]) / 2, h[2], 1.1, 1.45, 2, 1)
    if ground:
        plinth_strip(g, F, -W / 2, W / 2, GC_P)
        plinth_strip(g, B, -W / 2, W / 2, GC_P)
    return g, sockets


def gc_roof(W, chim=False):
    g = Geo()
    yr = gable_roof_x(g, W, GC_D, GC_T, GC_PITCH, 0.0, GC_OH, fascia="trim")
    g.box("metal", -W / 2, W / 2, -0.1, 0.05, 0.0, 0.14)        # gutter on the court side
    if chim:
        chimney(g, 0, -GC_D * 0.5 - 0.6, yr - 0.6, yr + 0.85)
    return g


def gc_corner(ground):
    """Corner block between the back range and a wing: inner corner at the origin,
    occupying x in [-D, 0], z in [-D, 0], outer walls on -x and -z."""
    g = Geo()
    D = GC_D
    y0 = GC_P if ground else 0.0
    y1 = y0 + GC_FH
    for F, (u0, u1) in ((back_at(-D), (0, D)), (left_at(-D), (-D, 0))):
        # back_at(-D): u runs along -x, so x in [-D, 0] -> u in [0, D]; left_at: u = z
        hs = []
        for c in (u0 + D * 0.3, u0 + D * 0.7):
            hs.append((c - 0.55, c + 0.55, y0 + 0.8, y0 + 2.25))
        g.wall("wall", F, u0, u1, y0, y1, hs)
        for h in hs:
            window(g, F, (h[0] + h[1]) / 2, h[2], 1.1, 1.45, 2, 1)
        if ground:
            g.fbox("plinth", F, u0 - 0.04 if F.n.x < 0 else u0, u1 + (0.04 if F.n.z < 0 else 0), 0, GC_P, -0.02, 0.04)
    return g


def gc_corner_roof(chim=True):
    g = Geo()
    D, t, k, o = GC_D, GC_T, TAN(GC_PITCH), GC_OH
    c = (-D / 2, -D / 2)
    h = lambda d: d * k

    def P(x, z, d, off=0.0):
        return V(x, h(d) + off, z)
    # outer back slope (faces -z): d = z + D
    back = slope_axes((-1, 0, 0), (0, -k, -1))
    left = slope_axes((0, 0, 1), (-1, -k, 0))
    court_b = slope_axes((1, 0, 0), (0, -k, 1))
    court_w = slope_axes((0, 0, -1), (1, -k, 0))
    for off, slot in ((t, "roof"), (0.0, "trim")):
        flip = off == 0.0
        faces = [
            ([P(0, -D - o, -o, off), P(-D - o, -D - o, -o, off), P(c[0], c[1], D / 2, off), P(0, c[1], D / 2, off)], back),
            ([P(-D - o, -D - o, -o, off), P(-D - o, 0, -o, off), P(c[0], 0, D / 2, off), P(c[0], c[1], D / 2, off)], left),
            ([P(0, c[1], D / 2, off), P(c[0], c[1], D / 2, off), P(0, 0, 0, off)], court_b),
            ([P(c[0], c[1], D / 2, off), P(c[0], 0, D / 2, off), P(0, 0, 0, off)], court_w),
        ]
        for pts, ax in faces:
            g.poly(slot, pts[::-1] if flip else pts, None if flip else ax)
    # fascias on the two outer edges
    g.quad("trim", P(-D - o, -D - o, -o), P(0, -D - o, -o), P(0, -D - o, -o, t), P(-D - o, -D - o, -o, t))
    g.quad("trim", P(-D - o, 0, -o), P(-D - o, -D - o, -o), P(-D - o, -D - o, -o, t), P(-D - o, 0, -o, t))
    if chim:
        chimney(g, -D * 0.5, -D * 0.5, D / 2 * k - 0.3, D / 2 * k + 1.0)
    return g


def gc_rounded_timber(g, x0, x1, y0, y1, z0, z1, radius):
    """Timber with a rounded plan profile and flat end grain."""
    outline = []
    for x, z, start in ((x1 - radius, z1 - radius, 0),
                        (x0 + radius, z1 - radius, 90),
                        (x0 + radius, z0 + radius, 180),
                        (x1 - radius, z0 + radius, 270)):
        for step in range(4):
            angle = math.radians(start + step * 30)
            outline.append((x + radius * math.cos(angle), z + radius * math.sin(angle)))
    bottom = [V(x, y0, z) for x, z in outline]
    top = [V(x, y1, z) for x, z in outline]
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        g.quad("timber", bottom[j], bottom[i], top[i], top[j])
    g.poly("timber", bottom)
    g.poly("timber", top[::-1])


def gc_canopy(g, width, height, depth):
    """Barrel-shaped painted hood. Its back edge seats against the facade."""
    profile = []
    for i in range(17):
        angle = math.pi * i / 32
        profile.append((height + 0.30 * math.cos(angle), depth * math.sin(angle)))
    profile.extend((y - 0.065, z) for y, z in reversed(profile.copy()))
    left = [V(-width / 2, y, z) for y, z in profile]
    right = [V(width / 2, y, z) for y, z in profile]
    for i in range(len(profile)):
        j = (i + 1) % len(profile)
        g.quad("fabric", left[i], left[j], right[j], right[i])
    # End caps are narrow strips, including the front lip, so triangulation is stable.
    for i in range(16):
        j = len(profile) - 1 - i
        g.quad("fabric", left[i], left[j], left[j-1], left[i+1])
        g.quad("fabric", right[i+1], right[j-1], right[j], right[i])


def gc_gable_end(side, floors):
    """Street end of a wing: end wall with windows and the gable, closing the wing roof.
    Local frame: facade at z = 0 facing +z, the wing runs back to -z. The wing's court side
    is on +x for a left wing (side -1) and on -x for a right wing (side +1)."""
    g = Geo()
    D = GC_D
    F = FRONT
    ye = GC_P + GC_FH * floors
    k = TAN(GC_PITCH)
    yr = ye + D / 2 * k
    hs = []
    for f in range(floors):
        y0 = GC_P + GC_FH * f
        for c in (-0.95, 0.95):
            hs.append((c - 0.55, c + 0.55, y0 + 0.8, y0 + 2.25))
    hs.append((-0.4, 0.4, ye + 0.3, ye + 1.3))
    g.wall("wall", F, -D / 2, D / 2, GC_P, ye, [h for h in hs if h[3] <= ye])
    poly_wall(g, "wall", F, [(-D / 2, ye), (D / 2, ye), (0, yr)], [hs[-1]])
    for left, right, bottom, top in hs:
        width = right - left
        window(g, F, (left + right) / 2, bottom, width, top - bottom,
               cols=2 if width > 1 else 1, rows=2 if width > 1 else 1,
               inset=0.24, reveal_slot="timber", box=bottom < 2)
    # A continuous timber drip cap shelters the pair of street-facing windows.
    for floor in range(floors):
        head = GC_P + GC_FH * floor + 2.30
        gc_rounded_timber(g, -1.72, 1.72, head, head + 0.13, 0, 0.31, 0.10)
        gc_canopy(g, 3.56, head + 0.18, 0.46)
        for bracket in (-1.42, 0, 1.42):
            g.box("timber", bracket - 0.06, bracket + 0.06, head - 0.18, head, 0, 0.19)
    plinth_strip(g, F, -D / 2, D / 2, GC_P)
    # verge: the wing's roof continued over the gable; outer side has the eave overhang
    o = GC_OH
    verge = 0.35
    sub = Geo()
    # Both wing ends face +z. Their ridge rotations have opposite signs.
    x0, x1 = (-verge, 0.0) if side < 0 else (0.0, verge)
    gable_roof_x(sub, 0, D, GC_T, GC_PITCH, 0.0, o, "roof", "trim", x0, x1)

    def rot(p):
        across = p.z + D / 2
        return V(-side * across, p.y + ye, side * p.x)

    g.merge(sub, rot)
    # Close the slab at the same plane as the verge, on both roof slopes.
    for sign in (-1, 1):
        overhang = o if sign == side else 0.0
        eave = (D / 2 + overhang) * sign
        height = ye - overhang * k
        face = [V(eave, height - 0.04, verge), V(0, yr - 0.04, verge),
                V(0, yr + GC_T, verge), V(eave, height + GC_T, verge)]
        g.poly("timber", face if sign < 0 else face[::-1])
    return g


def build_gc():
    for W, nm, sk in ((4, "gc", True), (2, "gc_link", False)):
        g, s = gc_shell(W, True, sk)
        reg(nm + "_shell_g", g, "gc", "shell", "ground", sockets=s, size=[W, GC_P + GC_FH, GC_D])
        g, s = gc_shell(W, False, sk)
        reg(nm + "_shell_u", g, "gc", "shell", "upper", sockets=s, size=[W, GC_FH, GC_D])
        reg(nm + "_roof", gc_roof(W), "gc", "roof", "roof", size=[W, 0, GC_D])
    reg("gc_roof_chimney", gc_roof(4, True), "gc", "roof", "roof", size=[4, 0, GC_D])
    reg("gc_corner_g", gc_corner(True), "gc", "corner", "ground", size=[GC_D, GC_P + GC_FH, GC_D])
    reg("gc_corner_u", gc_corner(False), "gc", "corner", "upper", size=[GC_D, GC_FH, GC_D])
    reg("gc_corner_roof", gc_corner_roof(), "gc", "roof", "roof", size=[GC_D, 0, GC_D])
    for side, sfx in ((-1, "L"), (1, "R")):
        for fl in (2, 3):
            reg("gc_gable_%s%d" % (sfx, fl), gc_gable_end(side, fl), "gc", "end", "ground", size=[GC_D, 0, 0])

    S = SOCKETS["gc_front"]
    w, h = S["w"], S["h"]

    def doors_infill(g, pairs, inset=0.14, F=FRONT, leaf="door"):
        """Fill the opening with wall and a set of doors/windows: pairs = [(cu, w, h, kind)]."""
        holes = [(cu - ww / 2, cu + ww / 2, 0, hh) if kd != "win" else (cu - ww / 2, cu + ww / 2, 0.85, 0.85 + hh) for cu, ww, hh, kd in pairs]
        g.wall("wall", F, -w / 2, w / 2, 0, h, holes)
        for (cu, ww, hh, kd), hl in zip(pairs, holes):
            if kd == "door":
                door(g, F, cu, 0, ww, hh, inset=inset, leaf=leaf)
            elif kd == "french":
                window(g, F, cu, 0, ww, hh, 2, 1, sill=False, inset=inset)
            else:
                window(g, F, cu, 0.85, ww, hh, 2, 1, inset=inset)

    # gallery: timber posts carrying an access deck (ground) / balustrade on the deck (upper)
    dz = 1.6
    g = Geo()
    doors_infill(g, [(-0.75, 0.95, 2.15, "door"), (0.8, 1.1, 1.3, "win")])
    for x in (-1.85, 1.85):
        gc_rounded_timber(g, x - 0.09, x + 0.09, -GC_P, 2.5, dz - 0.25, dz - 0.07, 0.045)
    g.box("timber", -2.0, 2.0, 2.5, 2.7, 0.0, dz)                       # deck
    g.box("timber", -2.0, 2.0, 2.3, 2.5, dz - 0.25, dz - 0.07)           # beam
    # Curved timber knees span from the inner post faces to the beam soffit.
    for side in (-1, 1):
        for i in range(10):
            strip = []
            for j in (i, i + 1):
                angle = math.pi * j / 20
                x = side * (1.76 - 0.62 * (1 - math.cos(angle)))
                low = 2.30 - 0.44 * (1 - math.sin(angle))
                strip.append((x, low))
            if side > 0:
                strip.reverse()
            (a, ya), (b, yb) = strip
            near, far = dz - 0.22, dz - 0.10
            front = [V(a, ya, far), V(b, yb, far), V(b, 2.30, far), V(a, 2.30, far)]
            back = [V(p.x, p.y, near) for p in front]
            g.poly("timber", front)
            g.poly("timber", back[::-1])
            g.quad("timber", back[0], back[1], front[1], front[0])
    g.box("paving", -2.0, 2.0, -GC_P, -0.27, 0.0, dz)
    lamp(g, FRONT, -0.0, 1.9, 0.0)
    pot_plant(g, 1.5, -0.27, 0.45, 1.0, 11)
    reg("gc_gallery_g", g, "gc", "part", ["ground"], socket="gc_front")
    g = Geo()
    doors_infill(g, [(-0.75, 0.95, 2.15, "door"), (0.8, 1.1, 1.3, "win")])
    for x in (-1.85, 1.85):
        gc_rounded_timber(g, x - 0.08, x + 0.08, -0.3, 2.7, dz - 0.24, dz - 0.08, 0.045)
    railing(g, FRONT, -1.95, 1.95, -0.3, dz - 0.16, 1.0, 0.14, slot="timber", post=0.05, top=0.08)
    g.box("timber", -2.0, 2.0, 2.52, 2.7, dz - 0.25, dz - 0.07)
    pot_plant(g, 1.3, -0.3, 0.55, 0.9, 12, False)

    # Projecting rafters cast a striped shadow over the shared upper gallery.
    for x in (-1.65, -1.1, -0.55, 0, 0.55, 1.1, 1.65):
        gc_rounded_timber(g, x - 0.055, x + 0.055, 2.56, 2.69, 0, dz + 0.18, 0.045)
    reg("gc_gallery_u", g, "gc", "part", ["upper"], socket="gc_front")

    # patio: french doors onto a paved patio with a low wall and a fence to the neighbour
    g = Geo()
    doors_infill(g, [(-0.35, 1.6, 2.2, "french"), (1.15, 0.6, 1.3, "win")])
    gc_canopy(g, 3.12, 2.34, 0.64)
    pd = 1.95
    g.box("paving", -1.98, 1.98, -GC_P, -0.0, 0.0, pd)
    for a, b in ((-1.98, -1.05), (0.35, 1.98)):           # low wall with a gap to step through
        g.box("brickg", a, b, 0.0, 0.25, pd - 0.25, pd)
        g.box("trim", a, b, 0.25, 0.32, pd - 0.27, pd + 0.02)
    for i in range(9):
        z = 0.12 + i * (pd - 0.3) / 8
        g.box("timber", 1.86, 1.96, 0.0, 1.5, z - 0.05, z + 0.05)
    g.box("timber", 1.84, 1.98, 1.35, 1.45, 0.0, pd - 0.25)
    # table and two chairs, a planter
    g.cyl("metal", -0.9, 1.0, 0.0, 0.7, 0.04, 6)
    g.cyl("fabric", -0.9, 1.0, 0.7, 0.74, 0.38, 32)
    for dx in (-0.55, 0.55):
        x = -0.9 + dx
        gc_rounded_timber(g, x - 0.18, x + 0.18, 0.42, 0.47, 0.82, 1.18, 0.06)
        back = x + math.copysign(0.15, dx)
        gc_rounded_timber(g, back - 0.025, back + 0.025, 0.47, 0.85, 0.84, 1.16, 0.02)
        for leg_x in (x - 0.13, x + 0.13):
            for leg_z in (0.87, 1.13):
                g.cyl("metal", leg_x, leg_z, 0, 0.42, 0.018, 8, r1=0.024)
    shrub(g, 1.3, 0.0, 1.2, 0.42, 13, 3)
    reg("gc_patio_g", g, "gc", "part", ["ground"], socket="gc_front")

    # juliet: french doors with a flush railing (upper)
    g = Geo()
    doors_infill(g, [(-0.6, 1.4, 2.25, "french"), (1.0, 0.8, 1.3, "win")])
    railing(g, FRONT, -1.32, 0.12, 0.0, 0.12, 1.0, 0.11)
    g.box("pot", 0.35, 1.6, 0.6, 0.8, 0.02, 0.24)
    reg("gc_juliet_u", g, "gc", "part", ["upper"], socket="gc_front")

    # loggia: recessed balcony with railing and plants (ground and upper)
    g = Geo()
    rd = 1.4
    RF = front_at(-rd)
    doors_infill(g, [(-0.5, 1.5, 2.2, "french"), (1.05, 0.7, 1.3, "win")], F=RF)
    # Round the two upper corners continuously from the facade to the back wall.
    radius = 0.34
    g.reveal("wall", FRONT, -w / 2, w / 2, 0, h - radius, rd, 0.0, "lr")
    g.reveal("wall", FRONT, -w / 2 + radius, w / 2 - radius, 0, h, rd, 0.0, "t")
    for side in (-1, 1):
        cx = side * (w / 2 - radius)
        corner = V(side * w / 2, h, 0)
        for i in range(8):
            points = []
            for j in (i, i + 1):
                angle = j * math.pi / 16
                points.append(V(cx + side * radius * math.cos(angle),
                                h - radius + radius * math.sin(angle), 0))
            a, b = points if side > 0 else points[::-1]
            g.poly("wall", [a, corner, b])
            offset = V(0, 0, -rd)
            g.quad("wall", a, b, b + offset, a + offset)
    g.box("paving", -w / 2, w / 2, -0.02, 0.0, -rd, 0.0)
    railing(g, FRONT, -w / 2, w / 2, 0.0, -0.08, 1.0, 0.11)
    g.box("glow", -0.15, 0.15, h - 0.05, h, -rd / 2 - 0.15, -rd / 2 + 0.15)
    pot_plant(g, -1.2, 0.0, -0.4, 1.1, 14)
    pot_plant(g, 1.2, 0.0, -0.4, 1.0, 15)
    reg("gc_loggia", g, "gc", "part", ["ground", "upper"], socket="gc_front")

    # balcony: projecting slab with metal railing, planters (upper)
    g = Geo()
    doors_infill(g, [(-0.45, 1.6, 2.25, "french"), (1.1, 0.7, 1.3, "win")])
    bd = 1.35
    g.box("trim", -1.9, 1.9, -0.18, 0.0, 0.0, bd)
    railing(g, FRONT, -1.9, 1.9, 0.0, bd - 0.04, 1.05, 0.12)
    g.box("metal", -1.92, -1.88, 0.0, 1.05, 0.0, bd)
    g.box("metal", 1.88, 1.92, 0.0, 1.05, 0.0, bd)
    g.box("pot", -1.7, 1.7, 0.0, 0.3, bd - 0.42, bd - 0.12)
    for i in range(7):
        g.blob("leaf" if i % 3 else "flowerw", -1.5 + i * 0.5, 0.42, bd - 0.27, 0.26, 0.2, 0.18, 6, 3, 0.2, 20 + i)
    for i in range(2):
        g.box("timber", -0.4 + i * 1.0, -0.0 + i * 1.0, 0.42, 0.47, 0.35, 0.75)
    reg("gc_balcony_u", g, "gc", "part", ["upper"], socket="gc_front")


BUILDERS = [build_ng, build_gc]


# ======================================================================== Brick Market Streets
# Raised ground floor at 0.6 over a stone plinth with cellar vents; floor k at 0.6 + 3k;
# sockets 0.3 above each floor. Cornice and roof at 6.6.
BM_D, BM_P, BM_FH, BM_PITCH, BM_T, BM_YE = 8.0, 0.6, 3.0, math.radians(42), 0.16, 6.6


def bm_shell(ground):
    g = Geo()
    W = 4
    F, B = FRONT, back_at(-BM_D)
    y0 = BM_P if ground else 0.0
    y1 = y0 + BM_FH
    g.wall("wall", F, -W / 2, W / 2, y0, y1, [hole("bm_bay", 0, y0 + 0.3)])
    sockets = [sock("bm_bay", 0, y0 + 0.3, "ground" if ground else "upper")]
    bh = [(-1.0 - 0.45, -1.0 + 0.45, y0 + 0.8, y0 + 2.4), (1.0 - 0.45, 1.0 + 0.45, y0 + 0.8, y0 + 2.4)]
    g.wall("wall", B, -W / 2, W / 2, y0, y1, bh)
    for h in bh:
        window(g, B, (h[0] + h[1]) / 2, h[2], 0.9, 1.6, 2, 2, lintel="trim")
    if ground:
        for F2 in (F, B):
            g.fbox("plinth", F2, -W / 2, W / 2, 0, BM_P, -0.02, 0.05, skip=("+u", "-u"))
            for c in (-1.0, 1.0):
                g.fbox("metal", F2, c - 0.3, c + 0.3, 0.15, 0.4, 0.05, 0.06, skip=("-n",))
    else:
        band(g, F, -W / 2, W / 2, 0.0, 0.14, 0.05)
        band(g, B, -W / 2, W / 2, 0.0, 0.14, 0.05)
    return g, sockets


def bm_roof(dormer=False, chim=False):
    g = Geo()
    W = 4
    yr = gable_roof_x(g, W, BM_D, BM_T, BM_PITCH, 0.3, 0.3, fascia="trim")
    # cornice
    g.box("trim", -W / 2, W / 2, -0.28, 0.0, -0.02, 0.18)
    g.box("trim", -W / 2, W / 2, -0.28, 0.0, -BM_D - 0.18, -BM_D + 0.02)
    k = TAN(BM_PITCH)
    if dormer:
        # dormer: cheeks and front stand on the slope, a small gable roof on top
        zf, zb = -0.9, -2.6
        ys = BM_T + (-zf) * k * 0 + 0.0
        yb0 = (0.0 + (-zf) * k) + BM_T - 0.05          # roof surface height at the dormer front
        yt = yb0 + 1.35
        hw = 0.65
        F = front_at(zf)
        g.wall("membrane", F, -hw, hw, yb0, yt, [(-0.42, 0.42, yb0 + 0.15, yt - 0.18)])
        window(g, F, 0, yb0 + 0.15, 0.84, yt - 0.18 - yb0 - 0.15, 2, 2, sill=False, inset=0.08, reveal_slot="membrane")
        for s in (-1, 1):
            x = s * hw
            yb_back = zb * -k + BM_T - 0.05 if False else (-zb) * k + BM_T - 0.05
            pts = [V(x, yb0, zf), V(x, yt, zf), V(x, yt, zb), V(x, min(yb_back, yt), zb)]
            g.poly("membrane", pts if s > 0 else pts[::-1])
        dl = (zf - zb) + 0.2
        g.merge(_porch_roof(hw, dl, yt, 1.0, "roof", 0.0), lambda p: V(p.x, p.y, zb + p.z))
        g.poly("membrane", [V(-hw, yt, zf), V(hw, yt, zf), V(0, yt + hw, zf)])
    if chim:
        chimney(g, 1.3, -BM_D / 2, yr - 0.8, yr + 1.0, 0.7, 0.6)
    return g


def bm_flat_roof(side=0):
    """Flat roof with a parapet (upper tier: roof garden). side != 0 makes the end piece."""
    g = Geo()
    W = 4
    D = BM_D
    if side == 0:
        g.box("membrane", -W / 2, W / 2, -0.05, 0.05, -D, 0)
        for F, n in ((FRONT, 1), (back_at(-D), -1)):
            g.fbox("wall", F, -W / 2, W / 2, 0, 1.0, -0.3, 0.0, skip=("+u", "-u"))
            g.fbox("trim", F, -W / 2, W / 2, 1.0, 1.1, -0.34, 0.05, skip=("+u", "-u"))
            g.fbox("trim", F, -W / 2, W / 2, -0.3, 0.0, -0.02, 0.12, skip=("+u", "-u"))     # cornice
    else:
        F = left_at(0) if side < 0 else right_at(0)
        u0, u1 = (-D, 0) if side < 0 else (0, D)
        g.fbox("wall", F, u0 + 0.3, u1 - 0.3, 0, 1.0, -0.3, 0.0, skip=("+n",))
        g.wall("wall", F, u0, u1, 0, 1.0)
        g.fbox("trim", F, u0 - 0.06, u1 + 0.06, 0.99, 1.12, -0.34, 0.06)
        g.fbox("trim", F, u0 - 0.13, u1 + 0.13, -0.31, 0.01, -0.02, 0.13)
    return g


def bm_end(side, flat=False):
    g = Geo()
    D = BM_D
    F = left_at(0) if side < 0 else right_at(0)
    u0, u1 = (-D, 0) if side < 0 else (0, D)
    c = (u0 + u1) / 2
    hs = []
    for f in range(2):
        y0 = BM_P + BM_FH * f
        hs.append((c - 0.45, c + 0.45, y0 + 0.8, y0 + 2.4))
    g.wall("wall", F, u0, u1, BM_P, BM_YE, hs)
    for h in hs:
        window(g, F, c, h[2], 0.9, 1.6, 2, 2, lintel="trim")
    g.fbox("plinth", F, u0 - 0.05, u1 + 0.05, 0, BM_P, -0.02, 0.05)
    g.fbox("trim", F, u0 - 0.05, u1 + 0.05, BM_P + BM_FH, BM_P + BM_FH + 0.14, -0.02, 0.05)
    if not flat:
        k = TAN(BM_PITCH)
        yr = BM_YE + D / 2 * k
        # gable wall up to the roof top, with stone coping on the rakes (parapet gable)
        tri = [(u0, BM_YE), (u1, BM_YE), (c, yr + BM_T)]
        poly_wall(g, "wall", F, tri, [])
        # coping along the rakes
        for a, b in (((u0 - 0.3 * (1 if side > 0 else 1), BM_YE - 0.3 * k), (c, yr)), ((c, yr), (u1 + 0.3, BM_YE - 0.3 * k))):
            pass
        cw = 0.36
        for s in (-1, 1):
            ua = c + s * (D / 2 + 0.3)
            ya = BM_YE - 0.3 * k
            pts_top = [F.p(ua, ya + BM_T + 0.12, -0.32), F.p(c, yr + BM_T + 0.12, -0.32), F.p(c, yr + BM_T + 0.12, 0.04), F.p(ua, ya + BM_T + 0.12, 0.04)]
            g.poly("trim", pts_top if (s < 0) == (side < 0) else pts_top[::-1])
            pts_out = [F.p(ua, ya - 0.04, 0.04), F.p(c, yr - 0.04, 0.04), F.p(c, yr + BM_T + 0.12, 0.04), F.p(ua, ya + BM_T + 0.12, 0.04)]
            g.poly("trim", pts_out if s < 0 else pts_out[::-1])
        g.fbox("trim", F, u0 - 0.35, u0 + 0.05, BM_YE - 0.55, BM_YE - 0.2, -0.32, 0.06)
        g.fbox("trim", F, u1 - 0.05, u1 + 0.35, BM_YE - 0.55, BM_YE - 0.2, -0.32, 0.06)
        # chimney stack on the gable apex
        cz = F.p(c, 0, -0.35)
        g.box("brickg", cz.x - 0.4 if side > 0 else cz.x - 0.4, cz.x + 0.4, yr - 0.4, yr + 1.4, cz.z - 0.5, cz.z + 0.5)
        g.box("trim", cz.x - 0.47, cz.x + 0.47, yr + 1.4, yr + 1.52, cz.z - 0.57, cz.z + 0.57)
        for dz in (-0.25, 0.0, 0.25):
            g.cyl("pot", cz.x, cz.z + dz, yr + 1.52, yr + 1.8, 0.08, 6)
    else:
        g.merge(bm_flat_roof(side), lambda p: V(p.x, p.y + BM_YE, p.z))
    return g


def build_bm():
    for gr, nm in ((True, "bm_shell_g"), (False, "bm_shell_u")):
        g, s = bm_shell(gr)
        reg(nm, g, "bm", "shell", "ground" if gr else "upper", sockets=s, size=[4, BM_P + BM_FH if gr else BM_FH, BM_D])
    reg("bm_roof", bm_roof(), "bm", "roof", "roof", size=[4, 0, BM_D])
    reg("bm_roof_dormer", bm_roof(True), "bm", "roof", "roof", size=[4, 0, BM_D])
    reg("bm_roof_flat", bm_flat_roof(), "bm", "roof", "roof", size=[4, 0, BM_D])
    for side, sfx in ((-1, "L"), (1, "R")):
        reg("bm_end_" + sfx, bm_end(side), "bm", "end", "ground", size=[0, BM_YE, BM_D])
        reg("bm_end_flat_" + sfx, bm_end(side, True), "bm", "end", "ground", size=[0, BM_YE, BM_D])
    # party wall chimney stack between two houses of a terrace (sits on the ridge)
    g = Geo()
    k = TAN(BM_PITCH)
    yr = BM_D / 2 * k + BM_T
    g.box("brickg", -0.45, 0.45, yr - 0.6, yr + 1.3, -BM_D / 2 - 0.55, -BM_D / 2 + 0.55)
    g.box("trim", -0.52, 0.52, yr + 1.3, yr + 1.42, -BM_D / 2 - 0.62, -BM_D / 2 + 0.62)
    for dz in (-0.28, 0.0, 0.28):
        g.cyl("pot", 0, -BM_D / 2 + dz, yr + 1.42, yr + 1.75, 0.08, 6)
    reg("bm_party_stack", g, "bm", "roofend", "roof")

    S = SOCKETS["bm_bay"]
    w, h = S["w"], S["h"]

    def infill(g, holes):
        g.wall("wall", FRONT, -w / 2, w / 2, 0, h, holes)

    # sash: two tall sash windows with stone sills and lintels
    for nm, boxes in (("bm_sash", False), ("bm_sash_box", True)):
        g = Geo()
        hs = [(-0.8 - 0.45, -0.8 + 0.45, 0.25, 2.05), (0.8 - 0.45, 0.8 + 0.45, 0.25, 2.05)]
        infill(g, hs)
        for hh in hs:
            window(g, FRONT, (hh[0] + hh[1]) / 2, 0.25, 0.9, 1.8, 2, 3, lintel="trim", box=boxes)
        reg(nm, g, "bm", "part", ["ground", "upper"], socket="bm_bay")

    # oriel: a projecting bay window with a lead roof on stone brackets
    g = Geo()
    infill(g, [(-1.15, 1.15, 0.25, 2.2)])
    g.reveal("wall", FRONT, -1.15, 1.15, 0.25, 2.2, 0.1, 0.0, "lrtb")
    d, a = 0.65, 0.45                     # projection, chamfer width
    xs = [(-1.25, 0.0), (-1.25 + a, d), (1.25 - a, d), (1.25, 0.0)]
    y0, y1 = 0.1, 2.25
    for i in range(3):
        (xa, za), (xb, zb) = xs[i], xs[i + 1]
        F = Frame((xa, 0, za), (xb - xa, 0, zb - za))
        L = math.hypot(xb - xa, zb - za)
        g.wall("trim", F, 0, L, y0, y1, [(0.12, L - 0.12, y0 + 0.35, y1 - 0.2)])
        window(g, F, L / 2, y0 + 0.35, L - 0.24, y1 - 0.2 - y0 - 0.35, 2 if i == 1 else 1, 2, sill=False, inset=0.05, reveal_slot="trim")
    # base and roof
    base = [V(x, y0, z) for x, z in xs]
    top = [V(x, y1, z) for x, z in xs]
    g.poly("trim", base)
    g.poly("trim", [V(x, y0 - 0.25, z) for x, z in xs][::-1])
    for i in range(3):
        (xa, za), (xb, zb) = xs[i], xs[i + 1]
        g.quad("trim", V(xa, y0 - 0.25, za), V(xb, y0 - 0.25, zb), V(xb, y0, zb), V(xa, y0, za))
    apex = [V(x * 0.7, y1 + 0.3, z * 0.35) for x, z in xs]
    for i in range(3):
        g.quad("membrane", top[i + 1], top[i], apex[i], apex[i + 1])
    g.poly("membrane", [top[0], top[3], apex[3], apex[0]][::-1])
    for x in (-0.8, 0.8):
        g.box("trim", x - 0.1, x + 0.1, y0 - 0.45, y0 - 0.25, 0.0, 0.4)
    _box_plants_line(g, -0.75, 0.75, y0 + 0.35, d + 0.15)
    reg("bm_oriel", g, "bm", "part", ["ground", "upper"], socket="bm_bay")

    # shop front (ground)
    g = Geo()
    infill(g, [(-1.5, 1.5, -0.25 + 0.0, 2.0)])
    # shopfront sits in the hole, from just above the stoop line up to the fascia
    g.reveal("wall", FRONT, -1.5, 1.5, -0.25, 2.0, 0.15, 0.0, "lrt")
    window(g, FRONT, -0.45, 0.25, 1.9, 1.6, 3, 1, sill=False, inset=0.1, frame_w=0.1)
    g.wall("frame", front_at(-0.1), -1.5, 1.5, -0.25, 2.0, [(-1.4, 0.5, 0.25, 1.85), (0.65, 1.35, -0.25, 1.95)])
    door(g, front_at(-0.1), 1.0, -0.25, 0.7, 2.2, inset=0.05)
    g.fbox("frame", FRONT, -1.6, 1.6, 2.0, 2.4, -0.02, 0.1)              # fascia board
    g.fbox("frame", FRONT, -1.6, 1.6, -0.6, -0.25, -0.02, 0.06)           # stall riser
    g.box("trim", 0.55, 1.45, -0.6, -0.25, 0.0, 0.5)                      # shop step
    lamp(g, FRONT, -1.75, 1.95, 0.0) if False else None
    reg("bm_shop", g, "bm", "part", ["ground"], socket="bm_bay")

    def stoop(g, cx, wd, top=-0.3 + 0.3, base=-0.9, depth=1.65, rails=True):
        steps = 4
        for i in range(steps):
            y = base + (top - base) * (i + 1) / steps
            g.box("trim", cx - wd / 2, cx + wd / 2, base, y, 0.0, depth - depth * i / steps)
        if rails:
            for s in (-1, 1):
                x = cx + s * (wd / 2 - 0.04)
                pts_y = [base + 0.95, top + 0.95]
                F = Frame((x, 0, 0), (0, 0, 1))
                g.quad("metal", V(x - 0.02, top + 0.9, 0.05), V(x - 0.02, top + 0.95, 0.05), V(x - 0.02, base + 0.95, depth - 0.05), V(x - 0.02, base + 0.9, depth - 0.05))
                g.quad("metal", V(x + 0.02, base + 0.9, depth - 0.05), V(x + 0.02, base + 0.95, depth - 0.05), V(x + 0.02, top + 0.95, 0.05), V(x + 0.02, top + 0.9, 0.05))
                for t in (0.15, 0.5, 0.85):
                    zz = depth * t - 0.05 * (t - 0.5)
                    yy = top + (base - top) * t
                    g.box("metal", x - 0.015, x + 0.015, yy - 0.05, yy + 0.93, zz - 0.015, zz + 0.015)

    # door: front door with fanlight and stone surround, stoop and a side window
    g = Geo()
    infill(g, [(-1.05, -0.05, 0.0, 2.15), (0.45, 1.3, 0.35, 2.05)])
    door(g, FRONT, -0.55, 0.0, 1.0, 1.75, fanlight=0.4, glazed_top=False)
    g.fbox("trim", FRONT, -1.25, -1.05, 0.0, 2.35, -0.02, 0.08)
    g.fbox("trim", FRONT, -0.05, 0.15, 0.0, 2.35, -0.02, 0.08)
    g.fbox("trim", FRONT, -1.3, 0.2, 2.15, 2.45, -0.02, 0.12)
    window(g, FRONT, 0.875, 0.35, 0.85, 1.7, 2, 2, lintel="trim", box=True)
    stoop(g, -0.55, 1.2)
    lamp(g, FRONT, 0.25, 1.75, 0.0)
    # small hood over the door
    g.box("membrane", -1.3, 0.2, 2.45, 2.55, -0.02, 0.5)
    for x in (-1.2, 0.1):
        g.box("trim", x - 0.05, x + 0.05, 2.2, 2.45, 0.0, 0.4)
    reg("bm_door", g, "bm", "part", ["ground"], socket="bm_bay")

    # shared entry: wide timber doorway to a common stair (poor tier)
    g = Geo()
    infill(g, [(-0.8, 0.8, -0.3, 2.3)])
    rd = 0.9
    g.reveal("timber", FRONT, -0.8, 0.8, -0.3, 2.3, rd, 0.0, "lrt")
    g.wall("timber", front_at(-rd), -0.8, 0.8, -0.3, 2.3, [(-0.6, 0.6, -0.3, 2.0)])
    door(g, front_at(-rd), 0, -0.3, 1.2, 2.3, inset=0.02, double=True, glazed_top=True)
    g.fbox("timber", FRONT, -1.0, -0.8, -0.9, 2.5, -0.02, 0.12)
    g.fbox("timber", FRONT, 0.8, 1.0, -0.9, 2.5, -0.02, 0.12)
    g.fbox("timber", FRONT, -1.0, 1.0, 2.3, 2.5, -0.02, 0.12)
    for i in range(3):
        y = -0.9 + 0.2 * (i + 1)
        g.box("trim", -0.8, 0.8, -0.9, y, 0.0, 0.9 - 0.3 * i)
    g.box("trim", -0.8, 0.8, -0.32, -0.3, -rd, 0.0)
    g.box("glow", -0.12, 0.12, 2.15, 2.3, -0.12, 0.0) if False else None
    lamp(g, FRONT, 0.0, 2.05, -rd + 0.02) if False else None
    g.box("glow", -0.1, 0.1, 2.1, 2.3, -rd / 2 - 0.1, -rd / 2 + 0.1)
    reg("bm_door_shared", g, "bm", "part", ["ground"], socket="bm_bay")

    # grand entrance: double door under a timber canopy, lanterns and topiary (upper tier)
    g = Geo()
    infill(g, [(-0.9, 0.9, -0.3, 2.3)])
    g.reveal("wall", FRONT, -0.9, 0.9, -0.3, 2.3, 0.3, 0.0, "lrt")
    g.wall("timber", front_at(-0.3), -0.9, 0.9, -0.3, 2.3, [(-0.7, 0.7, -0.3, 2.1)])
    door(g, front_at(-0.3), 0, -0.3, 1.4, 2.4, inset=0.02, double=True, glazed_top=False)
    for s in (-1, 1):
        g.box("timber", s * 1.15 - 0.09, s * 1.15 + 0.09, -0.3, 2.45, 0.0, 0.18)
        lamp(g, FRONT, s * 1.15, 1.85, 0.18)
        pot_plant(g, s * 1.65, -0.9, 0.45, 1.3, 30 + s, False)
    g.box("timber", -1.3, 1.3, 2.45, 2.55, 0.0, 0.9)
    g.box("membrane", -1.35, 1.35, 2.55, 2.6, -0.02, 0.95)
    for s in (-1, 1):
        g.box("timber", s * 1.2 - 0.06, s * 1.2 + 0.06, 2.1, 2.45, 0.0, 0.8)
    g.box("trim", -1.3, 1.3, -0.9, -0.6, 0.0, 1.4)
    g.box("trim", -1.1, 1.1, -0.6, -0.3, 0.0, 0.75)
    reg("bm_door_grand", g, "bm", "part", ["ground"], socket="bm_bay")


def _box_plants_line(g, x0, x1, y, z):
    k = 0
    x = x0
    while x <= x1 + 1e-6:
        g.blob("leaf" if k % 3 else "flowerw", x, y + 0.1, z, 0.16, 0.13, 0.13, 6, 3, 0.15, 40 + k)
        x += 0.25
        k += 1


BUILDERS.append(build_bm)


# ======================================================================== Village Farmsteads
# One storey long house over a stone plinth (0.3), walls to 3.0, mossy slate roof with the
# ridge along the street. The barn turns its gable to the yard with a barn-end socket.
VF_D, VF_P, VF_YE, VF_PITCH, VF_T, VF_OH = 7.0, 0.3, 3.0, math.radians(42), 0.16, 0.4
BARN_W, BARN_D, BARN_YE, BARN_PITCH = 6.0, 8.0, 3.3, math.radians(42)


def vf_shell():
    g = Geo()
    W = 4
    F, B = FRONT, back_at(-VF_D)
    g.wall("wall", F, -W / 2, W / 2, VF_P, VF_YE, [hole("vf_bay", 0, VF_P)])
    bh = [(-0.5, 0.5, 1.0, 2.2)]
    g.wall("wall", B, -W / 2, W / 2, VF_P, VF_YE, bh)
    window(g, B, 0, 1.0, 1.0, 1.2, 2, 2)
    plinth_strip(g, F, -W / 2, W / 2, VF_P, 0.06)
    plinth_strip(g, B, -W / 2, W / 2, VF_P, 0.06)
    return g, [sock("vf_bay", 0, VF_P, "ground")]


def vf_roof(chim=False):
    g = Geo()
    yr = gable_roof_x(g, 4, VF_D, VF_T, VF_PITCH, VF_OH, VF_OH, fascia="timber")
    if chim:
        chimney(g, 0.6, -VF_D / 2 + 0.6, yr - 0.6, yr + 0.9, 0.7, 0.6)
    return g


def vf_end(side):
    g = Geo()
    D = VF_D
    F = left_at(0) if side < 0 else right_at(0)
    u0, u1 = (-D, 0) if side < 0 else (0, D)
    c = (u0 + u1) / 2
    k = TAN(VF_PITCH)
    yr = VF_YE + D / 2 * k
    hs = [(c - 0.5, c + 0.5, 1.0, 2.2), (c - 0.3, c + 0.3, VF_YE + 0.6, VF_YE + 1.3)]
    g.wall("wall", F, u0, u1, VF_P, VF_YE, [hs[0]])
    poly_wall(g, "wall", F, [(u0, VF_YE), (u1, VF_YE), (c, yr)], [hs[1]])
    window(g, F, c, 1.0, 1.0, 1.2, 2, 2)
    window(g, F, c, VF_YE + 0.6, 0.6, 0.7, 1, 1, sill=False)
    g.fbox("plinth", F, u0 - 0.06, u1 + 0.06, 0, VF_P, -0.02, 0.06)
    roof_end_x(g, D, VF_T, VF_PITCH, VF_OH, VF_OH, side, 0.35)
    return g


def vf_barn(socketed=True):
    """The barn as one shell: gable to the front with the barn-end socket, its own roof."""
    g = Geo()
    W, D, ye = BARN_W, BARN_D, BARN_YE
    k = TAN(BARN_PITCH)
    yr = ye + W / 2 * k
    F = FRONT
    g.wall("wall", F, -W / 2, W / 2, 0.15, ye, [hole("vf_barn", 0, 0.15)])
    poly_wall(g, "wall", F, [(-W / 2, ye), (W / 2, ye), (0, yr)], [(-0.35, 0.35, ye + 0.5, ye + 1.1)])
    g.fbox("timber", F, -0.4, 0.4, ye + 0.45, ye + 1.15, -0.02, 0.04, skip=("-n",))
    for i in range(5):
        g.fbox("frame", F, -0.33, 0.33, ye + 0.52 + i * 0.12, ye + 0.56 + i * 0.12, -0.0, 0.05)
    B = back_at(-D)
    g.wall("wall", B, -W / 2, W / 2, 0.15, ye, [])
    poly_wall(g, "wall", B, [(-W / 2, ye), (W / 2, ye), (0, yr)], [])
    for side in (-1, 1):
        SF = left_at(-W / 2) if side < 0 else right_at(W / 2)
        u0, u1 = (-D, 0) if side < 0 else (0, D)
        hs = [(u0 + D * f - 0.35, u0 + D * f + 0.35, 1.4, 2.2) for f in (0.3, 0.7)]
        g.wall("wall", SF, u0, u1, 0.15, ye, hs)
        for h in hs:
            window(g, SF, (h[0] + h[1]) / 2, 1.4, 0.7, 0.8, 2, 1)
        g.fbox("plinth", SF, u0 - 0.06, u1 + 0.06, 0, 0.15, -0.02, 0.06)
    plinth_strip(g, F, -W / 2, W / 2, 0.15, 0.06)
    plinth_strip(g, B, -W / 2, W / 2, 0.15, 0.06)
    # roof: ridge along z, verge overhang at front and back
    sub = Geo()
    roof_gable_z(sub, W, D, ye, VF_T, BARN_PITCH, 0.45, "roof", "timber")
    g.merge(sub)
    # eaves beyond the side walls
    for side in (-1, 1):
        sub = Geo()
        roof_gable_z_eave(sub, D, ye, VF_T, BARN_PITCH, 0.45, side, 0.4)
        g.merge(sub, lambda p, s=side: V(p.x + s * W / 2, p.y, p.z))
    lamp(g, F, 0, ye - 0.2, 0.0)
    return g, [sock("vf_barn", 0, 0.15, "ground")]


def build_vf():
    g, s = vf_shell()
    reg("vf_shell", g, "vf", "shell", "ground", sockets=s, size=[4, VF_YE, VF_D])
    reg("vf_roof", vf_roof(), "vf", "roof", "roof", size=[4, 0, VF_D])
    reg("vf_roof_chimney", vf_roof(True), "vf", "roof", "roof", size=[4, 0, VF_D])
    for side, sfx in ((-1, "L"), (1, "R")):
        reg("vf_end_" + sfx, vf_end(side), "vf", "end", "ground", size=[0, VF_YE, VF_D])
    g, s = vf_barn()
    reg("vf_barn", g, "vf", "shell", "ground", sockets=s, size=[BARN_W, BARN_YE, BARN_D])

    S = SOCKETS["vf_bay"]
    w, h = S["w"], S["h"]
    # door: plank door under a small hood, lantern, bench
    g = Geo()
    g.wall("wall", FRONT, -w / 2, w / 2, 0, h, [(-0.95, 0.05, 0, 2.1), (0.55, 1.35, 0.7, 1.9)])
    door(g, FRONT, -0.45, 0, 1.0, 2.1, glazed_top=True, leaf="timber")
    window(g, FRONT, 0.95, 0.7, 0.8, 1.2, 2, 2)
    lamp(g, FRONT, 0.25, 1.75, 0.0)
    g.box("trim", -1.1, 0.2, -VF_P, 0.0, 0.0, 0.55)
    g.box("timber", -1.15, 0.25, 2.15, 2.25, -0.02, 0.4)
    for x in (-1.05, 0.15):
        g.quad("timber", V(x, 1.75, 0.02), V(x, 2.15, 0.36), V(x, 2.15, 0.02), V(x, 1.75, 0.02)) if False else g.box("timber", x - 0.04, x + 0.04, 1.85, 2.15, 0.0, 0.3)
    for x in (0.6, 1.45):
        g.box("timber", x - 0.05, x + 0.05, -VF_P, 0.12, 0.4, 0.75)
    g.box("timber", 0.5, 1.55, 0.12, 0.2, 0.35, 0.8)
    pot_plant(g, -1.3, -VF_P, 0.4, 1.0, 51)
    reg("vf_door", g, "vf", "part", ["ground"], socket="vf_bay")
    # windows: a pair of cottage windows with shutters
    g = Geo()
    hs = [(-1.25, -0.25, 0.75, 1.95), (0.25, 1.25, 0.75, 1.95)]
    g.wall("wall", FRONT, -w / 2, w / 2, 0, h, hs)
    for hh in hs:
        window(g, FRONT, (hh[0] + hh[1]) / 2, 0.75, 1.0, 1.2, 2, 2, box=True)
    reg("vf_windows", g, "vf", "part", ["ground"], socket="vf_bay")
    # glazed garden doors
    g = Geo()
    g.wall("wall", FRONT, -w / 2, w / 2, 0, h, [(-1.2, 1.2, 0, 2.15)])
    window(g, FRONT, 0, 0, 2.4, 2.15, 4, 1, sill=False, frame_w=0.09)
    g.box("trim", -1.3, 1.3, -VF_P, 0.0, 0.0, 0.5)
    shrub(g, -1.6, -VF_P, 0.55, 0.32, 52, 3) if False else None
    reg("vf_glazed", g, "vf", "part", ["ground"], socket="vf_bay")

    S = SOCKETS["vf_barn"]
    w, h = S["w"], S["h"]
    # barn doors: big X-braced sliding doors on a rail
    g = Geo()
    F = front_at(0.04)
    g.wall("timber", front_at(-0.12), -w / 2, w / 2, 0, h, [])
    g.reveal("wall", FRONT, -w / 2, w / 2, 0, h, 0.12, 0.0, "lrt")
    for s in (-1, 1):
        a, b = (-w / 2 - 0.05, -0.01) if s < 0 else (0.01, w / 2 + 0.05)
        g.box("timber", a, b, 0.0, h + 0.05, 0.0, 0.08)
        for y0, y1 in ((0.0, 0.18), (h - 0.13, h + 0.05), (h / 2 - 0.08, h / 2 + 0.08)):
            g.box("timber", a, b, y0, y1, 0.08, 0.13)
        for (ya, yb) in ((0.18, h / 2 - 0.08), (h / 2 + 0.08, h - 0.13)):
            g.quad("timber", V(a + 0.05, ya, 0.13), V(a + 0.2, ya, 0.13), V(b - 0.05, yb, 0.13), V(b - 0.2, yb, 0.13))
            g.quad("timber", V(b - 0.2, ya, 0.13), V(b - 0.05, ya, 0.13), V(a + 0.2, yb, 0.13), V(a + 0.05, yb, 0.13))
    g.box("metal", -w / 2 - 0.3, w / 2 + 0.3, h + 0.12, h + 0.2, 0.0, 0.1)
    reg("vf_barn_doors", g, "vf", "part", ["ground"], socket="vf_barn")
    # glazed barn end: black steel glazing (converted barn)
    g = Geo()
    window(g, FRONT, 0, 0, w, h, 4, 2, sill=False, frame_w=0.1, inset=0.1)
    g.box("trim", -w / 2 - 0.1, w / 2 + 0.1, -0.15, 0.0, 0.0, 0.6)
    reg("vf_barn_glazed", g, "vf", "part", ["ground"], socket="vf_barn")
    # hay loft: shuttered loft opening over a lower plank wall, hay bales inside
    g = Geo()
    g.wall("timber", FRONT, -w / 2, w / 2, 0, h, [(-1.1, 1.1, 1.2, 2.6)])
    for i in range(10):
        x = -w / 2 + w * i / 10
        g.box("timber", x + 0.01, x + w / 10 - 0.01, 0.0, 1.2, 0.0, 0.04)
    g.reveal("timber", FRONT, -1.1, 1.1, 1.2, 2.6, 0.7, 0.0, "lrtb")
    g.wall("timber", front_at(-0.7), -1.1, 1.1, 1.2, 2.6, [])
    for x in (-0.55, 0.45):
        g.box("hay", x - 0.45, x + 0.45, 1.2, 1.65, -0.65, -0.05)
    g.box("hay", -0.4, 0.5, 1.65, 2.1, -0.65, -0.1)
    for s in (-1, 1):
        a = s * 1.1
        b = s * 2.15
        g.box("timber", min(a, b), max(a, b), 1.15, 2.65, 0.0, 0.06)
    reg("vf_barn_hayloft", g, "vf", "part", ["ground"], socket="vf_barn")


BUILDERS.append(build_vf)


# ======================================================================== Downtown Terrace Blocks
# Flat-roofed blocks, floor k at 3k, sockets 0.15 above each floor. Shells come in depths
# 12 (full), 10 and 8 (stepped upper floors); the penthouse floor is glazed all round.
DT_FH, DT_DEPTHS = 3.0, (12.0, 10.0, 8.0)


def dt_shell(D, glass=False, ground=False):
    g = Geo()
    W = 4
    F, B = FRONT, back_at(-D)
    if glass:
        window(g, F, 0, 0.1, 3.9, 2.8, 3, 1, sill=False, frame_w=0.08, inset=0.0)
        window(g, B, 0, 0.1, 3.9, 2.8, 3, 1, sill=False, frame_w=0.08, inset=0.0)
        g.box("membrane", -W / 2, W / 2, 0.0, 0.1, -D, 0.0, skip=("-y",))
        return g, []
    g.wall("wall", F, -W / 2, W / 2, 0, DT_FH, [hole("dt_bay", 0, 0.15)])
    sockets = [sock("dt_bay", 0, 0.15, "ground" if ground else "upper")]
    bh = [(-1.0 - 0.6, -1.0 + 0.6, 0.85, 2.55), (1.0 - 0.6, 1.0 + 0.6, 0.85, 2.55)]
    g.wall("wall", B, -W / 2, W / 2, 0, DT_FH, bh)
    for h in bh:
        window(g, B, (h[0] + h[1]) / 2, h[2], 1.2, 1.7, 2, 1, sill=False)
    band(g, F, -W / 2, W / 2, 0.0, 0.12, 0.03, "frame")
    band(g, B, -W / 2, W / 2, 0.0, 0.12, 0.03, "frame")
    return g, sockets


def dt_end(side, D, glass=False):
    g = Geo()
    F = left_at(0) if side < 0 else right_at(0)
    u0, u1 = (-D, 0) if side < 0 else (0, D)
    if glass:
        n = int(D / 2)
        for i in range(n):
            c = u0 + (u1 - u0) * (i + 0.5) / n
            window(g, F, c, 0.1, (u1 - u0) / n - 0.02, 2.8, 1, 1, sill=False, frame_w=0.08, inset=0.0)
        return g
    hs = []
    n = int(D / 4)
    for i in range(n):
        c = u0 + (u1 - u0) * (i + 0.5) / n
        hs.append((c - 0.6, c + 0.6, 0.85, 2.55))
    g.wall("wall", F, u0, u1, 0, DT_FH, hs)
    for h in hs:
        window(g, F, (h[0] + h[1]) / 2, h[2], 1.2, 1.7, 2, 1, sill=False)
    band(g, F, u0 - 0.03, u1 + 0.03, 0.0, 0.12, 0.03, "frame")
    return g


def dt_roof(D, side=0, garden=False, ph=False):
    """Flat roof slice with a parapet front and back (or an end piece, side = -1 / +1)."""
    g = Geo()
    W = 4
    if ph:
        # penthouse roof: thin dark slab with a deep overhang
        if side == 0:
            g.box("membrane", -W / 2, W / 2, 0.0, 0.3, -D - 0.6, 0.6)
        else:
            a, b = (-0.6, 0.0) if side < 0 else (0.0, 0.6)
            g.box("membrane", a, b, 0.0, 0.3, -D - 0.6, 0.6)
        return g
    if side == 0:
        g.box("membrane", -W / 2, W / 2, -0.05, 0.02, -D + 0.25, -0.25, skip=("-y",))
        for F in (FRONT, back_at(-D)):
            g.fbox("wall", F, -W / 2, W / 2, 0, 0.55, -0.25, 0.0, skip=("+u", "-u"))
            g.fbox("frame", F, -W / 2, W / 2, 0.55, 0.62, -0.28, 0.03, skip=("+u", "-u"))
            railing(g, F, -W / 2, W / 2, 0.62, -0.12, 0.55, 0.5, "metal", 0.03, 0.04)
    else:
        F = left_at(0) if side < 0 else right_at(0)
        u0, u1 = (-D, 0) if side < 0 else (0, D)
        g.fbox("wall", F, u0 + 0.25, u1 - 0.25, 0, 0.55, -0.25, 0.0, skip=("+n",))
        g.wall("wall", F, u0, u1, 0, 0.55)
        g.fbox("frame", F, u0 - 0.03, u1 + 0.03, 0.55, 0.63, -0.28, 0.03)
        railing(g, F, u0 + 0.12, u1 - 0.12, 0.63, -0.12, 0.55, 0.5, "metal", 0.03, 0.04)
    return g


def dt_terrace(side=0, depth=2.0):
    """Terrace on the roof of the floor below a set-back floor: deck, front balustrade, planters."""
    g = Geo()
    W = 4
    if side == 0:
        g.box("paving", -W / 2, W / 2, -0.05, 0.05, -depth, 0.0, skip=("-y",))
        g.fbox("wall", FRONT, -W / 2, W / 2, 0, 0.35, -0.22, 0.0, skip=("+u", "-u"))
        g.fbox("frame", FRONT, -W / 2, W / 2, 0.35, 0.42, -0.25, 0.03, skip=("+u", "-u"))
        railing(g, FRONT, -W / 2, W / 2, 0.42, -0.11, 0.7, 0.13, "metal", 0.025, 0.04)
        g.box("pot", -1.6, 1.6, 0.05, 0.45, -0.75, -0.3)
        for i in range(7):
            g.blob("leaf" if i % 3 else "flowerw", -1.5 + i * 0.5, 0.62, -0.52, 0.28, 0.24, 0.22, 6, 3, 0.2, 60 + i)
        g.cyl("metal", 0.7, -1.4, 0.05, 0.75, 0.03, 6)
        g.cyl("timber", 0.7, -1.4, 0.75, 0.79, 0.35, 10)
        for dx in (-0.5, 0.5):
            g.box("timber", 0.7 + dx - 0.17, 0.7 + dx + 0.17, 0.42, 0.47, -1.57, -1.23)
    else:
        F = left_at(0) if side < 0 else right_at(0)
        u0, u1 = (-depth, 0) if side < 0 else (0, depth)
        g.fbox("wall", F, u0, u1, 0, 0.35, -0.22, 0.0)
        g.fbox("frame", F, u0 - 0.03, u1 + 0.03, 0.35, 0.42, -0.25, 0.03)
        railing(g, F, u0 + 0.1, u1 - 0.1, 0.42, -0.11, 0.7, 0.13, "metal", 0.025, 0.04)
    return g


def build_dt():
    for D in DT_DEPTHS:
        d = int(D)
        g, s = dt_shell(D, ground=True)
        if D == 12:
            reg("dt_shell_g", g, "dt", "shell", "ground", sockets=s, size=[4, DT_FH, D])
        g, s = dt_shell(D)
        reg("dt_shell_u%d" % d, g, "dt", "shell", "upper", sockets=s, size=[4, DT_FH, D])
        reg("dt_roof%d" % d, dt_roof(D), "dt", "roof", "roof", size=[4, 0, D])
        for side, sfx in ((-1, "L"), (1, "R")):
            reg("dt_end%d_%s" % (d, sfx), dt_end(side, D), "dt", "end", "upper", size=[0, DT_FH, D])
            reg("dt_roofend%d_%s" % (d, sfx), dt_roof(D, side), "dt", "roofend", "roof", size=[0, 0, D])
    g, s = dt_shell(8.0, glass=True)
    reg("dt_penthouse", g, "dt", "shell", "upper", size=[4, DT_FH, 8.0])
    reg("dt_penthouse_roof", dt_roof(8.0, ph=True), "dt", "roof", "roof", size=[4, 0, 8.0])
    reg("dt_terrace", dt_terrace(), "dt", "roof", "roof", size=[4, 0, 2.0])
    for side, sfx in ((-1, "L"), (1, "R")):
        reg("dt_penthouse_end_" + sfx, dt_end(side, 8.0, True), "dt", "end", "upper", size=[0, DT_FH, 8.0])
        reg("dt_penthouse_roofend_" + sfx, dt_roof(8.0, side, ph=True), "dt", "roofend", "roof")
        reg("dt_terrace_end_" + sfx, dt_terrace(side), "dt", "roofend", "roof", size=[0, 0, 2.0])

    S = SOCKETS["dt_bay"]
    w, h = S["w"], S["h"]
    # punched: wall with a pair of tall windows
    g = Geo()
    hs = [(-1.6, -0.25, 0.35, 2.45), (0.25, 1.6, 0.35, 2.45)]
    g.wall("wall", FRONT, -w / 2, w / 2, 0, h, hs)
    for hh in hs:
        window(g, FRONT, (hh[0] + hh[1]) / 2, 0.35, 1.35, 2.1, 2, 1, sill=False, inset=0.18)
        g.fbox("frame", FRONT, hh[0] - 0.03, hh[1] + 0.03, 0.3, 0.35, -0.18, 0.04)
    reg("dt_punched", g, "dt", "part", ["ground", "upper"], socket="dt_bay")
    # balcony: inset loggia with railing and plants
    g = Geo()
    rd = 1.5
    g.reveal("timber", FRONT, -w / 2, w / 2, 0, h, rd, 0.0, "t")
    g.reveal("wall", FRONT, -w / 2, w / 2, 0, h, rd, 0.0, "lr")
    g.box("paving", -w / 2, w / 2, -0.05, 0.0, -rd, 0.0, skip=("-y",))
    window(g, front_at(-rd), 0, 0, w, h, 3, 1, sill=False, inset=0.0, frame_w=0.08)
    railing(g, FRONT, -w / 2, w / 2, 0.0, -0.06, 1.05, 0.1)
    g.box("glow", -0.15, 0.15, h - 0.04, h, -rd / 2 - 0.15, -rd / 2 + 0.15)
    pot_plant(g, -1.35, 0.0, -0.45, 1.3, 70)
    pot_plant(g, 1.35, 0.0, -0.45, 1.1, 71)
    g.cyl("metal", 0.0, -0.8, 0.0, 0.7, 0.03, 6)
    g.cyl("timber", 0.0, -0.8, 0.7, 0.74, 0.3, 10)
    reg("dt_balcony", g, "dt", "part", ["upper"], socket="dt_bay")
    # fins: full-height glazing behind vertical timber fins
    g = Geo()
    window(g, FRONT, 0, 0, w, h, 2, 1, sill=False, inset=0.35, frame_w=0.07, reveal_slot="timber")
    for i in range(9):
        x = -w / 2 + 0.2 + i * (w - 0.4) / 8
        g.box("timber", x - 0.04, x + 0.04, 0.0, h, 0.0, 0.22)
    g.box("timber", -w / 2, w / 2, h - 0.1, h, 0.0, 0.22)
    g.box("timber", -w / 2, w / 2, 0.0, 0.08, 0.0, 0.22)
    reg("dt_fins", g, "dt", "part", ["ground", "upper"], socket="dt_bay")
    # entry: recessed timber-lined entrance with glazed doors
    g = Geo()
    rd = 1.2
    g.wall("wall", FRONT, -w / 2, w / 2, 0, h, [(-1.1, 1.1, 0, h)])
    g.reveal("timber", FRONT, -1.1, 1.1, 0, h, rd, 0.0, "lrt")
    g.box("paving", -1.1, 1.1, -0.15, 0.0, -rd, 0.0, skip=("-y",))
    window(g, front_at(-rd), 0, 0, 2.2, h, 3, 1, sill=False, inset=0.0, frame_w=0.08)
    g.box("frame", -0.42, 0.42, 0.0, 2.3, -rd + 0.02, -rd + 0.08)
    g.quad("glass", V(-0.36, 0.06, -rd + 0.081), V(0.36, 0.06, -rd + 0.081), V(0.36, 2.24, -rd + 0.081), V(-0.36, 2.24, -rd + 0.081))
    g.box("glow", -0.2, 0.2, h - 0.04, h, -rd / 2 - 0.2, -rd / 2 + 0.2)
    pot_plant(g, -1.55, -0.15, 0.45, 1.2, 72, False)
    reg("dt_entry", g, "dt", "part", ["ground"], socket="dt_bay")
    # cafe: shop glazing, fabric awning, two tables
    g = Geo()
    window(g, FRONT, 0, 0, w, h, 3, 1, sill=False, inset=0.12, frame_w=0.09)
    g.box("frame", -w / 2 - 0.1, w / 2 + 0.1, h - 0.1, h + 0.08, -0.02, 0.1)
    k = TAN(math.radians(20))
    g.quad("fabric", V(-1.9, h - 0.1 - 1.3 * k, 1.3), V(1.9, h - 0.1 - 1.3 * k, 1.3), V(1.9, h - 0.1, 0.1), V(-1.9, h - 0.1, 0.1))
    g.quad("fabric", V(1.9, h - 0.1 - 1.3 * k - 0.04, 1.3), V(-1.9, h - 0.1 - 1.3 * k - 0.04, 1.3), V(-1.9, h - 0.14, 0.1), V(1.9, h - 0.14, 0.1))
    g.box("fabric", -1.9, 1.9, h - 0.1 - 1.3 * k - 0.25, h - 0.1 - 1.3 * k, 1.28, 1.32)
    for x in (-1.0, 1.0):
        g.cyl("metal", x, 0.75, -0.15, 0.55, 0.03, 6)
        g.cyl("metal", x, 0.75, 0.55, 0.58, 0.3, 10)
        for dx in (-0.45, 0.45):
            g.box("metal", x + dx - 0.15, x + dx + 0.15, 0.27, 0.31, 0.6, 0.9)
            g.box("metal", x + dx - 0.15, x + dx + 0.15, 0.31, 0.7, 0.6 if dx < 0 else 0.87, 0.63 if dx < 0 else 0.9)
    reg("dt_cafe", g, "dt", "part", ["ground"], socket="dt_bay")
    # lobby: tall glazing with a timber frame (upper tier ground floor)
    g = Geo()
    window(g, FRONT, 0, 0, w, h, 4, 1, sill=False, inset=0.25, frame_w=0.07, reveal_slot="timber")
    g.fbox("timber", FRONT, -w / 2, w / 2, h - 0.25, h, -0.02, 0.12)
    for x in (-1.3, 1.3):
        pot_plant(g, x, -0.15, 0.45, 1.3, 73 + int(x), False)
    reg("dt_lobby", g, "dt", "part", ["ground"], socket="dt_bay")


BUILDERS.append(build_dt)


# ======================================================================== garden and street props
# Site props (placement "site"): pivot on the ground. Linear pieces (hedge, fences, walls)
# run along +x from x = 0 to x = their length, so the planner can chain them.

def tree(kind, seed):
    import random
    rnd = random.Random(seed)
    g = Geo()
    if kind == "birch":
        g.cyl("flowerw", 0, 0, 0, 5.2, 0.13, 7, r1=0.07)
        for i in range(6):
            y = 2.6 + i * 0.55
            a = rnd.uniform(0, 6.28)
            g.blob("leaf", math.cos(a) * 0.5, y + 0.6, math.sin(a) * 0.5, 1.0 - i * 0.08, 0.9, 1.0 - i * 0.08, 7, 4, 0.25, seed + i)
    elif kind == "fruit":
        g.cyl("bark", 0, 0, 0, 1.5, 0.14, 7, r1=0.1)
        for i in range(5):
            a = i * 1.26 + rnd.uniform(-0.3, 0.3)
            g.blob("leaf", math.cos(a) * 0.9, 2.3 + rnd.uniform(-0.2, 0.3), math.sin(a) * 0.9, 1.0, 0.8, 1.0, 7, 4, 0.25, seed + i)
        g.blob("leaf", 0, 2.9, 0, 1.1, 0.8, 1.1, 7, 4, 0.2, seed + 9)
        for i in range(14):
            a = rnd.uniform(0, 6.28)
            r = rnd.uniform(0.8, 1.6)
            g.blob("pot" if i % 2 else "flower", math.cos(a) * r, rnd.uniform(1.8, 3.3), math.sin(a) * r, 0.09, 0.09, 0.09, 5, 3, 0, seed + 20 + i)
    else:   # round shade tree
        g.cyl("bark", 0, 0, 0, 2.6, 0.22, 7, r1=0.14)
        for i in range(7):
            a = i * 0.9 + rnd.uniform(-0.3, 0.3)
            r = 1.2 if i < 6 else 0
            g.blob("leaf", math.cos(a) * r, 3.6 + rnd.uniform(-0.3, 0.5) + (0.8 if i == 6 else 0), math.sin(a) * r, 1.6, 1.3, 1.6, 8, 5, 0.22, seed + i)
    return g


def build_props():
    for kind, seeds in (("birch", (1, 2)), ("fruit", (3,)), ("round", (4, 5))):
        for s in seeds:
            reg("tree_%s_%d" % (kind, s), tree(kind, s * 17), "props", "prop", "site")
    for name, seed in (("tree_gc_birch", 31), ("tree_gc_fruit", 53)):
        rng = random.Random(seed)
        g = Geo()
        g.cyl("bark", 0, 0, 0, 3.2, 0.13, 10, r1=0.055)
        for i in range(9):
            angle = i * 2.4
            reach = 0.48 + 0.22 * math.sin(i)
            y = 2.45 + 0.23 * i
            g.blob("leaf", math.cos(angle) * reach, y, math.sin(angle) * reach,
                   0.73, 0.76, 0.72, 12, 8, 0.09, rng.randrange(10000))
        reg(name, g, "props", "prop", "site")
    # hedge, 2 m (flowering variant for gardens)
    for nm, fl in (("hedge", 0), ("hedge_flower", 1)):
        g = Geo()
        g.box("leaf", 0.0, 2.0, 0.0, 0.95, -0.4, 0.4)
        for i in range(4):
            g.blob("leaf", 0.25 + i * 0.5, 0.95, 0, 0.34, 0.2, 0.42, 6, 3, 0.15, 80 + i)
        if fl:
            for i in range(6):
                g.blob("flowerw" if i % 2 else "flower", 0.2 + i * 0.32, 1.0 + (i % 2) * 0.08, 0.33 if i % 3 else -0.3, 0.13, 0.11, 0.13, 5, 3, 0.1, 90 + i)
        reg(nm, g, "props", "prop", "site")
    # picket fence 2 m, and a 1 m gate
    g = Geo()
    for i in range(14):
        x = 0.07 + i * (2.0 - 0.14) / 13
        g.box("timber", x - 0.035, x + 0.035, 0.0, 0.95, -0.02, 0.02)
        g.poly("timber", [V(x - 0.035, 0.95, 0.02), V(x + 0.035, 0.95, 0.02), V(x, 1.02, 0.02)])
    for y in (0.25, 0.7):
        g.box("timber", 0.0, 2.0, y, y + 0.07, -0.06, -0.02)
    g.box("timber", -0.05, 0.05, 0.0, 1.05, -0.06, 0.04)
    reg("fence_picket", g, "props", "prop", "site")
    g = Geo()
    for i in range(7):
        x = 0.07 + i * (1.0 - 0.14) / 6
        g.box("timber", x - 0.035, x + 0.035, 0.0, 0.95, -0.02, 0.02)
        g.poly("timber", [V(x - 0.035, 0.95, 0.02), V(x + 0.035, 0.95, 0.02), V(x, 1.02, 0.02)])
    for y in (0.25, 0.7):
        g.box("timber", 0.0, 1.0, y, y + 0.07, -0.06, -0.02)
    g.box("timber", -0.05, 0.05, 0.0, 1.05, -0.06, 0.04)
    reg("fence_picket_1", g, "props", "prop", "site")
    g = Geo()
    g.box("timber", 0.0, 2.0, 0.85, 0.95, -0.05, 0.05)
    g.box("timber", 0.0, 2.0, 0.42, 0.5, -0.05, 0.05)
    for x in (0.0, 1.0):
        g.box("timber", x - 0.06, x + 0.06, 0.0, 1.05, -0.06, 0.06)
    reg("fence_rail", g, "props", "prop", "site")
    g = Geo()
    for i in range(8):
        x = 0.08 + i * 0.12
        g.box("timber", x - 0.04, x + 0.04, 0.05, 0.9, -0.02, 0.02)
    g.box("timber", 0.0, 1.0, 0.2, 0.27, -0.06, -0.02)
    g.box("timber", 0.0, 1.0, 0.65, 0.72, -0.06, -0.02)
    for x in (-0.06, 1.06):
        g.box("timber", x - 0.06, x + 0.06, 0.0, 1.15, -0.06, 0.06)
    reg("gate_picket", g, "props", "prop", "site")
    # brick garden wall 2 m with coping; a pillar with a lantern; a timber door gate
    for nm, hgt in (("wall_garden", 1.25), ("wall_low", 0.5)):
        g = Geo()
        g.box("brickg", 0.0, 2.0, 0.0, hgt, -0.15, 0.15)
        g.box("trim", 0.0, 2.0, hgt, hgt + 0.08, -0.2, 0.2)
        reg(nm, g, "props", "prop", "site")
    g = Geo()
    g.box("brickg", -0.25, 0.25, 0.0, 1.7, -0.25, 0.25)
    g.box("trim", -0.3, 0.3, 1.7, 1.8, -0.3, 0.3)
    g.poly("trim", [V(-0.3, 1.8, 0.3), V(0.3, 1.8, 0.3), V(0, 1.98, 0)])
    g.poly("trim", [V(0.3, 1.8, -0.3), V(-0.3, 1.8, -0.3), V(0, 1.98, 0)])
    g.poly("trim", [V(-0.3, 1.8, -0.3), V(-0.3, 1.8, 0.3), V(0, 1.98, 0)])
    g.poly("trim", [V(0.3, 1.8, 0.3), V(0.3, 1.8, -0.3), V(0, 1.98, 0)])
    lamp(g, FRONT, 0.0, 1.35, 0.25)
    reg("pillar", g, "props", "prop", "site")
    g = Geo()
    g.box("timber", 0.0, 1.5, 0.0, 1.5, -0.04, 0.04)
    for i in range(6):
        g.box("timber", 0.02 + i * 0.25, 0.23 + i * 0.25, 0.05, 1.45, 0.04, 0.06)
    g.box("metal", 0.1, 1.4, 1.1, 1.14, 0.06, 0.08)
    g.box("metal", 0.1, 1.4, 0.35, 0.39, 0.06, 0.08)
    reg("gate_wood", g, "props", "prop", "site")
    # lamp post
    g = Geo()
    g.cyl("metal", 0, 0, 0, 0.25, 0.12, 8, r1=0.08)
    g.cyl("metal", 0, 0, 0.25, 3.0, 0.05, 6)
    g.box("metal", -0.16, 0.16, 3.0, 3.06, -0.16, 0.16)
    g.box("glow", -0.12, 0.12, 3.06, 3.4, -0.12, 0.12)
    g.poly("metal", [V(-0.18, 3.4, 0.18), V(0.18, 3.4, 0.18), V(0, 3.6, 0)])
    g.poly("metal", [V(0.18, 3.4, -0.18), V(-0.18, 3.4, -0.18), V(0, 3.6, 0)])
    g.poly("metal", [V(-0.18, 3.4, -0.18), V(-0.18, 3.4, 0.18), V(0, 3.6, 0)])
    g.poly("metal", [V(0.18, 3.4, 0.18), V(0.18, 3.4, -0.18), V(0, 3.6, 0)])
    reg("lamp_post", g, "props", "prop", "site")
    # bench
    g = Geo()
    g.box("timber", -0.8, 0.8, 0.42, 0.48, -0.22, 0.22)
    g.box("timber", -0.8, 0.8, 0.55, 0.85, -0.24, -0.18)
    for x in (-0.7, 0.7):
        g.box("metal", x - 0.03, x + 0.03, 0.0, 0.42, -0.2, 0.2)
    reg("bench", g, "props", "prop", "site")
    # table set with umbrella (upper tier terraces)
    g = Geo()
    g.box("timber", -0.8, 0.8, 0.72, 0.77, -0.45, 0.45)
    for x in (-0.7, 0.7):
        for z in (-0.35, 0.35):
            g.box("timber", x - 0.03, x + 0.03, 0.0, 0.72, z - 0.03, z + 0.03)
    for x in (-0.5, 0.5):
        for s in (-1, 1):
            z = s * 0.75
            g.box("timber", x - 0.2, x + 0.2, 0.43, 0.47, z - 0.2, z + 0.2)
            g.box("timber", x - 0.2, x + 0.2, 0.47, 0.95, z + s * 0.17, z + s * 0.2)
    g.cyl("metal", 0, 0, 0.77, 2.3, 0.025, 6)
    n = 8
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        g.poly("fabric", [V(1.3 * math.cos(a1), 2.0, 1.3 * math.sin(a1)), V(1.3 * math.cos(a0), 2.0, 1.3 * math.sin(a0)), V(0, 2.4, 0)][::-1])
        g.poly("fabric", [V(1.3 * math.cos(a0), 1.98, 1.3 * math.sin(a0)), V(1.3 * math.cos(a1), 1.98, 1.3 * math.sin(a1)), V(0, 2.38, 0)][::-1][::-1])
    reg("table_set", g, "props", "prop", "site")
    # raised vegetable bed 2 x 1.2 with cabbages
    g = Geo()
    g.box("timber", 0.0, 2.0, 0.0, 0.3, -0.6, 0.6)
    g.box("soil", 0.05, 1.95, 0.3, 0.32, -0.55, 0.55, skip=("-y",))
    k = 0
    for i in range(5):
        for j in range(3):
            g.blob("leaf", 0.25 + i * 0.37, 0.42, -0.35 + j * 0.35, 0.16, 0.12, 0.16, 6, 3, 0.25, 100 + k)
            k += 1
    reg("veg_bed", g, "props", "prop", "site")
    # pergola 3 x 3 (roof gardens, farm yards)
    g = Geo()
    for x in (-1.4, 1.4):
        for z in (-1.4, 1.4):
            g.box("timber", x - 0.08, x + 0.08, 0.0, 2.4, z - 0.08, z + 0.08)
    for x in (-1.4, 1.4):
        g.box("timber", x - 0.08, x + 0.08, 2.4, 2.58, -1.6, 1.6)
    for i in range(8):
        z = -1.4 + i * 0.4
        g.box("timber", -1.7, 1.7, 2.58, 2.68, z - 0.04, z + 0.04)
    for i in range(5):
        g.blob("leaf", -1.4 + (i % 2) * 2.8, 2.5, -1.2 + i * 0.6, 0.35, 0.25, 0.35, 6, 3, 0.3, 120 + i)
    reg("pergola", g, "props", "prop", "site")
    # long planter with shrubs (1.6 m)
    g = Geo()
    g.box("timber", 0.0, 1.6, 0.0, 0.5, -0.3, 0.3)
    for i in range(3):
        shrub(g, 0.3 + i * 0.5, 0.5, 0.0, 0.28, 130 + i, 2 if i != 1 else 0)
    reg("planter", g, "props", "prop", "site")
    g = Geo()
    pot_plant(g, 0, 0, 0, 1.4, 140)
    reg("pot", g, "props", "prop", "site")
    g = Geo()
    shrub(g, 0, 0, 0, 0.6, 141, 5)
    reg("shrub", g, "props", "prop", "site")
    g = Geo()
    shrub(g, 0, 0, 0, 0.5, 142, 6, "flower")
    reg("shrub_lilac", g, "props", "prop", "site")
    # wood shed: lean-to on posts with a log pile (poor farmstead)
    g = Geo()
    W, D = 2.6, 1.8
    for x in (0.0, W):
        for z in (0.0, -D):
            g.box("timber", x - 0.07, x + 0.07, 0.0, 2.1 if z == 0 else 2.5, z - 0.07, z + 0.07)
    k = TAN(math.radians(12))
    g.quad("roof", V(-0.2, 2.15, 0.3), V(W + 0.2, 2.15, 0.3), V(W + 0.2, 2.15 + (D + 0.5) * k, -D - 0.2), V(-0.2, 2.15 + (D + 0.5) * k, -D - 0.2))
    g.quad("timber", V(W + 0.2, 2.07, 0.3), V(-0.2, 2.07, 0.3), V(-0.2, 2.07 + (D + 0.5) * k, -D - 0.2), V(W + 0.2, 2.07 + (D + 0.5) * k, -D - 0.2))
    g.wall("timber", back_at(-D), -W, 0, 0, 2.5, []) if False else g.box("timber", 0, W, 0, 2.5, -D - 0.05, -D)
    for i in range(6):
        for j in range(5 - (i // 2)):
            g.cyl("timber", 0.3 + j * 0.45 + (i % 2) * 0.2, -0.9, 0.12 + i * 0.2, 0.12 + i * 0.2 + 0.001, 0.1, 6, cap=False) if False else None
    for i in range(5):
        for j in range(5 - i):
            x = 0.35 + j * 0.42 + i * 0.21
            y = 0.12 + i * 0.2
            g.box("bark", x - 0.1, x + 0.1, y - 0.1, y + 0.1, -D + 0.1, -0.3)
            g.box("hay", x - 0.07, x + 0.07, y - 0.07, y + 0.07, -0.3, -0.28)
    reg("woodshed", g, "props", "prop", "site")
    # carport / cart shed link (middle farmstead): open timber bay with a slate roof
    g = Geo()
    W, D = 3.0, 6.0
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        for z in (-0.4, -D + 0.6):
            g.box("timber", x - 0.1, x + 0.1, 0.0, 2.6, z - 0.1, z + 0.1)
        g.box("timber", x - 0.1, x + 0.1, 2.6, 2.8, -D + 0.3, -0.1)
    sub = Geo()
    gable_roof_x(sub, W, D - 0.4, 0.14, math.radians(30), 0.3, 0.3, "roof", "timber")
    g.merge(sub, lambda p: V(p.x, p.y + 2.8, p.z - 0.2))
    for z in (-0.4, -D + 0.6):
        pass
    # cart wheel against the post
    g.cyl("timber", -W / 2 + 0.35, -1.5, 0.0, 0.001, 0.01, 4, cap=False) if False else None
    reg("cartshed", g, "props", "prop", "site")


BUILDERS.append(build_props)

# Family rules the game reads from kit.json. zones: where the family may stand
# (inner = inner city, outer = outer edge of town, country = countryside beyond town).
# finishes: the three wall finishes of the finishes sheet, each in a street palette
# ("warm", "earth", "classic") so neighbours can share a palette across families.
FAMILIES = {
    "ng": {"name": "Nordic Gables", "zones": ["outer"], "roof": "roof_clay",
           "finishes": {"ng_batten_green": "earth", "ng_clap_ochre": "warm", "ng_shingle_blue": "classic"}},
    "gc": {"name": "Garden Courts", "zones": ["outer", "inner"], "roof": "roof_seam",
           "finishes": {"gc_render_white": "classic", "gc_render_yellow": "warm", "gc_timber_grey": "earth"}},
    "bm": {"name": "Brick Market Streets", "zones": ["inner"], "roof": "roof_clay",
           "finishes": {"bm_brick_yellow": "warm", "bm_brick_brown": "earth", "bm_brick_red": "classic"}},
    "vf": {"name": "Village Farmsteads", "zones": ["country"], "roof": "roof_slate_moss",
           "finishes": {"vf_timber_black": "earth", "vf_stone_cream": "warm", "vf_barn_red": "classic"}},
    "dt": {"name": "Downtown Terrace Blocks", "zones": ["inner"], "roof": "roof_flat",
           "finishes": {"dt_panel_cream": "warm", "dt_metal_grey": "classic", "dt_tile_olive": "earth"}},
}
