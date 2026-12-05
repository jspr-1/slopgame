"""Accessories: glasses, earrings, watch, bow tie, lanyard badge, hats, a folder carried in the hand."""
import math

from mathutils import Matrix, Vector

import charlib as L
import parts_body as PB
import parts_clothes as PC
from charlib import V, TAU, smooth, lerp

HW = {'head': 1.0}


def eye_center(sx):
    surf = PB.HEAD_SURF
    loc, nor = surf.front(sx * 0.039, PB.HEAD_Z0 + 0.53 * PB.HEAD_H, 0.0)
    return loc, nor


def glasses(shape):
    p = L.Part('acc_glasses_' + shape, 'acc_face')
    rims = []
    for sx in (-1, 1):
        c, nor = eye_center(sx)
        c = c + V((0, -0.014, 0.001))
        pts = []
        for j in range(28):
            a = TAU * j / 28
            if shape == 'round':
                x, z = math.cos(a) * 0.024, math.sin(a) * 0.022
            else:
                x = L.se(math.cos(a), 4.0) * 0.027
                z = L.se(math.sin(a), 4.0) * 0.019
            pts.append(c + V((x, 0.003 * (x * sx > 0) * abs(x) / 0.027, z)))
        PC.loop_tube(p, pts, 0.0022 if shape == 'round' else 0.0026, 'frame', HW, n=8, ref=V((0, -1, 0)))
        rows = []
        for k in range(3):
            rows.append([c + (q - c) * (1 - k / 2.0) + V((0, 0.001, 0)) for q in pts])
        p.grid(rows, 'lens', HW, closed=True)
        rims.append((c, pts))
    # bridge
    a = rims[0][0] + V((0.022 if rims[0][0].x < 0 else -0.022, 0, 0.006))
    b = rims[1][0] + V((-0.022 if rims[1][0].x > 0 else 0.022, 0, 0.006))
    L.tube(p, L.catmull([a, (a + b) / 2 + V((0, -0.004, 0.006)), b], 8), 0.0019, 'frame', HW, n=6, ref=V((0, -1, 0)))
    # temples back to the ears
    for (c, pts), sx in zip(rims, (-1, 1)):
        hinge = c + V((sx * 0.027, 0.004, 0.004))
        w, cy, d = PB.head_shape('A')(0.5)
        ear = V((sx * (w + 0.004), cy + d * 0.25, PB.HEAD_Z0 + 0.47 * PB.HEAD_H))
        L.tube(p, L.catmull([hinge, hinge.lerp(ear, 0.5) + V((sx * 0.006, 0, 0)), ear], 10), 0.0018, 'frame', HW, n=6,
               rb=0.0026, ref=V((0, 0, 1)), round1=1, cap0=True)
    return p


def earrings():
    p = L.Part('acc_earrings', 'acc_ears')
    at = PB.head_shape('A')
    for sx in (-1, 1):
        w, cy, d = at(0.36)
        c = V((sx * (w * 0.93 + 0.012), cy + d * 0.2, PB.HEAD_Z0 + 0.33 * PB.HEAD_H))
        pts = [c + V((0, math.cos(a) * 0.009, -0.009 + math.sin(a) * 0.009)) for a in [TAU * j / 20 for j in range(20)]]
        PC.loop_tube(p, pts, 0.0022, 'gold', HW, n=8, ref=V((sx, 0, 0)))
    return p


def watch():
    p = L.Part('acc_watch', 'acc_wrist')
    s = 1
    path = PB.arm_path(s, 0.93, 0.96, 3)
    c = path[1]
    tg = (path[2] - path[0]).normalized()
    ex, ey = L.perp_frame(tg, V((1, 0, 0)))
    pts = L.ring(c, ex, ey, 0.026, 0.028, 22)
    PC.loop_tube(p, pts, 0.0045, 'acc', PB.arm_weights(s), n=8, rb=0.002, ref=None)
    face = c + ex * 0.028
    rows = [L.ring(face + ex * k * 0.003, ey, tg, 0.011, 0.011, 18) for k in range(3)]
    p.grid(rows, 'metal', PB.arm_weights(s), closed=True, cap1=True)
    return p


