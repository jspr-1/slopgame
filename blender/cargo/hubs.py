"""The five cargo hub levels. Hub space: origin = where the office path meets the sidewalk,
x along the street (the yard grows toward +x and the rear), z toward the street (+z), y up.
The office (the only interior) and its entrance stay at the same spot at every level."""
import math
from parts import *

# Layout data, shared with Godot (written to scripts/world/cargo_data.gd by build.py).
# docks: name, x (axis), zf (where the rear bumper stops), kinds that may use it, raised (dock height floor)
LEVELS = {
    1: dict(name="Village Yard", foot=(-4.0, -14.0, 14.5, 0.0), crossings=[(9.8, 14.2)],
            docks=[dict(n="V1", x=12.0, zf=-12.6, kinds=["van"], raised=False)]),
    2: dict(name="Local Depot", foot=(-4.5, -31.0, 27.0, 0.0), crossings=[(10.0, 15.4), (21.8, 26.2)],
            docks=[dict(n="D1", x=13.0, zf=-15.6, kinds=["van", "box"], raised=True),
                   dict(n="V1", x=24.0, zf=-14.0, kinds=["van"], raised=False)]),
    3: dict(name="Town Freight Hall", foot=(-5.0, -35.0, 37.0, 0.0), crossings=[(5.5, 14.3), (20.4, 26.3), (30.0, 35.8)],
            docks=[dict(n="D1", x=12.0, zf=-17.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="D2", x=24.0, zf=-17.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="S1", x=33.6, zf=-30.2, kinds=["curtain"], raised=True, side=True),
                   dict(n="V1", x=7.6, zf=-17.6, kinds=["van"], raised=False)]),
    4: dict(name="Regional Terminal", foot=(-6.0, -45.0, 51.0, 0.0), crossings=[(10.4, 16.3), (20.4, 26.3), (30.4, 36.3), (45.9, 50.1)],
            docks=[dict(n="D1", x=14.0, zf=-21.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="D2", x=24.0, zf=-21.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="D3", x=34.0, zf=-21.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="V1", x=48.0, zf=-20.0, kinds=["van"], raised=False)]),
    5: dict(name="Logistics Campus", foot=(-6.0, -61.0, 52.0, 0.0), crossings=[(7.2, 21.7), (22.4, 28.3), (31.4, 48.7)],
            docks=[dict(n="D1", x=17.0, zf=-35.6, kinds=["van", "box", "curtain", "semi"], raised=True),
                   dict(n="D2", x=26.0, zf=-35.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="D3", x=35.0, zf=-35.6, kinds=["van", "box", "curtain"], raised=True),
                   dict(n="D4", x=44.0, zf=-35.6, kinds=["van", "box", "curtain", "semi"], raised=True),
                   dict(n="V1", x=10.0, zf=-20.0, kinds=["van"], raised=False)]),
}
DOCK_Y = 1.2


def dock_marks(h, lv):
    for d in LEVELS[lv]["docks"]:
        h.mark("M_dock_" + d["n"], (d["x"], 0.0, d["zf"]), 0.0)
        if d.get("side"):
            h.mark("M_load_" + d["n"], (d["x"] - 2.2, DOCK_Y, d["zf"] + 5.0), -math.pi / 2)
        elif d["raised"]:
            h.mark("M_load_" + d["n"], (d["x"], DOCK_Y, d["zf"] - 1.0), math.pi)
        else:
            h.mark("M_load_" + d["n"], (d["x"], APRON_Y, d["zf"] - 0.6), math.pi)
    h.mark("M_spawn", (LEVELS[lv]["docks"][0]["x"], 0.0, LEVELS[lv]["docks"][0]["zf"]), 0.0)


def pallets(h, x, z, n=2, wrap=False, ry=0.0):
    g = h.g
    g.xf.push((x, 0, z), ry)
    for k in range(n):
        y = k * 1.05
        g.box_ab("pallet", (-0.6, y, -0.5), (0.6, y + 0.14, 0.5))
        g.box_ab("wrap" if wrap else "crate", (-0.55, y + 0.14, -0.45), (0.55, y + 1.0, 0.45), 0.04)
        g.layer = "detail"
        if not wrap:
            for s in (-1, 1):
                g.box_ab("timber_dark", (-0.56, y + 0.5 + s * 0.2, -0.46), (0.56, y + 0.56 + s * 0.2, 0.46))
        g.layer = "main"
    g.xf.pop()


