"""Shared building parts for the hubs: frontage, aprons, fences, doors, windows, sheds,
greenery and the manager's office (the only interior)."""
import math
from geo import Geo

KERB_Z = 2.2          # road edge (kerb face) in hub space; the hub origin is the back of the sidewalk
WALK_Y = 0.12         # sidewalk / path top
APRON_Y = 0.05        # yard surface top
FLOOR_Y = 0.15        # office floor top
ROOM = (-2.4, 2.4, -7.2, -3.2)   # office room inner x0, x1, z0 (back), z1 (front)
CEIL = 2.95
DOOR_W = 1.2
DOOR_H = 2.3


class Hub:
    """A hub level being built: render geometry, collision boxes and markers."""

    def __init__(self, name, uvs):
        self.g = Geo(name)
        self.g.uv_scale = uvs
        self.cols = []        # (name, centre, size, ry)
        self.marks = []       # (name, pos, ry)
        self.hulls = []       # (name, points): sloped collision such as the office ramp

    def col(self, name, a, b):
        c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
        s = (abs(b[0] - a[0]), abs(b[1] - a[1]), abs(b[2] - a[2]))
        self.cols.append((name, c, s, 0.0))

    def mark(self, name, pos, ry=0.0):
        self.marks.append((name, pos, ry))

    def solid(self, mat, a, b, bevel=0.0, col=None):
        self.g.box_ab(mat, a, b, bevel)
        if col:
            self.col(col, a, b)


# ---------------------------------------------------------------------- ground

def frontage(h, x0, x1, crossings):
    """Sidewalk along the hub's street front (z 0..KERB_Z) with dropped kerbs at the crossings."""
    g = h.g
    cuts = sorted(crossings)
    x = x0
    segs = []
    for a, b in cuts:
        if a > x:
            segs.append((x, a, False))
        segs.append((max(a, x0), min(b, x1), True))
        x = b
    if x < x1:
        segs.append((x, x1, False))
    for a, b, drop in segs:
        if b - a < 0.05:
            continue
        if drop:
            g.box_ab("concrete", (a, 0, 0), (b, 0.06, KERB_Z))
            g.box_ab("kerb", (a, 0, KERB_Z - 0.22), (b, 0.08, KERB_Z))
        else:
            g.box_ab("paving", (a, 0, 0), (b, WALK_Y, KERB_Z - 0.22))
            g.box_ab("kerb", (a, 0, KERB_Z - 0.22), (b, 0.16, KERB_Z), 0.03)
    # a strip of asphalt under the kerb line so the old country road edge is hidden
    g.box_ab("asphalt", (x0 - 1.0, 0.0, KERB_Z), (x1 + 1.0, 0.035, KERB_Z + 1.4))


def slab(h, mat, x0, z0, x1, z1, y=APRON_Y):
    h.g.box_ab(mat, (x0, 0, z0), (x1, y, z1))


def path(h, z_to, w=1.6):
    """Paved path from the sidewalk to the office door."""
    h.g.box_ab("paving", (-w / 2, 0, z_to), (w / 2, WALK_Y, 0))


def bay_lines(h, x, z0, z1, w=3.6):
    """Painted reversing guides for a dock."""
    g = h.g
    for s in (-1, 1):
        g.box_ab("paint_white", (x + s * w / 2 - 0.06, APRON_Y, z0), (x + s * w / 2 + 0.06, APRON_Y + 0.012, z1))
    g.box_ab("paint_yellow", (x - 0.06, APRON_Y, z0), (x + 0.06, APRON_Y + 0.012, z0 + 2.5))


def lawn(h, x0, z0, x1, z1):
    h.g.box_ab("lawn", (x0, 0, z0), (x1, 0.04, z1))


def bush(h, x, z, r=0.7, seed=0, mat="leaf"):
    g = h.g
    pts = []
    for i in range(9):
        a = i * 2.39996 + seed
        for y in (0.15, r * 0.9, r * 1.5):
            rr = r * (1.0 if y < r else 0.55) * (0.85 + 0.15 * math.sin(a * 3 + seed))
            pts.append((x + rr * math.cos(a), y, z + rr * math.sin(a)))
    g.hull(mat, pts)