def bowtie():
    p = L.Part('acc_bowtie', 'acc_neck')
    c = V((0, -0.052, 1.47))
    L.ellipsoid(p, c, (0.007, 0.006, 0.008), 'tie', PC.upper_weights, n=10, m=6)
    for sx in (-1, 1):
        rows = []
        for k in range(6):
            u = k / 5
            x = sx * lerp(0.004, 0.034, u)
            h = lerp(0.006, 0.018, u ** 0.7)
            rows.append(L.ring(c + V((x, -0.002 + 0.004 * u * u, 0)), V((0, 0, 1)), V((0, 1, 0)), h, 0.0045, 12))
        p.grid(rows, 'tie', PC.upper_weights, closed=True, cap0=True, cap1=True, flip=sx < 0)
    return p


def lanyard():
    p = L.Part('acc_lanyard', 'acc_neck')
    prof = PB.torso_profile('m', 0.03)
    pts = []
    for j in range(13):
        th = lerp(-1.25, 1.25, j / 12) + math.pi
        pts.append(V((math.sin(th) * 0.062, 0.006 - math.cos(th) * 0.058, 1.47 + 0.008 * math.cos(th * 0.5) ** 2)))
    # down the chest to the badge
    left = [pts[-1], PC.surf_point(prof, 1.4, 0.55, 0.004), PC.surf_point(prof, 1.3, 0.2, 0.006), PC.surf_point(prof, 1.23, 0.04, 0.008)]
    right = [pts[0], PC.surf_point(prof, 1.4, -0.55, 0.004), PC.surf_point(prof, 1.3, -0.2, 0.006), PC.surf_point(prof, 1.23, -0.04, 0.008)]
    cord = L.catmull(right[::-1], 8)[::-1] + pts[1:-1] + L.catmull(left, 8)
    L.tube(p, cord, 0.0026, 'acc', PC.upper_weights, n=6, rb=0.0055, ref=V((0, -1, 0)))
    badge_c = PC.surf_point(prof, 1.18, 0.0, 0.014)
    rows = []
    for k in range(4):
        rows.append(L.ring(badge_c + V((0, -0.0012 * k, 0)), V((1, 0, 0)), V((0, 0, 1)), 0.027 - 0.002 * (k == 3), 0.038 - 0.002 * (k == 3), 16, 6.0))
    p.grid(rows, 'paper', PB.torso_weights, closed=True, cap0=True, cap1=True, flip=True)
    rows = []
    for k in range(2):
        rows.append(L.ring(badge_c + V((0, -0.0047 - 0.0008 * k, 0.026)), V((1, 0, 0)), V((0, 0, 1)), 0.024, 0.008, 12, 6.0))
    p.grid(rows, 'acc', PB.torso_weights, closed=True, cap1=True, flip=True)
    L.ellipsoid(p, badge_c + V((0, -0.0052, -0.004)), (0.011, 0.001, 0.011), 'skin', PB.torso_weights, n=10, m=5)
    return p