# ---------------------------------------------------------------------- level 1

def level1(h):
    g = h.g
    lv = LEVELS[1]
    frontage(h, lv["foot"][0], lv["foot"][2], lv["crossings"])
    path(h, -2.2)
    lawn(h, -4.0, -14.0, 3.6, 0.0)
    slab(h, "gravel", 3.6, -13.6, 14.5, 0.0, 0.045)
    slab(h, "concrete", 10.6, -12.6, 13.4, -4.0, 0.07)
    # ochre timber office hut with a pitched metal roof, gable to the street
    office_room(h)
    office_walls(h, -2.6, 2.6, -7.4, 3.0, "clad_ochre")
    g.prism("clad_ochre", [(-2.6, 3.0), (2.6, 3.0), (0.0, 4.4)], -7.4, -3.0, "z")
    ang = math.atan2(1.4, 2.6)
    for s in (-1, 1):
        g.xf.push((s * 1.45, 3.72, -5.2), 0.0, 0.0, -s * ang)
        g.box("roof_metal", (0, 0, 0), (3.35, 0.14, 5.1), 0.03)
        g.xf.pop()
    g.box("roof_metal", (0, 4.47, -5.2), (0.3, 0.12, 5.1), 0.03)
    g.box_ab("clad_ochre", (-2.7, 0.0, -7.5), (2.7, 0.35, -2.9))       # skirting
    window(h, -2.15, -1.25, 1.1, 2.0, -3.0, "trim_white", mull=1)
    window(h, -4.6, -3.6, 1.1, 2.0, 2.6, "trim_white", ry=math.pi / 2, mull=1)
    window(h, 3.6, 4.6, 1.1, 2.0, 2.6, "trim_white", ry=-math.pi / 2, mull=1)
    g.box("trim_dark", (1.4, 4.0, -6.3), (0.4, 1.0, 0.4), 0.03)        # chimney
    g.box("trim_dark", (1.4, 4.55, -6.3), (0.5, 0.1, 0.5), 0.02)
    sign_logo(h, 1.55, 2.45, -2.95, 0.9)
    # open timber canopy beside the hut, pallets beneath
    posts = [(4.2, -6.2), (9.3, -6.2), (4.2, -11.8), (9.3, -11.8)]
    for x, z in posts:
        h.solid("timber", (x - 0.13, 0, z - 0.13), (x + 0.13, 3.3, z + 0.13), 0.03, "post")
        g.layer = "detail"
        for dx, dz in ((1, 0), (-1, 0)):
            if 4.2 <= x + dx * 0.8 <= 9.3:
                g.beam("timber", (x, 2.6, z), (x + dx * 0.8, 3.25, z), 0.12)
        g.layer = "main"
    for z in (-6.2, -11.8):
        g.box_ab("timber", (3.9, 3.25, z - 0.14), (9.6, 3.5, z + 0.14))
    for x in (4.2, 9.3):
        g.box_ab("timber", (x - 0.12, 3.3, -12.2), (x + 0.12, 3.5, -5.8))
    g.prism("timber", [(3.9, 3.5), (9.6, 3.5), (6.75, 4.5)], -6.3, -6.1, "z")
    ang = math.atan2(1.0, 2.85)
    for s in (-1, 1):
        g.xf.push((6.75 + s * 1.55, 4.08, -9.0), 0.0, 0.0, -s * ang)
        g.box("roof_metal", (0, 0, 0), (3.5, 0.12, 7.0), 0.03)
        g.xf.pop()
    pallets(h, 5.3, -10.6, 2)
    pallets(h, 6.7, -10.6, 1, True)
    pallets(h, 8.1, -10.6, 2, False)
    pallets(h, 5.3, -8.4, 1, True)
    # van stop stand: pallet stack and bollards at its end
    pallets(h, 12.0, -13.15, 1, True, 0.0)
    bollard(h, 10.8, -12.9)
    bollard(h, 13.2, -12.9)
    # fences and greenery
    fence_timber(h, (-4.0, -0.6), (-1.0, -0.6))
    fence_timber(h, (1.0, -0.6), (3.4, -0.6))
    fence_timber(h, (-4.0, -0.6), (-4.0, -13.8))
    fence_timber(h, (-4.0, -13.8), (14.5, -13.8))
    fence_timber(h, (14.5, -13.8), (14.5, -0.6))
    for (x, z, r, s) in [(-3.2, -2.0, 0.6, 1), (-3.3, -8.6, 0.7, 2), (3.0, -1.4, 0.5, 3), (-1.9, -1.4, 0.45, 4)]:
        bush(h, x, z, r, s)
    tree(h, -2.4, -11.6, 6.5, 1, conifer=True)
    tree(h, 2.4, -11.8, 5.5, 2)
    rock(h, 2.6, -2.2, 0.35, 1)
    path_light(h, 1.0, -0.9)
    dock_marks(h, 1)