def tree(h, x, z, ht=6.0, seed=0, conifer=False):
    g = h.g
    g.cyl("bark", (x, ht * 0.25, z), 0.16, ht * 0.5, "y", 7)
    if conifer:
        for k, (y0, r) in enumerate([(ht * 0.3, ht * 0.28), (ht * 0.52, ht * 0.22), (ht * 0.72, ht * 0.15)]):
            g.cyl("leaf_dark", (x, y0 + ht * 0.12, z), r, ht * 0.26, "y", 8, r2=0.05)
    else:
        pts = []
        R = ht * 0.3
        for i in range(14):
            a = i * 2.39996 + seed
            for yy in (-0.6, 0.0, 0.6):
                rr = R * math.sqrt(1 - yy * yy) * (0.85 + 0.2 * math.sin(a * 2.3 + seed))
                pts.append((x + rr * math.cos(a), ht * 0.62 + yy * R * 0.9, z + rr * math.sin(a)))
        g.hull("leaf", pts)


def rock(h, x, z, r=0.5, seed=0):
    pts = []
    for i in range(8):
        a = i * 0.785 + seed
        pts.append((x + r * math.cos(a), 0.0, z + r * 0.8 * math.sin(a)))
        pts.append((x + r * 0.6 * math.cos(a + 0.3), r * 0.7, z + r * 0.5 * math.sin(a + 0.3)))
    h.g.hull("stone", pts)


# ---------------------------------------------------------------------- fences, posts, lamps

def fence_timber(h, a, b, ht=1.1, col=True):
    """Split-rail timber fence from a to b on the ground (x, z)."""
    g = h.g
    L = math.dist(a, b)
    n = max(1, int(L / 2.4))
    for i in range(n + 1):
        t = i / n
        x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        g.box("timber_dark", (x, ht / 2, z), (0.14, ht, 0.14), 0.02)
    for y in (ht * 0.45, ht * 0.85):
        g.beam("timber", (a[0], y, a[1]), (b[0], y, b[1]), 0.08, 0.12)
    if col:
        h.cols.append(("fence", ((a[0] + b[0]) / 2, ht / 2, (a[1] + b[1]) / 2), (abs(b[0] - a[0]) + 0.15, ht, abs(b[1] - a[1]) + 0.15), 0.0))


def fence_metal(h, a, b, ht=1.6, col=True):
    g = h.g
    L = math.dist(a, b)
    n = max(1, int(L / 2.5))
    for i in range(n + 1):
        t = i / n
        x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        g.box("trim_dark", (x, ht / 2, z), (0.09, ht, 0.09))
    g.beam("trim_dark", (a[0], ht - 0.1, a[1]), (b[0], ht - 0.1, b[1]), 0.05)
    g.beam("trim_dark", (a[0], 0.15, a[1]), (b[0], 0.15, b[1]), 0.05)
    g.layer = "detail"
    m = max(2, int(L / 0.18))
    for i in range(m):
        t = (i + 0.5) / m
        x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        g.box("trim_dark", (x, ht / 2, z), (0.025, ht - 0.25, 0.025))
    g.layer = "main"
    if col:
        h.cols.append(("fence", ((a[0] + b[0]) / 2, ht / 2, (a[1] + b[1]) / 2), (abs(b[0] - a[0]) + 0.1, ht, abs(b[1] - a[1]) + 0.1), 0.0))


def pier(h, x, z, w=0.6, ht=1.9):
    h.solid("concrete", (x - w / 2, 0, z - w / 2), (x + w / 2, ht, z + w / 2), 0.04, "pier")
    h.g.box("trim_dark", (x, ht + 0.04, z), (w + 0.08, 0.08, w + 0.08), 0.02)


def bollard(h, x, z, ht=1.0):
    h.g.cyl("paint_yellow", (x, ht / 2, z), 0.11, ht, "y", 10)
    h.g.cyl("rubber", (x, ht + 0.02, z), 0.12, 0.05, "y", 10)
    h.cols.append(("bollard", (x, ht / 2, z), (0.24, ht, 0.24), 0.0))


def path_light(h, x, z):
    g = h.g
    g.cyl("trim_dark", (x, 0.45, z), 0.07, 0.9, "y", 8)
    g.box("lamp", (x, 0.84, z), (0.12, 0.1, 0.12))


