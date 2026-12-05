"""Village Mayors - City Hall, modelled from script (Blender, headless), in the rounded cartoon style.

Cartoon restyle: every edge carries a soft round bevel (lib.BEVEL_SCALE lifts the old hairline ones), walls
are single slabs with holes so only real edges round over, openings get fat cream surrounds with keystones,
corners get quoins, parapets get chunky cornices, and textures are big pillowed blocks (make_toon_textures.py,
run after make_textures.py). Across the road stand three houses in the same language (see "neighbours").

    python3 build_city_hall.py -- <out.glb> <texture_dir>
    (or: blender -b -P build_city_hall.py -- <out.glb> <texture_dir>)

Follows the City Hall design library (Village Mayors Design Library / City Hall): warm limestone,
pale oak soffits and joinery, bronze frames, sage stone and fabric, cream floors. Five growth tiers
share one anchor, the south entrance threshold at x = 0, z = 0:

    1 Village Office   one civic room, oak door between two tall windows, one sage banner
    2 Town Office      a bay more each side, deep canopy, counter between mayor and commissioner
    3 Civic Loggia     two-storey limestone loggia, engraved portal, lobby with twin stairs,
                       six-office commissioner corridor, mayor's north-east corner suite upstairs
    4 Council Hall     + lower west wing with the council chamber and an evening door
    5 Regional Hall    + east wing for departmental teams, rear gallery, planted garden court

Coordinates are Godot's (x east, y up, +z south / toward the square). Every object hangs under a
group node named T + the tiers it belongs to (T345 = tiers 3, 4 and 5). Object names carry the
collision class: __col__ (trimesh), __nc__ (none), __colonly__ (invisible, e.g. stair ramps).
door__<id>__<L|R> leaves slide; door__<id>__<L|R>__sw<N|S|E|W> leaves swing open toward that side.
light__... empties are lamps, marker__... empties are spawn points.
"""
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402
from lib import (box, bx, cyl, rod, blob, sector, prism, loft, text_geo, group, acc, marker)  # noqa: E402

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
OUT = os.path.abspath(args[0])
TEX = os.path.abspath(args[1])

bpy.ops.wm.read_factory_settings(use_empty=True)

lib.define_materials({
    'limestone': dict(tex='limestone.png', tile=2.4, rough=0.7),
    'limestone_plain': dict(col='#f4e3c6', rough=0.7),
    'trim': dict(col='#fcf3e3', rough=0.55),
    'oak': dict(tex='oak.png', tile=1.0, rough=0.55),
    'oak_dark': dict(col='#80583a', rough=0.65),
    'plaster': dict(tex='plaster.png', tile=2.5, rough=0.92),
    'ivory': dict(col='#f2e9da', rough=0.45),
    'cream_floor': dict(tex='stone_floor.png', tile=1.6, rough=0.55),
    'terrazzo': dict(tex='terrazzo.png', tile=2.0, rough=0.5),
    'sage_marble': dict(tex='sage_marble.png', tile=3.0, rough=0.3),
    'sage': dict(col='#8fb08a', rough=0.6),
    'marble': dict(tex='marble.png', tile=3.2, rough=0.22),
    'paving': dict(tex='paving.png', tile=3.2, rough=0.85),
    'gravel': dict(tex='gravel.png', tile=1.5, rough=1.0),
    'grass': dict(tex='grass.png', tile=9.0, rough=1.0),
    'sidewalk': dict(tex='sidewalk.png', tile=2.0, rough=0.85),
    'brick': dict(tex='brick.png', tile=1.2, rough=0.85),
    'hedge': dict(col='#6e9e45', rough=0.95),
    'fabric_sage': dict(tex='fabric.png', tile=0.6, rough=0.95),
    'fabric_cream': dict(col='#efe5d3', rough=0.95),
    'fabric_beige': dict(col='#d9c7ae', rough=0.9),
    'metal_dark': dict(col='#3a3631', rough=0.45, metal=0.4),
    'bronze': dict(col='#7d5537', rough=0.42, metal=0.45),
    'bronze_light': dict(col='#c08a54', rough=0.35, metal=0.6),
    'steel': dict(col='#bdb8b0', rough=0.3, metal=1.0),
    'glass': dict(col='#bfe3ee', alpha=0.2, rough=0.04),
    'glass_frosted': dict(col='#f3efe6', alpha=0.78, rough=0.35),
    'light_warm': dict(col='#fff3dc', emit='#ffd9a6', strength=4.0),
    'screen': dict(col='#20262b', emit='#cfe2e6', strength=0.9),
    'displays': dict(tex='displays.png', tile=1.0, rough=0.8),
    'asphalt': dict(col='#5a5f6e', rough=0.85),
    'road_line': dict(col='#f6f2e6', rough=0.7),
    'kerb': dict(col='#dedbe0', rough=0.7),
    'bark': dict(col='#7d5a40', rough=0.9),
    'leaf_a': dict(col='#8cbd4c', rough=0.9),
    'leaf_b': dict(col='#a9cc58', rough=0.9),
    'leaf_c': dict(col='#6aa040', rough=0.9),
    'leaf_olive': dict(col='#8db766', rough=0.85),
    'leaf_plant': dict(col='#5f8a50', rough=0.8),
    'lavender': dict(col='#a78fe0', rough=0.9),
    'flower_white': dict(col='#f4f1e6', rough=0.9),
    'flower_cream': dict(col='#efe0b0', rough=0.9),
    'soil': dict(col='#5b4636', rough=1.0),
    'drystone': dict(col='#d2c2a6', rough=0.9),
    'hill': dict(col='#7fae55', rough=1.0),
    'paper': dict(col='#f7f3ea', rough=0.9),
    'binder': dict(col='#efe8da', rough=0.7),
    'f_sage': dict(col='#8aa385', rough=0.6),
    'f_oak': dict(col='#c9a473', rough=0.6),
    'f_grey': dict(col='#8f8b85', rough=0.6),
    'skin_a': dict(col='#f0c8a8', rough=0.7),
    'skin_b': dict(col='#c79a74', rough=0.7),
    'skin_c': dict(col='#8d6448', rough=0.7),
    'hair_a': dict(col='#a0522d', rough=0.8),
    'hair_b': dict(col='#3b2f2a', rough=0.8),
    'hair_c': dict(col='#d8c3a0', rough=0.8),
    'hair_d': dict(col='#8e8a86', rough=0.8),
    'cloth_sage': dict(col='#7f9a78', rough=0.85),
    'cloth_navy': dict(col='#3f4f63', rough=0.85),
    'cloth_cream': dict(col='#eadfcd', rough=0.85),
    'cloth_rust': dict(col='#b07050', rough=0.85),
    'cloth_ochre': dict(col='#c8a050', rough=0.85),
    # neighbouring houses (cartoon palette that sits next to the limestone)
    'plaster_cream': dict(col='#f7e6c4', rough=0.8),
    'plaster_ochre': dict(col='#f2c66e', rough=0.8),
    'plaster_rose': dict(col='#efb39b', rough=0.8),
    'plaster_blue': dict(col='#bcd3e0', rough=0.8),
    'roof_terra': dict(col='#cf6a42', rough=0.65),
    'roof_terra_dark': dict(col='#b3573a', rough=0.65),
    'roof_slate': dict(col='#5f6f8a', rough=0.55),
    'roof_slate_dark': dict(col='#52607a', rough=0.55),
    'shutter_sage': dict(col='#79a378', rough=0.6),
    'shutter_blue': dict(col='#5b88b0', rough=0.6),
    'shutter_red': dict(col='#b9564a', rough=0.6),
    'door_red': dict(col='#bd4a3c', rough=0.55),
    'door_teal': dict(col='#3e8580', rough=0.55),
    'door_navy': dict(col='#3f5578', rough=0.55),
    'win_house': dict(col='#4f6f86', rough=0.15),
    'curtain': dict(col='#f6e7c6', rough=0.9),
    'flower_red': dict(col='#e9564b', rough=0.85),
    'flower_pink': dict(col='#f39ac0', rough=0.85),
    'flower_yellow': dict(col='#f7d24c', rough=0.85),
    'fence_white': dict(col='#fbf6ee', rough=0.6),
    'awning_a': dict(col='#4f8d66', rough=0.85),
    'mailbox': dict(col='#d9a640', rough=0.5),
}, TEX)

FL = 0.6        # ground floor level
UL = 5.2        # upper floor level
SLB = 4.85      # underside of the upper slab
RB = 9.6        # underside of the roof
RT = 10.0
PAR = 10.9      # top of parapet / loggia beam
CX = 15.0       # core half width
ZN = -24.4      # core north face
W = 0.4         # wall thickness
LIGHTS = []


# ================================================================== helpers

def B3(axis, ua, ub, ya, yb, ta, tb, m, cls='col', s=0.0, grp=None, a=None):
    """Box along a wall: axis 'x' means the wall runs along x (u = x, t = z)."""
    if axis == 'x':
        bx(ua, ub, ya, yb, ta, tb, m, cls, s, grp, a)
    else:
        bx(ta, tb, ya, yb, ua, ub, m, cls, s, grp, a)


def window(axis, ua, ub, ya, yb, t0, t1, frame='bronze', panes=2, grp=None, sill=True, transom=None):
    """Glazed opening filler, cartoon proportions: fat rounded bronze frame and mullions, glass in the middle."""
    if yb - ya < 0.05:
        return
    tm = (t0 + t1) / 2
    f = 0.1
    fr = acc('nc', 0.03, grp)
    B3(axis, ua, ub, yb - f, yb, tm - 0.08, tm + 0.08, frame, a=fr)
    B3(axis, ua, ub, ya, ya + f, tm - 0.08, tm + 0.08, frame, a=fr)
    B3(axis, ua, ua + f, ya, yb, tm - 0.08, tm + 0.08, frame, a=fr)
    B3(axis, ub - f, ub, ya, yb, tm - 0.08, tm + 0.08, frame, a=fr)
    for i in range(1, panes):
        u = ua + (ub - ua) * i / panes
        B3(axis, u - 0.04, u + 0.04, ya, yb, tm - 0.065, tm + 0.065, frame, a=fr)
    if transom:
        B3(axis, ua, ub, transom - 0.04, transom + 0.04, tm - 0.065, tm + 0.065, frame, a=fr)
    B3(axis, ua + f, ub - f, ya + f, yb - f, tm - 0.012, tm + 0.012, 'glass', 'col', 0, grp)
    if sill:
        B3(axis, ua - 0.12, ub + 0.12, ya - 0.16, ya, min(t0, t1) - 0.16, max(t0, t1) + 0.16, 'trim', 'nc', 0.05, grp)


def surround(axis, ua, ub, ya, yb, tf, out, grp=None, sill=True, key=True, bw=0.2, pr=0.09):
    """Chunky cartoon trim around an opening on the wall face at t = tf whose outside is +out:
    jambs, a fat head with a keystone, and a deep rounded sill."""
    tA, tB = sorted((tf - out * 0.03, tf + out * pr))
    a = acc('nc', 0.045, grp)
    B3(axis, ua - bw, ua, ya, yb, tA, tB, 'trim', a=a)
    B3(axis, ub, ub + bw, ya, yb, tA, tB, 'trim', a=a)
    hA, hB = sorted((tf - out * 0.03, tf + out * (pr + 0.05)))
    B3(axis, ua - bw - 0.08, ub + bw + 0.08, yb, yb + 0.28, hA, hB, 'trim', a=acc('nc', 0.06, grp))
    if key:
        um = (ua + ub) / 2
        kw0, kw1 = 0.15, 0.21
        kA, kB = sorted((tf - out * 0.03, tf + out * (pr + 0.12)))
        lib.extrude([(um - kw0, yb - 0.08), (um + kw0, yb - 0.08), (um + kw1, yb + 0.38), (um - kw1, yb + 0.38)],
                    axis, kA, kB, 'trim', 'nc', 0.045, grp)
    if sill:
        sA, sB = sorted((tf - out * 0.03, tf + out * 0.24))
        B3(axis, ua - bw - 0.06, ub + bw + 0.06, ya - 0.22, ya, sA, sB, 'trim', a=acc('nc', 0.06, grp))


def wall(axis, t0, t1, u0, u1, y0, y1, openings=(), mat='limestone', grp=None, sh=0.05, inner=None, inner_side=None, trim=True):
    """One rounded wall slab with rectangular openings (ua, ub, ya, yb, kind[, panes]). kind: win | open.
    inner: interior finish on the inner_side (+1 = the t1 face, -1 = the t0 face). Exterior walls (those with
    an inner side) get chunky trim around every opening."""
    ops = sorted(openings)
    lib.slab_wall(axis, t0, t1, u0, u1, y0, y1, ops, mat, inner, inner_side, 'col', sh, grp)
    for o in ops:
        if o[4] == 'win':
            window(axis, o[0], o[1], o[2], o[3], t0, t1, grp=grp, panes=o[5] if len(o) > 5 else 2, sill=False)
        if inner_side is not None and trim:
            out = -inner_side
            tf = t1 if out > 0 else t0
            door = o[2] <= y0 + 0.05
            surround(axis, o[0], o[1], o[2], o[3], tf, out, grp, sill=not door, key=(o[1] - o[0]) < 4.5)


def quoins(cx, cz, sx, sz, y0, y1, grp=None, la=0.95, lb=0.55, h=0.5, gap=0.07, pr=0.08, depth=0.4, mat='trim'):
    """Alternating corner stones on the building corner (cx, cz) whose two faces look toward +sx (x) and +sz (z)."""
    a = acc('nc', 0.05, grp)
    k = 0
    y = y0
    while y + h * 0.6 < y1:
        yt = min(y1, y + h - gap)
        lx, lz = (la, lb) if k % 2 == 0 else (lb, la)
        bx(min(cx - sx * lx, cx + sx * pr), max(cx - sx * lx, cx + sx * pr), y, yt,
           min(cz - sz * depth, cz + sz * pr), max(cz - sz * depth, cz + sz * pr), mat, a=a)
        bx(min(cx - sx * depth, cx + sx * pr), max(cx - sx * depth, cx + sx * pr), y, yt,
           min(cz - sz * lz, cz + sz * pr), max(cz - sz * lz, cz + sz * pr), mat, a=a)
        y += h
        k += 1


def cornice(x0, x1, z0, z1, y, grp=None, big=1.0, inset=1.0):
    """Chunky rounded cornice on a parapet top: a soft bed moulding and a fat overhanging cap."""
    o1, o2 = 0.16 * big, 0.36 * big
    lib.frame(x0 - o1, x1 + o1, z0 - o1, z1 + o1, inset + o1, y - 0.22 * big, y + 0.06, 'trim', 'nc', 0.07, grp)
    lib.frame(x0 - o2, x1 + o2, z0 - o2, z1 + o2, inset + o2, y + 0.06, y + 0.34 * big, 'trim', 'col', 0.1, grp)


def base_course(x0, x1, z0, z1, y1=0.75, grp=None, out=0.14, skip=()):
    """Rounded plinth band hugging the foot of a building outline (sides in `skip`: 'n', 's', 'e', 'w')."""
    a = acc('nc', 0.08, grp)
    if 's' not in skip:
        bx(x0 - out, x1 + out, 0.0, y1, z1 - 0.3, z1 + out, 'limestone_plain', a=a)
    if 'n' not in skip:
        bx(x0 - out, x1 + out, 0.0, y1, z0 - out, z0 + 0.3, 'limestone_plain', a=a)
    if 'w' not in skip:
        bx(x0 - out, x0 + 0.3, 0.0, y1, z0 - out, z1 + out, 'limestone_plain', a=a)
    if 'e' not in skip:
        bx(x1 - 0.3, x1 + out, 0.0, y1, z0 - out, z1 + out, 'limestone_plain', a=a)


def door_leaf(did, side, x0, x1, y0, y1, z0, z1, grp, frame='bronze', fill='glass', swing=None):
    name = 'door__%s__%s' % (did, side) + ('__sw%s' % swing if swing else '')
    a = acc(grp=grp, name=name, sh=0.008)
    axis = 'x' if (x1 - x0) > (z1 - z0) else 'z'
    if axis == 'x':
        u0, u1, t0, t1 = x0, x1, z0, z1
    else:
        u0, u1, t0, t1 = z0, z1, x0, x1
    f = 0.07
    tm = (t0 + t1) / 2

    def P(ua, ub, ya, yb, ta, tb, m):
        B3(axis, ua, ub, ya, yb, ta, tb, m, a=a)
    if fill == 'glass':
        P(u0, u1, y1 - f, y1, t0, t1, frame)
        P(u0, u1, y0, y0 + f * 1.4, t0, t1, frame)
        P(u0, u0 + f, y0, y1, t0, t1, frame)
        P(u1 - f, u1, y0, y1, t0, t1, frame)
        P(u0 + f, u1 - f, y0 + f, y1 - f, tm - 0.012, tm + 0.012, 'glass')
    else:
        P(u0, u1, y0, y1, t0, t1, fill)
        for (ya, yb) in ((y0 + 0.25, y0 + (y1 - y0) * 0.45), (y0 + (y1 - y0) * 0.52, y1 - 0.25)):
            for s in (-1, 1):
                ts = (t1, t1 + 0.012) if s > 0 else (t0 - 0.012, t0)
                P(u0 + 0.14, u1 - 0.14, ya, yb, ts[0], ts[1], 'oak_dark')
    hu = u1 - 0.12 if side == 'L' else u0 + 0.12
    for s in (-1, 1):
        P(hu - 0.016, hu + 0.016, y0 + 0.75, y0 + 1.75, tm + s * 0.06 - 0.016, tm + s * 0.06 + 0.016, 'bronze_light')
        P(hu - 0.016, hu + 0.016, y0 + 0.75, y0 + 0.78, min(tm, tm + s * 0.06), max(tm, tm + s * 0.06), 'bronze_light')
        P(hu - 0.016, hu + 0.016, y0 + 1.72, y0 + 1.75, min(tm, tm + s * 0.06), max(tm, tm + s * 0.06), 'bronze_light')


def door_pair(did, u0, u1, y0, y1, t, grp, axis='x', frame='bronze', fill='glass', swing=None):
    m = (u0 + u1) / 2
    if axis == 'x':
        door_leaf(did, 'L', u0, m, y0, y1, t - 0.035, t + 0.035, grp, frame, fill, swing)
        door_leaf(did, 'R', m, u1, y0, y1, t - 0.035, t + 0.035, grp, frame, fill, swing)
    else:
        door_leaf(did, 'L', t - 0.035, t + 0.035, y0, y1, u0, m, grp, frame, fill, swing)
        door_leaf(did, 'R', t - 0.035, t + 0.035, y0, y1, m, u1, grp, frame, fill, swing)


def light(kind, p, energy, rng, col='ffdcb0', grp=None, shadow=False):
    grp = grp or lib.CUR['grp']
    name = 'light__%s__%s__%s__%s__%s__%d' % (kind, ('%.2f' % energy).replace('.', 'p'), ('%.1f' % rng).replace('.', 'p'),
                                              col, 'sh' if shadow else 'ns', len(LIGHTS))
    LIGHTS.append(name)
    marker(name, p, grp)


def downlight(x, y, z, energy=0.0, rng=0.0, grp=None):
    cyl((x, y - 0.02, z), 0.09, 0.025, 'light_warm', n=14, cls='nc', grp=grp)
    cyl((x, y - 0.024, z), 0.12, 0.012, 'bronze', n=14, cls='nc', grp=grp)
    if energy > 0:
        light('omni', (x, y - 0.5, z), energy, rng, grp=grp)


def ring_light(cx, cz, r, y, top, grp=None, w=0.08):
    sector(cx, cz, r - w, r, -math.pi, math.pi, y, y + 0.08, 'bronze', 64, 'nc', 0, grp)
    sector(cx, cz, r - w + 0.01, r - 0.01, -math.pi, math.pi, y - 0.006, y, 'light_warm', 64, 'nc', 0, grp)
    for a in (0.3, 2.4, 4.5):
        rod((cx + r * math.sin(a), y + 0.08, cz + r * math.cos(a)), (cx + r * math.sin(a), top, cz + r * math.cos(a)), 0.005, 'bronze', 4, grp=grp)


def pot(x, z, y=FL, r=0.34, h=0.62, kind='olive', tree_h=2.2, seed=0, grp=None):
    """Ivory planter with an olive tree, white flowers or a leafy plant."""
    cyl((x, y, z), r * 0.82, h, 'ivory', n=24, r_top=r, cls='col', grp=grp)
    cyl((x, y + h - 0.06, z), r * 0.92, 0.04, 'soil', n=20, cls='nc', grp=grp)
    rnd = random.Random(seed)
    if kind == 'olive':
        top = (x + rnd.uniform(-0.1, 0.1), y + h + tree_h * 0.55, z + rnd.uniform(-0.1, 0.1))
        rod((x, y + h - 0.05, z), top, 0.05, 'bark', 6, grp=grp)
        for i in range(7):
            a = i * 0.9 + seed
            rr = 0.25 + rnd.random() * 0.25
            blob((top[0] + rr * math.cos(a), top[1] + 0.15 + rnd.random() * tree_h * 0.35, top[2] + rr * math.sin(a)),
                 (0.36, 0.32, 0.36), 'leaf_olive', 2, seed * 11 + i, 0.04, grp=grp)
    elif kind == 'flowers':
        for i in range(9):
            a = i * 0.7 + seed
            blob((x + r * 0.5 * math.cos(a), y + h + 0.12, z + r * 0.5 * math.sin(a)), (0.13, 0.1, 0.13), 'flower_white', 1, i + seed, 0.2, grp=grp)
        blob((x, y + h + 0.05, z), (r * 0.8, 0.1, r * 0.8), 'leaf_plant', 1, seed, 0.15, grp=grp)
    else:
        for i in range(8):
            a = i / 8 * 6.28 + rnd.random()
            tip = (x + 0.42 * math.cos(a), y + h + tree_h * (0.4 + 0.35 * rnd.random()), z + 0.42 * math.sin(a))
            rod((x, y + h - 0.05, z), tip, 0.014, 'leaf_plant', 5, grp=grp)
            blob(tip, (0.2, 0.11, 0.2), 'leaf_plant', 1, seed * 13 + i, 0.2, grp=grp)
        blob((x, y + h + tree_h * 0.3, z), (0.34, 0.42, 0.34), 'leaf_plant', 2, seed, 0.2, grp=grp)


def _P(x, y, z, yaw):
    def P(px, py, pz):
        rx, rz = lib.rot_y(px, pz, yaw)
        return (x + rx, y + py, z + rz)
    return P


def tub_chair(x, z, yaw, y=FL, fabric='fabric_sage', grp=None):
    """Rounded tub armchair on tapered oak legs. Faces +z before yaw."""
    P = _P(x, y, z, yaw)
    for sx in (-0.25, 0.25):
        for sz in (-0.22, 0.22):
            rod(P(sx, 0.0, sz), P(sx * 0.85, 0.26, sz * 0.85), 0.022, 'oak', 8, grp=grp)
    blob(P(0, 0.36, 0.03), (0.33, 0.1, 0.3), fabric, 2, 1, 0.0, grp=grp)
    rings = []
    n = 14
    for k in range(n + 1):
        ang = math.radians(-125 + 250 * k / n)
        h = 0.5 + 0.26 * math.cos(ang * 0.72)
        ring = []
        for (r, yy) in ((0.36, 0.26), (0.45, 0.26), (0.45, h), (0.36, h)):
            ring.append(P(r * math.sin(ang), yy, -r * math.cos(ang)))
        rings.append(ring)
    loft(rings, fabric, a=acc('nc', 0.03, grp))
    box(P(0, 0.4, 0), (0.86, 0.8, 0.8), 'oak', 'colonly', 0, yaw, grp)