# ---------------------------------------------------------------------- level 2

def level2(h):
    g = h.g
    lv = LEVELS[2]
    frontage(h, lv["foot"][0], lv["foot"][2], lv["crossings"])
    path(h, -2.2)
    lawn(h, -4.5, -31.0, 3.8, 0.0)
    slab(h, "apron", 3.8, -30.8, 27.0, 0.0)
    slab(h, "concrete", 22.6, -14.0, 25.4, -5.0, 0.07)
    # pale office annex
    office_room(h)
    office_walls(h, -2.6, 3.6, -10.0, 3.1, "clad_cream")
    g.prism("clad_cream", [(-10.0, 3.1), (-3.0, 3.1), (-6.5, 4.6)], -2.6, 3.6, "x")
    ang = math.atan2(1.5, 3.5)
    for s in (-1, 1):
        g.xf.push((0.5, 3.95, -6.5 + s * 1.9), 0.0, s * ang, 0.0)
        g.box("roof_metal", (0, 0, 0), (6.8, 0.14, 4.1), 0.03)
        g.xf.pop()
    g.box_ab("plinth", (-2.7, 0, -10.1), (3.7, 0.4, -2.9))
    window(h, 1.15, 2.25, 1.0, 2.2, -3.0, "trim_white", mull=1)
    window(h, -2.25, -1.15, 1.0, 2.2, -3.0, "trim_white", mull=1)
    window(h, 3.6, 4.7, 1.0, 2.2, 2.6, "trim_white", ry=math.pi / 2, mull=1)
    g.box_ab("trim_dark", (-1.0, 2.75, -2.95), (1.0, 2.85, -2.1))      # door hood
    sign_logo(h, 1.7, 2.6, -2.93, 0.8, back="trim_white")
    # link and the sage gable shed with one raised dock
    g.box_ab("clad_sage", (3.6, 0, -16.0), (6.0, 3.4, -8.0))
    flat_roof(h, 3.6, 6.0, -16.0, -8.0, 3.4, 0.25)
    h.col("link", (3.6, 0, -16.0), (6.0, 3.4, -8.0))
    gable_shed(h, 6.0, 20.0, -30.0, -16.0, 6.0, 8.4, "clad_sage", "roof_metal", "z", plinth=DOCK_Y)
    roller_door(h, 13.0, -16.0, 3.4, 3.8, DOCK_Y)
    for x in (10.8, 15.2):
        bollard(h, x, -15.5, 1.1)
    window(h, 7.0, 9.0, 4.0, 5.0, -16.0, "trim_white", mull=1)
    window(h, 17.0, 19.0, 4.0, 5.0, -16.0, "trim_white", mull=1)
    g.box_ab("concrete", (6.0, 0, -16.0), (8.6, DOCK_Y, -15.0))          # steps up to the dock
    for k in range(4):
        g.box_ab("concrete", (8.6 + k * 0.0, 0, -15.0 + k * 0.3), (9.6, DOCK_Y - k * 0.3, -14.7 + k * 0.3))
    # van stop beside the shed
    pallets(h, 24.0, -14.6, 2, True)
    bollard(h, 22.8, -14.2)
    bollard(h, 25.2, -14.2)
    bay_lines(h, 13.0, -15.6, -6.0)
    fence_metal(h, (27.0, -0.6), (27.0, -30.8))
    fence_metal(h, (20.2, -30.8), (27.0, -30.8))
    fence_timber(h, (-4.5, -0.6), (-1.0, -0.6))
    fence_timber(h, (-4.5, -0.6), (-4.5, -30.8))
    for (x, z, r, s) in [(-3.4, -2.2, 0.7, 1), (-3.5, -9.0, 0.8, 2), (-3.0, -14.0, 0.6, 3), (2.8, -1.3, 0.55, 4), (-1.9, -1.3, 0.5, 5)]:
        bush(h, x, z, r, s)
    tree(h, -2.0, -20.0, 7.5, 1, conifer=True)
    tree(h, 1.5, -24.0, 6.5, 3)
    tree(h, -1.5, -27.5, 8.0, 4, conifer=True)
    path_light(h, 1.0, -0.9)
    dock_marks(h, 2)