def wall_lamp(h, x, y, z, ry=0.0):
    g = h.g
    g.xf.push((x, y, z), ry)
    g.box("trim_dark", (0, 0, 0.12), (0.12, 0.12, 0.24))
    g.box("trim_dark", (0, -0.05, 0.3), (0.34, 0.08, 0.3), 0.02)
    g.box("lamp", (0, -0.1, 0.3), (0.26, 0.02, 0.22))
    g.xf.pop()


def sign_logo(h, x, y, z, w=1.6, ry=0.0, back="trim_dark"):
    """Company sign: the twin stripe on a panel (no text)."""
    g = h.g
    g.xf.push((x, y, z), ry)
    g.box(back, (0, 0, 0), (w, w * 0.42, 0.08), 0.02)
    for k in range(2):
        y0 = -w * 0.12 + k * w * 0.13
        g.poly("stripe_cream" if back != "trim_white" else "stripe_green",
               [(-w * 0.38 + k * 0.05, y0, 0.045), (w * 0.3 + k * 0.05, y0 + w * 0.06, 0.045),
                (w * 0.3 + k * 0.05, y0 + w * 0.1, 0.045), (-w * 0.38 + k * 0.05, y0 + w * 0.04, 0.045)])
    g.xf.pop()


# ---------------------------------------------------------------------- doors, windows

def roller_door(h, x, z, w=3.6, ht=4.0, y0=0.0, raised=True, bumpers=True, ry=0.0):
    """A sealed dock shutter on a wall facing +Z at z (or rotated by ry about (x, z))."""
    g = h.g
    g.xf.push((x, 0, z), ry)
    g.box_ab("shutter", (-w / 2, y0, -0.05), (w / 2, y0 + ht, 0.04))
    g.box_ab("dock_seal", (-w / 2 - 0.3, y0 - 0.05, 0.0), (-w / 2, y0 + ht + 0.3, 0.35))
    g.box_ab("dock_seal", (w / 2, y0 - 0.05, 0.0), (w / 2 + 0.3, y0 + ht + 0.3, 0.35))
    g.box_ab("dock_seal", (-w / 2 - 0.3, y0 + ht, 0.0), (w / 2 + 0.3, y0 + ht + 0.35, 0.4))
    g.box_ab("trim_dark", (-w / 2, y0 + ht - 0.35, 0.04), (w / 2, y0 + ht, 0.18))    # shutter box
    if raised:
        # dock leveller lip and rubber bumpers at sill height
        g.box_ab("steel", (-w / 2 + 0.2, y0 - 0.06, 0.0), (w / 2 - 0.2, y0, 0.32))
        if bumpers:
            for s in (-1, 1):
                g.box_ab("rubber", (s * (w / 2 - 0.15) - 0.15, y0 - 0.5, 0.0), (s * (w / 2 - 0.15) + 0.15, y0 - 0.05, 0.4), 0.03)
    g.layer = "detail"
    g.box_ab("trim_dark", (-0.25, y0 + 0.35, 0.04), (0.25, y0 + 0.45, 0.09))    # handle
    g.layer = "main"
    g.xf.pop()
    wall_lamp(h, x, y0 + ht + 0.9, z + 0.0, ry)


def window(h, x0, x1, y0, y1, z, frame="trim_white", glass="glass", mull=1, ry=0.0, cx=0.0, cz=0.0, sill=True, depth=0.08):
    """Glazing set in a wall facing +Z at z (in the frame rotated by ry around (cx, cz))."""
    g = h.g
    g.xf.push((cx, 0, cz), ry)
    t = 0.07
    g.box_ab(glass, (x0, y0, z - 0.02), (x1, y1, z + 0.01))
    g.box_ab(frame, (x0 - t, y0 - t, z), (x1 + t, y0, z + depth))
    g.box_ab(frame, (x0 - t, y1, z), (x1 + t, y1 + t, z + depth))
    g.box_ab(frame, (x0 - t, y0, z), (x0, y1, z + depth))
    g.box_ab(frame, (x1, y0, z), (x1 + t, y1, z + depth))
    if sill:
        g.box_ab(frame, (x0 - t - 0.05, y0 - t - 0.04, z), (x1 + t + 0.05, y0 - t, z + 0.16))
    g.layer = "detail"
    for i in range(1, mull + 1):
        xm = x0 + (x1 - x0) * i / (mull + 1)
        g.box_ab(frame, (xm - 0.03, y0, z), (xm + 0.03, y1, z + depth * 0.7))
    g.layer = "main"
    g.xf.pop()