def hat(kind, PH):
    p = L.Part('acc_' + kind, 'acc_head')
    if kind == 'beanie':
        line = lambda th: 30.0 + 6.0 * math.cos(th * math.pi / 180.0) - 14.0 * smooth(120, 180, th)
        PH.cap(p, line, lambda th, t: 0.024 + 0.01 * smooth(0.5, 1.0, t), edge=0.016, mat='acc', rows=18)
        # folded brim
        pts = []
        for j in range(40):
            th = 360.0 * j / 40
            a = line(th if th <= 180 else 360 - th)
            q, nor = PH.scalp(th, a + 4, 0.03)
            pts.append(q)
        PC.loop_tube(p, pts, 0.02, 'acc', HW, n=10, rb=0.012)
    elif kind == 'cap':
        line = lambda th: 38.0 - 6 * smooth(60, 180, th)
        PH.cap(p, line, lambda th, t: 0.02, edge=0.014, mat='acc', rows=16)
        # brim to the front
        rows = []
        for k in range(8):
            u = k / 7
            r = []
            for j in range(17):
                th = lerp(-62, 62, j / 16)
                q, nor = PH.scalp(th, 37, 0.018)
                fwd = V((math.sin(th * math.pi / 180), -math.cos(th * math.pi / 180), 0))
                r.append(q + fwd * 0.075 * u * (1 - 0.35 * (abs(th) / 62) ** 2) + V((0, 0, -0.014 * u * u)))
            rows.append(r)
        top = [[q + V((0, 0, 0.003)) for q in r] for r in rows]
        bot = [[q + V((0, 0, -0.003)) for q in r] for r in rows]
        sec = [top[i] + bot[i][::-1] for i in range(len(rows))]
        p.grid(list(map(list, zip(*sec))), 'acc2', HW, closed=False)
        p.grid([[top[i][j] for i in range(8)] + [bot[i][j] for i in range(7, -1, -1)] for j in (0, 16)], 'acc2', HW, closed=False)
        q, nor = PH.scalp(0, 89, 0.022)
        L.ellipsoid(p, q, (0.008, 0.008, 0.004), 'acc2', HW, n=10, m=5)
    elif kind == 'bucket':
        line = lambda th: 26.0 - 10 * smooth(60, 180, th)
        PH.cap(p, line, lambda th, t: 0.028, edge=0.02, mat='acc', rows=16)
        pts = []
        rows = []
        for k in range(5):
            u = k / 4
            r = []
            for j in range(40):
                th = 360.0 * j / 40
                a = line(th if th <= 180 else 360 - th)
                q, nor = PH.scalp(th, a, 0.03)
                d = V((q.x, q.y - PH.C.y, 0)).normalized()
                r.append(q + d * 0.055 * u + V((0, 0, -0.03 * u)))
            rows.append(r)
        top = rows
        bot = [[q + V((0, 0, -0.005)) for q in r] for r in rows]
        p.grid(top, 'acc', HW, closed=True, flip=True)
        p.grid(bot, 'acc', HW, closed=True)
        PC.loop_tube(p, top[-1], 0.004, 'acc', HW, n=6)
    return p


def folder():
    p = L.Part('acc_folder', 'acc_hand')
    s = -1
    sd = 'R'
    w = {'hand.' + sd: 1.0}
    x = s * (0.226 + L.ARM_DX)
    y0, y1, z0, z1 = -0.13, 0.11, 0.55, 0.8
    rows = []
    for k in range(4):
        r = []
        th = 0.012 * (1 if k in (1, 2) else 0.7)
        xx = x + s * (0.0 if k < 2 else 0.0)
        for (y, z) in ((y0, z0), (y1, z0), (y1, z1), (y0, z1)):
            pass
    pts = []
    for j in range(24):
        a = TAU * j / 24
        y = L.se(math.cos(a), 8.0) * (y1 - y0) / 2 + (y0 + y1) / 2
        z = L.se(math.sin(a), 8.0) * (z1 - z0) / 2 + (z0 + z1) / 2
        pts.append((y, z))
    rows = [[V((x - 0.007 + 0.014 * k / 3, y, z)) for (y, z) in pts] for k in range(4)]
    p.grid(rows, 'acc', w, closed=True, cap0=True, cap1=True, flip=True)
    # papers peeking out
    rows = [[V((x - 0.004 + 0.008 * k, y * 0.96 + 0.002, min(z, z1 + 0.008) - 0.004)) for (y, z) in pts] for k in range(2)]
    p.grid(rows, 'paper', w, closed=True, cap0=True, cap1=True, flip=True)
    return p


def build_all(PH):
    out = [glasses('round'), glasses('square'), earrings(), watch(), bowtie(), lanyard(), PC.build_belt(), folder()]
    for k in ('beanie', 'cap', 'bucket'):
        out.append(hat(k, PH))
    return out