def side_chair(x, z, yaw, y=FL, fabric='fabric_cream', grp=None):
    P = _P(x, y, z, yaw)
    for sx in (-0.22, 0.22):
        for sz in (-0.2, 0.2):
            rod(P(sx, 0, sz), P(sx, 0.44, sz), 0.02, 'oak', 8, grp=grp)
    box(P(0, 0.48, 0), (0.52, 0.09, 0.5), fabric, 'nc', 0.035, yaw, grp)
    box(P(0, 0.78, -0.23), (0.5, 0.42, 0.07), fabric, 'nc', 0.03, yaw, grp)
    box(P(0, 0.45, 0), (0.56, 0.9, 0.56), 'oak', 'colonly', 0, yaw, grp)


def task_chair(x, z, yaw, y=FL, col='fabric_sage', grp=None, high=False):
    P = _P(x, y, z, yaw)
    for i in range(5):
        a = i / 5 * 6.283
        rod(P(0, 0.07, 0), P(0.3 * math.cos(a), 0.04, 0.3 * math.sin(a)), 0.018, 'bronze', 6, grp=grp)
        cyl(P(0.3 * math.cos(a), 0.0, 0.3 * math.sin(a)), 0.025, 0.04, 'metal_dark', n=8, cls='nc', grp=grp)
    rod(P(0, 0.05, 0), P(0, 0.42, 0), 0.03, 'bronze', 10, grp=grp)
    box(P(0, 0.48, 0.02), (0.54, 0.1, 0.5), col, 'nc', 0.04, yaw, grp)
    hb = 0.95 if high else 0.6
    box(P(0, 0.55 + hb / 2, -0.25), (0.5, hb, 0.09), col, 'nc', 0.045, yaw, grp)
    if high:
        for sx in (-0.31, 0.31):
            box(P(sx, 0.72, 0.0), (0.06, 0.05, 0.38), col, 'nc', 0.02, yaw, grp)
            rod(P(sx, 0.5, -0.05), P(sx, 0.7, -0.05), 0.015, 'bronze', 6, grp=grp)
    box(P(0, 0.5, 0), (0.6, 1.0, 0.6), 'oak', 'colonly', 0, yaw, grp)


def person(x, z, yaw, y=FL, seated=True, outfit='cloth_sage', skin='skin_a', hair='hair_a', seed=0, grp=None, long_hair=False):
    """A friendly stylised figure of rounded forms, facing +z before yaw."""
    P = _P(x, y, z, yaw)
    a = acc('nc', 'smooth', grp)
    hy = 0.52 if seated else 0.95
    legs = 'f_grey' if outfit == 'cloth_navy' else 'cloth_navy'
    if seated:
        for sx in (-0.11, 0.11):
            rod(P(sx, hy, -0.05), P(sx, hy, 0.36), 0.075, legs, 8, grp=grp)
            rod(P(sx, hy, 0.36), P(sx, 0.06, 0.4), 0.065, legs, 8, grp=grp)
            blob(P(sx, 0.05, 0.46), (0.06, 0.045, 0.11), 'metal_dark', 1, 1, 0.0, a=a)
    else:
        for sx in (-0.1, 0.1):
            rod(P(sx, hy, 0), P(sx, 0.06, 0.02), 0.07, legs, 8, grp=grp)
            blob(P(sx, 0.05, 0.08), (0.06, 0.045, 0.11), 'metal_dark', 1, 1, 0.0, a=a)
    blob(P(0, hy + 0.32, 0), (0.2, 0.32, 0.14), outfit, 2, seed, 0.03, a=a)
    blob(P(0, hy + 0.56, 0.0), (0.23, 0.1, 0.15), outfit, 2, seed + 1, 0.02, a=a)
    blob(P(0, hy + 0.6, 0.08), (0.07, 0.06, 0.04), 'cloth_cream', 1, 3, 0.0, a=a)
    for sx in (-1, 1):
        sh_ = P(sx * 0.22, hy + 0.52, 0.0)
        el = P(sx * 0.25, hy + 0.26, 0.12 if seated else 0.0)
        hd = P(sx * 0.13, hy + 0.3, 0.38) if seated else P(sx * 0.24, hy + 0.05, 0.03)
        rod(sh_, el, 0.06, outfit, 8, grp=grp)
        rod(el, hd, 0.05, outfit, 8, grp=grp)
        blob(hd, (0.05, 0.04, 0.06), skin, 1, 2, 0.0, a=a)
    rod(P(0, hy + 0.6, 0), P(0, hy + 0.72, 0.01), 0.05, skin, 8, grp=grp)
    blob(P(0, hy + 0.83, 0.02), (0.13, 0.15, 0.13), skin, 2, 5, 0.0, a=a)
    blob(P(0, hy + 0.92, -0.02), (0.145, 0.1, 0.145), hair, 2, seed + 7, 0.05, a=a)
    blob(P(0, hy + 0.84, -0.07), (0.14, 0.14, 0.09), hair, 2, seed + 8, 0.05, a=a)
    if long_hair:
        blob(P(0, hy + 0.7, -0.08), (0.17, 0.2, 0.1), hair, 2, seed + 9, 0.08, a=a)
    for sx in (-0.045, 0.045):
        blob(P(sx, hy + 0.85, 0.135), (0.016, 0.02, 0.01), 'metal_dark', 1, 1, 0.0, a=a)
    box(P(0, hy + 0.775, 0.137), (0.05, 0.01, 0.01), 'cloth_rust', 'nc', 0, yaw, grp)


def binders(x, y, z, yaw, n=6, grp=None):
    for i in range(n):
        lx, lz = lib.rot_y(-0.035 * n + 0.07 * i + 0.035, 0, yaw)
        box((x + lx, y + 0.16, z + lz), (0.06, 0.32, 0.26), 'binder', 'nc', 0, yaw, grp)
        lx2, lz2 = lib.rot_y(-0.035 * n + 0.07 * i + 0.035, 0.131, yaw)
        box((x + lx2, y + 0.2, z + lz2), (0.035, 0.05, 0.003), 'f_oak', 'nc', 0, yaw, grp)


def shelves(x, z, yaw, w=2.4, h=2.5, d=0.38, y=FL, grp=None, seed=1, rows=5, glow=True):
    """Built-in oak shelving with ordered binders, books and vases. Faces +z before yaw."""
    P = _P(x, y, z, yaw)
    rnd = random.Random(seed)
    box(P(0, h / 2, -d / 2 + 0.01), (w, h, 0.02), 'oak', 'col', 0.0, yaw, grp)
    for sx in (-w / 2, w / 2):
        box(P(sx, h / 2, 0), (0.04, h, d), 'oak', 'col', 0.008, yaw, grp)
    box(P(0, 0.35, 0.01), (w, 0.7, d), 'oak', 'col', 0.01, yaw, grp)
    for r in range(1, rows + 1):
        yy = 0.7 + (r - 1) * (h - 0.7) / rows
        box(P(0, yy + 0.015, 0), (w, 0.03, d), 'oak', 'col', 0.006, yaw, grp)
        if glow and r > 1:
            box(P(0, yy - 0.002, d / 2 - 0.05), (w - 0.1, 0.006, 0.02), 'light_warm', 'nc', 0, yaw, grp)
        if r == rows:
            break
        px = -w / 2 + 0.1
        while px < w / 2 - 0.3:
            k = rnd.random()
            if k < 0.45:
                nb = rnd.randint(4, 7)
                lx, lz = lib.rot_y(px + nb * 0.035, 0, yaw)
                binders(x + lx, y + yy + 0.03, z + lz, yaw, nb, grp)
                px += nb * 0.07 + 0.12
            elif k < 0.65:
                cyl(P(px + 0.08, yy + 0.03, 0), 0.07, 0.16 + 0.1 * rnd.random(), 'ivory', n=14, r_top=0.045, cls='nc', grp=grp)
                px += 0.3
            elif k < 0.8:
                for b in range(3):
                    box(P(px + 0.12, yy + 0.04 + b * 0.03, 0), (0.24, 0.028, 0.18), ('f_sage', 'paper', 'f_oak')[b], 'nc', 0, yaw + 0.05 * b, grp)
                px += 0.34
            else:
                px += 0.25