def ribbon(h, x0, x1, y0, y1, z, step=1.5, frame="frame_teal", ry=0.0, cx=0.0, cz=0.0, backing=None):
    """Curtain-wall glazing with mullions every step metres. backing: list of (xa, xb) spans
    that get a dark panel just behind the glass (offices beyond the walkable room)."""
    g = h.g
    g.xf.push((cx, 0, cz), ry)
    g.box_ab("glass", (x0, y0, z - 0.03), (x1, y1, z))
    for xa, xb in (backing or []):
        g.box_ab("backing", (max(x0, xa), y0, z - 0.35), (min(x1, xb), y1, z - 0.3))
    n = max(1, int(round((x1 - x0) / step)))
    for i in range(n + 1):
        xm = x0 + (x1 - x0) * i / n
        g.box_ab(frame, (xm - 0.05, y0 - 0.02, z - 0.02), (xm + 0.05, y1 + 0.02, z + 0.1))
    g.box_ab(frame, (x0 - 0.05, y0 - 0.1, z - 0.02), (x1 + 0.05, y0 + 0.02, z + 0.12))
    g.box_ab(frame, (x0 - 0.05, y1 - 0.02, z - 0.02), (x1 + 0.05, y1 + 0.1, z + 0.12))
    g.xf.pop()


# ---------------------------------------------------------------------- sheds

def gable_shed(h, x0, x1, z0, z1, eave, ridge, wall, roof, ridge_along="z", plinth=0.0, overhang=0.35, colname="shed"):
    """A shed with a gable roof. ridge_along z: gables face the street (+Z) and the back."""
    g = h.g
    if plinth > 0:
        g.box_ab("plinth", (x0, 0, z0), (x1, plinth, z1))
    g.box_ab(wall, (x0, plinth, z0), (x1, eave, z1))
    if ridge_along == "z":
        xm = (x0 + x1) / 2
        g.prism(wall, [(x0, eave), (x1, eave), (xm, ridge)], z0, z1, "z")
        half = (x1 - x0) / 2 + overhang
        L = math.hypot(half, ridge - eave + overhang * (ridge - eave) / ((x1 - x0) / 2))
        ang = math.atan2(ridge - eave, (x1 - x0) / 2)
        for s in (-1, 1):
            g.xf.push((xm + s * half / 2 - s * 0.0, (eave + ridge) / 2 + 0.12, (z0 + z1) / 2), 0.0, 0.0, -s * ang)
            g.box(roof, (0, 0, 0), (half / math.cos(ang) * 1.0 + 0.05, 0.16, (z1 - z0) + overhang * 2), 0.04)
            g.xf.pop()
    else:
        zm = (z0 + z1) / 2
        g.prism(wall, [(z0, eave), (z1, eave), (zm, ridge)], x0, x1, "x")
        half = (z1 - z0) / 2 + overhang
        ang = math.atan2(ridge - eave, (z1 - z0) / 2)
        for s in (-1, 1):
            g.xf.push(((x0 + x1) / 2, (eave + ridge) / 2 + 0.12, zm + s * half / 2), 0.0, s * ang, 0.0)
            g.box(roof, (0, 0, 0), ((x1 - x0) + overhang * 2, 0.16, half / math.cos(ang) + 0.05), 0.04)
            g.xf.pop()
    h.col(colname, (x0, 0, z0), (x1, eave, z1))


def flat_roof(h, x0, x1, z0, z1, y, parapet=0.4, mat="trim_dark"):
    g = h.g
    g.box_ab("roof_metal", (x0 + 0.1, y - 0.05, z0 + 0.1), (x1 - 0.1, y + 0.05, z1 - 0.1))
    for a, b in [((x0, y, z1 - 0.2), (x1, y + parapet, z1)), ((x0, y, z0), (x1, y + parapet, z0 + 0.2)),
                 ((x0, y, z0), (x0 + 0.2, y + parapet, z1)), ((x1 - 0.2, y, z0), (x1, y + parapet, z1))]:
        g.box_ab(mat, a, b, 0.03)


