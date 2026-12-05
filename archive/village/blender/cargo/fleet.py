"""The cargo fleet: ochre panel van, sage rigid box truck, slate-blue curtain-side truck and the
deep-teal articulated semi (tractor and trailer as separate assets with matching coupling points).

Vehicle space (Godot): origin on the ground under the rear axle (tandem / bogie centre), nose
toward +Z, left side +X. Every wheel has its origin at the hub and spins about its local X axis;
front wheels sit under W_xx_steer pivots that turn about Y. Shared livery: the twin stripe
(material cargo_stripe_*, independent of the body paint), amber roof lights, softened bumpers.
"""
import math
from shapely.geometry import Polygon
from geo import Geo, empty, col_box


def inset(profile, b):
    p = Polygon(profile).buffer(-b, join_style=2)
    return list(p.exterior.coords)[:-1]


def shell(g, mat, profile, half_w, b=0.07):
    """A softened body: side profile (z, y) extruded across x with chamfered edges (convex)."""
    pts = []
    inner = inset(profile, b)
    for s in (-1, 1):
        for (z, y) in inner:
            pts.append((s * half_w, y, z))
        for (z, y) in profile:
            pts.append((s * (half_w - b), y, z))
    g.hull(mat, pts)


def side_poly(g, mat, pts_zy, x, flip_side):
    pts = [(x, y, z) for (z, y) in pts_zy]
    g.poly(mat, pts if flip_side else pts[::-1])


def both_sides(g, mat, pts_zy, half_w, off=0.006):
    side_poly(g, mat, pts_zy, half_w + off, True)
    side_poly(g, mat, pts_zy, -half_w - off, False)


def stripes(g, mat, z0, y0, length, rise, half_w, gap=0.32, thick=0.2, n=2):
    """The twin stripe: two parallel bands rising toward the rear."""
    for k in range(n):
        a = y0 + k * gap
        both_sides(g, mat, [(z0 + length, a), (z0 + length, a + thick), (z0, a + thick + rise), (z0, a + rise)], half_w)


def wheel(coll, mats, uvs, name, pos, r, w, dual=False, parent=None):
    g = Geo(name)
    g.uv_scale = uvs
    widths = [(-w * 0.55, w), (w * 0.55, w)] if dual else [(0.0, w)]
    for (dx, ww) in widths:
        g.cyl("tyre", (dx, 0, 0), r, ww, "x", 16)
        g.cyl("rim", (dx + math.copysign(ww / 2 + 0.005, pos[0]) if not dual else dx, 0, 0), r * 0.58, 0.02 if not dual else ww + 0.01, "x", 12)
    g.cyl("chassis", (math.copysign(w * (1.1 if dual else 0.5) + 0.01, pos[0]), 0, 0), r * 0.22, 0.04, "x", 8)
    obs = g.to_objects(mats, coll, parent=parent, name=name)
    ob = obs[0]
    if parent is None:
        from geo import gv
        ob.location = gv(*pos)
    return ob


def wheels(coll, mats, uvs, axles, track, r, w, steer_front=True, dual_rear=False):
    """axles: list of (z, label, steer). Returns names."""
    names = []
    for (z, label, steer) in axles:
        for side, sx in (("L", 1), ("R", -1)):
            nm = "W_%s%s" % (label[0], side) + label[1:]
            pos = (sx * track / 2, r, z)
            if steer:
                piv = empty(nm + "_steer", pos, coll, size=0.3, kind="PLAIN_AXES")
                wheel(coll, mats, uvs, nm, pos, r, w, False, parent=piv)
            else:
                wheel(coll, mats, uvs, nm, pos, r, w, dual_rear and label[0] == "R")
            names.append(nm)
    return names


def lights_amber(g, z, y, xs=(-0.45, 0.45)):
    for x in xs:
        g.box("amber", (x, y + 0.06, z), (0.18, 0.12, 0.14), 0.03)