def rounded_rect(cx, cz, hw, hd, r, n=6):
    pts = []
    for (ox, oz, a0) in ((hw - r, hd - r, 0), (-hw + r, hd - r, 90), (-hw + r, -hd + r, 180), (hw - r, -hd + r, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            pts.append((cx + ox + r * math.cos(a), cz + oz + r * math.sin(a)))
    return pts


def desk_glow(x, z, yaw, w=1.8, d=0.8, y=FL, grp=None, top='ivory'):
    """Commissioner / mayor desk: oak body, ivory top, glowing recessed plinth."""
    def placed(poly):
        out = []
        for (px, pz) in poly:
            rx, rz = lib.rot_y(px, pz, yaw)
            out.append((x + rx, z + rz))
        return out
    prism(placed(rounded_rect(0, 0, w / 2 - 0.05, d / 2 - 0.05, 0.16)), y + 0.1, y + 0.72, 'oak', 'col', 0.015, grp)
    prism(placed(rounded_rect(0, 0, w / 2 - 0.12, d / 2 - 0.12, 0.1)), y, y + 0.1, 'oak_dark', 'nc', 0, grp)
    prism(placed(rounded_rect(0, 0, w / 2 - 0.1, d / 2 - 0.1, 0.12)), y + 0.02, y + 0.04, 'light_warm', 'nc', 0, grp)
    prism(placed(rounded_rect(0, 0, w / 2, d / 2, 0.2)), y + 0.72, y + 0.77, top, 'col', 0.012, grp)


def laptop(x, y, z, yaw, grp=None):
    """Open laptop for a user sitting on its -z side (before yaw); screen stands at +z."""
    P = _P(x, y, z, yaw)
    box(P(0, 0.008, 0), (0.34, 0.016, 0.24), 'steel', 'nc', 0.004, yaw, grp)
    loft([[P(-0.17, 0.016, 0.12), P(0.17, 0.016, 0.12), P(0.17, 0.016, 0.13), P(-0.17, 0.016, 0.13)],
          [P(-0.17, 0.24, 0.2), P(0.17, 0.24, 0.2), P(0.17, 0.24, 0.21), P(-0.17, 0.24, 0.21)]], 'steel', 'nc', 0, grp=grp)
    loft([[P(-0.155, 0.03, 0.118), P(0.155, 0.03, 0.118), P(0.155, 0.03, 0.119), P(-0.155, 0.03, 0.119)],
          [P(-0.155, 0.225, 0.188), P(0.155, 0.225, 0.188), P(0.155, 0.225, 0.189), P(-0.155, 0.225, 0.189)]], 'screen', 'nc', 0, grp=grp)


def mushroom_lamp(x, y, z, grp=None, glow=True):
    cyl((x, y, z), 0.08, 0.02, 'bronze_light', n=16, cls='nc', grp=grp)
    rod((x, y + 0.02, z), (x, y + 0.36, z), 0.012, 'bronze_light', 8, grp=grp)
    blob((x, y + 0.4, z), (0.17, 0.09, 0.17), 'flower_cream', 2, 1, 0.0, grp=grp)
    cyl((x, y + 0.33, z), 0.15, 0.04, 'light_warm', n=16, cls='nc', grp=grp)
    if glow:
        light('omni', (x, y + 0.3, z), 0.25, 2.2, 'ffd29a', grp=grp)


def emblem_parts(cx, cy, s):
    """The civic emblem in 2D: a shield outline holding a sprout. Polygons in plane coords, ~2 s tall."""
    polys = []

    def shield(k):
        pts = []
        w, h = s * 0.85 * k, s * 1.0 * k
        top = cy + h * 0.82
        for i in range(9):
            t = i / 8
            pts.append((cx - w + 2 * w * t, top - 0.06 * s * math.sin(math.pi * t)))
        for i in range(1, 12):
            t = i / 11
            pts.append((cx + w * math.cos(t * math.pi / 2) ** 0.9, top - (h * 1.85) * (t ** 1.3)))
        for i in range(10, 0, -1):
            t = i / 11
            pts.append((cx - w * math.cos(t * math.pi / 2) ** 0.9, top - (h * 1.85) * (t ** 1.3)))
        return pts
    o = shield(1.0)
    i_ = [(x, y - 0.02 * s) for (x, y) in shield(0.86)]
    n = len(o)
    for k in range(n):
        k2 = (k + 1) % n
        polys.append([o[k], o[k2], i_[k2], i_[k]])
    polys.append([(cx - 0.035 * s, cy - 0.95 * s), (cx + 0.035 * s, cy - 0.95 * s), (cx + 0.035 * s, cy + 0.2 * s), (cx - 0.035 * s, cy + 0.2 * s)])

    def leaf(bx_, by_, ang, L, Wd):
        pts = []
        for j in range(13):
            t = j / 12
            pts.append((t * L, Wd * math.sin(math.pi * t)))
        for j in range(11, 0, -1):
            t = j / 12
            pts.append((t * L, -Wd * math.sin(math.pi * t) * 0.6))
        c, s_ = math.cos(ang), math.sin(ang)
        return [(bx_ + px * c - py * s_, by_ + px * s_ + py * c) for (px, py) in pts]
    polys.append(leaf(cx, cy + 0.15 * s, math.radians(90), 0.75 * s, 0.17 * s))
    polys.append(leaf(cx, cy - 0.15 * s, math.radians(35), 0.62 * s, 0.16 * s))
    polys.append(leaf(cx, cy - 0.15 * s, math.radians(145), 0.62 * s, 0.16 * s))
    polys.append(leaf(cx, cy - 0.55 * s, math.radians(25), 0.5 * s, 0.13 * s))
    polys.append(leaf(cx, cy - 0.55 * s, math.radians(155), 0.5 * s, 0.13 * s))
    return polys


def emblem(plane, c, s, depth, mat, cls='nc', grp=None, facing=1):
    """Raised emblem. plane 'z': on a wall facing +z*facing; plane 'x': on a wall facing +x*facing."""
    a = acc(cls, 0, grp)
    for poly in emblem_parts(0, 0, s):
        if plane == 'z':
            r0 = [(c[0] + px * facing, c[1] + py, c[2]) for (px, py) in poly]
            r1 = [(c[0] + px * facing, c[1] + py, c[2] + depth * facing) for (px, py) in poly]
        else:
            r0 = [(c[0], c[1] + py, c[2] - px * facing) for (px, py) in poly]
            r1 = [(c[0] + depth * facing, c[1] + py, c[2] - px * facing) for (px, py) in poly]
        loft([r0, r1], mat, a=a)


def emblem_cutter(c, s, depth):
    """Cutter (verts, faces) engraving the emblem into a wall facing +z at z = c[2]."""
    verts, faces = [], []
    for poly in emblem_parts(c[0], c[1], s):
        b = len(verts)
        n = len(poly)
        verts.extend([(px, py, c[2] - depth) for (px, py) in poly])
        verts.extend([(px, py, c[2] + 0.05) for (px, py) in poly])
        for k in range(n):
            k2 = (k + 1) % n
            faces.append((b + k, b + k2, b + n + k2, b + n + k))
        faces.append(tuple(b + k for k in reversed(range(n))))
        faces.append(tuple(b + n + k for k in range(n)))
    return verts, faces


def banner(x, z, y_top, yaw=0.0, h=2.6, w=0.85, grp=None):
    """Sage banner between bronze rods, ivory border and emblem on both faces."""
    def Q(px, py, pz):
        rx, rz = lib.rot_y(px, pz, yaw)
        return (x + rx, py, z + rz)
    box(Q(0, y_top - h / 2, 0), (w, h, 0.03), 'sage', 'nc', 0.008, yaw, grp)
    box(Q(0, y_top + 0.02, 0), (w + 0.12, 0.04, 0.04), 'bronze', 'nc', 0.005, yaw, grp)
    box(Q(0, y_top - h - 0.02, 0), (w + 0.04, 0.04, 0.04), 'bronze', 'nc', 0.005, yaw, grp)
    a = acc('nc', 0, grp)
    for f in (1, -1):
        for (dx, dy, sx, sy) in ((0, h / 2 - 0.1, w - 0.16, 0.025), (0, -h / 2 + 0.1, w - 0.16, 0.025),
                                 (w / 2 - 0.08, 0, 0.025, h - 0.2), (-w / 2 + 0.08, 0, 0.025, h - 0.2)):
            box(Q(dx, y_top - h / 2 + dy, 0.016 * f), (sx, sy, 0.004), 'flower_white', 'nc', 0, yaw, grp)
        cy_ = y_top - h * 0.38
        for poly in emblem_parts(0, 0, w * 0.24):
            r0 = [Q(px * f, cy_ + py, 0.015 * f) for (px, py) in poly]
            r1 = [Q(px * f, cy_ + py, 0.02 * f) for (px, py) in poly]
            loft([r0, r1], 'flower_white', a=a)


def tree(x, z, h=7.0, seed=0, grp=None, kind='round', sub=3):
    """Cartoon tree: a soft tapered trunk that leans a little, and a puffy cloud of round leaf balls,
    the upper balls a lighter green so the canopy reads as lit from above."""
    rnd = random.Random(seed)
    lean = (rnd.uniform(-0.35, 0.35), rnd.uniform(-0.35, 0.35))
    top = (x + lean[0], h * 0.5, z + lean[1])
    r0 = 0.2 + h * 0.022
    mid = (x + lean[0] * 0.4, h * 0.25, z + lean[1] * 0.4)
    a = acc('col', 'smooth', grp)
    # one smooth tapered tube with a soft flared foot, bending gently toward the lean
    rings = []
    for (t, rr) in ((0.0, 1.55), (0.06, 1.25), (0.16, 1.05), (0.4, 0.95), (0.7, 0.86), (1.0, 0.78)):
        cxr = x + lean[0] * t * t
        czr = z + lean[1] * t * t
        rings.append([(cxr + r0 * rr * math.cos(2 * math.pi * j / 14), top[1] * t, czr + r0 * rr * math.sin(2 * math.pi * j / 14)) for j in range(14)])
    loft(rings, 'bark', a=a)
    blob(top, (r0 * 0.8, r0 * 0.5, r0 * 0.8), 'bark', 1, seed, 0.0, a=a)
    for k in range(3):
        ang = k * 2.1 + seed
        rod(top, (top[0] + 0.9 * math.cos(ang) * h / 7, top[1] + 1.0 * h / 7, top[2] + 0.9 * math.sin(ang) * h / 7), r0 * 0.45, 'bark', 8, grp=grp)
    s = h / 7.0
    if kind == 'poplar':
        for k in range(5):
            t = k / 4
            rad = s * (1.25 - 0.55 * abs(t - 0.35))
            blob((top[0] + rnd.uniform(-0.2, 0.2), h * (0.42 + 0.55 * t), top[2] + rnd.uniform(-0.2, 0.2)),
                 (rad, rad * 1.05, rad), ('leaf_c', 'leaf_a', 'leaf_a', 'leaf_b', 'leaf_b')[k], sub, seed * 17 + k, 0.03, grp=grp)
        return
    cy = h * 0.74
    blob((top[0], cy, top[2]), (1.9 * s, 1.55 * s, 1.9 * s), 'leaf_c', sub, seed * 17, 0.035, grp=grp)
    n = 6
    for k in range(n):
        ang = k / n * 2 * math.pi + rnd.uniform(-0.3, 0.3) + seed
        rr = (1.45 + rnd.uniform(-0.15, 0.2)) * s
        rad = (1.05 + rnd.uniform(-0.1, 0.2)) * s
        yy = cy + rnd.uniform(-0.45, 0.15) * s
        blob((top[0] + rr * math.cos(ang), yy, top[2] + rr * math.sin(ang)), (rad, rad * 0.92, rad),
             'leaf_a' if k % 2 else 'leaf_c', sub, seed * 17 + k + 1, 0.035, grp=grp)
    for k in range(3):
        ang = k / 3 * 2 * math.pi + seed * 0.7
        rr = 0.8 * s
        rad = (1.0 + rnd.uniform(0, 0.2)) * s
        blob((top[0] + rr * math.cos(ang), cy + 1.05 * s, top[2] + rr * math.sin(ang)), (rad, rad * 0.9, rad),
             'leaf_b', sub, seed * 17 + 20 + k, 0.035, grp=grp)
    blob((top[0], cy + 1.75 * s, top[2]), (0.95 * s, 0.8 * s, 0.95 * s), 'leaf_b', sub, seed * 17 + 30, 0.03, grp=grp)


def flowerbed(x0, x1, z0, z1, seed=0, grp=None, density=1.0, lavender=0.5, y=0.0):
    """Cartoon bed: round lavender puffs, white flower balls and soft leafy mounds."""
    rnd = random.Random(seed)
    n = int(abs(x1 - x0) * abs(z1 - z0) * 1.2 * density)
    a = acc('nc', 'smooth', grp)
    for i in range(n):
        x = rnd.uniform(x0, x1)
        z = rnd.uniform(z0, z1)
        r = rnd.random()
        k = 0.85 + rnd.random() * 0.35
        if r < lavender:
            blob((x, y + 0.24 * k, z), (0.22 * k, 0.28 * k, 0.22 * k), 'lavender', 2, i + seed, 0.03, a=a)
        elif r < lavender + 0.2:
            blob((x, y + 0.18 * k, z), (0.2 * k, 0.18 * k, 0.2 * k), 'flower_white', 2, i + seed, 0.03, a=a)
        else:
            blob((x, y + 0.12 * k, z), (0.3 * k, 0.2 * k, 0.3 * k), 'leaf_c' if r < 0.9 else 'leaf_a', 2, i + seed, 0.04, a=a)


def bollard(x, z, grp=None):
    cyl((x, 0, z), 0.16, 0.12, 'metal_dark', n=16, cls='col', grp=grp)
    cyl((x, 0.1, z), 0.12, 0.62, 'metal_dark', n=16, r_top=0.11, cls='col', grp=grp)
    cyl((x, 0.6, z), 0.115, 0.12, 'light_warm', n=16, cls='nc', grp=grp)
    blob((x, 0.74, z), (0.13, 0.1, 0.13), 'metal_dark', 2, 1, 0.0, grp=grp)


def bench(x, z, yaw, L=1.8, grp=None, y=0.0):
    P = _P(x, y, z, yaw)
    for sx in (-L / 2 + 0.25, L / 2 - 0.25):
        box(P(sx, 0.2, 0), (0.22, 0.4, 0.5), 'limestone_plain', 'col', 0.06, yaw, grp)
    box(P(0, 0.46, 0), (L, 0.14, 0.56), 'oak', 'col', 0.055, yaw, grp)


def lamp_post(x, z, grp=None, h=3.6):
    """Cartoon street lamp: fat rounded foot, slim pole with a collar, a chunky lantern and a domed cap."""
    cyl((x, 0, z), 0.22, 0.18, 'metal_dark', n=18, r_top=0.19, cls='col', grp=grp)
    cyl((x, 0.18, z), 0.16, 0.5, 'metal_dark', n=18, r_top=0.09, cls='col', grp=grp)
    cyl((x, 0.6, z), 0.075, h - 0.6, 'metal_dark', n=14, cls='col', grp=grp)
    for yy in (1.4, h - 0.15):
        blob((x, yy, z), (0.12, 0.07, 0.12), 'metal_dark', 2, 1, 0.0, grp=grp)
    box((x, h + 0.02, z), (0.34, 0.1, 0.34), 'metal_dark', 'nc', 0.04, 0.0, grp)
    cyl((x, h + 0.05, z), 0.17, 0.42, 'light_warm', n=6, r_top=0.21, cls='nc', grp=grp)
    for k in range(6):
        ang = k / 6 * 2 * math.pi
        rod((x + 0.18 * math.cos(ang), h + 0.06, z + 0.18 * math.sin(ang)),
            (x + 0.22 * math.cos(ang), h + 0.47, z + 0.22 * math.sin(ang)), 0.022, 'metal_dark', 6, grp=grp)
    cyl((x, h + 0.46, z), 0.3, 0.08, 'metal_dark', n=6, r_top=0.26, cls='nc', grp=grp)
    blob((x, h + 0.56, z), (0.22, 0.16, 0.22), 'metal_dark', 2, 3, 0.0, grp=grp)
    blob((x, h + 0.76, z), (0.05, 0.06, 0.05), 'metal_dark', 1, 3, 0.0, grp=grp)
    light('omni', (x, h + 0.25, z), 0.6, 7.0, 'ffd39a', grp=grp)


def display(plane_axis, c, w, h, idx, facing=1, grp=None):
    """Framed department display using one cell of the displays atlas (3 x 2)."""
    g = grp or lib.CUR['grp']
    a = acc('nc', 0, g, name='%s__nc__displays' % g)
    u0, v0 = (idx % 3) / 3.0, 1.0 - (idx // 3 + 1) / 2.0
    u1, v1 = u0 + 1 / 3.0, v0 + 0.5
    if plane_axis == 'z':
        zz = c[2] + 0.045 * facing
        q = [(c[0] - w / 2 * facing, c[1] - h / 2, zz), (c[0] + w / 2 * facing, c[1] - h / 2, zz),
             (c[0] + w / 2 * facing, c[1] + h / 2, zz), (c[0] - w / 2 * facing, c[1] + h / 2, zz)]
        bx(c[0] - w / 2 - 0.06, c[0] + w / 2 + 0.06, c[1] - h / 2 - 0.06, c[1] + h / 2 + 0.06,
           min(c[2], c[2] + 0.04 * facing), max(c[2], c[2] + 0.04 * facing), 'oak', 'nc', 0.004, grp)
    else:
        xx = c[0] + 0.045 * facing
        q = [(xx, c[1] - h / 2, c[2] + w / 2 * facing), (xx, c[1] - h / 2, c[2] - w / 2 * facing),
             (xx, c[1] + h / 2, c[2] - w / 2 * facing), (xx, c[1] + h / 2, c[2] + w / 2 * facing)]
        bx(min(c[0], c[0] + 0.04 * facing), max(c[0], c[0] + 0.04 * facing), c[1] - h / 2 - 0.06, c[1] + h / 2 + 0.06,
           c[2] - w / 2 - 0.06, c[2] + w / 2 + 0.06, 'oak', 'nc', 0.004, grp)
    a.add(q, [(0, 1, 2, 3)], 'displays', uvs=[[(u0, v0), (u1, v0), (u1, v1), (u0, v1)]])


def steps(x0, x1, z_top, n=4, rise=0.15, run=0.5, grp=None, y_top=FL):
    """Front steps descending toward +z from z_top, with an invisible ramp collider."""
    for i in range(n):
        yt = y_top - rise * (i + 1)
        if yt <= 0.001:
            break
        bx(x0, x1, 0.0, yt, z_top + run * i, z_top + run * (i + 1), 'limestone_plain', 'col', 0.015, grp)
    zb = z_top + run * n + 0.1
    loft([[(x0, y_top, z_top - 0.05), (x1, y_top, z_top - 0.05), (x1, y_top - 0.12, z_top - 0.05), (x0, y_top - 0.12, z_top - 0.05)],
          [(x0, 0.0, zb), (x1, 0.0, zb), (x1, -0.12, zb), (x0, -0.12, zb)]], 'limestone', 'colonly', 0, grp)


# ================================================================== grounds (every tier)
group('T12345')
bx(-140, 140, -0.4, 0.0, -110, 30.0, 'grass', 'col', 0)
bx(-140, 140, -0.4, 0.0, 39.0, 110.0, 'grass', 'col', 0)
# the village road: soft blue-grey asphalt, a dashed centre line, fat rounded kerbs and pale slab pavements
bx(-140, 140, -0.4, 0.03, 32.0, 37.0, 'asphalt', 'col', 0)
x = -138.0
while x < 138.0:
    bx(x, x + 2.6, 0.03, 0.045, 34.42, 34.58, 'road_line', 'nc', 0)
    x += 5.0
for (z0, z1) in ((30.0, 32.0), (37.0, 39.0)):
    bx(-140, 140, -0.4, 0.12, z0, z1, 'sidewalk', 'col', 0)
for zk in (32.0, 37.0):
    bx(-140, 140, -0.1, 0.17, zk - 0.16, zk + 0.16, 'kerb', 'col', 0.07)
for i in range(18):
    a = i / 18 * 2 * math.pi
    r = 118 + 12 * math.sin(i * 1.7)
    blob((r * math.sin(a), -10, r * math.cos(a)), (36, 18 + 6 * math.sin(i * 2.3), 36), 'hill', 3, 300 + i, 0.04, cls='nc')
rnd = random.Random(2)
SPOTS = []
for i in range(85):
    for _ in range(60):
        x = rnd.uniform(-90, 90)
        z = rnd.uniform(-90, 28)
        if -42 < x < 42 and -58 < z < 30:
            continue
        if all(math.hypot(x - a, z - b) > 6 for (a, b) in SPOTS):
            SPOTS.append((x, z))
            break
for i, (x, z) in enumerate(SPOTS):
    tree(x, z, 6.5 + (i % 5) * 0.9, i, kind='poplar' if i % 7 == 0 else 'round', sub=2)
for (x, z) in ((-60, 45), (-35, 52), (40, 50), (65, 44), (4.0, 58)):
    tree(x, z, 8.0, int(x * 3 + z))
for k in range(14):
    rr = random.Random(k)
    x = rr.uniform(-85, 85)
    z = rr.uniform(-80, 25)
    if -44 < x < 44 and -60 < z < 30:
        continue
    flowerbed(x - 3, x + 3, z - 2, z + 2, 900 + k, density=0.5)
for s in (-1, 1):
    for k in range(10):
        x = s * (44 + k * 4.0)
        bx(x - 2.0, x + 2.0, 0.0, 0.7, 26.5, 27.3, 'drystone', 'col', 0.08)

# ================================================================== TIER 1: Village Office
group('T1')
T1X, T1Z, T1H = 5.4, -8.4, 4.6
bx(-T1X - 0.1, T1X + 0.1, 0.0, FL - 0.02, T1Z - 0.1, 0.0, 'limestone_plain', sh=0.02)
bx(-T1X + W, T1X - W, FL - 0.02, FL, T1Z + W, -0.02, 'cream_floor', sh=0)
wall('x', -W, 0.0, -T1X, T1X, FL, FL + T1H,
     [(-0.85, 0.85, FL, FL + 2.6, 'open'), (-4.1, -2.1, FL + 0.5, FL + 3.6, 'win', 3), (2.1, 4.1, FL + 0.5, FL + 3.6, 'win', 3)],
     inner='plaster', inner_side=-1)
wall('x', T1Z, T1Z + W, -T1X, T1X, FL, FL + T1H, [(-3.6, -1.8, FL + 0.9, FL + 3.4, 'win'), (1.8, 3.6, FL + 0.9, FL + 3.4, 'win')],
     inner='plaster', inner_side=1)
for s in (-1, 1):
    t0, t1 = (T1X - W, T1X) if s > 0 else (-T1X, -T1X + W)
    wall('z', t0, t1, T1Z, 0.0, FL, FL + T1H, [(-5.6, -2.8, FL + 0.9, FL + 3.4, 'win', 2)], inner='plaster', inner_side=-s)
bx(-T1X, T1X, FL + T1H, FL + T1H + 0.35, T1Z, 0.0, 'plaster', 'col', 0)
bx(-T1X - 0.15, T1X + 0.15, FL + T1H + 0.35, FL + T1H + 0.85, T1Z - 0.15, 0.15, 'limestone', 'col', 0.05)
cornice(-T1X - 0.15, T1X + 0.15, T1Z - 0.15, 0.15, FL + T1H + 0.85)
for (qx, qz, sx_, sz_) in ((-T1X, 0.0, -1, 1), (T1X, 0.0, 1, 1), (-T1X, T1Z, -1, -1), (T1X, T1Z, 1, -1)):
    quoins(qx, qz, sx_, sz_, FL + 0.02, FL + T1H + 0.3)
base_course(-T1X - 0.1, T1X + 0.1, T1Z - 0.1, 0.0, skip=('s',))
for s_ in (-1, 1):
    bx(min(s_ * (T1X + 0.24), s_ * 1.8), max(s_ * (T1X + 0.24), s_ * 1.8), 0.0, FL, -0.3, 0.14, 'limestone_plain', 'nc', 0.08)
bx(-T1X + W, T1X - W, FL + T1H - 0.01, FL + T1H, T1Z + W, -W, 'plaster', 'nc', 0)
# oak door swinging in, inside the chunky cream surround
door_pair('t1front', -0.85, 0.85, FL, FL + 2.6, -0.2, 'T1', fill='oak', frame='oak', swing='N')
bx(-1.8, 1.8, 0.0, FL, 0.0, 0.9, 'limestone_plain', 'col', 0.02)
steps(-1.8, 1.8, 0.9, n=4, grp='T1')
for s in (-1, 1):
    bx(s * 1.35 - 0.05, s * 1.35 + 0.05, FL + 1.8, FL + 2.3, 0.0, 0.08, 'bronze', 'nc', 0.005)
    bx(s * 1.35 - 0.035, s * 1.35 + 0.035, FL + 1.85, FL + 2.25, 0.08, 0.09, 'light_warm', 'nc', 0)
banner(1.6, 0.35, FL + 3.9, 0.0, h=2.2, w=0.7)
rod((1.6, FL + 3.95, 0.0), (1.6, FL + 3.95, 0.35), 0.02, 'bronze', 6)
light('omni', (0, FL + 2.5, 1.0), 0.6, 4.5, 'ffd39a')
# one civic room: desk facing the door, visitor chairs by the window, crest on the plaster wall
desk_glow(0, -5.3, 0.0, w=1.9, d=0.85)
task_chair(0, -6.1, 0.0, high=True, col='fabric_beige')
person(0, -6.05, 0.0, outfit='cloth_sage', skin='skin_a', hair='hair_a', seed=1, long_hair=True)
laptop(0.45, FL + 0.77, -5.3, -0.3)
mushroom_lamp(-0.65, FL + 0.77, -5.45)
binders(-0.2, FL + 0.77, -5.0, 0.0, 4)
for x in (-3.1, -2.1):
    tub_chair(x, -1.4, math.pi + (0.2 if x < -2.5 else -0.2))
cyl((-2.6, FL, -0.75), 0.3, 0.48, 'oak', n=20, cls='col')
pot(-2.6, -0.75, y=FL + 0.48, r=0.12, h=0.14, kind='flowers', seed=5)
emblem('z', (0, FL + 3.0, T1Z + W + 0.012), 0.45, 0.025, 'bronze')
shelves(3.4, T1Z + W + 0.2, 0.0, w=2.4, h=2.4, seed=3, rows=4)
shelves(-3.4, T1Z + W + 0.2, 0.0, w=2.4, h=2.4, seed=4, rows=4)
pot(4.4, -1.2, kind='plant', tree_h=1.3, seed=9)
sector(0, -3.4, 0.0, 1.6, -math.pi, math.pi, FL, FL + 0.01, 'fabric_sage', 48, 'nc', 0)
for (x, z) in ((-2.5, -2.5), (2.5, -2.5), (-2.5, -6.0), (2.5, -6.0)):
    downlight(x, FL + T1H, z)
light('omni', (0, FL + 3.4, -4.0), 1.5, 8.0)
# gravel path, lamp posts, beds, trees
bx(-1.4, 1.4, -0.1, 0.02, 2.3, 30.0, 'gravel', 'col', 0)
for z in (8.0, 20.0):
    lamp_post(2.2, z, h=3.4)
flowerbed(-5.5, -2.0, 0.8, 3.0, 11, density=1.2)
flowerbed(2.6, 5.5, 0.8, 3.0, 12, density=1.2)
tree(-9.0, 4.0, 7.0, 501)
tree(9.5, 2.0, 6.5, 502)

# ================================================================== TIER 2: Town Office
group('T2')
T2X, T2Z, T2H = 10.6, -10.4, 4.8
bx(-T2X - 0.1, T2X + 0.1, 0.0, FL - 0.02, T2Z - 0.1, 0.0, 'limestone_plain', sh=0.02)
bx(-T2X + W, T2X - W, FL - 0.02, FL, T2Z + W, -0.02, 'cream_floor', sh=0)
wall('x', -W, 0.0, -T2X, T2X, FL, FL + T2H,
     [(-1.9, 1.9, FL, FL + 3.5, 'open'),
      (-9.2, -7.2, FL + 0.6, FL + 3.4, 'win', 3), (-6.0, -4.0, FL + 0.6, FL + 3.4, 'win', 3),
      (4.0, 6.0, FL + 0.6, FL + 3.4, 'win', 3), (7.2, 9.2, FL + 0.6, FL + 3.4, 'win', 3)], inner='plaster', inner_side=-1)
wall('x', T2Z, T2Z + W, -T2X, T2X, FL, FL + T2H, [(-8.4, -6.4, FL + 0.9, FL + 3.4, 'win'), (6.4, 8.4, FL + 0.9, FL + 3.4, 'win')],
     inner='plaster', inner_side=1)
for s in (-1, 1):
    t0, t1 = (T2X - W, T2X) if s > 0 else (-T2X, -T2X + W)
    wall('z', t0, t1, T2Z, 0.0, FL, FL + T2H, [(-7.4, -4.6, FL + 0.9, FL + 3.4, 'win'), (-3.6, -0.8, FL + 0.9, FL + 3.4, 'win')],
         inner='plaster', inner_side=-s)
bx(-T2X, T2X, FL + T2H, FL + T2H + 0.35, T2Z, 0.0, 'plaster', 'col', 0)
bx(-T2X - 0.15, T2X + 0.15, FL + T2H + 0.35, FL + T2H + 0.8, T2Z - 0.15, 0.15, 'limestone', 'col', 0.05)
cornice(-T2X - 0.15, T2X + 0.15, T2Z - 0.15, 0.15, FL + T2H + 0.8)
for (qx, qz, sx_, sz_) in ((-T2X, 0.0, -1, 1), (T2X, 0.0, 1, 1), (-T2X, T2Z, -1, -1), (T2X, T2Z, 1, -1)):
    quoins(qx, qz, sx_, sz_, FL + 0.02, FL + T2H + 0.3, la=0.55, lb=0.36)
base_course(-T2X - 0.1, T2X + 0.1, T2Z - 0.1, 0.0, skip=('s',))
for s_ in (-1, 1):
    bx(min(s_ * (T2X + 0.24), s_ * 3.3), max(s_ * (T2X + 0.24), s_ * 3.3), 0.0, FL, -0.3, 0.14, 'limestone_plain', 'nc', 0.08)
bx(-T2X + W, T2X - W, FL + T2H - 0.01, FL + T2H, T2Z + W, -W, 'plaster', 'nc', 0)
# the deep centre canopy on two limestone piers, raised above the parapet
CAN_Z = 3.0
for s in (-1, 1):
    bx(s * 2.6 - 0.45, s * 2.6 + 0.45, FL, FL + 4.4, CAN_Z - 0.9, CAN_Z, 'limestone', 'col', 0.09)
    bx(s * 2.6 - 0.6, s * 2.6 + 0.6, FL, FL + 0.7, CAN_Z - 1.05, CAN_Z + 0.15, 'trim', 'nc', 0.08)
    bx(s * 2.6 - 0.58, s * 2.6 + 0.58, FL + 3.95, FL + 4.4, CAN_Z - 1.03, CAN_Z + 0.13, 'trim', 'nc', 0.08)
bx(-3.3, 3.3, FL + 4.4, FL + 5.9, -0.2, CAN_Z + 0.1, 'limestone', 'col', 0.08)
bx(-3.5, 3.5, FL + 5.75, FL + 6.15, -0.4, CAN_Z + 0.3, 'trim', 'nc', 0.12)
x = -2.1
while x < 2.15:
    bx(x - 0.05, x + 0.05, FL + 4.32, FL + 4.4, 0.0, CAN_Z - 0.05, 'oak', 'nc', 0)
    x += 0.15
for (xx, zz) in ((-1.2, 0.9), (1.2, 0.9), (-1.2, 2.2), (1.2, 2.2)):
    downlight(xx, FL + 4.32, zz)
light('omni', (0, FL + 3.6, 1.5), 1.0, 6.0, 'ffd8a0')
bx(-3.3, 3.3, 0.0, FL, 0.0, CAN_Z, 'limestone_plain', 'col', 0.01)
bx(-3.3, 3.3, FL - 0.02, FL + 0.001, 0.0, CAN_Z, 'cream_floor', 'nc', 0)
for s in (-1, 1):
    window('x', min(s * 0.95, s * 1.9), max(s * 0.95, s * 1.9), FL, FL + 2.7, -0.3, -0.1, panes=1, sill=False)
window('x', -1.9, 1.9, FL + 2.7, FL + 3.5, -0.3, -0.1, panes=3, sill=False)
door_pair('t2front', -0.95, 0.95, FL, FL + 2.7, -0.2, 'T2')
banner(-2.6, CAN_Z + 0.06, FL + 3.9, 0.0, h=2.2, w=0.7)
banner(2.6, CAN_Z + 0.06, FL + 3.9, 0.0, h=2.2, w=0.7)
for s in (-1, 1):
    pot(s * 4.0, CAN_Z + 0.8, y=0.0, r=0.36, h=0.7, kind='plant', tree_h=1.1, seed=20 + s)
steps(-3.3, 3.3, CAN_Z, n=4, grp='T2')
# interior: central counter, mayor's room (west), commissioner workroom (east), glazed partitions
prism(rounded_rect(0, -5.6, 1.6, 0.4, 0.3), FL + 0.1, FL + 1.05, 'oak', 'col', 0.015)
prism(rounded_rect(0, -5.6, 1.5, 0.32, 0.25), FL, FL + 0.1, 'light_warm', 'nc', 0)
prism(rounded_rect(0, -5.6, 1.7, 0.48, 0.34), FL + 1.05, FL + 1.1, 'ivory', 'col', 0.01)
task_chair(0, -6.5, 0.0)
person(0, -6.45, 0.0, outfit='cloth_cream', skin='skin_b', hair='hair_b', seed=4)
laptop(0.6, FL + 1.1, -5.65, -0.25)
emblem('z', (0, FL + 3.2, T2Z + W + 0.012), 0.5, 0.025, 'bronze')
for s in (-1, 1):
    xp = s * 3.6
    for (z0, z1) in ((T2Z + W, -6.3), (-4.6, -W)):
        bx(xp - 0.03, xp + 0.03, FL, FL + 3.1, z0, z1, 'glass', 'col', 0)
        n = max(1, int((z1 - z0) / 1.1))
        for k in range(n + 1):
            zz = z0 + (z1 - z0) * k / n
            bx(xp - 0.04, xp + 0.04, FL, FL + 3.1, zz - 0.03, zz + 0.03, 'bronze', 'nc', 0)
    bx(xp - 0.05, xp + 0.05, FL + 3.1, FL + T2H, T2Z + W, -W, 'plaster', 'col', 0.01)
    bx(xp - 0.06, xp + 0.06, FL + 3.1, FL + 3.16, T2Z + W, -W, 'bronze', 'nc', 0)
# mayor's room
desk_glow(-7.0, -6.2, math.pi / 2, w=1.9, d=0.85)
task_chair(-7.9, -6.2, math.pi / 2, high=True, col='fabric_beige')
mushroom_lamp(-6.8, FL + 0.77, -6.9)
laptop(-7.05, FL + 0.77, -5.8, math.pi / 2 - 0.3)
for z in (-6.9, -5.5):
    side_chair(-5.8, z, -math.pi / 2)
shelves(-T2X + W + 0.2, -8.8, math.pi / 2, w=2.2, h=2.5, seed=5, rows=4)
banner(-8.6, T2Z + W + 0.1, FL + 3.6, 0.0, h=2.2, w=0.65)
# commissioner workroom
desk_glow(7.0, -6.6, 0.0, w=1.8, d=0.8)
task_chair(7.0, -7.4, 0.0)
person(7.0, -7.35, 0.0, outfit='cloth_navy', skin='skin_c', hair='hair_b', seed=6)
laptop(7.45, FL + 0.77, -6.55, -0.35)
mushroom_lamp(6.4, FL + 0.77, -6.75)
display('z', (7.0, FL + 2.5, T2Z + W + 0.012), 1.5, 1.0, 0)
tub_chair(8.7, -4.6, -2.4)
bx(5.0, 9.2, FL, FL + 0.7, T2Z + W, T2Z + W + 0.5, 'oak', 'col', 0.015)
pot(9.6, -1.4, kind='plant', tree_h=1.3, seed=31)
pot(-9.6, -1.4, kind='olive', tree_h=1.6, seed=32)
for x in (-5.0, 5.0):
    bx(x - 0.9, x + 0.9, FL, FL + 0.44, -1.3, -0.8, 'oak', 'col', 0.02)
    bx(x - 0.85, x + 0.85, FL + 0.44, FL + 0.52, -1.28, -0.82, 'fabric_sage', 'nc', 0.02)
for (xx, zz) in ((-7.0, -3.0), (-7.0, -7.5), (0.0, -3.0), (0.0, -7.5), (7.0, -3.0), (7.0, -7.5)):
    downlight(xx, FL + T2H, zz)
light('omni', (0, FL + 3.5, -3.5), 1.2, 8.0)
light('omni', (-7.0, FL + 3.5, -5.5), 0.9, 6.0)
light('omni', (7.0, FL + 3.5, -5.5), 0.9, 6.0)
# forecourt
bx(-12.0, 12.0, -0.1, 0.02, CAN_Z + 1.4, 14.0, 'paving', 'col', 0)
bx(-3.0, 3.0, -0.1, 0.02, 14.0, 30.0, 'paving', 'col', 0)
for s in (-1, 1):
    bx(s * 8.0 - 2.4, s * 8.0 + 2.4, 0.0, 0.5, 6.0, 8.4, 'limestone_plain', 'col', 0.03)
    flowerbed(s * 8.0 - 2.2, s * 8.0 + 2.2, 6.2, 8.2, 40 + s, density=2.0, y=0.3)
    for z in (10.0, 20.0):
        lamp_post(s * 4.0, z)
    bench(s * 6.0, 11.5, math.pi)
    tree(s * 14.0, 6.0, 7.0, 520 + s)
    tree(s * 16.0, -6.0, 7.5, 530 + s)

# ================================================================== TIER 3+: the Civic Loggia core
group('T345')
GZ = 0.0              # glazing line
LZ = 3.2              # loggia front (piers, beam)
SIDE_LOG = -4.0       # side loggias reach back to here
GX = CX - 1.4         # glazing line of the side loggias (x = +-13.6)
bx(-CX, CX, 0.0, FL - 0.02, ZN, LZ, 'limestone_plain', sh=0.02)
bx(-6.5, 6.5, FL - 0.02, FL, -9.4, GZ - 0.02, 'terrazzo', sh=0)
bx(-CX + W, CX - W, FL - 0.02, FL, ZN + W, -9.4, 'cream_floor', sh=0)
for s in (-1, 1):
    bx(min(s * 6.5, s * GX), max(s * 6.5, s * GX), FL - 0.02, FL, -9.4, GZ - 0.02, 'cream_floor', sh=0)
    bx(min(s * GX, s * (CX - W)), max(s * GX, s * (CX - W)), FL - 0.02, FL, -9.4, SIDE_LOG - 0.6, 'cream_floor', sh=0)
bx(-CX, CX, FL - 0.02, FL, GZ, LZ, 'cream_floor', 'col', 0)
for s in (-1, 1):
    bx(min(s * GX, s * CX), max(s * GX, s * CX), FL - 0.02, FL, SIDE_LOG - 0.6, GZ, 'cream_floor', 'col', 0)
# broad steps along the whole front and down both side loggias
for i in range(4):
    yt = FL - 0.15 * (i + 1)
    z0 = LZ + 0.5 * i
    bx(-CX - 0.5 * (i + 1), CX + 0.5 * (i + 1), 0.0, yt, z0, z0 + 0.5, 'limestone_plain', 'col', 0.015)
    for s in (-1, 1):
        x0 = s * (CX + 0.5 * i)
        bx(min(x0, x0 + s * 0.5), max(x0, x0 + s * 0.5), 0.0, yt, SIDE_LOG - 0.6 - 0.5 * (i + 1), LZ, 'limestone_plain', 'col', 0.015)
loft([[(-CX - 2.2, FL, LZ - 0.05), (CX + 2.2, FL, LZ - 0.05), (CX + 2.2, FL - 0.12, LZ - 0.05), (-CX - 2.2, FL - 0.12, LZ - 0.05)],
      [(-CX - 2.2, 0.0, LZ + 2.1), (CX + 2.2, 0.0, LZ + 2.1), (CX + 2.2, -0.12, LZ + 2.1), (-CX - 2.2, -0.12, LZ + 2.1)]], 'limestone', 'colonly', 0)
for s in (-1, 1):
    za, zb = SIDE_LOG - 0.6, LZ
    loft([[(s * (CX - 0.05), FL, za), (s * (CX - 0.05), FL, zb), (s * (CX - 0.05), FL - 0.12, zb), (s * (CX - 0.05), FL - 0.12, za)],
          [(s * (CX + 2.1), 0.0, za), (s * (CX + 2.1), 0.0, zb), (s * (CX + 2.1), -0.12, zb), (s * (CX + 2.1), -0.12, za)]], 'limestone', 'colonly', 0)

# loggia piers, beam, oak soffit
PIERS = [(-CX, -CX + 1.4)] + [(c - 0.5, c + 0.5) for c in (-11.0, -7.3, -3.5, 3.5, 7.3, 11.0)] + [(CX - 1.4, CX)]
def pier(x0, x1, z0, z1, y0=FL, y1=RB, grp=None):
    """Cartoon pier: soft round shaft, a fat cushion base and a chunky two-step capital."""
    bx(x0, x1, y0, y1, z0, z1, 'limestone', 'col', 0.1, grp)
    bx(x0 - 0.16, x1 + 0.16, y0, y0 + 0.62, z0 - 0.16, z1 + 0.16, 'trim', 'col', 0.1, grp)
    bx(x0 - 0.08, x1 + 0.08, y0 + 0.62, y0 + 0.82, z0 - 0.08, z1 + 0.08, 'trim', 'nc', 0.07, grp)
    bx(x0 - 0.07, x1 + 0.07, y1 - 0.62, y1 - 0.44, z0 - 0.07, z1 + 0.07, 'trim', 'nc', 0.07, grp)
    bx(x0 - 0.17, x1 + 0.17, y1 - 0.44, y1, z0 - 0.17, z1 + 0.17, 'trim', 'nc', 0.1, grp)


for (a, b) in PIERS:
    pier(a, b, LZ - 1.2, LZ)
bx(-CX, CX, RB, PAR, GZ - 0.4, LZ, 'limestone', 'col', 0.06)
bx(-CX - 0.12, CX + 0.12, RB, RB + 0.34, LZ - 0.05, LZ + 0.2, 'trim', 'nc', 0.07)
cornice(-CX, CX, ZN, LZ, PAR, big=1.35, inset=1.2)
mod = acc('nc', 0.05)
n = 32
for k in range(n + 1):
    xx = -CX + 0.25 + (2 * CX - 0.5) * k / n
    bx(xx - 0.12, xx + 0.12, PAR - 0.66, PAR - 0.28, LZ - 0.1, LZ + 0.34, 'trim', a=mod)
for s in (-1, 1):
    zz = LZ - 0.6
    while zz > ZN + 0.2:
        bx(min(s * (CX - 0.1), s * (CX + 0.34)), max(s * (CX - 0.1), s * (CX + 0.34)), PAR - 0.66, PAR - 0.28, zz - 0.12, zz + 0.12, 'trim', a=mod)
        zz -= 0.9
for s in (-1, 1):
    pier(min(s * CX, s * (CX - 1.4)), max(s * CX, s * (CX - 1.4)), SIDE_LOG - 0.6, SIDE_LOG)
    bx(min(s * (CX + 0.12), s * (CX - 0.05)), max(s * (CX + 0.12), s * (CX - 0.05)), RB, RB + 0.34, ZN - 0.12, LZ + 0.2, 'trim', 'nc', 0.07)
    bx(min(s * GX, s * CX), max(s * GX, s * CX), RB, PAR, SIDE_LOG - 0.6, GZ, 'limestone', 'col', 0.02)
x = -CX + 0.1
while x < CX - 0.05:
    bx(x - 0.07, x + 0.07, RB - 0.06, RB, GZ, LZ - 1.2, 'oak', 'nc', 0)
    x += 0.16
for s in (-1, 1):
    z = SIDE_LOG + 0.08
    while z < GZ:
        bx(min(s * GX, s * (CX - 0.05)), max(s * GX, s * (CX - 0.05)), RB - 0.06, RB, z - 0.07, z + 0.07, 'oak', 'nc', 0)
        z += 0.16
for xc in (-12.75, -9.15, -5.4, 5.4, 9.15, 12.75):
    for zz in (0.7, 1.5):
        downlight(xc - 0.6, RB - 0.06, zz)
        downlight(xc + 0.6, RB - 0.06, zz)
    light('omni', (xc, 6.5, 1.0), 0.7, 6.5, 'ffd8a2')
for s in (-1, 1):
    downlight(s * (CX - 0.7), RB - 0.06, -2.0)
    light('omni', (s * (CX - 0.7), 6.5, -2.0), 0.5, 5.5, 'ffd8a2')

# two-storey bronze glazing along the front, the slab line between
for s in (-1, 1):
    u0, u1 = (2.6, GX) if s > 0 else (-GX, -2.6)
    n = int(round((u1 - u0) / 0.95))
    for k in range(n):
        a = u0 + (u1 - u0) * k / n
        b = u0 + (u1 - u0) * (k + 1) / n
        window('x', a, b, FL, SLB - 0.05, GZ - 0.1, GZ + 0.1, panes=1, sill=False, transom=FL + 3.0)
        window('x', a, b, UL + 0.2, RB, GZ - 0.1, GZ + 0.1, panes=1, sill=False)
    bx(u0, u1, SLB - 0.05, UL + 0.2, GZ - 0.12, GZ + 0.05, 'limestone_plain', 'col', 0.01)
window('x', -2.6, 2.6, UL + 0.2, RB, GZ - 0.1, GZ + 0.1, panes=4, sill=False)
bx(-2.6, 2.6, SLB - 0.05, UL + 0.2, GZ - 0.12, GZ + 0.05, 'limestone_plain', 'col', 0.01)
for s in (-1, 1):
    t0, t1 = s * GX - 0.1, s * GX + 0.1
    for (a, b) in ((SIDE_LOG - 0.6, SIDE_LOG + 1.4), (SIDE_LOG + 1.4, GZ)):
        window('z', a, b, FL, SLB - 0.05, t0, t1, panes=1, sill=False, transom=FL + 3.0)
        window('z', a, b, UL + 0.2, RB, t0, t1, panes=1, sill=False)
    bx(min(t0, t1) - 0.02, max(t0, t1) + 0.02, SLB - 0.05, UL + 0.2, SIDE_LOG - 0.6, GZ, 'limestone_plain', 'col', 0.01)

# the portal: limestone frame, engraved lintel, oak soffit, ring light, bronze doors
PO_X, PO_IN, PO_Y, PO_LINT = 4.0, 2.6, 7.6, 5.5
PO_Z1 = LZ + 0.4
for s in (-1, 1):
    bx(min(s * PO_IN, s * PO_X), max(s * PO_IN, s * PO_X), FL, PO_Y, GZ, PO_Z1, 'limestone', 'col', 0.1)
lintel = acc('col', 0.06, name='T345__col__lintel')
bx(-PO_X, PO_X, PO_LINT, PO_Y, GZ, PO_Z1, 'limestone', a=lintel)
bx(-PO_X - 0.2, PO_X + 0.2, PO_Y - 0.12, PO_Y + 0.22, GZ - 0.2, PO_Z1 + 0.2, 'trim', 'nc', 0.08)
bx(-PO_X - 0.38, PO_X + 0.38, PO_Y + 0.22, PO_Y + 0.56, GZ - 0.38, PO_Z1 + 0.38, 'trim', 'col', 0.12)
for s in (-1, 1):
    bx(min(s * (PO_IN - 0.02), s * (PO_IN + 0.34)), max(s * (PO_IN - 0.02), s * (PO_IN + 0.34)), FL, PO_LINT,
       PO_Z1 - 0.1, PO_Z1 + 0.14, 'trim', 'nc', 0.07)
    bx(min(s * (PO_X - 0.05), s * (PO_X + 0.2)), max(s * (PO_X - 0.05), s * (PO_X + 0.2)), FL, FL + 0.7,
       GZ - 0.2, PO_Z1 + 0.2, 'trim', 'nc', 0.09)
bx(-PO_IN - 0.42, PO_IN + 0.42, PO_LINT - 0.02, PO_LINT + 0.34, PO_Z1 - 0.1, PO_Z1 + 0.18, 'trim', 'nc', 0.08)
lib.extrude([(-0.24, PO_LINT - 0.1), (0.24, PO_LINT - 0.1), (0.32, PO_LINT + 0.58), (-0.32, PO_LINT + 0.58)],
            'x', PO_Z1 - 0.1, PO_Z1 + 0.28, 'trim', 'nc', 0.06)
x = -PO_IN + 0.08
while x < PO_IN:
    bx(x - 0.06, x + 0.06, PO_LINT - 0.06, PO_LINT, GZ + 0.1, PO_Z1, 'oak', 'nc', 0)
    x += 0.15
ring_light(0, 1.7, 0.85, PO_LINT - 0.55, PO_LINT - 0.06)
light('omni', (0, PO_LINT - 0.9, 1.9), 1.0, 5.5, 'ffd6a0')
for s in (-1, 1):
    window('x', min(s * 1.4, s * PO_IN), max(s * 1.4, s * PO_IN), FL, FL + 3.3, GZ - 0.1, GZ + 0.1, panes=1, sill=False)
window('x', -PO_IN, PO_IN, FL + 3.3, PO_LINT, GZ - 0.1, GZ + 0.1, panes=4, sill=False)
door_pair('front', -1.4, 1.4, FL, FL + 3.3, GZ, 'T345')
bx(-1.6, 1.6, FL, FL + 0.012, GZ + 0.3, GZ + 1.8, 'fabric_beige', 'nc', 0)
for s in (-1, 1):
    banner(s * 4.55, PO_Z1 - 0.3, 6.6, 0.0, h=3.2, w=0.95)
    rod((s * 4.0, 6.65, PO_Z1 - 0.3), (s * 4.55, 6.65, PO_Z1 - 0.3), 0.02, 'bronze', 6)
for i, xc in enumerate((-12.75, -9.15, -5.4, 5.4, 9.15, 12.75)):
    pot(xc, 1.2, r=0.42, h=0.75, kind='olive', tree_h=2.6, seed=70 + i)
for s in (-1, 1):
    pot(s * (CX - 0.7), -2.0, r=0.4, h=0.7, kind='olive', tree_h=2.3, seed=80 + s)

# side facades: limestone grid, big bronze windows, oak slats over the rear bay
SW = [(-23.2, -19.6), (-18.4, -14.8), (-8.8, SIDE_LOG - 1.0)]
XH = (-12.0, -9.8)    # cross-hall bay: window in tier 3, door to the wing later
for s in (-1, 1):
    t0, t1 = (CX - W, CX) if s > 0 else (-CX, -CX + W)
    ops0 = [(a, b, FL + 0.8, SLB - 0.4, 'win', 3) for (a, b) in SW] + [(XH[0], XH[1], FL, SLB - 0.4, 'open')]
    ops1 = [(a, b, UL + 0.6, RB - 0.5, 'win', 3) for (a, b) in SW] + [(XH[0], XH[1], UL + 0.6, RB - 0.5, 'win', 2)]
    wall('z', t0, t1, ZN, SIDE_LOG - 0.6, FL, SLB, ops0, inner='plaster', inner_side=-s)
    wall('z', t0, t1, ZN, SIDE_LOG - 0.6, SLB, RB, ops1, inner='plaster', inner_side=-s)
    bx(t0, t1, RB, PAR, ZN, SIDE_LOG - 0.6, 'limestone', 'col', 0.02)
    bx(min(s * (CX - 0.05), s * (CX + 0.2)), max(s * (CX - 0.05), s * (CX + 0.2)), SLB - 0.12, UL + 0.18, ZN - 0.2, SIDE_LOG - 0.6, 'trim', 'nc', 0.07)
    for (yy0, yy1) in ((FL + 0.8, SLB - 0.4), (UL + 0.6, RB - 0.5)):
        z = -23.1
        while z < -19.7:
            xo = s * (CX + 0.02)
            bx(min(xo, xo + s * 0.12), max(xo, xo + s * 0.12), yy0, yy1, z - 0.04, z + 0.04, 'oak', 'nc', 0.005)
            z += 0.2
    g_win = 'T34' if s > 0 else 'T3'
    g_door = 'T5' if s > 0 else 'T45'
    window('z', XH[0], XH[1], FL + 0.8, SLB - 0.4, t0, t1, panes=2, grp=g_win)
    B3('z', XH[0], XH[1], FL, FL + 0.8, t0, t1, 'limestone', 'col', 0.01, g_win)
    window('z', XH[0], XH[1], FL + 3.2, SLB - 0.4, t0, t1, panes=2, grp=g_door, sill=False)
    door_pair('wing%d' % (s + 1), XH[0] + 0.1, XH[1] - 0.1, FL, FL + 3.2, (t0 + t1) / 2, g_door, axis='z')

# rear facade: ground windows, the corridor window, a garden door; upper ribbon windows
ops0 = [(a, a + 2.4, FL + 0.8, SLB - 0.4, 'win', 3) for a in (-13.6, -10.0, 7.6)]
ops0 += [(-1.2, 1.2, FL + 0.55, SLB - 0.4, 'win', 2), (11.0, 12.2, FL, FL + 2.5, 'open')]
ops1 = [(-13.6, -3.8, UL + 0.6, RB - 0.5, 'win', 7), (-3.0, 3.0, UL + 0.6, RB - 0.5, 'win', 4), (12.6, 14.0, UL + 0.6, RB - 0.5, 'win', 1)]
wall('x', ZN, ZN + W, -CX, CX, FL, SLB, ops0, inner='plaster', inner_side=1)
wall('x', ZN, ZN + W, -CX, CX, SLB, RB, ops1, inner='plaster', inner_side=1)
bx(-CX, CX, RB, PAR, ZN, ZN + W, 'limestone', 'col', 0.02)
bx(-CX - 0.2, CX + 0.2, SLB - 0.12, UL + 0.18, ZN - 0.2, ZN + 0.05, 'trim', 'nc', 0.07)
for s in (-1, 1):
    quoins(s * CX, ZN, s, -1, FL, RB + 0.2, la=0.8, lb=0.5, h=0.55)
    bx(min(s * (CX + 0.14), s * (CX - 0.3)), max(s * (CX + 0.14), s * (CX - 0.3)), 0.0, FL, ZN - 0.14, SIDE_LOG - 0.6, 'limestone_plain', 'nc', 0.08)
bx(-CX - 0.14, 10.4, 0.0, FL, ZN - 0.14, ZN + 0.3, 'limestone_plain', 'nc', 0.08)
bx(12.8, CX + 0.14, 0.0, FL, ZN - 0.14, ZN + 0.3, 'limestone_plain', 'nc', 0.08)
door_leaf('rear', 'L', 11.0, 12.2, FL, FL + 2.5, ZN + 0.165, ZN + 0.235, 'T345', 'oak', 'oak', swing='N')
steps(10.6, 12.6, ZN, n=4, grp='T345') if False else None
bx(10.6, 12.6, 0.0, FL, ZN - 1.2, ZN, 'limestone_plain', 'col', 0.015)
loft([[(10.6, FL, ZN - 1.15), (12.6, FL, ZN - 1.15), (12.6, FL - 0.12, ZN - 1.15), (10.6, FL - 0.12, ZN - 1.15)],
      [(10.6, 0.0, ZN - 3.0), (12.6, 0.0, ZN - 3.0), (12.6, -0.12, ZN - 3.0), (10.6, -0.12, ZN - 3.0)]], 'limestone', 'colonly', 0)
for i in range(3):
    bx(10.6, 12.6, 0.0, FL - 0.15 * (i + 1), ZN - 1.2 - 0.5 * (i + 1), ZN - 1.2 - 0.5 * i, 'limestone_plain', 'col', 0.015)
# roof
bx(-CX + W, CX - W, RB, RT, ZN + W, GZ - 0.4, 'plaster', 'col', 0)
bx(-CX + W, CX - W, RT, RT + 0.05, ZN + W, GZ - 0.4, 'gravel', 'nc', 0)
for s in (-1, 1):
    bx(min(s * GX, s * CX), max(s * GX, s * CX), RB, RT, SIDE_LOG - 0.6, GZ, 'plaster', 'col', 0)
for (x0, z0) in ((-8.0, -18.0), (6.0, -20.0)):
    bx(x0, x0 + 2.2, RT, RT + 0.9, z0, z0 + 1.2, 'metal_dark', 'nc', 0.02)

# ---------------------------------------------------------------- upper slab, atrium void
VX = 6.5
VZ = -9.0
bx(-CX + W, CX - W, SLB, UL - 0.02, ZN + W, VZ, 'plaster', 'col', 0)
for s in (-1, 1):
    bx(min(s * VX, s * GX), max(s * VX, s * GX), SLB, UL - 0.02, VZ, GZ - 0.12, 'plaster', 'col', 0)
    bx(min(s * GX, s * (CX - W)), max(s * GX, s * (CX - W)), SLB, UL - 0.02, VZ, SIDE_LOG - 0.6, 'plaster', 'col', 0)
bx(-CX + W, CX - W, UL - 0.02, UL, ZN + W, VZ, 'cream_floor', 'nc', 0)
for s in (-1, 1):
    bx(min(s * VX, s * GX), max(s * VX, s * GX), UL - 0.02, UL, VZ, GZ - 0.12, 'cream_floor', 'nc', 0)
    bx(min(s * GX, s * (CX - W)), max(s * GX, s * (CX - W)), UL - 0.02, UL, VZ, SIDE_LOG - 0.6, 'cream_floor', 'nc', 0)
# oak fascia band on the gallery edges
bx(-VX, VX, SLB - 0.25, UL + 0.04, VZ, VZ + 0.08, 'oak', 'col', 0.01)
for s in (-1, 1):
    bx(min(s * VX, s * (VX - 0.08)), max(s * VX, s * (VX - 0.08)), SLB - 0.25, UL + 0.04, VZ, GZ - 0.12, 'oak', 'col', 0.01)
# atrium ceiling: dropped plaster frame with a warm cove and downlights
for s in (-1, 1):
    bx(min(s * VX, s * (VX - 1.1)), max(s * VX, s * (VX - 1.1)), RB - 0.45, RB, VZ, GZ - 0.4, 'plaster', 'nc', 0.01)
    bx(min(s * (VX - 1.1), s * (VX - 1.13)), max(s * (VX - 1.1), s * (VX - 1.13)), RB - 0.25, RB - 0.2, VZ + 1.1, GZ - 1.5, 'light_warm', 'nc', 0)
bx(-VX, VX, RB - 0.45, RB, VZ, VZ + 1.1, 'plaster', 'nc', 0.01)
bx(-VX, VX, RB - 0.45, RB, GZ - 1.5, GZ - 0.4, 'plaster', 'nc', 0.01)
bx(-VX + 1.1, VX - 1.1, RB - 0.25, RB - 0.2, VZ + 1.1, VZ + 1.13, 'light_warm', 'nc', 0)
for xx in (-4.0, -1.3, 1.3, 4.0):
    for zz in (-6.5, -3.0):
        downlight(xx, RB, zz)
for s in (-1, 1):
    for zz in (-8.4, -5.0, -1.5):
        downlight(s * (VX - 0.55), RB - 0.45, zz)

# ---------------------------------------------------------------- lobby
FWZ = -9.4
bx(-3.2, 3.2, FL, RB - 0.45, FWZ, FWZ + 0.45, 'sage_marble', 'col', 0.02)
bx(-3.25, 3.25, FL, FL + 0.1, FWZ - 0.02, FWZ + 0.47, 'oak_dark', 'nc', 0.005)
light('spot', (0, RB - 0.6, -7.2), 2.4, 9.0, 'ffe2b8')
RZ = -7.4
prism(rounded_rect(0, RZ, 2.3, 0.42, 0.4, 8), FL + 0.1, FL + 1.08, 'ivory', 'col', 0.02)
prism(rounded_rect(0, RZ, 2.2, 0.34, 0.33, 8), FL, FL + 0.1, 'oak_dark', 'nc', 0)
prism(rounded_rect(0, RZ, 2.22, 0.36, 0.34, 8), FL + 0.06, FL + 0.08, 'light_warm', 'nc', 0)
prism(rounded_rect(0, RZ - 0.55, 2.1, 0.3, 0.2, 6), FL + 0.72, FL + 0.76, 'oak', 'nc', 0.008)
task_chair(-0.7, RZ - 0.95, 0.0, col='fabric_beige')
person(-0.7, RZ - 0.9, 0.0, outfit='cloth_sage', skin='skin_b', hair='hair_c', seed=11, long_hair=True)
laptop(0.6, FL + 0.76, RZ - 0.55, 0.0)
cyl((1.6, FL + 1.08, RZ + 0.1), 0.09, 0.2, 'ivory', n=14, r_top=0.06, cls='nc')
blob((1.6, FL + 1.38, RZ + 0.1), (0.16, 0.12, 0.16), 'flower_white', 1, 4, 0.2)
ring_light(0, RZ + 0.4, 1.9, 7.3, RB - 0.45, w=0.09)
light('omni', (0, 6.9, RZ + 0.4), 1.6, 9.0)
light('omni', (0, 7.5, -2.5), 2.0, 12.0)
light('omni', (0, 3.2, -3.0), 0.9, 7.0)
sector(0, -2.6, 1.6, 1.75, -math.pi, math.pi, FL, FL + 0.003, 'sage', 64, 'nc', 0)
for s in (-1, 1):
    bx(s * 4.6 - 0.18, s * 4.6 + 0.18, FL, FL + 1.7, -1.2, -1.1, 'bronze', 'col', 0.01)
    for k in range(3):
        bx(s * 4.6 - 0.12, s * 4.6 + 0.05, FL + 1.35 - k * 0.22, FL + 1.39 - k * 0.22, -1.1, -1.095, 'flower_cream', 'nc', 0)
    tub_chair(s * 4.4, -3.0, -s * 1.2)
    tub_chair(s * 5.6, -2.2, -s * 2.0 + math.pi)
    cyl((s * 5.2, FL, -3.2), 0.3, 0.4, 'oak', n=20, cls='col')
    prism(rounded_rect(s * 3.2, -0.9, 0.55, 0.32, 0.3, 6), FL + 0.08, FL + 0.44, 'fabric_sage', 'col', 0.04)
    pot(s * 6.0, -8.6, kind='plant', tree_h=1.5, seed=90 + s)

# ---------------------------------------------------------------- twin curved stairs (mirrored)
ST_CZ = VZ
R_IN, R_OUT = 4.35, 5.75
PH0 = -math.radians(70)
NSTEP = 27
RISE = (UL - FL) / NSTEP


def stair_pt(s, r, ph, y):
    return (s * r * math.cos(ph), y, ST_CZ - r * math.sin(ph))


def h_lin(ph):
    return FL + (UL - FL) * (ph - PH0) / (0 - PH0)


for s in (-1, 1):
    st = acc('col', 0.012, name='T345__col__stair%d' % (s + 1))
    stn = acc('nc', 0.008, name='T345__nc__stairtread%d' % (s + 1))
    for i in range(NSTEP):
        p0 = PH0 + (0 - PH0) * i / NSTEP
        p1 = PH0 + (0 - PH0) * (i + 1) / NSTEP
        yt = FL + RISE * (i + 1)
        n = 3
        for (pa, mat, y0, y1, aa) in ((p0, 'ivory', yt - RISE - 0.02, yt - 0.045, st), (p0 - (p1 - p0) * 0.1, 'oak', yt - 0.045, yt, stn)):
            outer = [stair_pt(s, R_OUT - 0.14, pa + (p1 - pa) * k / n, 0) for k in range(n + 1)]
            inner = [stair_pt(s, R_IN + 0.14, pa + (p1 - pa) * k / n, 0) for k in range(n + 1)]
            poly = [(p[0], p[2]) for p in outer] + [(p[0], p[2]) for p in reversed(inner)]
            if s < 0:
                poly = list(reversed(poly))
            prism(poly, y0, y1, mat, a=aa)
    N = 72
    body = []
    for k in range(N + 1):
        ph = PH0 + (0 - PH0) * k / N
        y = h_lin(ph)
        top, bot = y - 0.03, max(FL, y - 0.45)
        if k == 0:
            top, bot = FL + 0.01, FL
        body.append([stair_pt(s, R_IN + 0.14, ph, top), stair_pt(s, R_OUT - 0.14, ph, top),
                     stair_pt(s, R_OUT - 0.14, ph, bot), stair_pt(s, R_IN + 0.14, ph, bot)])
    loft(body, 'ivory', a=st)
    for (r0, r1) in ((R_IN, R_IN + 0.14), (R_OUT - 0.14, R_OUT)):
        strg, glas, rail = [], [], []
        for k in range(N + 1):
            ph = PH0 + (0 - PH0) * k / N
            y = h_lin(ph)
            yb = max(FL, y - 0.45)
            strg.append([stair_pt(s, r0, ph, yb), stair_pt(s, r1, ph, yb), stair_pt(s, r1, ph, y + 0.22), stair_pt(s, r0, ph, y + 0.22)])
            rm = (r0 + r1) / 2
            glas.append([stair_pt(s, rm - 0.012, ph, y + 0.22), stair_pt(s, rm + 0.012, ph, y + 0.22),
                         stair_pt(s, rm + 0.012, ph, y + 0.98), stair_pt(s, rm - 0.012, ph, y + 0.98)])
            rail.append([stair_pt(s, rm + 0.035 * math.cos(2 * math.pi * j / 8), ph, y + 1.01 + 0.035 * math.sin(2 * math.pi * j / 8)) for j in range(8)])
        loft(strg, 'ivory', a=st)
        loft(glas, 'glass', a=st)
        loft(rail, 'bronze', a=acc('nc', 'smooth', name='T345__nc__rails'))
    ramp = []
    for k in range(N + 1):
        ph = PH0 + (0 - PH0) * k / N
        y = h_lin(ph)
        ramp.append([stair_pt(s, R_IN + 0.14, ph, y), stair_pt(s, R_OUT - 0.14, ph, y),
                     stair_pt(s, R_OUT - 0.14, ph, y - 0.2), stair_pt(s, R_IN + 0.14, ph, y - 0.2)])
    loft(ramp, 'ivory', 'colonly', 0)


def glass_rail(x0, z0, x1, z1, y, grp=None):
    L = math.hypot(x1 - x0, z1 - z0)
    yaw = -math.atan2(z1 - z0, x1 - x0)
    c = ((x0 + x1) / 2, y, (z0 + z1) / 2)
    box((c[0], y + 0.53, c[2]), (L, 0.9, 0.024), 'glass', 'col', 0, yaw, grp)
    box((c[0], y + 1.02, c[2]), (L, 0.06, 0.06), 'bronze', 'col', 0.02, yaw, grp)
    box((c[0], y + 0.04, c[2]), (L, 0.08, 0.06), 'bronze', 'nc', 0, yaw, grp)


for s in (-1, 1):
    glass_rail(s * 3.2, VZ + 0.06, s * R_IN, VZ + 0.06, UL)
    glass_rail(s * R_OUT, VZ + 0.06, s * (VX - 0.06), VZ + 0.06, UL)
    glass_rail(s * (VX - 0.06), VZ + 0.3, s * (VX - 0.06), GZ - 0.2, UL)

# ---------------------------------------------------------------- ground side rooms (open offices)
for s in (-1, 1):
    xp = s * VX
    for (z0, z1) in ((-9.4, -6.8), (-5.2, GZ - 0.15)):
        bx(xp - 0.03, xp + 0.03, FL, FL + 3.4, z0, z1, 'glass', 'col', 0)
        n = max(1, int((z1 - z0) / 1.25))
        for k in range(n + 1):
            zz = z0 + (z1 - z0) * k / n
            bx(xp - 0.05, xp + 0.05, FL, FL + 3.4, zz - 0.035, zz + 0.035, 'oak', 'nc', 0.008)
        bx(xp - 0.06, xp + 0.06, FL, FL + 0.1, z0, z1, 'oak', 'nc', 0.005)
    bx(xp - 0.06, xp + 0.06, FL + 3.4, SLB, -9.4, GZ - 0.15, 'plaster', 'col', 0.01)
    bx(xp - 0.07, xp + 0.07, FL + 3.4, FL + 3.48, -9.4, GZ - 0.15, 'oak', 'nc', 0.005)
    wall('x', -9.8, -9.4, min(s * VX, s * (CX - W)), max(s * VX, s * (CX - W)), FL, SLB,
         [(min(s * 9.4, s * 10.8), max(s * 9.4, s * 10.8), FL, FL + 2.6, 'open')], mat='plaster')
    for (xx, zz) in ((s * 8.6, -2.8), (s * 11.4, -2.8)):
        desk_glow(xx, zz, 0.0, w=1.5, d=0.75)
        task_chair(xx, zz - 0.75, 0.0)
        mushroom_lamp(xx - 0.45, FL + 0.77, zz - 0.1)
        laptop(xx + 0.25, FL + 0.77, zz - 0.05, 0.0)
    person(s * 8.6, -3.5, 0.0, outfit='cloth_cream' if s > 0 else 'cloth_rust', skin='skin_c' if s > 0 else 'skin_a',
           hair='hair_b' if s > 0 else 'hair_d', seed=20 + s)
    prism(rounded_rect(s * 10.0, -7.0, 1.3, 0.6, 0.5, 8), FL + 0.72, FL + 0.77, 'oak', 'col', 0.01)
    cyl((s * 10.0, FL, -7.0), 0.1, 0.72, 'bronze', n=10, cls='col')
    for (dx, dz, yaw) in ((-0.8, 0.85, math.pi), (0.8, 0.85, math.pi), (-0.8, -0.85, 0.0), (0.8, -0.85, 0.0)):
        side_chair(s * 10.0 + dx, -7.0 + dz, yaw)
    shelves(s * (CX - W - 0.2), -6.6, -s * math.pi / 2, w=2.6, h=2.6, seed=100 + s, rows=5)
    pot(s * 12.8, -0.8, kind='plant', tree_h=1.4, seed=105 + s)
    for (xx, zz) in ((s * 8.5, -1.5), (s * 11.5, -1.5), (s * 8.5, -5.5), (s * 11.5, -5.5), (s * 10.0, -8.5)):
        downlight(xx, SLB, zz)
    light('omni', (s * 10.0, 3.6, -3.5), 1.0, 7.5)
    light('omni', (s * 10.0, 3.6, -7.5), 0.6, 5.0)

# ---------------------------------------------------------------- cross hall and commissioner corridor
CH = (-12.0, -9.8)
CORR_X = 1.3
wall('x', CH[0] - 0.4, CH[0], -CX + W, CX - W, FL, SLB,
     [(-CORR_X, CORR_X, FL, SLB, 'open'), (-9.6, -8.4, FL, FL + 2.4, 'open'), (8.4, 9.6, FL, FL + 2.4, 'open')], mat='plaster')
for x in (-9.0, 9.0):
    door_leaf('staff%d' % (1 if x > 0 else 0), 'L', x - 0.6, x + 0.6, FL, FL + 2.4, CH[0] - 0.235, CH[0] - 0.165, 'T345', 'oak', 'oak', swing='N')
    bx(x - 0.68, x + 0.68, FL + 2.4, FL + 2.48, CH[0] - 0.42, CH[0] + 0.02, 'oak', 'nc', 0)
for xx in (-12.0, -6.0, 0.0, 6.0, 12.0):
    downlight(xx, SLB, (CH[0] + CH[1]) / 2, energy=0.45 if xx in (-6.0, 6.0) else 0.0, rng=5.0)
for s in (-1, 1):
    bx(s * 3.4 - 1.0, s * 3.4 + 1.0, FL, FL + 0.44, CH[0] + 0.02, CH[0] + 0.55, 'oak', 'col', 0.02)
    bx(s * 3.4 - 0.95, s * 3.4 + 0.95, FL + 0.44, FL + 0.52, CH[0] + 0.05, CH[0] + 0.52, 'fabric_sage', 'nc', 0.03)
    bx(s * 3.4 - 1.0, s * 3.4 + 1.0, FL + 0.52, FL + 1.1, CH[0] + 0.0, CH[0] + 0.1, 'fabric_sage', 'nc', 0.03)

OFF_W = 3.7
OFFICES = [('Planning', -1, 0, 0), ('Public Works', -1, 1, 2), ('Environment', -1, 2, 5),
           ('Finance', 1, 0, 1), ('Community', 1, 1, 3), ('Economy', 1, 2, 4)]
OUTFITS = [('cloth_sage', 'skin_a', 'hair_a', True), ('cloth_navy', 'skin_b', 'hair_b', False), ('cloth_ochre', 'skin_c', 'hair_b', True),
           ('cloth_cream', 'skin_a', 'hair_d', False), ('cloth_rust', 'skin_b', 'hair_c', True), ('cloth_sage', 'skin_c', 'hair_b', False)]
CZ0 = CH[0] - 0.4
OX0, OX1 = 1.45, 6.2
for s in (-1, 1):
    bx(min(s * CORR_X, s * (CORR_X - 0.25)), max(s * CORR_X, s * (CORR_X - 0.25)), SLB - 0.3, SLB, ZN + W, CZ0, 'plaster', 'nc', 0.005)
    bx(min(s * (CORR_X - 0.25), s * (CORR_X - 0.27)), max(s * (CORR_X - 0.25), s * (CORR_X - 0.27)), SLB - 0.2, SLB - 0.16, ZN + W + 0.3, CZ0 - 0.2, 'light_warm', 'nc', 0)
for k in range(4):
    downlight(0, SLB, CZ0 - 1.6 - k * 3.0, energy=0.5 if k % 2 == 0 else 0.0, rng=5.0)
for k, (dept, s, slot, disp) in enumerate(OFFICES):
    z1 = CZ0 - 0.15 - slot * (OFF_W + 0.15)
    z0 = z1 - OFF_W
    lo, hi = min(s * OX0, s * OX1), max(s * OX0, s * OX1)
    bx(lo - (0.0 if s > 0 else 0.15), hi + (0.15 if s > 0 else 0.0), FL, SLB, z0 - 0.15, z0, 'plaster', 'col', 0.01)
    if slot == 0:
        bx(lo, hi, FL, SLB, z1, z1 + 0.15, 'plaster', 'col', 0.01)
    xo = s * (OX1 + 0.075)
    bx(xo - 0.075, xo + 0.075, FL, SLB, z0 - 0.15, z1 + 0.15, 'plaster', 'col', 0.01)
    # glazed bronze frontage on the corridor and an open glass door
    xf = s * (CORR_X + 0.075)
    dz0, dz1 = z1 - 1.15, z1 - 0.15
    bx(xf - 0.03, xf + 0.03, FL, FL + 2.7, z0, dz0, 'glass', 'col', 0)
    for zz in (z0 + 0.03, dz0, z0 + (dz0 - z0) / 2):
        bx(xf - 0.05, xf + 0.05, FL, FL + 2.7, zz - 0.03, zz + 0.03, 'bronze', 'nc', 0)
    bx(xf - 0.06, xf + 0.06, FL + 2.7, SLB, z0 - 0.15, z1 + 0.15, 'plaster', 'col', 0.01)
    bx(xf - 0.07, xf + 0.07, FL + 2.68, FL + 2.76, z0, z1, 'bronze', 'nc', 0)
    bx(xf - 0.05, xf + 0.05, FL, FL + 2.7, dz1, z1 + 0.15, 'bronze', 'col', 0)
    dx0 = s * (CORR_X + 0.15)
    bx(min(dx0, dx0 + s * 0.95), max(dx0, dx0 + s * 0.95), FL + 0.02, FL + 2.64, dz1 - 0.06, dz1 - 0.02, 'glass', 'nc', 0)
    bx(min(dx0, dx0 + s * 0.95), max(dx0, dx0 + s * 0.95), FL + 0.02, FL + 0.12, dz1 - 0.07, dz1 - 0.01, 'bronze', 'nc', 0)
    bx(min(dx0, dx0 + s * 0.95), max(dx0, dx0 + s * 0.95), FL + 2.56, FL + 2.64, dz1 - 0.07, dz1 - 0.01, 'bronze', 'nc', 0)
    rod((dx0 + s * 0.85, FL + 0.8, dz1 - 0.12), (dx0 + s * 0.85, FL + 1.8, dz1 - 0.12), 0.015, 'bronze_light', 6)
    npx = s * CORR_X
    bx(min(npx, npx - s * 0.015), max(npx, npx - s * 0.015), FL + 1.45, FL + 1.65, z0 + 0.4, z0 + 0.9, 'bronze_light', 'nc', 0.004)
    # desk faces the entrance; laptop and lamp offset
    dxc = s * 4.3
    yaw_desk = -s * math.pi / 2
    zc = (z0 + z1) / 2 - 0.3
    desk_glow(dxc, zc, yaw_desk, w=1.7, d=0.8)
    cx_ = dxc + s * 0.78
    task_chair(cx_, zc, yaw_desk)
    o = OUTFITS[k]
    person(cx_, zc, yaw_desk, outfit=o[0], skin=o[1], hair=o[2], seed=40 + k, long_hair=o[3])
    lx, lz = lib.rot_y(0.45, 0.05, yaw_desk)
    laptop(dxc + lx, FL + 0.77, zc + lz, yaw_desk + 0.35 * s)
    lx, lz = lib.rot_y(-0.62, -0.1, yaw_desk)
    mushroom_lamp(dxc + lx, FL + 0.77, zc + lz)
    tub_chair(s * 2.7, z0 + 0.8, -s * math.pi / 2 - s * 0.5)
    xb_ = s * (OX1 - 0.22)
    bx(min(xb_ - s * 0.22, xb_ + s * 0.2), max(xb_ - s * 0.22, xb_ + s * 0.2), FL, FL + 0.75, z0 + 0.3, z1 - 0.3, 'oak', 'col', 0.015)
    display('x', (s * OX1, FL + 2.05, (z0 + z1) / 2), 1.5, 1.0, disp, facing=-s)
    pot(s * (OX1 - 0.4), z1 - 0.45, r=0.22, h=0.4, kind='plant', tree_h=0.7, seed=120 + k)
    sector(dxc - s * 0.6, zc, 0.0, 1.0, -math.pi, math.pi, FL, FL + 0.01, 'fabric_beige', 32, 'nc', 0)
    for zz in (z0 + 1.0, z1 - 1.0):
        downlight(s * 3.8, SLB, zz)
    light('omni', (s * 3.8, 3.5, (z0 + z1) / 2), 0.8, 5.0)
bx(-1.3, 1.3, FL, FL + 0.5, ZN + W, ZN + W + 0.55, 'ivory', 'col', 0.02)
pot(-0.55, ZN + W + 0.3, y=FL + 0.5, r=0.26, h=0.4, kind='olive', tree_h=1.4, seed=130)
pot(0.6, ZN + W + 0.3, y=FL + 0.5, r=0.2, h=0.32, kind='plant', tree_h=0.5, seed=131)

# ---------------------------------------------------------------- back corner staff rooms
for s in (-1, 1):
    bx(min(s * (OX1 + 0.15), s * (OX1 + 0.35)), max(s * (OX1 + 0.15), s * (OX1 + 0.35)), FL, SLB, ZN + W, CZ0, 'plaster', 'col', 0.01)
    for zz in (-15.0, -18.6):
        bx(s * 10.0 - 1.2, s * 10.0 + 1.2, FL, FL + 0.74, zz - 0.4, zz + 0.4, 'oak', 'col', 0.015)
        for dz in (-0.75, 0.75):
            task_chair(s * 10.0, zz + dz, 0.0 if dz < 0 else math.pi)
        downlight(s * 10.0, SLB, zz)
    shelves(s * 10.0, ZN + W + 0.2, 0.0, w=4.0, h=2.6, seed=140 + s) if s < 0 else None
    light('omni', (s * 10.5, 3.5, -18.0), 0.7, 7.0)

# ================================================================== upper floor
MS_Z = -12.6


def glazed_front(z, x0, x1, gaps, y0=UL, y1=RB, grp=None):
    cuts = sorted([x0, x1] + [g[0] for g in gaps] + [g[1] for g in gaps])
    for i in range(len(cuts) - 1):
        a, b = cuts[i], cuts[i + 1]
        mid = (a + b) / 2
        if any(g[0] <= mid <= g[1] for g in gaps) or b - a < 0.01:
            continue
        bx(a, b, y0, y0 + 3.0, z - 0.02, z + 0.02, 'glass', 'col', 0, grp)
        n = max(1, int((b - a) / 1.3))
        for k in range(n + 1):
            xx = a + (b - a) * k / n
            bx(xx - 0.04, xx + 0.04, y0, y0 + 3.0, z - 0.05, z + 0.05, 'bronze', 'nc', 0, grp)
    bx(x0, x1, y0 + 3.0, y1, z - 0.08, z + 0.08, 'plaster', 'col', 0.01, grp)
    bx(x0, x1, y0 + 2.97, y0 + 3.05, z - 0.09, z + 0.09, 'bronze', 'nc', 0, grp)
    for g in gaps:
        for gx in g[:2]:
            bx(gx - 0.05, gx + 0.05, y0, y0 + 3.0, z - 0.08, z + 0.08, 'bronze', 'nc', 0, grp)


glazed_front(MS_Z, -CX + W, CX - W, [(-9.6, -8.4), (-0.6, 0.6), (7.4, 9.4)])
door_pair('mayor', 7.4, 9.4, UL, UL + 2.95, MS_Z, 'T345')
for x in (-3.4, 3.4):
    bx(x - 0.1, x + 0.1, UL, RB, ZN + W, MS_Z - 0.08, 'plaster', 'col', 0.01)
for xx in (-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0):
    downlight(xx, RB, (MS_Z + VZ) / 2, energy=0.5 if xx in (-8.0, 0.0, 8.0) else 0.0, rng=5.5)

# ---------------------------------------------------------------- the mayor's NE corner suite
MX0, MX1 = 3.5, CX - W
MZ0 = ZN + W
MCX = 9.0
marble = acc('col', 0.01, name='T345__col__marblewall')
bx(MCX - 3.0, MCX + 3.0, UL, RB, MZ0, MZ0 + 0.2, 'marble', a=marble)
bx(MCX - 3.0, MCX + 3.0, RB - 0.3, RB - 0.27, MZ0 + 0.2, MZ0 + 0.45, 'light_warm', 'nc', 0)
bx(MCX - 3.05, MCX + 3.05, UL, UL + 0.08, MZ0, MZ0 + 0.24, 'oak_dark', 'nc', 0.004)
light('spot', (MCX, RB - 0.3, MZ0 + 1.6), 2.6, 7.0, 'ffe0b4')
for s in (-1, 1):
    px = MCX + s * 3.6
    pz = MZ0 + 0.6
    cyl((px, UL, pz), 0.18, 0.05, 'bronze_light', n=20, cls='nc')
    rod((px, UL, pz), (px, UL + 3.0, pz), 0.022, 'bronze_light', 10)
    blob((px, UL + 3.05, pz), (0.05, 0.08, 0.05), 'bronze_light', 1, 2, 0.0)
    rings = []
    for k in range(10):
        t = k / 9
        y = UL + 2.95 - 2.1 * t
        rad = 0.05 + 0.16 * math.sin(math.pi * min(1, t * 1.2)) * (1 - 0.3 * t)
        rings.append([(px + rad * math.cos(2 * math.pi * j / 10) * (1.0 + 0.25 * math.sin(j * 2.0 + k)), y,
                       pz + rad * math.sin(2 * math.pi * j / 10)) for j in range(10)])
    loft(rings, 'sage', a=acc('nc', 'smooth'))
DZ = -19.4
desk_glow(MCX, DZ, 0.0, w=2.6, d=1.0, y=UL)
task_chair(MCX, DZ - 0.95, 0.0, y=UL, col='fabric_beige', high=True)
DY = UL + 0.77
box((MCX + 0.6, DY + 0.33, DZ + 0.25), (0.7, 0.42, 0.02), 'metal_dark', 'nc', 0.006, -0.3)
box((MCX + 0.6, DY + 0.33, DZ + 0.238), (0.66, 0.38, 0.004), 'screen', 'nc', 0, -0.3)
box((MCX + 0.6, DY + 0.08, DZ + 0.28), (0.05, 0.16, 0.04), 'steel', 'nc', 0, -0.3)
box((MCX + 0.6, DY + 0.005, DZ + 0.28), (0.22, 0.01, 0.16), 'steel', 'nc', 0.003, -0.3)
mushroom_lamp(MCX - 1.0, DY, DZ + 0.2)
binders(MCX - 0.4, DY, DZ + 0.25, 0.0, 5)
box((MCX + 0.05, DY + 0.006, DZ - 0.15), (0.32, 0.012, 0.23), 'paper', 'nc', 0.002, 0.08)
rod((MCX + 0.3, DY + 0.01, DZ - 0.2), (MCX + 0.42, DY + 0.01, DZ - 0.09), 0.006, 'bronze_light', 6)
for s in (-1, 1):
    tub_chair(MCX + s * 0.75, DZ + 1.35, math.pi + s * 0.12, y=UL, fabric='fabric_cream')
prism(rounded_rect(MCX, DZ + 0.4, 2.6, 1.8, 0.4, 6), UL, UL + 0.012, 'fabric_sage', 'nc', 0)
prism(rounded_rect(MCX, DZ + 0.4, 2.45, 1.65, 0.35, 6), UL + 0.012, UL + 0.014, 'fabric_beige', 'nc', 0)
shelves(MX0 + 0.3, -20.6, math.pi / 2, w=3.8, h=2.8, y=UL, seed=151, rows=5)
bx(MX1 - 0.45, MX1, UL, UL + 0.75, -23.1, -14.9, 'oak', 'col', 0.015)
for zz in (-22.6, -21.2, -17.6, -16.2):
    binders(MX1 - 0.22, UL + 0.75, zz, math.pi / 2, 5)
tub_chair(13.2, -14.4, -2.2, y=UL)
tub_chair(11.6, -13.8, math.pi + 0.2, y=UL)
cyl((12.5, UL, -14.6), 0.42, 0.45, 'oak', n=24, cls='col')
pot(12.5, -14.6, y=UL + 0.45, r=0.11, h=0.16, kind='flowers', seed=160)
pot(MX0 + 0.5, -13.3, y=UL, kind='olive', tree_h=2.0, seed=161)
pot(MX1 - 0.5, -23.4, y=UL, kind='plant', tree_h=1.6, seed=162)
ring_light(MCX, DZ + 0.2, 1.6, RB - 0.7, RB)
light('omni', (MCX, RB - 1.2, DZ + 0.2), 1.4, 8.0)
light('omni', (12.0, RB - 1.5, -14.5), 0.6, 5.0)
for (xx, zz) in ((MX0 + 1.0, -14.0), (MX1 - 1.0, -22.5), (MX0 + 1.0, -22.5)):
    downlight(xx, RB, zz)
for x in (4.8, 5.9, 10.8, 11.9):
    tub_chair(x, MS_Z + 0.75, 0.0, y=UL)
cyl((13.0, UL, MS_Z + 0.75), 0.3, 0.5, 'oak', n=20, cls='col')
pot(13.0, MS_Z + 0.75, y=UL + 0.5, r=0.1, h=0.14, kind='flowers', seed=170)

# ---------------------------------------------------------------- upper NW: commissioners' meeting room
MRX = -9.0
prism(rounded_rect(MRX, -18.4, 2.4, 0.9, 0.6, 8), UL + 0.72, UL + 0.77, 'oak', 'col', 0.012)
for xx in (MRX - 1.4, MRX + 1.4):
    bx(xx - 0.08, xx + 0.08, UL, UL + 0.72, -18.9, -17.9, 'oak_dark', 'col', 0.005)
for k in range(4):
    xx = MRX - 1.8 + k * 1.2
    side_chair(xx, -17.2, math.pi, y=UL)
    side_chair(xx, -19.6, 0.0, y=UL)
display('z', (MRX, UL + 2.0, ZN + W + 0.012), 2.2, 1.4, 0)
bx(-CX + W, -CX + W + 0.45, UL, UL + 0.75, -23.1, -14.9, 'oak', 'col', 0.015)
pot(-4.2, -13.4, y=UL, kind='olive', tree_h=1.9, seed=181)
light('omni', (MRX, RB - 1.2, -18.4), 1.0, 7.0)
for (xx, zz) in ((MRX - 1.5, -16.0), (MRX + 1.5, -16.0), (MRX - 1.5, -21.0), (MRX + 1.5, -21.0)):
    downlight(xx, RB, zz)
# upper centre: quiet reading room with shelves
for k, z in enumerate((-15.2, -17.8, -20.4)):
    shelves(-3.1, z, math.pi / 2, w=2.2, h=2.6, y=UL, seed=190 + k, rows=5)
    shelves(3.1, z, -math.pi / 2, w=2.2, h=2.6, y=UL, seed=195 + k, rows=5)
bench(0, -22.8, 0.0, L=1.6, y=UL)
tub_chair(-1.0, -17.0, 0.6, y=UL)
tub_chair(1.0, -17.0, -0.6, y=UL)
light('omni', (0, RB - 1.5, -18.0), 0.7, 6.0)

# ---------------------------------------------------------------- upper side workspaces overlooking the atrium
for s in (-1, 1):
    for (xx, zz) in ((s * 8.8, -6.4), (s * 11.6, -6.4), (s * 8.8, -3.0), (s * 11.6, -3.0)):
        desk_glow(xx, zz, 0.0, w=1.5, d=0.75, y=UL)
        task_chair(xx, zz - 0.75, 0.0, y=UL)
        laptop(xx + 0.2, UL + 0.77, zz - 0.05, 0.0)
        mushroom_lamp(xx - 0.5, UL + 0.77, zz - 0.15, glow=False)
    person(s * 11.6, -3.7, 0.0, y=UL, outfit='cloth_navy', skin='skin_a', hair='hair_c', seed=60 + s)
    tub_chair(s * 9.0, -1.0, math.pi, y=UL)
    tub_chair(s * 10.4, -1.0, math.pi, y=UL)
    cyl((s * 9.7, UL, -1.7), 0.3, 0.42, 'oak', n=20, cls='col')
    pot(s * 12.8, -1.0, y=UL, kind='olive', tree_h=1.9, seed=200 + s)
    for (xx, zz) in ((s * 8.8, -5.0), (s * 11.6, -5.0), (s * 10.2, -1.6), (s * 10.2, -8.2)):
        downlight(xx, RB, zz)
    light('omni', (s * 10.2, RB - 1.4, -4.5), 1.0, 7.5)

# ================================================================== wings (tiers 4 and 5)
WG_Z0, WG_Z1 = ZN, SIDE_LOG - 2.0      # -24.4 .. -6.0
WH = 5.0
WRB = FL + WH
WPAR = WRB + 1.1


def wing_shell(s, z0, z1, grp, front_door=None, ends=(True, True)):
    """A lower limestone wing on side s (-1 west / +1 east) between z0..z1 (outer x = 31)."""
    group(grp)
    xo = s * 31.0
    lo, hi = min(xo, s * CX), max(xo, s * CX)
    bx(lo, hi, 0.0, FL - 0.02, z0, z1, 'limestone_plain', sh=0.02)
    bx(lo + 0.02, hi - 0.02, FL - 0.02, FL, z0 + W, z1 - W, 'cream_floor', sh=0)
    t0, t1 = (xo - W, xo) if s > 0 else (xo, xo + W)
    n = int((z1 - z0) / 3.6)
    ops = []
    for k in range(n):
        za = z0 + 0.8 + k * (z1 - z0 - 1.6) / n
        zb = za + (z1 - z0 - 1.6) / n - 1.0
        ops.append((za, zb, FL + 0.8, WRB - 0.6, 'win', 3))
    wall('z', t0, t1, z0, z1, FL, WRB, ops, inner='plaster', inner_side=-s)
    for (zz, zin, on, fd) in ((z1, z1 - W, ends[1], front_door), (z0, z0 + W, ends[0], None)):
        if not on:
            continue
        ta, tb = min(zz, zin), max(zz, zin)
        ops = []
        nx = int((hi - lo) / 3.4)
        for k in range(nx):
            xa = lo + 0.9 + k * (hi - lo - 1.8) / nx
            xb = xa + (hi - lo - 1.8) / nx - 1.0
            if fd and xa - 0.5 < fd[1] and xb + 0.5 > fd[0]:
                continue
            ops.append((xa, xb, FL + 0.8, WRB - 0.6, 'win', 3))
        if fd:
            ops.append((fd[0], fd[1], FL, FL + 3.0, 'open'))
        wall('x', ta, tb, lo, hi, FL, WRB, ops, inner='plaster', inner_side=-1 if zz == z1 else 1)
        bx(lo, hi, WRB, WPAR, ta, tb, 'limestone', 'col', 0.02)
    bx(lo, hi, WRB, WRB + 0.4, z0, z1, 'plaster', 'col', 0)
    bx(lo + 0.3, hi - 0.3, WRB + 0.4, WRB + 0.45, z0 + 0.3, z1 - 0.3, 'gravel', 'nc', 0)
    bx(t0, t1, WRB, WPAR, z0, z1, 'limestone', 'col', 0.02)
    bx(lo, hi, WRB - 0.01, WRB, z0 + W, z1 - W, 'plaster', 'nc', 0)
    # cartoon trim: fat cornice, quoins on the free corners, rounded plinth band
    cornice(lo, hi, z0, z1, WPAR, inset=0.9)
    bx(min(xo + s * 0.14, xo - s * 0.3), max(xo + s * 0.14, xo - s * 0.3), 0.0, FL, z0 - (0.14 if ends[0] else 0), z1 + 0.14, 'limestone_plain', 'nc', 0.08)
    for (zz, on, sz_) in ((z1, ends[1], 1), (z0, ends[0], -1)):
        if on:
            quoins(xo, zz, s, sz_, FL, WRB + 0.2, la=0.75, lb=0.45)
            if not (front_door and zz == z1):
                bx(lo, hi, 0.0, FL, min(zz + sz_ * 0.14, zz - sz_ * 0.3), max(zz + sz_ * 0.14, zz - sz_ * 0.3), 'limestone_plain', 'nc', 0.08)


# ---------------------------------------------------------------- tier 4+: west wing with the council chamber
wing_shell(-1, WG_Z0, WG_Z1, 'T45', front_door=(-22.0, -20.0), ends=(False, True))
group('T45')
door_pair('evening', -22.0, -20.0, FL, FL + 3.0, WG_Z1 - 0.2, 'T45')
bx(-23.0, -19.0, FL + 3.2, FL + 3.45, WG_Z1 - 0.2, WG_Z1 + 1.6, 'limestone', 'col', 0.02)
x = -22.9
while x < -19.05:
    bx(x - 0.05, x + 0.05, FL + 3.14, FL + 3.2, WG_Z1, WG_Z1 + 1.55, 'oak', 'nc', 0)
    x += 0.14
downlight(-21.0, FL + 3.14, WG_Z1 + 0.8)
light('omni', (-21.0, FL + 2.6, WG_Z1 + 1.0), 0.6, 5.0, 'ffd39a')
banner(-23.6, WG_Z1 + 0.25, FL + 3.0, 0.0, h=2.0, w=0.6)
bx(-23.0, -19.0, 0.0, FL, WG_Z1, WG_Z1 + 0.6, 'limestone_plain', 'col', 0.015)
steps(-23.0, -19.0, WG_Z1 + 0.6, n=4, grp='T45')
bx(-23.0, -19.0, -0.1, 0.02, WG_Z1 + 2.0, 6.2, 'paving', 'col', 0)
# vestibule from the cross hall: a short passage x -18.6 .. -15 with a bench and a plant
bx(-18.8, -18.6, FL, WRB, WG_Z0 + W, -13.8, 'plaster', 'col', 0.01)
bx(-18.8, -18.6, FL, WRB, -8.6, WG_Z1 - W, 'plaster', 'col', 0.01)
bx(-18.8, -18.6, FL + 3.0, WRB, -13.8, -8.6, 'plaster', 'col', 0.01)
for zz in (-13.8, -8.6):
    bx(-18.85, -18.55, FL, FL + 3.0, zz - 0.06, zz + 0.06, 'oak', 'nc', 0.008)
bx(-18.85, -18.55, FL + 2.95, FL + 3.05, -13.8, -8.6, 'oak', 'nc', 0.008)
for zz in (-11.0, -18.0):
    downlight(-16.8, WRB, zz, energy=0.5, rng=5.0)
pot(-17.6, -14.6, kind='plant', tree_h=1.4, seed=210)
bx(-18.4, -15.6, FL, FL + 0.44, -22.6, -22.1, 'oak', 'col', 0.02)
bx(-18.35, -15.65, FL + 0.44, FL + 0.52, -22.58, -22.12, 'fabric_sage', 'nc', 0.02)
display('x', (-18.6, FL + 2.0, -19.0), 1.6, 1.05, 3, facing=1)
# chamber x -30.6 .. -18.8: public seating near the vestibule, curved dais, council table
for row in range(3):
    xx = -20.2 - row * 0.95
    for k in range(4):
        side_chair(xx, -19.6 + k * 1.15, -math.pi / 2, fabric='fabric_sage')
        side_chair(xx, -13.1 + k * 1.15, -math.pi / 2, fabric='fabric_sage')
DAIS_C = (-30.0, -15.2)
sector(DAIS_C[0], DAIS_C[1], 0.0, 5.0, math.radians(20), math.radians(160), FL, FL + 0.3, 'oak', 48, 'col', 0.02)
sector(DAIS_C[0], DAIS_C[1], 4.9, 5.0, math.radians(22), math.radians(158), FL + 0.3, FL + 0.32, 'bronze', 48, 'nc', 0)
loft([[(DAIS_C[0] + 5.3, FL, DAIS_C[1] - 1.5), (DAIS_C[0] + 5.3, FL, DAIS_C[1] + 1.5), (DAIS_C[0] + 5.3, FL - 0.1, DAIS_C[1] + 1.5), (DAIS_C[0] + 5.3, FL - 0.1, DAIS_C[1] - 1.5)],
      [(DAIS_C[0] + 4.5, FL + 0.3, DAIS_C[1] - 1.5), (DAIS_C[0] + 4.5, FL + 0.3, DAIS_C[1] + 1.5), (DAIS_C[0] + 4.5, FL + 0.2, DAIS_C[1] + 1.5), (DAIS_C[0] + 4.5, FL + 0.2, DAIS_C[1] - 1.5)]],
     'oak', 'colonly', 0)
for k in range(7):
    a = math.radians(38 + k * 17.3)
    r = 3.3
    xx, zz = DAIS_C[0] + r * math.sin(a), DAIS_C[1] + r * math.cos(a)
    box((xx, FL + 0.3 + 0.36, zz), (0.95, 0.72, 0.6), 'oak', 'col', 0.015, a)
    box((xx, FL + 0.3 + 0.74, zz), (1.0, 0.04, 0.68), 'ivory', 'nc', 0.008, a)
    cx_, cz_ = DAIS_C[0] + (r - 0.75) * math.sin(a), DAIS_C[1] + (r - 0.75) * math.cos(a)
    task_chair(cx_, cz_, a, y=FL + 0.3, col='fabric_beige')
    if k in (1, 3, 5):
        o = OUTFITS[k]
        person(cx_, cz_, a, y=FL + 0.3, outfit=o[0], skin=o[1], hair=o[2], seed=80 + k, long_hair=o[3])
z = WG_Z0 + W + 0.2
while z < WG_Z1 - W - 0.2:
    bx(-30.6, -30.45, FL + 0.2, WRB - 0.3, z - 0.035, z + 0.035, 'oak', 'nc', 0)
    z += 0.13
emblem('x', (-30.45, FL + 3.1, DAIS_C[1]), 0.7, 0.04, 'bronze', facing=1)
for zz in (DAIS_C[1] - 2.4, DAIS_C[1] + 2.4):
    rod((-30.0, FL + 0.3, zz), (-30.0, FL + 3.3, zz), 0.022, 'bronze_light', 10)
    loft([[(-30.0 + 0.16 * math.cos(2 * math.pi * j / 10) * (1 - 0.5 * t), FL + 3.2 - 2.0 * t,
            zz + 0.16 * math.sin(2 * math.pi * j / 10) * (1 - 0.5 * t)) for j in range(10)] for t in (0.0, 0.3, 0.7, 1.0)],
         'sage', a=acc('nc', 'smooth'))
for (xx, zz) in ((-27.0, -15.2), (-21.5, -15.2)):
    ring_light(xx, zz, 1.38, WRB - 1.2, WRB)
    light('omni', (xx, WRB - 1.6, zz), 1.2, 8.0)
for (xx, zz) in ((-24.0, -21.0), (-24.0, -9.0), (-29.0, -21.0), (-29.0, -9.0)):
    downlight(xx, WRB, zz)
pot(-30.0, -22.8, kind='olive', tree_h=1.8, seed=220)
pot(-30.0, -7.4, kind='olive', tree_h=1.8, seed=221)
# tier 4 only: the wing's north end wall (tier 5 opens it into the extension)
group('T4')
wall('x', WG_Z0, WG_Z0 + W, -31.0, -CX, FL, WRB, [(-28.0, -25.0, FL + 0.8, WRB - 0.6, 'win', 3)], inner='plaster', inner_side=1)
bx(-31.0, -CX, WRB, WPAR, WG_Z0, WG_Z0 + 0.35, 'limestone', 'col', 0.02)
group('T5')
wall('x', WG_Z0, WG_Z0 + W, -31.0, -CX, FL, WRB, [(-28.4, -19.4, FL, FL + 3.4, 'open')], mat='plaster')

# ---------------------------------------------------------------- tier 5: east wing, extensions, rear gallery, garden court
wing_shell(1, WG_Z0, WG_Z1, 'T5', ends=(False, True))
wing_shell(-1, -44.0, WG_Z0, 'T5', ends=(True, False))
wing_shell(1, -44.0, WG_Z0, 'T5', ends=(True, False))
group('T5')
wall('x', WG_Z0, WG_Z0 + W, CX, 31.0, FL, WRB, [(19.4, 28.4, FL, FL + 3.4, 'open')], mat='plaster')
TEAMS = [(20.0, -20.0), (26.0, -20.0), (20.0, -14.5), (26.0, -14.5), (20.0, -9.5), (26.0, -9.5),
         (20.0, -30.0), (26.0, -30.0), (20.0, -36.5), (26.0, -36.5)]
for i, (xx, zz) in enumerate(TEAMS):
    for (dx, dz, yaw) in ((-0.8, -0.45, 0.0), (0.8, -0.45, 0.0), (-0.8, 0.45, math.pi), (0.8, 0.45, math.pi)):
        desk_glow(xx + dx, zz + dz, yaw, w=1.5, d=0.8)
        task_chair(xx + dx, zz + dz * 2.6, yaw)
    for (dx, yaw) in ((-0.8, 0.0), (0.8, math.pi)):
        lx, lz = (xx + dx + 0.3, zz - 0.45) if yaw == 0.0 else (xx + dx - 0.3, zz + 0.45)
        laptop(lx, FL + 0.77, lz, yaw)
    if i % 2 == 0:
        o = OUTFITS[i % 6]
        person(xx - 0.8, zz - 1.17, 0.0, outfit=o[0], skin=o[1], hair=o[2], seed=300 + i, long_hair=o[3])
    light('omni', (xx, WRB - 1.4, zz), 0.8, 7.0)
    downlight(xx, WRB, zz)
display('x', (30.6, FL + 2.3, -17.0), 2.0, 1.3, 1, facing=-1)
display('x', (30.6, FL + 2.3, -33.0), 2.0, 1.3, 2, facing=-1)
pot(16.2, -7.2, kind='olive', tree_h=1.8, seed=230)
pot(30.0, -7.2, kind='plant', tree_h=1.5, seed=231)
pot(16.2, -25.4, kind='plant', tree_h=1.5, seed=232)
# west extension: hearing room with a divisible oak partition
for k in range(5):
    side_chair(-21.6 - k * 1.0, -30.0, math.pi)
    side_chair(-21.6 - k * 1.0, -32.6, 0.0)
prism(rounded_rect(-23.6, -31.3, 3.0, 0.6, 0.5, 8), FL + 0.72, FL + 0.77, 'oak', 'col', 0.012)
for xx in (-26.0, -21.2):
    bx(xx - 0.08, xx + 0.08, FL, FL + 0.72, -31.7, -30.9, 'oak_dark', 'col', 0.005)
display('x', (-30.6, FL + 2.4, -31.3), 2.4, 1.6, 4, facing=1)
for k in range(8):
    if k % 2 == 0:
        zz = -37.2 + k * 0.45
        bx(-24.05, -23.95, FL, WRB - 0.2, zz, zz + 0.43, 'oak', 'nc', 0.008)
for xx in (-27.0, -21.0):
    bench(xx, -41.5, 0.0, L=2.2, y=FL)
for (xx, zz) in ((-24.0, -28.0), (-24.0, -34.0), (-24.0, -40.5)):
    light('omni', (xx, WRB - 1.4, zz), 0.8, 7.0)
    downlight(xx, WRB, zz)
# court-facing walls of the extensions, with the door from the rear gallery
for s in (-1, 1):
    t0, t1 = (CX, CX + W) if s > 0 else (-CX - W, -CX)
    ops = [(za, za + 2.6, FL + 0.6, WRB - 0.6, 'win', 2) for za in (-37.0, -33.4, -29.8)]
    ops.append((-42.6, -39.6, FL, FL + 3.2, 'open'))
    wall('z', t0, t1, -44.0, ZN, FL, WRB, ops, inner='plaster', inner_side=s)
    bx(t0, t1, WRB, WPAR, -44.0, ZN, 'limestone', 'col', 0.02)
# rear gallery joining the wings, glazed to the court, door on the axis
RGZ0, RGZ1 = -44.0, -38.0
bx(-CX, CX, 0.0, FL - 0.02, RGZ0, RGZ1, 'limestone_plain', sh=0.02)
bx(-CX, CX, FL - 0.02, FL, RGZ0 + W, RGZ1, 'cream_floor', sh=0)
wall('x', RGZ0, RGZ0 + W, -CX, CX, FL, WRB, [(xa, xa + 2.6, FL + 0.8, WRB - 0.6, 'win', 2) for xa in (-13.0, -8.0, -3.0, 2.0, 7.0, 11.6)],
     inner='plaster', inner_side=1)
for s in (-1, 1):
    for k in range(5):
        xa = s * (1.2 + k * (CX - 1.2) / 5)
        xb = s * (1.2 + (k + 1) * (CX - 1.2) / 5)
        window('x', min(xa, xb), max(xa, xb), FL, WRB - 0.3, RGZ1 - 0.1, RGZ1 + 0.1, panes=1, sill=False, transom=FL + 3.2)
window('x', -1.2, 1.2, FL + 3.2, WRB - 0.3, RGZ1 - 0.1, RGZ1 + 0.1, panes=2, sill=False)
door_pair('court', -1.2, 1.2, FL, FL + 3.2, RGZ1, 'T5')
bx(-1.2, 1.2, 0.0, FL, RGZ1, RGZ1 + 0.6, 'limestone_plain', 'col', 0.015)
steps(-1.2, 1.2, RGZ1 + 0.6, n=4, grp='T5')
bx(-CX, CX, WRB - 0.3, WRB, RGZ1 - 0.15, RGZ1 + 0.1, 'limestone', 'col', 0.01)
bx(-CX, CX, WRB, WRB + 0.4, RGZ0, RGZ1 + 0.6, 'plaster', 'col', 0)
bx(-CX, CX, WRB, WPAR, RGZ1 + 0.25, RGZ1 + 0.6, 'limestone', 'col', 0.02)
bx(-CX, CX, WRB, WPAR, RGZ0, RGZ0 + 0.35, 'limestone', 'col', 0.02)
cornice(-CX, CX, RGZ0, RGZ1 + 0.6, WPAR, inset=0.6)
x = -CX + 0.1
while x < CX:
    bx(x - 0.07, x + 0.07, WRB - 0.06, WRB, RGZ1, RGZ1 + 0.58, 'oak', 'nc', 0)
    x += 0.16
for k in range(5):
    bench(-12.0 + k * 6.0, RGZ0 + 1.0, 0.0, L=2.0, y=FL)
    pot(-9.0 + k * 6.0, RGZ0 + 0.9, kind='olive', tree_h=1.6, seed=240 + k)
    light('omni', (-12.0 + k * 6.0, WRB - 1.2, -41.0), 0.6, 6.0)
    downlight(-12.0 + k * 6.0, WRB, -41.0)
# garden court: lawn, clipped hedges, paths, trees, a round planter in the middle
bx(-CX, CX, -0.1, 0.03, RGZ1, ZN, 'grass', 'col', 0)
bx(-1.2, 1.2, 0.0, 0.05, RGZ1 + 2.0, ZN - 3.2, 'paving', 'col', 0)
bx(-CX, CX, 0.0, 0.05, -31.9, -30.5, 'paving', 'col', 0)
bx(10.6, 12.6, 0.0, 0.05, ZN - 3.2, -31.9, 'paving', 'col', 0)
for (sx, sz) in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
    cxq = sx * 7.6
    czq = -31.2 + sz * 3.6
    prism(rounded_rect(cxq, czq, 5.6, 2.1, 0.9, 6), 0.0, 0.6, 'hedge', 'col', 0.05)
    tree(cxq + sx * 2.6, czq, 6.0, 260 + sx * 3 + sz)
    flowerbed(cxq - 3.0, cxq + 1.0, czq - 1.4, czq + 1.4, 270 + sx + sz * 5, density=0.8, y=0.5)
cyl((0, 0, -31.2), 2.2, 0.55, 'limestone_plain', n=40, cls='col')
cyl((0, 0.55, -31.2), 2.0, 0.03, 'soil', n=40, cls='nc')
tree(0.0, -31.2, 5.5, 280)
for (xx, zz) in ((-1.6, -35.0), (1.6, -35.0), (-1.6, -27.4), (1.6, -27.4)):
    bollard(xx, zz)
light('omni', (0, 3.0, -31.2), 0.8, 10.0, 'ffd8a0')

# ================================================================== tier 3+ plaza
group('T345')
bx(-28.0, 28.0, -0.1, 0.02, 4.6, 30.0, 'paving', 'col', 0)
for (r0, r1, m) in ((5.0, 5.45, 'trim'), (4.35, 5.0, 'sage'), (4.1, 4.35, 'trim'), (0.0, 1.3, 'trim'), (1.3, 1.6, 'sage')):
    sector(0, 15.5, r0, r1, -math.pi, math.pi, 0.02, 0.034, m, 64, 'nc', 0)
for s in (-1, 1):
    bx(s * 3.0 - 0.25, s * 3.0 + 0.25, 0.02, 0.034, 5.2, 10.3, 'trim', 'nc', 0)
    bx(s * 3.0 - 0.25, s * 3.0 + 0.25, 0.02, 0.034, 20.7, 29.8, 'trim', 'nc', 0)
for s in (-1, 1):
    bx(min(s * (CX + 2.1), s * 28.0), max(s * (CX + 2.1), s * 28.0), -0.1, 0.02, SIDE_LOG - 3.0, 5.3, 'paving', 'col', 0)
for s in (-1, 1):
    for (x0, x1, z0, z1) in ((7.0, 13.0, 9.0, 12.5), (17.5, 24.0, 9.0, 12.5), (17.5, 24.0, 18.5, 22.5), (7.0, 13.0, 18.5, 22.5)):
        xa, xb = min(s * x0, s * x1), max(s * x0, s * x1)
        bx(xa, xb, 0.0, 0.32, z0, z1, 'limestone_plain', 'col', 0.03)
        bx(xa + 0.15, xb - 0.15, 0.32, 0.34, z0 + 0.15, z1 - 0.15, 'soil', 'nc', 0)
        flowerbed(xa + 0.3, xb - 0.3, z0 + 0.3, z1 - 0.3, int(100 + x0 * 3 + z0 + s * 50), density=1.6, y=0.3)
    tree(s * 20.8, 10.7, 7.5, 300 + s)
    tree(s * 10.0, 20.5, 6.8, 310 + s)
    for z in (8.0, 14.5, 24.5):
        bollard(s * 5.0, z)
    bench(s * 10.0, 15.6, 0.0, L=2.2)
    bench(s * 20.8, 15.6, 0.0, L=2.2)
    tree(s * 26.0, -1.0, 8.0, 320 + s)
    for z in (12.0, 24.0):
        lamp_post(s * 15.0, z, grp='T345')

# ================================================================== neighbours: three cartoon houses across the road
# They face the City Hall (north, -z) from the far side of the village road, in the same soft, chunky language:
# rounded slab walls, fat cream trim and quoins, stepped-tile roofs with round ridge rolls, shutters, flower boxes.
group('T12345')
HF = 0.45          # house ground floor
HW = 0.35          # house wall thickness
HZ = 43.5          # house fronts (z); front gardens run from the pavement (39) to here


def hwall(axis, tf, out, u0, u1, y0, y1, ops, mat):
    """House wall whose outer face is at t = tf, looking toward +out; ops: (ua, ub, ya, yb)."""
    t0, t1 = sorted((tf, tf - out * HW))
    lib.slab_wall(axis, t0, t1, u0, u1, y0, y1, [tuple(o[:4]) for o in ops], mat, None, None, 'col', 0.06)


def arc_poly(um, yc, r, a0, a1, n=12):
    return [(um + r * math.cos(a0 + (a1 - a0) * k / n), yc + r * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def arch_band(axis, um, yc, r0, r1, tA, tB, mat, sh=0.04, cls='nc'):
    poly = arc_poly(um, yc, r1, 0, math.pi, 16) + list(reversed(arc_poly(um, yc, r0, 0, math.pi, 16)))
    lib.extrude(poly, axis, tA, tB, mat, cls, sh)


def spandrels(axis, ua, ub, ytop, tA, tB, mat):
    r = (ub - ua) / 2
    um, yc = (ua + ub) / 2, ytop - r
    lib.extrude([(ua, ytop)] + arc_poly(um, yc, r, math.pi, math.pi / 2, 10), axis, tA, tB, mat, 'col', 0)
    lib.extrude([(ub, ytop)] + arc_poly(um, yc, r, 0, math.pi / 2, 10), axis, tA, tB, mat, 'col', 0)


def flower_box(axis, ua, ub, y, tf, out, col='oak_dark', seed=0, flowers=('flower_red', 'flower_pink')):
    """Window box hanging under a sill, overflowing with round flowers and leaves."""
    tA, tB = sorted((tf + out * 0.26, tf + out * 0.58))
    B3(axis, ua - 0.08, ub + 0.08, y - 0.34, y - 0.02, tA, tB, col, 'nc', 0.05)
    rnd = random.Random(seed)
    a = acc('nc', 'smooth')
    tm = tf + out * 0.42
    n = int((ub - ua) / 0.16) + 2
    for k in range(n):
        u = ua + (ub - ua) * (k + 0.5) / n + rnd.uniform(-0.05, 0.05)
        t = tm + rnd.uniform(-0.09, 0.09)
        p = (u, y + 0.04, t) if axis == 'x' else (t, y + 0.04, u)
        blob(p, (0.16, 0.13, 0.16), 'leaf_c' if k % 2 else 'leaf_a', 2, seed + k, 0.05, a=a)
    for k in range(n + 1):
        u = ua - 0.02 + (ub - ua + 0.04) * k / n + rnd.uniform(-0.04, 0.04)
        t = tm + rnd.uniform(-0.12, 0.12)
        yy = y + 0.12 + rnd.uniform(0, 0.08)
        p = (u, yy, t) if axis == 'x' else (t, yy, u)
        blob(p, (0.085, 0.075, 0.085), flowers[k % len(flowers)], 2, seed * 3 + k, 0.03, a=a)
    # a few trailing leaves spilling over the front
    for k in range(3):
        u = ua + (ub - ua) * (0.2 + 0.3 * k)
        t = tf + out * 0.6
        p = (u, y - 0.12, t) if axis == 'x' else (t, y - 0.12, u)
        blob(p, (0.1, 0.16, 0.08), 'leaf_a', 2, seed + 40 + k, 0.05, a=a)


def shutters(axis, ua, ub, ya, yb, tf, out, col):
    """A pair of chunky frame-and-panel shutters standing open beside the window trim."""
    w = (ub - ua) / 2 + 0.04
    tA, tB = sorted((tf + out * 0.0, tf + out * 0.08))
    rA, rB = sorted((tf + out * 0.06, tf + out * 0.12))
    a = acc('nc', 0.035)
    r = acc('nc', 0.025)
    for (s0, s1) in ((ua - 0.24 - w, ua - 0.24), (ub + 0.24, ub + 0.24 + w)):
        B3(axis, s0, s1, ya, yb, tA, tB, col, a=a)
        for yy in (ya + 0.08, (ya + yb) / 2, yb - 0.08):
            B3(axis, s0 + 0.05, s1 - 0.05, yy - 0.05, yy + 0.05, rA, rB, col, a=r)
        B3(axis, s0 + 0.04, s0 + 0.12, ya + 0.05, yb - 0.05, rA, rB, col, a=r)
        B3(axis, s1 - 0.12, s1 - 0.04, ya + 0.05, yb - 0.05, rA, rB, col, a=r)


def curtains(axis, ua, ub, ya, yb, t):
    """Cartoon tie-back curtains just behind the glass: two soft swags in the upper corners."""
    w, h = (ub - ua), (yb - ya)
    for side in (-1, 1):
        u0 = ua if side < 0 else ub
        pts = [(u0, yb)]
        for k in range(9):
            q = k / 8
            pts.append((u0 - side * w * 0.36 * (1 - q) ** 1.6, yb - h * 0.62 * q))
        pts.append((u0, yb - h * 0.62))
        lib.extrude(pts, axis, t - 0.012, t + 0.012, 'curtain', 'nc', 0)


def h_window(axis, ua, ub, ya, yb, tf, out, shutter=None, box=None, arch=False, panes=2, seed=0, sill=True, trim=True):
    """Window in a house wall (the opening is already cut): opaque cartoon glass, white cross frame,
    curtains, chunky surround, optional shutters and a flower box."""
    um = (ua + ub) / 2
    r = (ub - ua) / 2
    gt = tf - out * 0.2
    gA, gB = sorted((gt - 0.01, gt + 0.01))
    B3(axis, ua, ub, ya, yb, gA, gB, 'win_house', 'col', 0)
    curtains(axis, ua + 0.06, ub - 0.06, ya + 0.06, (yb - r) if arch else yb - 0.06, gt + out * 0.03)
    fA, fB = sorted((tf - out * 0.26, tf - out * 0.12))
    fr = acc('nc', 0.025)
    f = 0.08
    ytop = (yb - r) if arch else yb
    B3(axis, ua, ub, ya, ya + f, fA, fB, 'fence_white', a=fr)
    B3(axis, ua, ua + f, ya, ytop, fA, fB, 'fence_white', a=fr)
    B3(axis, ub - f, ub, ya, ytop, fA, fB, 'fence_white', a=fr)
    if not arch:
        B3(axis, ua, ub, yb - f, yb, fA, fB, 'fence_white', a=fr)
    for i in range(1, panes):
        u = ua + (ub - ua) * i / panes
        B3(axis, u - 0.035, u + 0.035, ya, yb, fA, fB, 'fence_white', a=fr)
    ym = ya + (ytop - ya) * 0.62
    B3(axis, ua, ub, ym - 0.035, ym + 0.035, fA, fB, 'fence_white', a=fr)
    if arch:
        tA, tB = sorted((tf - out * HW, tf))
        spandrels(axis, ua, ub, yb, tA, tB, WALLMAT[0])
        arch_band(axis, um, yb - r, r - f, r, fA, fB, 'fence_white', 0.025)
    if trim:
        bw = 0.2
        sA, sB = sorted((tf - out * 0.03, tf + out * 0.1))
        a = acc('nc', 0.045)
        B3(axis, ua - bw, ua, ya, ytop, sA, sB, 'trim', a=a)
        B3(axis, ub, ub + bw, ya, ytop, sA, sB, 'trim', a=a)
        if arch:
            arch_band(axis, um, yb - r, r, r + bw, sA, sB, 'trim', 0.045)
            kA, kB = sorted((tf - out * 0.03, tf + out * 0.18))
            lib.extrude([(um - 0.13, yb - 0.1), (um + 0.13, yb - 0.1), (um + 0.19, yb + 0.32), (um - 0.19, yb + 0.32)],
                        axis, kA, kB, 'trim', 'nc', 0.04)
        else:
            hA, hB = sorted((tf - out * 0.03, tf + out * 0.15))
            B3(axis, ua - bw - 0.08, ub + bw + 0.08, yb, yb + 0.26, hA, hB, 'trim', a=acc('nc', 0.06))
            kA, kB = sorted((tf - out * 0.03, tf + out * 0.22))
            lib.extrude([(um - 0.13, yb - 0.06), (um + 0.13, yb - 0.06), (um + 0.18, yb + 0.34), (um - 0.18, yb + 0.34)],
                        axis, kA, kB, 'trim', 'nc', 0.04)
        if sill:
            lA, lB = sorted((tf - out * 0.03, tf + out * 0.26))
            B3(axis, ua - bw - 0.06, ub + bw + 0.06, ya - 0.2, ya, lA, lB, 'trim', a=acc('nc', 0.06))
    if shutter and not arch:
        shutters(axis, ua, ub, ya, yb, tf, out, shutter)
    if box:
        flower_box(axis, ua, ub, ya - 0.2, tf, out, box, seed)


def applied_round_window(c, r, tf, out, axis='x'):
    """A round attic window laid on a gable: dark glass disc, white cross, fat cream ring."""
    def ring(r0, r1, tA, tB, mat, sh=0.04):
        poly = arc_poly(c[0], c[1], r1, 0, math.pi * 2, 28)[:-1]
        inner = arc_poly(c[0], c[1], r0, 0, math.pi * 2, 28)[:-1]
        if r0 <= 0:
            lib.extrude(poly, axis, tA, tB, mat, 'nc', sh)
            return
        lib.extrude(poly[:15] + list(reversed(inner[:15])), axis, tA, tB, mat, 'nc', sh)
        lib.extrude(poly[14:] + [poly[0]] + [inner[0]] + list(reversed(inner[14:])), axis, tA, tB, mat, 'nc', sh)
    tA, tB = sorted((tf - out * 0.02, tf + out * 0.04))
    ring(0, r, tA, tB, 'win_house', 0)
    fA, fB = sorted((tf + out * 0.02, tf + out * 0.08))
    B3(axis, c[0] - r, c[0] + r, c[1] - 0.035, c[1] + 0.035, fA, fB, 'fence_white', 'nc', 0.02)
    B3(axis, c[0] - 0.035, c[0] + 0.035, c[1] - r, c[1] + r, fA, fB, 'fence_white', 'nc', 0.02)
    rA, rB = sorted((tf - out * 0.02, tf + out * 0.16))
    ring(r, r + 0.2, rA, rB, 'trim', 0.05)


def h_door(axis, ua, ub, y0, ytop, tf, out, col, arch=True, seed=0, steps_n=0, step_d=0.42):
    """Front door: a chunky coloured leaf with raised panels, round knob, an arched fanlight and a fat surround."""
    um = (ua + ub) / 2
    r = (ub - ua) / 2
    ys = (ytop - r) if arch else ytop
    lA, lB = sorted((tf - out * 0.2, tf - out * 0.1))
    B3(axis, ua, ub, y0, ys, lA, lB, col, 'col', 0.03)
    pA, pB = sorted((tf - out * 0.1, tf - out * 0.05))
    pa = acc('nc', 0.035)
    for (ya_, yb_) in ((y0 + 0.2, y0 + (ys - y0) * 0.45), (y0 + (ys - y0) * 0.53, ys - 0.15)):
        B3(axis, ua + 0.13, um - 0.06, ya_, yb_, pA, pB, col, a=pa)
        B3(axis, um + 0.06, ub - 0.13, ya_, yb_, pA, pB, col, a=pa)
    kp = (ub - 0.16, y0 + 1.05, tf - out * 0.02) if axis == 'x' else (tf - out * 0.02, y0 + 1.05, ub - 0.16)
    blob(kp, (0.055, 0.055, 0.055), 'bronze_light', 2, 1, 0.0)
    if arch:
        gA, gB = sorted((tf - out * 0.16, tf - out * 0.14))
        lib.extrude(arc_poly(um, ys, r, 0, math.pi, 16), axis, gA, gB, 'win_house', 'col', 0)
        fA, fB = sorted((tf - out * 0.2, tf - out * 0.1))
        for k in range(1, 4):
            a_ = math.pi * k / 4
            p0 = (um, ys)
            p1 = (um + r * math.cos(a_), ys + r * math.sin(a_))
            d = (p1[0] - p0[0], p1[1] - p0[1])
            L = math.hypot(*d)
            nx, ny = -d[1] / L * 0.03, d[0] / L * 0.03
            lib.extrude([(p0[0] + nx, p0[1] + ny), (p1[0] + nx, p1[1] + ny), (p1[0] - nx, p1[1] - ny), (p0[0] - nx, p0[1] - ny)],
                        axis, fA, fB, 'fence_white', 'nc', 0)
        B3(axis, ua, ub, ys - 0.06, ys + 0.02, fA, fB, 'fence_white', 'nc', 0.02)
        tA, tB = sorted((tf - out * HW, tf))
        spandrels(axis, ua, ub, ytop, tA, tB, WALLMAT[0])
        sA, sB = sorted((tf - out * 0.03, tf + out * 0.12))
        arch_band(axis, um, ys, r, r + 0.22, sA, sB, 'trim', 0.05)
        kA, kB = sorted((tf - out * 0.03, tf + out * 0.22))
        lib.extrude([(um - 0.14, ytop - 0.1), (um + 0.14, ytop - 0.1), (um + 0.2, ytop + 0.36), (um - 0.2, ytop + 0.36)],
                    axis, kA, kB, 'trim', 'nc', 0.04)
    sA, sB = sorted((tf - out * 0.03, tf + out * 0.12))
    B3(axis, ua - 0.22, ua, y0, ys, sA, sB, 'trim', 'nc', 0.05)
    B3(axis, ub, ub + 0.22, y0, ys, sA, sB, 'trim', 'nc', 0.05)
    if not arch:
        B3(axis, ua - 0.3, ub + 0.3, ys, ys + 0.28, sA, sB, 'trim', 'nc', 0.06)
    # steps up to the threshold
    for k in range(steps_n):
        yt = y0 - (y0 / steps_n) * k
        d0 = step_d * (k + 1)
        tA, tB = sorted((tf, tf + out * d0))
        B3(axis, ua - 0.35 - 0.1 * k, ub + 0.35 + 0.1 * k, 0.0, yt, tA, tB, 'limestone_plain', 'col', 0.05)


def wall_lamp(p, out_dir, grp=None):
    """Little cartoon wall lantern; out_dir = (dx, dz) pointing away from the wall."""
    dx, dz = out_dir
    x, y, z = p
    box((x + dx * 0.05, y, z + dz * 0.05), (0.2, 0.32, 0.2) if dx == 0 else (0.2, 0.32, 0.2), 'metal_dark', 'nc', 0.04)
    rod((x + dx * 0.05, y + 0.1, z + dz * 0.05), (x + dx * 0.3, y + 0.1, z + dz * 0.3), 0.03, 'metal_dark', 8)
    cx_, cz_ = x + dx * 0.33, z + dz * 0.33
    cyl((cx_, y - 0.25, cz_), 0.1, 0.3, 'light_warm', n=6, r_top=0.13, cls='nc')
    cyl((cx_, y + 0.05, cz_), 0.17, 0.06, 'metal_dark', n=6, r_top=0.14, cls='nc')
    blob((cx_, y + 0.13, cz_), (0.12, 0.09, 0.12), 'metal_dark', 2, 1, 0.0)
    cyl((cx_, y - 0.3, cz_), 0.11, 0.05, 'metal_dark', n=6, cls='nc')
    light('omni', (cx_, y - 0.1, cz_), 0.5, 5.5, 'ffcf8a')


def chimney(x0, x1, z0, z1, y0, y1, mat='brick'):
    bx(x0, x1, y0, y1, z0, z1, mat, 'col', 0.05)
    bx(x0 - 0.1, x1 + 0.1, y1 - 0.06, y1 + 0.18, z0 - 0.1, z1 + 0.1, 'trim', 'nc', 0.06)
    cx_, cz_ = (x0 + x1) / 2, (z0 + z1) / 2
    for k, dx in enumerate((-0.17, 0.17) if x1 - x0 > 0.7 else (0.0,)):
        cyl((cx_ + dx, y1 + 0.18, cz_), 0.11, 0.32, 'roof_terra', n=14, r_top=0.13, cls='nc')
        cyl((cx_ + dx, y1 + 0.47, cz_), 0.14, 0.06, 'roof_terra', n=14, cls='nc')


def picket_fence(x0, x1, z, gaps=(), h=0.95, col='fence_white'):
    a = acc('col', 0.04)
    x = x0
    while x <= x1 + 1e-6:
        if not any(g0 - 0.05 < x < g1 + 0.05 for (g0, g1) in gaps):
            bx(x - 0.055, x + 0.055, 0.0, h, z - 0.04, z + 0.04, col, a=a)
            blob((x, h, z), (0.065, 0.08, 0.05), col, 1, 1, 0.0)
        x += 0.24
    segs = []
    cur = x0 - 0.06
    for (g0, g1) in sorted(gaps):
        segs.append((cur, g0 - 0.1))
        cur = g1 + 0.1
    segs.append((cur, x1 + 0.06))
    for (a0, a1) in segs:
        for yy in (0.32, h - 0.25):
            bx(a0, a1, yy - 0.05, yy + 0.05, z + 0.04, z + 0.11, col, 'nc', 0.03)
    for (g0, g1) in gaps:
        for gx in (g0 - 0.12, g1 + 0.12):
            bx(gx - 0.1, gx + 0.1, 0.0, h + 0.2, z - 0.1, z + 0.1, col, 'col', 0.05)
            blob((gx, h + 0.28, z), (0.12, 0.11, 0.12), col, 2, 1, 0.0)


def shrub(x, z, r=0.6, seed=0, mat='hedge'):
    rnd = random.Random(seed)
    a = acc('col', 'smooth')
    blob((x, r * 0.7, z), (r, r * 0.8, r), mat, 2, seed, 0.04, a=a)
    for k in range(3):
        ang = k * 2.1 + seed
        blob((x + r * 0.55 * math.cos(ang), r * 0.55, z + r * 0.55 * math.sin(ang)), (r * 0.6, r * 0.55, r * 0.6),
             'leaf_c' if k % 2 else mat, 2, seed + k + 1, 0.04, a=a)


WALLMAT = ['brick']


# ---------------------------------------------------------------- house A: narrow brick townhouse, gable to the street
def townhouse(cx, zf=HZ):
    WALLMAT[0] = 'brick'
    x0, x1 = cx - 3.2, cx + 3.2
    zb = zf + 8.0
    F1, YE = 3.6, 6.8
    YR = YE + 3.5
    bx(x0 - 0.14, x1 + 0.14, 0.0, HF, zf - 0.14, zb + 0.14, 'limestone_plain', 'col', 0.07)
    door = (cx - 2.35, cx - 1.05, HF, HF + 2.75)
    gwin = (cx - 0.15, cx + 2.35, HF + 0.85, HF + 2.6)
    w1 = (cx - 2.4, cx - 0.95, F1 + 0.65, F1 + 2.45)
    w2 = (cx + 0.95, cx + 2.4, F1 + 0.65, F1 + 2.45)
    hwall('x', zf, -1, x0, x1, HF, YE, [door, gwin, w1, w2], 'brick')
    # front gable: brick triangle with a round attic window
    lib.extrude([(x0, YE), (x1, YE), (cx, YR - 0.05)], 'x', zf, zf + HW, 'brick', 'col', 0)
    applied_round_window((cx, YE + 1.25), 0.48, zf, -1)
    side_ops = [(zf + 2.0, zf + 3.4, HF + 0.9, HF + 2.6), (zf + 5.0, zf + 6.4, F1 + 0.7, F1 + 2.4)]
    hwall('z', x0, -1, zf, zb, HF, YE, side_ops, 'brick')
    hwall('z', x1, 1, zf, zb, HF, YE, side_ops, 'brick')
    for o in side_ops:
        h_window('z', o[0], o[1], o[2], o[3], x0, -1, seed=int(o[0] * 7))
        h_window('z', o[0], o[1], o[2], o[3], x1, 1, seed=int(o[0] * 5))
    back_ops = [(cx - 1.6, cx + 0.2, HF + 0.9, HF + 2.6), (cx - 1.6, cx + 0.2, F1 + 0.7, F1 + 2.4)]
    hwall('x', zb, 1, x0, x1, HF, YE, back_ops, 'brick')
    lib.extrude([(x0, YE), (x1, YE), (cx, YR - 0.05)], 'x', zb - HW, zb, 'brick', 'col', 0)
    for o in back_ops:
        h_window('x', o[0], o[1], o[2], o[3], zb, 1, seed=3)
    h_door('x', door[0], door[1], door[2], door[3], zf, -1, 'door_teal', arch=True, steps_n=2)
    h_window('x', gwin[0], gwin[1], gwin[2], gwin[3], zf, -1, panes=3, box='oak_dark', seed=11)
    h_window('x', w1[0], w1[1], w1[2], w1[3], zf, -1, box='shutter_red', seed=12)
    h_window('x', w2[0], w2[1], w2[2], w2[3], zf, -1, box='shutter_red', seed=13)
    # string course, quoins, eaves
    lib.frame(x0 - 0.14, x1 + 0.14, zf - 0.14, zb + 0.14, 0.5, F1 - 0.12, F1 + 0.14, 'trim', 'nc', 0.06)
    for (qx, qz, sx_, sz_) in ((x0, zf, -1, -1), (x1, zf, 1, -1), (x0, zb, -1, 1), (x1, zb, 1, 1)):
        quoins(qx, qz, sx_, sz_, HF, F1 - 0.15, la=0.7, lb=0.4, h=0.46, depth=HW)
        quoins(qx, qz, sx_, sz_, F1 + 0.2, YE - 0.1, la=0.7, lb=0.4, h=0.46, depth=HW)
    for sx_ in (-1, 1):
        bx(min(cx + sx_ * 3.2, cx + sx_ * 3.4), max(cx + sx_ * 3.2, cx + sx_ * 3.4), YE - 0.7, YE - 0.42, zf - 0.1, zb + 0.1, 'trim', 'nc', 0.06)
    y_at = lib.gable_roof('z', x0, x1, zf, zb, YE, YR, 'roof_slate', ov=0.42, ov_t=0.5, th=0.3, courses=9,
                          ridge_mat='roof_slate_dark')
    chimney(cx + 0.9, cx + 1.7, zb - 2.6, zb - 1.8, y_at(cx + 1.3) - 0.6, YR + 0.9)
    wall_lamp((cx - 0.55, HF + 2.3, zf), (0, -1))
    # a bench and pots by the door
    for (px, pz) in ((cx - 2.95, zf - 0.55), (cx - 0.45, zf - 0.55)):
        cyl((px, 0, pz), 0.24, 0.42, 'roof_terra', n=18, r_top=0.3)
        blob((px, 0.62, pz), (0.3, 0.3, 0.3), 'hedge', 2, int(px * 10), 0.04)
    bench(cx + 1.2, zf - 0.7, math.pi, L=1.5)


# ---------------------------------------------------------------- house B: wide ochre cottage, eaves to the street, dormers
def cottage(cx, zf=HZ):
    WALLMAT[0] = 'plaster_ochre'
    x0, x1 = cx - 5.0, cx + 5.0
    zb = zf + 7.4
    YE = 3.95
    YR = YE + 3.7
    zc = (zf + zb) / 2
    bx(x0 - 0.14, x1 + 0.14, 0.0, HF, zf - 0.14, zb + 0.14, 'limestone_plain', 'col', 0.07)
    door = (cx - 0.65, cx + 0.65, HF, HF + 2.5)
    wl = (cx - 3.7, cx - 1.9, HF + 0.8, HF + 2.45)
    wr = (cx + 1.9, cx + 3.7, HF + 0.8, HF + 2.45)
    hwall('x', zf, -1, x0, x1, HF, YE, [door, wl, wr], 'plaster_ochre')
    h_door('x', door[0], door[1], door[2], door[3], zf, -1, 'door_red', arch=True, steps_n=1, step_d=0.6)
    h_window('x', wl[0], wl[1], wl[2], wl[3], zf, -1, shutter='shutter_sage', box='shutter_sage', seed=21)
    h_window('x', wr[0], wr[1], wr[2], wr[3], zf, -1, shutter='shutter_sage', box='shutter_sage', seed=22)
    side_ops = [(zf + 2.6, zf + 4.4, HF + 0.8, HF + 2.45)]
    for (xs, o_) in ((x0, -1), (x1, 1)):
        hwall('z', xs, o_, zf, zb, HF, YE, side_ops, 'plaster_ochre')
        t0, t1 = sorted((xs, xs - o_ * HW))
        lib.extrude([(zf, YE), (zb, YE), (zc, YR - 0.05)], 'z', t0, t1, 'plaster_ochre', 'col', 0)
        for o in side_ops:
            h_window('z', o[0], o[1], o[2], o[3], xs, o_, shutter='shutter_sage', seed=23)
        applied_round_window((zc, YE + 1.3), 0.42, xs, o_, axis='z')
    back_ops = [(cx - 3.0, cx - 1.4, HF + 0.8, HF + 2.45), (cx + 1.4, cx + 3.0, HF + 0.8, HF + 2.45)]
    hwall('x', zb, 1, x0, x1, HF, YE, back_ops, 'plaster_ochre')
    for o in back_ops:
        h_window('x', o[0], o[1], o[2], o[3], zb, 1, shutter='shutter_sage', seed=24)
    for (qx, qz, sx_, sz_) in ((x0, zf, -1, -1), (x1, zf, 1, -1), (x0, zb, -1, 1), (x1, zb, 1, 1)):
        quoins(qx, qz, sx_, sz_, HF, YE - 0.1, la=0.6, lb=0.38, h=0.44, depth=HW, mat='fence_white')
    lib.frame(x0 - 0.12, x1 + 0.12, zf - 0.12, zb + 0.12, 0.4, YE - 0.62, YE - 0.36, 'fence_white', 'nc', 0.06)
    y_at = lib.gable_roof('x', zf, zb, x0, x1, YE, YR, 'roof_terra', ov=0.6, ov_t=0.45, th=0.32, courses=9,
                          barge='fence_white', ridge_mat='roof_terra_dark')
    # two dormers on the street slope
    for xd in (cx - 2.8, cx + 2.8):
        zd = zf + 0.75
        dw = 0.95
        yb0 = y_at(zd) - 0.5
        yde = y_at(zd) + 1.85
        zend = zc - 0.1          # deep enough that the dormer's ridge dives into the main roof
        hwall('x', zd, -1, xd - dw, xd + dw, yb0, yde, [(xd - 0.55, xd + 0.55, y_at(zd) + 0.25, yde - 0.25)], 'plaster_cream')
        for sx_ in (-1, 1):
            xs = xd + sx_ * dw
            t0, t1 = sorted((xs, xs - sx_ * 0.22))
            bx(t0, t1, yb0, yde, zd, zend, 'plaster_cream', 'col', 0.05)
        lib.extrude([(xd - dw, yde), (xd + dw, yde), (xd, yde + 0.95)], 'x', zd, zd + 0.25, 'plaster_cream', 'col', 0)
        h_window('x', xd - 0.55, xd + 0.55, y_at(zd) + 0.25, yde - 0.25, zd, -1, sill=True, seed=int(xd * 3))
        lib.gable_roof('z', xd - dw, xd + dw, zd, zend, yde, yde + 0.95, 'roof_terra', ov=0.22, ov_t=0.28, th=0.22,
                       courses=4, lip=0.06, barge='fence_white', ridge_mat='roof_terra_dark')
    chimney(cx + 2.9, cx + 3.7, zc + 0.3, zc + 1.1, y_at(zc + 0.7) - 0.6, YR + 1.0)
    # porch: two fat turned posts and a little gable roof over the door
    for px in (cx - 1.05, cx + 1.05):
        cyl((px, 0.0, zf - 1.25), 0.2, 0.22, 'limestone_plain', n=16)
        loft([[(px + rr * math.cos(2 * math.pi * j / 16), yy, zf - 1.25 + rr * math.sin(2 * math.pi * j / 16)) for j in range(16)]
              for (rr, yy) in ((0.11, 0.2), (0.14, 0.45), (0.09, 0.9), (0.08, 2.1), (0.12, 2.5), (0.15, 2.75), (0.15, 2.95))],
             'fence_white', 'col', 'smooth')
    bx(cx - 1.3, cx + 1.3, 2.95, 3.15, zf - 1.45, zf, 'fence_white', 'nc', 0.05)
    lib.gable_roof('z', cx - 1.35, cx + 1.35, zf - 1.5, zf - 0.05, 3.15, 3.95, 'roof_terra', ov=0.18, ov_t=0.12, th=0.2,
                   courses=3, lip=0.06, barge='fence_white', ridge_mat='roof_terra_dark')
    bx(cx - 1.25, cx + 1.25, 0.0, HF - 0.12, zf - 1.5, zf, 'limestone_plain', 'col', 0.05)
    wall_lamp((cx + 0.95, HF + 2.1, zf), (0, -1))
    # garden: picket fence with a gate gap, a path, round shrubs and flowers
    picket_fence(cx - 5.4, cx + 5.4, 39.7, gaps=((cx - 0.75, cx + 0.75),))
    bx(cx - 0.75, cx + 0.75, -0.05, 0.05, 39.0, zf - 1.5, 'paving', 'col', 0)
    for (sx_, sz_) in ((-4.3, 41.2), (4.4, 41.0), (-2.2, 42.4), (2.4, 42.5)):
        shrub(cx + sx_, sz_, 0.55, int(sx_ * 13 + sz_))
    flowerbed(cx - 4.8, cx - 1.2, zf - 1.0, zf - 0.35, 501, density=1.6, lavender=0.3)
    flowerbed(cx + 1.2, cx + 4.8, zf - 1.0, zf - 0.35, 502, density=1.6, lavender=0.3)


# ---------------------------------------------------------------- house C: rose villa, limestone ground floor, hipped roof, balcony
def villa(cx, zf=HZ):
    x0, x1 = cx - 4.3, cx + 4.3
    zb = zf + 8.6
    F1, YE = 3.65, 6.85
    YR = YE + 2.9
    bx(x0 - 0.14, x1 + 0.14, 0.0, HF, zf - 0.14, zb + 0.14, 'limestone_plain', 'col', 0.07)
    door = (cx - 0.8, cx + 0.8, HF, HF + 3.0)
    gl = (cx - 3.4, cx - 2.0, HF + 0.75, HF + 2.95)
    gr = (cx + 2.0, cx + 3.4, HF + 0.75, HF + 2.95)
    bd = (cx - 0.75, cx + 0.75, F1 + 0.12, F1 + 2.55)
    ul = (cx - 3.4, cx - 2.0, F1 + 0.7, F1 + 2.45)
    ur = (cx + 2.0, cx + 3.4, F1 + 0.7, F1 + 2.45)
    WALLMAT[0] = 'limestone'
    hwall('x', zf, -1, x0, x1, HF, F1, [door, gl, gr], 'limestone')
    h_door('x', door[0], door[1], door[2], door[3], zf, -1, 'door_navy', arch=True, steps_n=2)
    h_window('x', gl[0], gl[1], gl[2], gl[3], zf, -1, arch=True, seed=31)
    h_window('x', gr[0], gr[1], gr[2], gr[3], zf, -1, arch=True, seed=32)
    WALLMAT[0] = 'plaster_rose'
    hwall('x', zf, -1, x0, x1, F1, YE, [bd, ul, ur], 'plaster_rose')
    h_window('x', bd[0], bd[1], bd[2], bd[3], zf, -1, sill=False, seed=33)
    h_window('x', ul[0], ul[1], ul[2], ul[3], zf, -1, shutter='shutter_blue', box='shutter_blue', seed=34)
    h_window('x', ur[0], ur[1], ur[2], ur[3], zf, -1, shutter='shutter_blue', box='shutter_blue', seed=35)
    side_g = [(zf + 2.4, zf + 3.8, HF + 0.8, HF + 2.9), (zf + 5.2, zf + 6.6, HF + 0.8, HF + 2.9)]
    side_u = [(zf + 2.4, zf + 3.8, F1 + 0.7, F1 + 2.45), (zf + 5.2, zf + 6.6, F1 + 0.7, F1 + 2.45)]
    for (xs, o_) in ((x0, -1), (x1, 1)):
        WALLMAT[0] = 'limestone'
        hwall('z', xs, o_, zf, zb, HF, F1, side_g, 'limestone')
        for o in side_g:
            h_window('z', o[0], o[1], o[2], o[3], xs, o_, arch=True, seed=36)
        WALLMAT[0] = 'plaster_rose'
        hwall('z', xs, o_, zf, zb, F1, YE, side_u, 'plaster_rose')
        for o in side_u:
            h_window('z', o[0], o[1], o[2], o[3], xs, o_, shutter='shutter_blue', seed=37)
    back_g = [(cx - 1.2, cx + 1.2, HF + 0.8, HF + 2.9)]
    back_u = [(cx - 2.6, cx - 1.2, F1 + 0.7, F1 + 2.45), (cx + 1.2, cx + 2.6, F1 + 0.7, F1 + 2.45)]
    WALLMAT[0] = 'limestone'
    hwall('x', zb, 1, x0, x1, HF, F1, back_g, 'limestone')
    for o in back_g:
        h_window('x', o[0], o[1], o[2], o[3], zb, 1, panes=3, seed=38)
    WALLMAT[0] = 'plaster_rose'
    hwall('x', zb, 1, x0, x1, F1, YE, back_u, 'plaster_rose')
    for o in back_u:
        h_window('x', o[0], o[1], o[2], o[3], zb, 1, shutter='shutter_blue', seed=39)
    # string course, quoins on the rose floor, a deep cornice with little brackets under the eaves
    lib.frame(x0 - 0.16, x1 + 0.16, zf - 0.16, zb + 0.16, 0.5, F1 - 0.14, F1 + 0.16, 'trim', 'nc', 0.07)
    for (qx, qz, sx_, sz_) in ((x0, zf, -1, -1), (x1, zf, 1, -1), (x0, zb, -1, 1), (x1, zb, 1, 1)):
        quoins(qx, qz, sx_, sz_, F1 + 0.2, YE - 0.3, la=0.65, lb=0.4, h=0.46, depth=HW)
    lib.frame(x0 - 0.16, x1 + 0.16, zf - 0.16, zb + 0.16, 0.5, YE - 0.42, YE - 0.16, 'trim', 'nc', 0.07)
    ka = acc('nc', 0.04)
    for k in range(11):
        u = x0 + 0.2 + (x1 - x0 - 0.4) * k / 10
        bx(u - 0.09, u + 0.09, YE - 0.62, YE - 0.2, zf - 0.5, zf - 0.1, 'trim', a=ka)
        bx(u - 0.09, u + 0.09, YE - 0.62, YE - 0.2, zb + 0.1, zb + 0.5, 'trim', a=ka)
    for k in range(11):
        u = zf + 0.2 + (zb - zf - 0.4) * k / 10
        bx(x0 - 0.5, x0 - 0.1, YE - 0.62, YE - 0.2, u - 0.09, u + 0.09, 'trim', a=ka)
        bx(x1 + 0.1, x1 + 0.5, YE - 0.62, YE - 0.2, u - 0.09, u + 0.09, 'trim', a=ka)
    lib.hip_roof(x0, x1, zf, zb, YE + 0.42, YR, 'roof_terra', ov=0.6, th=0.28, courses=8, ridge_mat='roof_terra_dark')
    for (chx, chz) in ((cx - 2.6, zf + 6.0), (cx + 2.6, zf + 6.0)):
        chimney(chx - 0.4, chx + 0.4, chz - 0.4, chz + 0.4, YE, YR + 0.5, 'plaster_rose')
    # balcony on two fat curly brackets, with round balusters
    bz0 = zf - 1.05
    bx(cx - 1.7, cx + 1.7, F1 - 0.1, F1 + 0.12, bz0, zf, 'trim', 'col', 0.07)
    for sx_ in (-1, 1):
        px = cx + sx_ * 1.2
        pts = [(zf, F1 - 0.1), (bz0 + 0.15, F1 - 0.1)]
        for k in range(9):
            q = k / 8
            pts.append((bz0 + 0.15 + (zf - bz0 - 0.15) * (1 - math.cos(q * math.pi / 2)), F1 - 0.1 - 1.0 * math.sin(q * math.pi / 2) ** 0.8))
        lib.extrude([(z_, y_) for (z_, y_) in pts], 'z', px - 0.13, px + 0.13, 'trim', 'nc', 0.05)
    ba = acc('col', 'smooth')
    xs_ = [cx - 1.55 + 3.1 * k / 12 for k in range(13)]
    zs_ = [bz0 + 0.12 + (zf - bz0 - 0.2) * k / 3 for k in range(4)]
    posts = [(x, bz0 + 0.12) for x in xs_] + [(cx - 1.55, z) for z in zs_[1:]] + [(cx + 1.55, z) for z in zs_[1:]]
    for (px, pz) in posts:
        loft([[(px + rr * math.cos(2 * math.pi * j / 12), F1 + yy, pz + rr * math.sin(2 * math.pi * j / 12)) for j in range(12)]
              for (rr, yy) in ((0.05, 0.12), (0.075, 0.3), (0.045, 0.55), (0.06, 0.75), (0.05, 0.86))], 'trim', a=ba)
    bx(cx - 1.65, cx + 1.65, F1 + 0.86, F1 + 1.02, bz0 + 0.04, bz0 + 0.22, 'trim', 'col', 0.06)
    for sx_ in (-1, 1):
        bx(min(cx + sx_ * 1.47, cx + sx_ * 1.65), max(cx + sx_ * 1.47, cx + sx_ * 1.65), F1 + 0.86, F1 + 1.02, bz0 + 0.04, zf, 'trim', 'col', 0.06)
    for (px, pz) in ((cx - 1.3, bz0 + 0.45), (cx + 1.3, bz0 + 0.45)):
        cyl((px, F1 + 0.12, pz), 0.16, 0.3, 'roof_terra', n=16, r_top=0.2)
        blob((px, F1 + 0.55, pz), (0.24, 0.22, 0.24), 'leaf_a', 2, int(px * 7), 0.04)
        for k in range(5):
            blob((px + 0.15 * math.cos(k * 1.3), F1 + 0.66 + 0.04 * (k % 2), pz + 0.15 * math.sin(k * 1.3)), (0.07, 0.06, 0.07), 'flower_pink', 2, k, 0.0)
    wall_lamp((cx - 1.25, HF + 2.2, zf), (0, -1))
    wall_lamp((cx + 1.25, HF + 2.2, zf), (0, -1))
    # garden wall with rounded coping, ball-topped gate piers, clipped hedges, a little round tree
    gw = acc('col', 0.06)
    for (a0, a1) in ((x0 - 0.6, cx - 1.0), (cx + 1.0, x1 + 0.6)):
        bx(a0, a1, 0.0, 0.62, 39.45, 39.85, 'limestone', a=gw)
        bx(a0 - 0.05, a1 + 0.05, 0.62, 0.8, 39.38, 39.92, 'trim', 'nc', 0.08)
    for gx in (cx - 1.15, cx + 1.15):
        bx(gx - 0.25, gx + 0.25, 0.0, 1.25, 39.4, 39.9, 'limestone', 'col', 0.07)
        bx(gx - 0.31, gx + 0.31, 1.25, 1.42, 39.34, 39.96, 'trim', 'nc', 0.07)
        blob((gx, 1.68, 39.65), (0.22, 0.22, 0.22), 'trim', 2, 1, 0.0)
    bx(cx - 1.0, cx + 1.0, -0.05, 0.05, 39.0, zf - 1.1, 'paving', 'col', 0)
    for sx_ in (-1, 1):
        prism(rounded_rect(cx + sx_ * 3.0, 40.6, 1.7, 0.45, 0.4, 6), 0.0, 1.0, 'hedge', 'col', 0.12)
    tree(cx + 3.3, zf - 2.2, 4.6, 777, sub=3)


townhouse(-14.6)
cottage(0.0)
villa(14.6)

# ================================================================== markers
marker('marker__spawn', (0.0, 0.2, 27.0), 'T12345')

# ================================================================== build, engrave, export
objs = lib.build_objects(None)
for o in objs:
    if o.name in ('T345__col__lintel', 'T345__col__marblewall'):
        lib.apply_modifiers(o)
tv, tf = text_geo('CITY HALL', 0.66, 0.2, spacing=1.3)
tv = [(x, y + 6.55, z + PO_Z1 - 0.05) for (x, y, z) in tv]
lib.engrave('T345__col__lintel', tv, tf, 'oak_dark')
ev, ef = emblem_cutter((MCX, UL + 2.75, MZ0 + 0.2), 0.62, 0.03)
lib.engrave('T345__col__marblewall', ev, ef, 'bronze')
for nm in ('T345__col__lintel', 'T345__col__marblewall'):
    o = bpy.data.objects[nm]
    print('CHECK', nm, len(o.data.vertices), [m.name for m in o.data.materials])

for o in bpy.context.scene.objects:
    o.select_set(True)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True,
                          export_lights=False, export_cameras=False, export_extras=False,
                          export_image_format='AUTO')
print('exported', OUT, 'objects', len(objs), 'lights', len(LIGHTS))