# ---------------------------------------------------------------------- manager's office

def office_room(h, wall_mat="office_wall"):
    """Floor, ceiling, furniture, dispatch map and the interaction marker. The room is the
    same at every level; each level wraps its own shell around it (see office_shell)."""
    g = h.g
    rx0, rx1, rz0, rz1 = ROOM
    # floor slab (walkable) with a low threshold at the door
    g.box_ab("office_floor", (rx0 - 0.2, APRON_Y, rz0 - 0.2), (rx1 + 0.2, FLOOR_Y, rz1 + 0.2))
    h.col("office_floor", (rx0 - 0.2, 0.0, rz0 - 0.2), (rx1 + 0.2, FLOOR_Y, rz1 + 0.2))
    g.box_ab("concrete", (-0.9, 0, rz1 + 0.2), (0.9, FLOOR_Y - 0.01, rz1 + 1.0))       # door landing
    h.col("landing", (-0.9, 0.0, rz1 + 0.2), (0.9, FLOOR_Y - 0.01, rz1 + 1.0))
    # the town ground collision is flat: a gentle ramp under the path lifts walkers onto the landing
    ly = FLOOR_Y - 0.01
    h.hulls.append(("ramp", [(sx * 0.9, y, z) for sx in (-1, 1) for (y, z) in ((0.0, 0.4), (0.0, rz1 + 1.0), (ly, rz1 + 1.0))]))
    # ceiling and light panel
    g.box_ab("office_wall", (rx0, CEIL, rz0), (rx1, CEIL + 0.1, rz1))
    g.box_ab("lamp", (-0.8, CEIL - 0.03, -5.6), (0.8, CEIL, -4.8))
    # dispatch desk: visitor side faces the door (+Z), staff side behind
    dz = -5.45
    g.box_ab("desk_top", (-1.25, 0.74, dz - 0.4), (1.25, 0.79, dz + 0.4), 0.015)
    g.box_ab("desk", (-1.2, FLOOR_Y, dz + 0.3), (1.2, 0.74, dz + 0.36))                 # modesty panel
    g.box_ab("desk", (-1.2, FLOOR_Y, dz - 0.38), (-1.12, 0.74, dz + 0.36))
    g.box_ab("desk", (1.12, FLOOR_Y, dz - 0.38), (1.2, 0.74, dz + 0.36))
    h.col("desk", (-1.25, 0.0, dz - 0.4), (1.25, 0.79, dz + 0.4))
    # monitor, keyboard, phone, papers
    g.box_ab("trim_dark", (-0.35, 0.79, dz - 0.2), (0.35, 1.22, dz - 0.16))
    g.box_ab("screen", (-0.32, 0.82, dz - 0.161), (0.32, 1.19, dz - 0.155))
    g.box_ab("trim_dark", (-0.05, 0.79, dz - 0.22), (0.05, 0.95, dz - 0.18))
    g.layer = "detail"
    g.box_ab("trim_dark", (-0.25, 0.79, dz + 0.02), (0.25, 0.81, dz + 0.16))
    g.box_ab("trim_dark", (0.65, 0.79, dz - 0.05), (0.85, 0.85, dz + 0.12))
    g.box_ab("paint_white", (-0.95, 0.79, dz - 0.1), (-0.6, 0.8, dz + 0.15))
    g.layer = "main"
    # office chair (staff side)
    cz = dz - 0.85
    g.cyl("trim_dark", (0, 0.3, cz), 0.04, 0.3, "y", 6)
    g.box_ab("fabric", (-0.27, 0.45, cz - 0.25), (0.27, 0.55, cz + 0.25), 0.04)
    g.box_ab("fabric", (-0.25, 0.55, cz - 0.3), (0.25, 1.1, cz - 0.22), 0.04)
    g.box_ab("trim_dark", (-0.3, FLOOR_Y, cz - 0.03), (0.3, FLOOR_Y + 0.05, cz + 0.03))
    g.box_ab("trim_dark", (-0.03, FLOOR_Y, cz - 0.3), (0.03, FLOOR_Y + 0.05, cz + 0.3))
    # dispatch map on the back wall
    g.box_ab("trim_dark", (-1.45, 1.15, rz0 + 0.0), (1.45, 2.3, rz0 + 0.05))
    g.box_ab("map_board", (-1.38, 1.22, rz0 + 0.05), (1.38, 2.23, rz0 + 0.07))
    # filing cabinet, shelf with binders, plant, visitor chair
    g.box_ab("steel", (1.6, FLOOR_Y, rz0 + 0.05), (2.35, 1.3, rz0 + 0.65), 0.02)
    h.col("cabinet", (1.6, 0.0, rz0 + 0.05), (2.35, 1.3, rz0 + 0.65))
    g.layer = "detail"
    for i in range(3):
        g.box_ab("trim_dark", (1.7, 0.4 + i * 0.36, rz0 + 0.64), (2.25, 0.43 + i * 0.36, rz0 + 0.67))
    g.layer = "main"
    g.box_ab("desk", (-2.35, 1.5, rz0 + 0.05), (-1.6, 1.54, rz0 + 0.35))
    for i, c in enumerate(["stripe_green", "paint_yellow", "fabric", "paint_white"]):
        g.box_ab(c, (-2.3 + i * 0.12, 1.54, rz0 + 0.08), (-2.2 + i * 0.12, 1.84, rz0 + 0.32))
    g.cyl("plant_pot", (-2.0, FLOOR_Y + 0.25, rz1 - 0.45), 0.22, 0.5, "y", 10, r2=0.26)
    bush(h, -2.0, rz1 - 0.45, 0.33, 2)
    g.box_ab("fabric", (1.65, 0.45, rz1 - 1.0), (2.2, 0.52, rz1 - 0.45), 0.03)          # visitor chair
    g.box_ab("fabric", (2.12, 0.52, rz1 - 1.0), (2.2, 0.95, rz1 - 0.45), 0.03)
    g.box_ab("trim_dark", (1.7, FLOOR_Y, rz1 - 0.95), (2.15, 0.45, rz1 - 0.5))
    # wall clock (detail)
    g.layer = "detail"
    g.cyl("paint_white", (1.0, 2.45, rz0 + 0.04), 0.16, 0.04, "z", 14)
    g.layer = "main"
    # markers
    h.mark("M_path_start", (0, WALK_Y, 0.0), math.pi)
    h.mark("M_ped_entrance", (0, FLOOR_Y, rz1 + 0.2), math.pi)
    h.mark("M_office_interact", (0, FLOOR_Y, -4.55), math.pi)
    h.mark("M_desk", (0, 0.8, dz), 0.0)