def cab(g, paint, z0, z1, y0, y1, half_w, rake=0.25):
    prof = [(z0, y0), (z0, y1), (z1 - rake, y1), (z1, y1 - 0.3), (z1, y0)]
    shell(g, paint, prof, half_w, 0.09)
    # windscreen, side windows, grille, lights, bumper
    g.poly("vglass", [(-half_w + 0.14, y0 + 0.95, z1 + 0.006), (half_w - 0.14, y0 + 0.95, z1 + 0.006),
                      (half_w - 0.2, y1 - 0.4, z1 + 0.006), (-half_w + 0.2, y1 - 0.4, z1 + 0.006)])
    both_sides(g, "vglass", [(z1 - 0.15, y0 + 0.95), (z1 - 0.15, y1 - 0.45), (z1 - 0.95, y1 - 0.45), (z1 - 0.95, y0 + 0.95)], half_w)
    g.box_ab("grille", (-half_w * 0.65, y0 + 0.2, z1), (half_w * 0.65, y0 + 0.75, z1 + 0.03))
    for s in (-1, 1):
        g.box_ab("headlight", (s * (half_w - 0.08), y0 + 0.2, z1), (s * (half_w - 0.42), y0 + 0.42, z1 + 0.035))
    g.box_ab("bumper", (-half_w - 0.02, y0 - 0.25, z1 - 0.12), (half_w + 0.02, y0 + 0.12, z1 + 0.16), 0.06)
    lights_amber(g, z1 - 0.55, y1)
    g.layer = "detail"
    for s in (-1, 1):
        g.box_ab("chassis", (s * (half_w + 0.02), y0 + 1.25, z1 - 0.5), (s * (half_w + 0.28), y0 + 1.75, z1 - 0.42))   # mirrors
        g.box_ab("trim_dark", (s * (half_w - 0.1), y0 - 0.35, z1 - 1.2), (s * (half_w + 0.02), y0 - 0.25, z1 - 0.7))   # step
        g.box_ab("trim_dark", (s * (half_w + 0.005), y0 + 0.7, z1 - 0.9), (s * (half_w + 0.03), y0 + 0.76, z1 - 0.7))  # handle
    g.layer = "main"


def finish(coll, mats, uvs, name, g, cols, marks, data):
    g.to_objects(mats, coll, name=name)
    for i, (c, s) in enumerate(cols):
        col_box("COL_%s_%d" % (name, i), c, s, coll)
    for (mn, pos, ry) in marks:
        empty(mn, pos, coll, ry=ry, size=0.4)
    data["faces"] = sum(len(v) for L in g.layers.values() for v in L.values())
    return {"data": {k: v for k, v in data.items() if k != "faces"}, "faces": data["faces"]}


# ---------------------------------------------------------------------- van

def van(coll, mats, uvs):
    g = Geo("van_body")
    g.uv_scale = uvs
    hw = 1.0
    prof = [(-1.0, 0.42), (-1.0, 2.3), (-0.88, 2.42), (2.0, 2.42), (2.95, 1.42), (3.78, 1.22), (4.0, 1.0), (4.0, 0.42)]
    shell(g, "paint_ochre", prof, hw, 0.08)
    g.box_ab("chassis", (-0.85, 0.3, -0.9), (0.85, 0.45, 3.9))
    # windscreen on the slope, cab side windows, rear door windows
    nz, ny = (2.95 - 2.0), (1.42 - 2.42)
    g.poly("vglass", [(-0.82, 1.5, 2.88 + 0.01), (0.82, 1.5, 2.88 + 0.01), (0.76, 2.34, 2.08 + 0.01), (-0.76, 2.34, 2.08 + 0.01)])
    both_sides(g, "vglass", [(2.72, 1.42), (2.1, 2.2), (1.72, 2.2), (1.72, 1.42)], hw)
    for s in (-1, 1):
        g.box_ab("vglass", (s * 0.06, 1.55, -1.006), (s * 0.82, 2.18, -1.0))
    g.box_ab("grille", (-0.45, 0.72, 3.99), (0.45, 0.92, 4.02))
    for s in (-1, 1):
        g.box_ab("headlight", (s * 0.55, 0.88, 3.86), (s * 0.88, 1.05, 3.95))
        g.box_ab("taillight", (s * 0.86, 0.85, -1.01), (s * 0.98, 1.5, -0.98))
    g.box_ab("bumper", (-0.98, 0.36, 3.88), (0.98, 0.7, 4.14), 0.06)
    g.box_ab("bumper", (-0.98, 0.36, -1.13), (0.98, 0.66, -0.95), 0.05)
    lights_amber(g, 1.9, 2.42)
    stripes(g, "stripe_cream", -0.75, 0.78, 0.38, 1.1, hw)
    g.layer = "detail"
    g.box_ab("trim_dark", (-0.012, 0.5, -1.012), (0.012, 2.3, -1.0))      # rear door seam
    for s in (-1, 1):
        g.box_ab("trim_dark", (s * 0.12, 1.25, -1.03), (s * 0.3, 1.31, -1.0))
        g.box_ab("chassis", (s * 1.02, 1.6, 2.55), (s * 1.24, 1.95, 2.62))        # mirrors
        g.box_ab("trim_dark", (s * 1.005, 1.25, 1.8), (s * 1.025, 1.3, 1.98))     # door handles
        g.box_ab("trim_dark", (s * 1.005, 0.5, 1.6), (s * 1.02, 2.38, 1.63))      # door shut lines
    g.layer = "main"
    wheels(coll, mats, uvs, [(3.0, "F", True), (0.0, "R", False)], 1.72, 0.36, 0.24)
    marks = [("M_load_rear", (0, 0.55, -1.13), math.pi), ("M_front", (0, 0, 4.14), 0.0)]
    data = dict(length=5.0, width=2.0, height=2.55, rear=1.13, front=4.14, wb=3.0, R=5.0, wheel_r=0.36, floor=0.55, cap=1)
    return finish(coll, mats, uvs, "van_body", g, [((0, 1.4, 1.5), (2.0, 2.0, 5.0))], marks, data)