# ---------------------------------------------------------------------- level 3

def sawtooth_hall(h, x0, x1, z0, z1, eave, peak, bays):
    g = h.g
    g.box_ab("plinth", (x0, 0, z0), (x1, DOCK_Y, z1))
    g.box_ab("brick_buff", (x0, DOCK_Y, z0), (x1, eave, z1))
    w = (x1 - x0) / bays
    for b in range(bays):
        a = x0 + w * b
        g.prism("brick_buff", [(a, eave), (a + w, eave), (a + 2.6, peak)], z0, z1, "z")
        # long roof slope and the glazed steep face (north light)
        g.beam("roof_metal", (a + 2.6, peak + 0.1, (z0 + z1) / 2), (a + w + 0.3, eave - 0.05, (z0 + z1) / 2), (z1 - z0) + 0.5, 0.18)
        g.beam("glass", (a - 0.05, eave, (z0 + z1) / 2), (a + 2.6, peak + 0.05, (z0 + z1) / 2), (z1 - z0) + 0.1, 0.1)
        window(h, a + 2.8, a + 5.4, eave + 0.5, eave + 1.7, z1, "trim_dark", glass="glass", mull=2, sill=False)
        g.box_ab("trim_dark", (a, eave - 0.25, z1), (a + w, eave, z1 + 0.12))
    h.col("hall", (x0, 0, z0), (x1, eave, z1))


def level3(h):
    g = h.g
    lv = LEVELS[3]
    frontage(h, lv["foot"][0], lv["foot"][2], lv["crossings"])
    path(h, -2.2)
    lawn(h, -5.0, -35.0, 4.2, 0.0)
    slab(h, "apron", 4.2, -34.8, 37.0, 0.0)
    # glazed corner office in buff brick
    office_room(h)
    office_walls(h, -2.6, 4.0, -12.0, 4.0, "brick_buff", glass_front=True, glass_left=True)
    flat_roof(h, -2.6, 4.0, -12.0, -3.0, 4.0, 0.35)
    g.box_ab("trim_dark", (-1.2, 2.85, -3.0), (1.2, 2.95, -1.9))           # door canopy
    sign_logo(h, 2.4, 3.55, -2.94, 1.1)
    g.box_ab("brick_buff", (4.0, 0, -18.0), (6.0, 4.0, -10.0))
    flat_roof(h, 4.0, 6.0, -18.0, -10.0, 4.0, 0.25)
    h.col("link", (4.0, 0, -18.0), (6.0, 4.0, -10.0))
    sawtooth_hall(h, 6.0, 30.0, -34.0, -18.0, 6.5, 10.0, 2)
    for x in (12.0, 24.0):
        roller_door(h, x, -18.0, 3.4, 3.8, DOCK_Y)
        for s in (-1, 1):
            bollard(h, x + s * 2.2, -17.5, 1.1)
        bay_lines(h, x, -17.6, -6.0)
    roller_door(h, 7.6, -18.0, 2.2, 2.6, 0.0, raised=False)
    # side loading strip for the curtain truck: platform along the hall's east wall
    g.box_ab("concrete", (30.0, 0, -30.4), (32.1, DOCK_Y, -19.6))
    h.col("side_platform", (30.0, 0, -30.4), (32.1, DOCK_Y, -19.6))
    for z in (-23.0, -27.0):
        roller_door(h, 30.0, z, 3.0, 3.6, DOCK_Y, raised=False, ry=math.pi / 2)
    g.box_ab("paint_yellow", (32.0, DOCK_Y, -30.4), (32.12, DOCK_Y + 0.05, -19.6))
    g.box_ab("concrete", (30.0, 0, -31.0), (37.0, 0.35, -30.6))
    for x in (33.0, 35.6):
        bollard(h, x, -30.8)
    for k in range(4):
        g.box_ab("concrete", (30.0, 0, -19.6 + k * 0.3), (32.1, DOCK_Y - (k + 1) * 0.3, -19.3 + k * 0.3))
    fence_metal(h, (37.0, -0.6), (37.0, -34.8))
    fence_metal(h, (30.0, -34.8), (37.0, -34.8))
    fence_timber(h, (-5.0, -0.6), (-1.0, -0.6))
    fence_timber(h, (-5.0, -0.6), (-5.0, -34.8))
    for (x, z, r, s) in [(-4.2, -2.0, 0.7, 1), (-4.0, -9.0, 0.8, 2), (2.8, -1.4, 0.55, 3), (-2.0, -1.4, 0.5, 4), (-3.8, -15.0, 0.7, 5)]:
        bush(h, x, z, r, s)
    tree(h, -2.5, -20.0, 8.0, 1, conifer=True)
    tree(h, 1.0, -24.0, 7.0, 2)
    tree(h, -2.0, -30.0, 8.5, 3, conifer=True)
    rock(h, -3.8, -5.5, 0.5, 2)
    path_light(h, 1.0, -0.9)
    dock_marks(h, 3)