def office_walls(h, x0, x1, z0, ht, wall, glass_front=False, glass_left=False, upper=None, inner="office_wall"):
    """Outer shell around the room. x0/x1/z0: outer extent (front is always at z=-3).
    Walls beyond the room are closed; glazed sides show the room, with dark backing elsewhere."""
    g = h.g
    rx0, rx1, rz0, rz1 = ROOM
    zf = rz1 + 0.2          # -3.0 outer front face
    t = 0.2
    # --- front wall with the door opening
    if glass_front:
        ribbon(h, x0 + 0.1, -DOOR_W / 2 - 0.15, 0.4, min(ht, 3.1) - 0.15, zf, 1.2, backing=[(x0, rx0 - 0.2)])
        ribbon(h, DOOR_W / 2 + 0.15, x1 - 0.1, 0.4, min(ht, 3.1) - 0.15, zf, 1.2, backing=[(rx1 + 0.2, x1)])
        g.box_ab(wall, (x0, 0, zf - t), (x1, 0.4, zf))
        g.box_ab(wall, (x0, min(ht, 3.1) - 0.15, zf - t), (x1, min(ht, 3.1) + 0.25, zf))
        h.col("office_front", (x0, 0, zf - t), (-DOOR_W / 2, ht, zf))
        h.col("office_front", (DOOR_W / 2, 0, zf - t), (x1, ht, zf))
    else:
        g.box_ab(wall, (x0, 0, zf - t), (-DOOR_W / 2, ht, zf))
        g.box_ab(wall, (DOOR_W / 2, 0, zf - t), (x1, ht, zf))
        h.col("office_front", (x0, 0, zf - t), (-DOOR_W / 2, ht, zf))
        h.col("office_front", (DOOR_W / 2, 0, zf - t), (x1, ht, zf))
    g.box_ab(wall, (-DOOR_W / 2, DOOR_H + FLOOR_Y, zf - t), (DOOR_W / 2, ht, zf))
    # door frame and the door leaf, open flat against the inside of the front wall
    for s in (-1, 1):
        g.box_ab("trim_dark", (s * DOOR_W / 2 - 0.06, FLOOR_Y, zf - t - 0.02), (s * DOOR_W / 2 + 0.06, DOOR_H + FLOOR_Y + 0.06, zf + 0.04))
    g.box_ab("trim_dark", (-DOOR_W / 2, DOOR_H + FLOOR_Y, zf - t - 0.02), (DOOR_W / 2, DOOR_H + FLOOR_Y + 0.08, zf + 0.04))
    g.box_ab("glass", (DOOR_W / 2 + 0.02, FLOOR_Y, zf - t - 0.06), (DOOR_W / 2 + DOOR_W - 0.05, DOOR_H + FLOOR_Y - 0.05, zf - t - 0.02))
    g.box_ab("trim_dark", (DOOR_W / 2 + 0.02, FLOOR_Y, zf - t - 0.09), (DOOR_W / 2 + DOOR_W - 0.05, FLOOR_Y + 0.12, zf - t - 0.02))
    # --- room's own inner walls where the shell is bigger than the room
    if x0 < rx0 - 0.25:
        g.box_ab(inner, (rx0 - t, FLOOR_Y, rz0 - t), (rx0, CEIL, rz1))
        h.col("office_wall", (rx0 - t, 0, rz0 - t), (rx0, CEIL, rz1))
    if x1 > rx1 + 0.25:
        g.box_ab(inner, (rx1, FLOOR_Y, rz0 - t), (rx1 + t, CEIL, rz1))
        h.col("office_wall", (rx1, 0, rz0 - t), (rx1 + t, CEIL, rz1))
    if z0 < rz0 - 0.25:
        g.box_ab(inner, (rx0 - t, FLOOR_Y, rz0 - t), (rx1 + t, CEIL, rz0))
        h.col("office_wall", (rx0 - t, 0, rz0 - t), (rx1 + t, CEIL, rz0))
    # --- outer side and back walls
    if glass_left:
        g.box_ab(wall, (x0, 0, z0), (x0 + t, 0.4, zf))
        ribbon(h, rz0 - 0.3, zf - 0.1, 0.4, min(ht, 3.1) - 0.15, -x0, 1.2, ry=-math.pi / 2)
        g.box_ab(wall, (x0, min(ht, 3.1) - 0.15, z0), (x0 + t, ht, zf))
        g.box_ab(wall, (x0, 0, z0), (x0 + t, ht, rz0 - 0.4))
    else:
        g.box_ab(wall, (x0, 0, z0), (x0 + t, ht, zf))
    h.col("office_side", (x0, 0, z0), (x0 + t, ht, zf))
    g.box_ab(wall, (x1 - t, 0, z0), (x1, ht, zf))
    h.col("office_side", (x1 - t, 0, z0), (x1, ht, zf))
    g.box_ab(wall, (x0, 0, z0), (x1, ht, z0 + t))
    h.col("office_back", (x0, 0, z0), (x1, ht, z0 + t))
    # inner face of the room walls (light plaster) so the interior reads as an office
    if not glass_front:
        g.box_ab(inner, (rx0, FLOOR_Y, rz1 - 0.01), (-DOOR_W / 2, CEIL, rz1))
        g.box_ab(inner, (DOOR_W / 2, FLOOR_Y, rz1 - 0.01), (rx1, CEIL, rz1))
    if x0 >= rx0 - 0.25 and not glass_left:
        g.box_ab(inner, (rx0, FLOOR_Y, rz0), (rx0 + 0.01, CEIL, rz1))
    if x1 <= rx1 + 0.25:
        g.box_ab(inner, (rx1 - 0.01, FLOOR_Y, rz0), (rx1, CEIL, rz1))
    if z0 >= rz0 - 0.25:
        g.box_ab(inner, (rx0, FLOOR_Y, rz0), (rx1, CEIL, rz0 + 0.01))
    # step at the door
    wall_lamp(h, 0, DOOR_H + 0.55, zf, 0.0)