# ---------------------------------------------------------------------- box truck

def box_truck(coll, mats, uvs):
    g = Geo("box_body")
    g.uv_scale = uvs
    g.box_ab("chassis", (-0.5, 0.55, -1.7), (0.5, 0.88, 5.4))
    g.box("box_white", (0, 2.25, 0.95), (2.44, 2.4, 5.5), 0.06)          # z -1.8 .. 3.7, y 1.05 .. 3.45
    g.box_ab("trim_dark", (-1.22, 1.0, -1.85), (1.22, 1.08, 3.7))        # body sill
    g.box_ab("rubber", (-1.15, 0.78, -1.95), (1.15, 1.05, -1.78), 0.03)  # rear loading sill / bumper
    g.box_ab("steel", (-0.6, 0.55, -1.9), (0.6, 0.6, -1.6))
    cab(g, "paint_sage", 3.85, 5.72, 0.98, 3.0, 1.16)
    stripes(g, "stripe_green", -1.45, 1.35, 0.42, 1.25, 1.22)
    for s in (-1, 1):
        g.box_ab("taillight", (s * 0.75, 0.82, -1.97), (s * 1.08, 1.0, -1.9))
        g.box_ab("chassis", (s * 1.0, 0.45, 1.8), (s * 1.18, 0.95, 3.0))        # side tank / box
    lights_amber(g, 5.2, 3.0)
    g.layer = "detail"
    g.box_ab("trim_dark", (-0.012, 1.1, -1.812), (0.012, 3.4, -1.8))
    for s in (-1, 1):
        for y in (1.5, 2.9):
            g.box_ab("steel", (s * 0.2, y, -1.83), (s * 0.5, y + 0.06, -1.8))
        g.box_ab("steel", (s * 1.12, 1.1, -1.83), (s * 1.18, 3.4, -1.8))
    g.layer = "main"
    wheels(coll, mats, uvs, [(4.4, "F", True), (0.0, "R", False)], 1.9, 0.48, 0.3, dual_rear=True)
    marks = [("M_load_rear", (0, 1.05, -1.95), math.pi), ("M_front", (0, 0, 5.88), 0.0)]
    data = dict(length=7.85, width=2.44, height=3.45, rear=1.97, front=5.88, wb=4.4, R=6.5, wheel_r=0.48, floor=1.05, cap=2)
    return finish(coll, mats, uvs, "box_body", g, [((0, 1.9, 1.95), (2.44, 3.0, 7.7))], marks, data)


# ---------------------------------------------------------------------- curtain truck