# ---------------------------------------------------------------------- level 4

def glulam_canopy(h, x0, x1, zf, zb, posts_x, z_post, y_front, y_back):
    g = h.g
    for x in posts_x:
        h.solid("timber", (x - 0.22, 0, z_post - 0.22), (x + 0.22, y_front - 0.35, z_post + 0.22), 0.05, "canopy_post")
        g.box_ab("concrete", (x - 0.35, 0, z_post - 0.35), (x + 0.35, 0.3, z_post + 0.35), 0.03)
        # Y-bracket at the top, spreading along the street (above truck height)
        for s in (-1, 1):
            g.beam("timber", (x, y_front - 1.9, z_post), (x + s * 1.6, y_front - 0.3, z_post), 0.24, 0.3)
        g.beam("timber", (x, y_front - 0.3, z_post), (x, y_back - 0.3, zb), 0.3, 0.4)        # rafter to the wall
    g.box_ab("timber", (x0, y_front - 0.55, z_post - 0.2), (x1, y_front - 0.1, z_post + 0.2))  # front beam
    pts = []
    for (x, z, y) in [(x0, zf, y_front), (x1, zf, y_front), (x0, zb, y_back), (x1, zb, y_back)]:
        pts += [(x, y - 0.1, z), (x, y + 0.12, z)]
    g.hull("roof_metal", pts)
    g.box_ab("timber", (x0 - 0.05, y_front - 0.15, zf - 0.05), (x1 + 0.05, y_front + 0.2, zf + 0.1))   # fascia
    for x in posts_x[:-1]:
        pass


def level4(h):
    g = h.g
    lv = LEVELS[4]
    frontage(h, lv["foot"][0], lv["foot"][2], lv["crossings"])
    path(h, -2.2)
    lawn(h, -6.0, -45.0, 5.5, 0.0)
    slab(h, "apron", 5.5, -44.8, 51.0, 0.0)
    # deep teal office volume with a ribbon window
    office_room(h)
    office_walls(h, -5.0, 5.0, -14.0, 4.6, "clad_teal", glass_front=True)
    flat_roof(h, -5.0, 5.0, -14.0, -3.0, 4.6, 0.3, "frame_teal")
    g.box_ab("trim_white", (-2.4, 3.05, -3.0), (2.4, 3.2, -1.4))          # entrance canopy
    g.box_ab("trim_dark", (-2.4, 3.0, -1.5), (2.4, 3.05, -1.4))
    sign_logo(h, -3.0, 3.75, -2.94, 1.3)
    g.box_ab("clad_teal", (5.0, 0, -22.0), (6.0, 4.0, -12.0))
    h.col("link", (5.0, 0, -22.0), (6.0, 4.0, -12.0))
    # wide silver shed, three doors under a laminated timber canopy
    gable_shed(h, 6.0, 44.0, -44.0, -22.0, 8.0, 9.8, "clad_silver", "roof_metal", "x", plinth=DOCK_Y)
    for x in (14.0, 24.0, 34.0):
        roller_door(h, x, -22.0, 3.4, 3.8, DOCK_Y)
        for s in (-1, 1):
            bollard(h, x + s * 2.2, -21.5, 1.1)
        bay_lines(h, x, -21.6, -6.0)
    glulam_canopy(h, 7.0, 41.0, -15.6, -22.0, [9.0, 19.0, 29.0, 39.0], -16.3, 6.8, 7.4)
    for x in (9.0, 19.0, 29.0, 39.0):
        g.box_ab("lamp", (x + 2.0, 6.15, -19.5), (x + 3.0, 6.2, -18.5))
    # van stop
    slab(h, "concrete", 46.6, -20.0, 49.4, -10.0, 0.07)
    pallets(h, 48.0, -20.6, 2, True)
    bollard(h, 46.8, -20.2)
    bollard(h, 49.2, -20.2)
    fence_metal(h, (51.0, -0.6), (51.0, -44.8))
    fence_metal(h, (44.0, -44.8), (51.0, -44.8))
    fence_timber(h, (-6.0, -0.6), (-1.0, -0.6))
    fence_timber(h, (-6.0, -0.6), (-6.0, -44.8))
    for (x, z, r, s) in [(-5.2, -2.2, 0.8, 1), (-4.8, -10.0, 0.8, 2), (3.8, -1.5, 0.6, 3), (-2.4, -1.5, 0.55, 4), (4.4, -16.0, 0.7, 5)]:
        bush(h, x, z, r, s)
    for (x, z, s, c) in [(-3.5, -20.0, 1, True), (1.0, -26.0, 2, False), (-3.0, -33.0, 3, True), (2.0, -40.0, 4, False)]:
        tree(h, x, z, 8.5, s, conifer=c)
    rock(h, -4.2, -6.0, 0.55, 3)
    rock(h, -3.4, -6.6, 0.35, 4)
    path_light(h, 1.0, -0.9)
    path_light(h, -1.0, -0.9)
    dock_marks(h, 4)