def curtain_truck(coll, mats, uvs):
    g = Geo("curtain_body")
    g.uv_scale = uvs
    hw = 1.25
    g.box_ab("chassis", (-0.5, 0.6, -2.3), (0.5, 0.95, 7.3))
    g.box_ab("trim_dark", (-hw, 1.15, -2.4), (hw, 1.32, 5.5), 0.03)       # bed
    # curtain sides between corner posts, pale roof, headboard, rear frame
    for s in (-1, 1):
        g.box_ab("curtain", (s * (hw - 0.02), 1.32, -2.3), (s * hw, 3.55, 5.4))
    g.box_ab("trailer_pale", (-hw, 3.55, -2.42), (hw, 3.72, 5.52), 0.04)
    g.box_ab("paint_slate", (-hw, 1.32, 5.35), (hw, 3.6, 5.55), 0.03)     # headboard
    g.box_ab("trim_dark", (-hw, 1.32, -2.42), (-hw + 0.12, 3.6, -2.3))
    g.box_ab("trim_dark", (hw - 0.12, 1.32, -2.42), (hw, 3.6, -2.3))
    g.box_ab("trailer_pale", (-hw + 0.12, 1.32, -2.41), (hw - 0.12, 3.55, -2.33))   # rear doors
    for s in (-1, 1):
        g.box_ab("trim_dark", (s * (hw - 0.03), 1.32, 1.4), (s * (hw + 0.01), 3.55, 1.52))   # middle post
    g.box_ab("rubber", (-1.15, 0.85, -2.52), (1.15, 1.12, -2.36), 0.03)
    cab(g, "paint_slate", 5.62, 7.6, 1.05, 3.4, 1.22)
    stripes(g, "stripe_cream", -1.9, 1.55, 0.36, 1.3, hw - 0.01)
    for s in (-1, 1):
        g.box_ab("taillight", (s * 0.75, 0.9, -2.54), (s * 1.1, 1.08, -2.46))
        g.box_ab("chassis", (s * 1.0, 0.5, 2.5), (s * 1.2, 1.0, 4.2))
        g.box_ab("steel", (s * 1.18, 0.62, 1.2), (s * 1.24, 0.72, 4.6))     # side guard
    lights_amber(g, 7.05, 3.4)
    # broad buckle shapes along the lower rail (dropped first at distance)
    g.layer = "detail"
    for s in (-1, 1):
        z = -2.0
        while z < 5.2:
            g.box_ab("trim_dark", (s * (hw - 0.01), 1.3, z - 0.07), (s * (hw + 0.035), 1.62, z + 0.07))
            g.box_ab("steel", (s * (hw + 0.02), 1.4, z - 0.09), (s * (hw + 0.05), 1.5, z + 0.09))
            g.box_ab("trim_dark", (s * (hw + 0.002), 1.62, z - 0.025), (s * (hw + 0.012), 3.5, z + 0.025))
            z += 0.6
    g.layer = "main"
    wheels(coll, mats, uvs, [(6.2, "F", True), (0.65, "R", False), (-0.65, "R2", False)], 1.95, 0.5, 0.3, dual_rear=True)
    marks = [("M_load_rear", (0, 1.32, -2.52), math.pi), ("M_load_side", (-hw - 0.05, 1.32, 1.5), -math.pi / 2),
             ("M_front", (0, 0, 7.76), 0.0)]
    data = dict(length=10.28, width=2.5, height=3.72, rear=2.52, front=7.76, wb=6.2, R=8.0, wheel_r=0.5, floor=1.32, cap=3)
    return finish(coll, mats, uvs, "curtain_body", g, [((0, 2.0, 2.6), (2.5, 3.4, 10.1))], marks, data)


# ---------------------------------------------------------------------- semi tractor

def semi_tractor(coll, mats, uvs):
    g = Geo("tractor_body")
    g.uv_scale = uvs
    hw = 1.24
    g.box_ab("chassis", (-0.5, 0.6, -1.0), (0.5, 0.95, 4.9))
    cab(g, "paint_teal", 3.22, 5.2, 1.05, 3.25, hw)
    # roof fairing (high-roof silhouette)
    g.hull("paint_teal", [(s * (hw - 0.08), 3.25, 3.25) for s in (-1, 1)] + [(s * (hw - 0.12), 3.25, 4.75) for s in (-1, 1)] +
           [(s * (hw - 0.15), 3.75, 3.3) for s in (-1, 1)] + [(s * (hw - 0.3), 3.6, 4.2) for s in (-1, 1)])
    lights_amber(g, 4.3, 3.62)
    stripes(g, "stripe_cream", 3.3, 1.4, 1.6, 0.0, hw, gap=0.22, thick=0.12)
    # fifth wheel, fuel tanks, mudguards, exhaust stack
    g.cyl("chassis", (0, 1.1, 0.0), 0.55, 0.12, "y", 16)
    g.box_ab("chassis", (-0.15, 1.12, 0.1), (0.15, 1.17, 0.6))
    for s in (-1, 1):
        g.cyl("steel", (s * 1.0, 0.78, 2.35), 0.32, 1.0, "z", 12)
        g.box_ab("chassis", (s * 0.75, 1.05, -1.25), (s * 1.28, 1.13, 1.15), 0.03)
        g.box_ab("taillight", (s * 0.8, 0.75, -1.06), (s * 1.1, 0.9, -1.0))
    g.cyl("steel", (-0.95, 2.6, 3.05), 0.09, 2.6, "y", 8)
    g.box_ab("bumper", (-1.1, 0.55, -1.08), (1.1, 0.75, -0.95))
    wheels(coll, mats, uvs, [(3.8, "F", True), (0.65, "R", False), (-0.65, "R2", False)], 2.0, 0.52, 0.3, dual_rear=True)
    marks = [("M_fifth_wheel", (0, 1.2, 0.0), 0.0), ("M_front", (0, 0, 5.36), 0.0)]
    data = dict(length=6.44, width=2.48, height=3.75, rear=1.08, front=5.36, wb=3.8, R=11.0, wheel_r=0.52, hitch=(0.0, 1.2, 0.0), cap=0)
    return finish(coll, mats, uvs, "tractor_body", g, [((0, 2.1, 4.2), (2.48, 2.3, 2.0)), ((0, 0.85, 1.5), (2.2, 0.6, 5.0))], marks, data)