# ---------------------------------------------------------------------- level 5

def solar_canopy(h, x0, x1, zf, zb, posts_x, z_post, y_at):
    """Broad asymmetric canopy: glulam V-posts, timber beams, solar panels on top.
    y_at(x, z) gives the underside height."""
    g = h.g
    pts, top = [], []
    for x in (x0, x1):
        for z in (zf, zb):
            y = y_at(x, z)
            pts += [(x, y, z), (x, y + 0.25, z)]
            top += [(x + (0.15 if x == x0 else -0.15), y + 0.27, z + (-0.15 if z == zf else 0.15)),
                    (x + (0.15 if x == x0 else -0.15), y + 0.33, z + (-0.15 if z == zf else 0.15))]
    g.hull("trim_white", pts)
    g.hull("solar", top)
    for x in posts_x:
        yt = y_at(x, z_post)
        g.box_ab("concrete", (x - 0.45, 0, z_post - 0.45), (x + 0.45, 0.35, z_post + 0.45), 0.04)
        g.beam("timber", (x, 0.2, z_post), (x, yt - 2.6, z_post), 0.5, 0.5)
        h.cols.append(("canopy_post", (x, 2.0, z_post), (0.5, 4.0, 0.5), 0.0))
        for dz in (2.6, -3.4):
            zt = z_post + dz
            g.beam("timber", (x, yt - 2.7, z_post), (x, y_at(x, zt) - 0.05, zt), 0.42, 0.42)
        g.beam("timber", (x, y_at(x, zf) - 0.2, zf), (x, y_at(x, zb) - 0.2, zb), 0.32, 0.5)
    g.beam("timber", (x0, y_at(x0, zf) - 0.3, zf + 0.2), (x1, y_at(x1, zf) - 0.3, zf + 0.2), 0.3, 0.55)
    g.beam("timber", (x0, y_at(x0, z_post + 2.6) - 0.3, z_post + 2.6), (x1, y_at(x1, z_post + 2.6) - 0.3, z_post + 2.6), 0.3, 0.5)