# ---------------------------------------------------------------------- semi trailer

def semi_trailer(coll, mats, uvs):
    g = Geo("trailer_body")
    g.uv_scale = uvs
    hw = 1.27
    LT = 7.3
    g.box("trailer_pale", (0, 2.63, 2.25), (2 * hw, 2.76, 12.5), 0.07)   # z -4 .. 8.5, y 1.25 .. 4.01
    g.box_ab("trim_dark", (-hw, 1.18, -4.02), (hw, 1.3, 8.5))
    g.box_ab("chassis", (-0.55, 0.85, -3.8), (0.55, 1.18, 8.2))
    g.cyl("chassis", (0, 1.15, LT), 0.12, 0.1, "y", 8)                 # kingpin plate
    stripes(g, "stripe_green", -3.5, 1.6, 0.45, 1.6, hw + 0.001)
    for s in (-1, 1):
        g.box_ab("steel", (s * 0.9 - 0.06, 0.25, 5.8 - 0.06), (s * 0.9 + 0.06, 1.18, 5.8 + 0.06))   # landing legs
        g.box_ab("chassis", (s * 0.9 - 0.15, 0.2, 5.8 - 0.15), (s * 0.9 + 0.15, 0.28, 5.8 + 0.15))
        g.box_ab("steel", (s * (hw - 0.06), 0.55, 1.9), (s * hw, 0.7, 5.3))                    # side guard
        g.box_ab("taillight", (s * 0.8, 0.85, -4.12), (s * 1.15, 1.02, -4.04))
        g.box_ab("chassis", (s * 0.6, 1.0, -2.2), (s * 1.3, 1.08, 2.2), 0.02)                  # mudguard rail
    g.box_ab("steel", (-1.2, 0.5, -4.15), (1.2, 0.68, -4.0))           # under-run guard
    g.box_ab("trim_dark", (-1.2, 0.68, -4.1), (-1.14, 1.18, -4.0))
    g.box_ab("trim_dark", (1.14, 0.68, -4.1), (1.2, 1.18, -4.0))
    g.layer = "detail"
    g.box_ab("trim_dark", (-0.012, 1.3, -4.03), (0.012, 3.95, -4.0))
    for s in (-1, 1):
        for x in (0.25, 0.85):
            g.box_ab("steel", (s * x - 0.02, 1.4, -4.05), (s * x + 0.02, 3.9, -4.0))
        for z in (-2.0, 1.0, 4.0, 7.0):
            g.box_ab("amber", (s * (hw + 0.005), 1.35, z), (s * (hw + 0.03), 1.42, z + 0.1))
    g.layer = "main"
    wheels(coll, mats, uvs, [(1.3, "R", False), (0.0, "R2", False), (-1.3, "R3", False)], 2.05, 0.45, 0.3, dual_rear=False)
    marks = [("M_kingpin", (0, 1.2, LT), 0.0), ("M_load_rear", (0, 1.25, -4.15), math.pi), ("M_front", (0, 0, 8.5), 0.0)]
    data = dict(length=12.5, width=2.54, height=4.01, rear=4.15, front=8.5, lt=LT, wheel_r=0.45, kingpin=(0.0, 1.2, LT), floor=1.25, cap=4)
    return finish(coll, mats, uvs, "trailer_body", g, [((0, 2.6, 2.25), (2.54, 2.8, 12.4))], marks, data)


BUILDERS = {"van": van, "box_truck": box_truck, "curtain_truck": curtain_truck, "semi_tractor": semi_tractor, "semi_trailer": semi_trailer}