def level5(h):
    g = h.g
    lv = LEVELS[5]
    frontage(h, lv["foot"][0], lv["foot"][2], lv["crossings"])
    path(h, -2.2, 2.0)
    lawn(h, -6.0, -61.0, 6.2, 0.0)
    slab(h, "apron", 6.2, -60.8, 52.0, 0.0)
    # glazed two-storey corner office, pale metal
    office_room(h)
    office_walls(h, -6.0, 6.0, -16.0, 7.4, "clad_pale", glass_front=True, glass_left=True)
    g.box_ab("clad_pale", (-6.05, 3.1, -16.0), (6.0, 4.0, -2.95))           # floor band
    ribbon(h, -5.8, 5.8, 4.1, 6.6, -3.0, 1.45, backing=[(-6.0, 6.0)])
    ribbon(h, -15.8, -3.2, 4.1, 6.6, 6.0, 1.45, ry=-math.pi / 2, backing=[(-16.0, -3.0)])
    flat_roof(h, -6.0, 6.0, -16.0, -3.0, 7.4, 0.4, "frame_teal")
    g.box_ab("trim_white", (-2.6, 3.25, -3.0), (2.6, 3.4, -1.1))            # entrance canopy
    sign_logo(h, 3.6, 7.05, -2.94, 2.0, back="frame_teal")
    for (a, b, k0) in [(-5.6, -1.2, 0), (1.2, 5.6, 3)]:
        g.box_ab("concrete", (a, 0, -2.7), (b, 0.5, -1.3))      # planters either side of the path
        for k in range(3):
            bush(h, a + 0.7 + k * 1.45, -2.0, 0.5, k + k0, "leaf_dark")
    g.box_ab("clad_pale", (6.0, 0, -36.0), (8.0, 6.0, -14.0))
    flat_roof(h, 6.0, 8.0, -36.0, -14.0, 6.0, 0.25)
    h.col("link", (6.0, 0, -36.0), (8.0, 6.0, -14.0))
    # two pale-metal wings
    for (x0, x1, ht) in [(8.0, 30.0, 11.0), (30.0, 52.0, 9.0)]:
        g.box_ab("plinth", (x0, 0, -60.0), (x1, DOCK_Y, -36.0))
        g.box_ab("clad_pale", (x0, DOCK_Y, -60.0), (x1, ht, -36.0))
        flat_roof(h, x0, x1, -60.0, -36.0, ht, 0.4)
        ribbon(h, x0 + 1.0, x1 - 1.0, ht - 2.6, ht - 1.4, -36.0, 2.0, backing=[(x0, x1)])
        h.col("wing", (x0, 0, -60.0), (x1, ht, -36.0))
    for x in (17.0, 26.0, 35.0, 44.0):
        roller_door(h, x, -36.0, 3.4, 3.8, DOCK_Y)
        for s in (-1, 1):
            bollard(h, x + s * 2.2, -35.5, 1.1)
        bay_lines(h, x, -35.6, -14.0)
    solar_canopy(h, 10.0, 52.5, -23.5, -36.0, [12.5, 21.5, 30.5, 39.5, 48.5], -26.5,
                 lambda x, z: 10.6 - (x - 10.0) * (3.6 / 44.0) + (z + 23.5) * 0.072)
    # van stop with a parcel kiosk
    slab(h, "concrete", 8.8, -20.3, 11.2, -12.0, 0.07)
    g.box_ab("clad_pale", (8.4, 0, -21.6), (11.6, 2.4, -20.3), 0.04)
    g.box_ab("frame_teal", (8.3, 2.4, -21.7), (11.7, 2.6, -20.1), 0.03)
    g.layer = "detail"
    for i in range(4):
        for j in range(3):
            g.box_ab("trim_dark", (8.6 + i * 0.75, 0.4 + j * 0.65, -20.32), (9.25 + i * 0.75, 0.95 + j * 0.65, -20.28))
    g.layer = "main"
    h.col("kiosk", (8.4, 0, -21.6), (11.6, 2.6, -20.3))
    # gate piers and fences
    pier(h, 49.4, -0.7)
    pier(h, 51.7, -0.7)
    fence_metal(h, (49.7, -0.7), (51.4, -0.7))
    fence_metal(h, (52.0, -1.0), (52.0, -60.8))
    fence_metal(h, (-6.0, -60.8), (52.0, -60.8))
    fence_metal(h, (-6.0, -0.7), (-6.0, -60.8))
    for (x, z, s, c) in [(-3.6, -20.0, 1, True), (1.5, -24.0, 2, False), (-3.0, -31.0, 3, True), (2.5, -38.0, 4, False),
                         (-2.5, -46.0, 5, True), (2.0, -53.0, 6, False)]:
        tree(h, x, z, 9.0, s, conifer=c)
    for (x, z, r, s) in [(-5.0, -8.0, 0.8, 1), (-4.8, -12.5, 0.7, 2), (5.0, -18.0, 0.6, 3)]:
        bush(h, x, z, r, s)
    rock(h, -4.8, -5.0, 0.6, 1)
    rock(h, -4.0, -5.6, 0.4, 2)
    for x in (-0.9, 0.9):
        path_light(h, x * 1.4, -0.9)
    dock_marks(h, 5)


BUILDERS = {1: level1, 2: level2, 3: level3, 4: level4, 5: level5}
