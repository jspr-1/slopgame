"""Skin parts: the shared body (neck, torso, arms, hands, legs) and the heads with their faces."""
import math

from mathutils import Matrix, Vector

import charlib as L
from charlib import V, TAU, pchip, smooth, clamp

# ------------------------------------------------------------------ bone sets
TORSO_B = ['hips', 'spine', 'chest']


def arm_b(s):
    sd = 'L' if s > 0 else 'R'
    return ['upper_arm.' + sd, 'forearm.' + sd, 'hand.' + sd]


def leg_b(s):
    sd = 'L' if s > 0 else 'R'
    return ['thigh.' + sd, 'shin.' + sd]


def layer_thigh_k(z):
    """How much the thighs pull the pelvis of clothes. Tops and bottoms share it so an untucked hem and
    the trousers under it move together; only the crotch (below 0.9) follows the legs fully."""
    return 0.3 + 0.7 * smooth(0.9, 0.86, z)


def layer_weights(p):
    return torso_weights(p, True, layer_thigh_k)


def torso_weights(p, extra_shoulders=True, thigh_k=1.0):
    """Torso skin and shirts: spine chain by height, the shoulders take the upper outer corner."""
    z = p.z
    w = {}
    # spine chain blend by height
    hz = [('hips', 0.98), ('spine', 1.12), ('chest', 1.32)]
    if z <= hz[0][1]:
        w['hips'] = 1.0
    elif z >= hz[-1][1]:
        w['chest'] = 1.0
    else:
        for i in range(len(hz) - 1):
            a, za = hz[i]
            b, zb = hz[i + 1]
            if za <= z <= zb:
                t = smooth(0, 1, (z - za) / (zb - za))
                w[a] = 1 - t
                w[b] = t
    if extra_shoulders:
        ax = abs(p.x)
        k = smooth(0.06, 0.13, ax) * smooth(1.26, 1.38, z)
        if k > 0:
            sd = 'L' if p.x > 0 else 'R'
            w = {b: v * (1 - k) for b, v in w.items()}
            # the outer shoulder cap rides the upper arm a little so raised arms pull the seam
            ka = smooth(0.12, 0.17, ax) * smooth(1.30, 1.40, z) * 0.55
            w['shoulder.' + sd] = k * (1 - ka)
            if ka > 0:
                w['upper_arm.' + sd] = k * ka
    # thighs pull the bottom of the pelvis
    tk = thigh_k(z) if callable(thigh_k) else thigh_k
    kl = smooth(0.96, 0.86, z) * smooth(0.02, 0.07, abs(p.x)) * tk
    if kl > 0:
        sd = 'L' if p.x > 0 else 'R'
        w = {b: v * (1 - kl) for b, v in w.items()}
        w['thigh.' + sd] = w.get('thigh.' + sd, 0) + kl
    return w


def limb_weights(chain, root_bone=None, root_k=None):
    """Weights along an arm or leg: blend between consecutive bones near the joint."""
    def f(p):
        best = None
        ws = {}
        for b in chain:
            d, t = L.seg_dist(p, L.bh(b), L.bt(b))
            ws[b] = 1.0 / (d + 0.006) ** 6
        tot = sum(ws.values())
        ws = {b: v / tot for b, v in ws.items()}
        if root_bone and root_k:
            k = root_k(p)
            if k > 0:
                ws = {b: v * (1 - k) for b, v in ws.items()}
                ws[root_bone] = ws.get(root_bone, 0) + k
        return ws
    return f


def arm_weights(s):
    sd = 'L' if s > 0 else 'R'
    sh = L.bh('upper_arm.' + sd)

    def rk(p):
        # near the shoulder joint, share with the shoulder (clavicle) so the seam into the torso holds
        d = (p - sh).length
        return 0.5 * smooth(0.07, 0.0, d) * smooth(1.30, 1.42, p.z)
    return limb_weights(arm_b(s), 'shoulder.' + sd, rk)


def leg_weights(s):
    sd = 'L' if s > 0 else 'R'

    def rk(p):
        return 0.5 * smooth(0.90, 0.99, p.z)
    return limb_weights(leg_b(s), 'hips', rk)


def neck_weights(p):
    z = p.z
    if z < 1.43:
        t = smooth(1.38, 1.45, z)
        return {'chest': 1 - t, 'neck': t}
    t = smooth(1.50, 1.56, z)
    return {'neck': 1 - t, 'head': t}


# ------------------------------------------------------------------ arm / leg paths (rest)

def arm_path(s, t0=0.0, t1=1.0, n=22):
    sd = 'L' if s > 0 else 'R'
    pts = [L.bh('upper_arm.' + sd) + V((-s * 0.016, 0, -0.004)), L.bh('upper_arm.' + sd).lerp(L.bt('upper_arm.' + sd), 0.5),
           L.bh('forearm.' + sd), L.bh('forearm.' + sd).lerp(L.bt('forearm.' + sd), 0.5), L.bt('forearm.' + sd)]
    full = L.catmull(pts, 200)
    a, b = int(t0 * 199), int(t1 * 199)
    sub = full[a:b + 1]
    return [sub[int(round(i * (len(sub) - 1) / (n - 1)))] for i in range(n)]


ARM_T_ELBOW = 0.52   # arm path parameter at the elbow (by chord length)


def arm_radius_skin(t):
    return pchip([(0, 0.034), (0.12, 0.033), (0.3, 0.03), (0.5, 0.026), (0.6, 0.027), (0.75, 0.026), (1.0, 0.021)])(t)


def leg_path(s, t0=0.0, t1=1.0, n=26):
    sd = 'L' if s > 0 else 'R'
    pts = [L.bh('thigh.' + sd) + V((0, 0, 0.03)), L.bh('thigh.' + sd).lerp(L.bt('thigh.' + sd), 0.5), L.bh('shin.' + sd),
           L.bh('shin.' + sd).lerp(L.bt('shin.' + sd), 0.45), L.bt('shin.' + sd)]
    full = L.catmull(pts, 240)
    a, b = int(t0 * 239), int(t1 * 239)
    sub = full[a:b + 1]
    return [sub[int(round(i * (len(sub) - 1) / (n - 1)))] for i in range(n)]


LEG_T_KNEE = 0.5


def leg_radius_skin(t):
    return pchip([(0, 0.062), (0.1, 0.057), (0.3, 0.048), (0.48, 0.039), (0.55, 0.038), (0.68, 0.04), (0.85, 0.03), (1.0, 0.025)])(t)


# ------------------------------------------------------------------ torso profile

def torso_profile(fit='m', add=0.0):
    """Half width, half depth, centre y and front bulge along z for the torso surface (+add of slack)."""
    if fit == 'f':
        W = pchip([(0.84, 0.118), (0.93, 0.132), (1.0, 0.126), (1.08, 0.104), (1.17, 0.108), (1.26, 0.118), (1.34, 0.124), (1.40, 0.126), (1.44, 0.108), (1.47, 0.074), (1.49, 0.045)])
        D = pchip([(0.84, 0.075), (0.95, 0.088), (1.08, 0.076), (1.18, 0.08), (1.28, 0.086), (1.36, 0.08), (1.42, 0.07), (1.47, 0.055), (1.49, 0.042)])
        bust = pchip([(1.15, 0.0), (1.22, 0.022), (1.27, 0.03), (1.32, 0.018), (1.38, 0.0)])
    else:
        W = pchip([(0.84, 0.116), (0.93, 0.126), (1.0, 0.122), (1.08, 0.114), (1.17, 0.118), (1.26, 0.126), (1.34, 0.134), (1.40, 0.138), (1.44, 0.116), (1.47, 0.08), (1.49, 0.047)])
        D = pchip([(0.84, 0.074), (0.95, 0.084), (1.08, 0.08), (1.18, 0.085), (1.28, 0.09), (1.36, 0.086), (1.42, 0.074), (1.47, 0.056), (1.49, 0.043)])
        bust = pchip([(1.15, 0.0), (1.27, 0.008), (1.38, 0.0)])
    C = pchip([(0.84, 0.004), (1.0, 0.0), (1.2, -0.004), (1.4, 0.004), (1.49, 0.008)])

    def at(z):
        return W(z) + add, D(z) + add, C(z), bust(z)
    return at


def torso_ring(z, prof, n=32, ex_n=2.5, front_open=None):
    w, d, cy, bu = prof(z)
    pts = []
    for j in range(n):
        th = TAU * j / n          # 0 = front (-Y), pi/2 = left (+X)
        x = L.se(math.sin(th), ex_n) * w
        yy = -L.se(math.cos(th), 2.2) * d
        # bust / chest bulge in front, two lobes
        if bu > 0 and math.cos(th) > 0:
            lobe = math.exp(-((abs(math.sin(th)) * w - 0.062) / 0.045) ** 2)
            yy -= bu * lobe * math.cos(th) ** 0.5
        pts.append(V((x, cy + yy, z)))
    return pts


# ------------------------------------------------------------------ body build

def build_body(fit='m'):
    parts = {}
    # neck
    p = L.Part('body_neck', 'body')
    path = [V((0, 0.01, 1.40)), V((0, 0.006, 1.47)), V((0, 0.004, 1.52)), V((0, 0.012, 1.58))]
    L.tube(p, L.catmull(path, 10), lambda t: L.lerp(0.043, 0.036, smooth(0, 0.5, t)), 'skin', neck_weights, n=20,
           rb=lambda t: L.lerp(0.044, 0.038, smooth(0, 0.5, t)), ref=V((1, 0, 0)))
    parts['body_neck'] = p
    # torso (rarely seen: under every top)
    p = L.Part('body_torso_' + fit, 'body')
    prof = torso_profile(fit, -0.012)
    zs = [0.84 + (1.49 - 0.84) * i / 26 for i in range(27)]
    L.Part.grid(p, [torso_ring(z, prof) for z in zs], 'skin', torso_weights, cap0=True, cap1=True)
    parts['body_torso_' + fit] = p
    # arms
    p = L.Part('body_arms', 'body')
    for s in (1, -1):
        L.tube(p, arm_path(s, 0, 1, 26), arm_radius_skin, 'skin', arm_weights(s), n=18, ref=V((s, 0, 0)),
               rb=lambda t: arm_radius_skin(t) * (1.08 if t < 0.5 else 0.94), cap0=True, cap1=True)
    parts['body_arms'] = p
    # hands
    p = L.Part('body_hands', 'body')
    for s in (1, -1):
        build_hand(p, s)
    parts['body_hands'] = p
    # legs
    p = L.Part('body_legs', 'body')
    for s in (1, -1):
        L.tube(p, leg_path(s, 0, 1, 30), leg_radius_skin, 'skin', leg_weights(s), n=20, ref=V((s, 0, 0)),
               rb=lambda t: leg_radius_skin(t) * (1.05 if 0.55 < t < 0.85 else 1.0), cap0=True, cap1=True)
    parts['body_legs'] = p
    return parts


def build_hand(p, s):
    sd = 'L' if s > 0 else 'R'
    hb = 'hand.' + sd
    w0 = L.bh(hb)
    # palm: rounded slab from the wrist to the knuckles, palm facing in (-s X)
    rows = []
    for i in range(9):
        t = i / 8
        z = L.lerp(w0.z + 0.012, 0.786, t)
        cx = s * (L.lerp(0.233, 0.2385, t) + L.ARM_DX)
        cy = L.lerp(0.002, -0.0005, t)
        wy = L.lerp(0.023, 0.036, smooth(0, 0.6, t))     # half width (across the fingers)
        wx = L.lerp(0.014, 0.0125, t)                       # half thickness
        if t > 0.85:
            k = (t - 0.85) / 0.15
            wx *= 1 - 0.25 * k
            wy *= 1 - 0.06 * k
        ring = []
        for j in range(18):
            th = TAU * j / 18
            ring.append(V((cx + L.se(math.cos(th), 3.0) * wx, cy + L.se(math.sin(th), 3.0) * wy, z)))
        rows.append(ring)
    p.grid(rows, 'skin', [hb, 'forearm.' + sd], cap0=True, cap1=0.006, sharp=6)
    # fingers
    for f, (y, zk, l1, l2) in L.FINGERS.items():
        b1, b2 = 'f_%s1.%s' % (f, sd), 'f_%s2.%s' % (f, sd)
        a, m, e = L.bh(b1), L.bt(b1), L.bt(b2)
        r = 0.0084 if f != 'pinky' else 0.0074
        path = L.catmull([a + V((0, 0, 0.006)), a.lerp(m, 0.5), m, m.lerp(e, 0.5), e], 12)
        L.tube(p, path, lambda t, r=r: r * L.lerp(1.0, 0.86, t), 'skin', [b1, b2, hb], n=12, ref=V((s, 0, 0)),
               rb=lambda t, r=r: r * L.lerp(1.06, 0.9, t), round1=3, cap0=True, sharp=8)
    # thumb
    b1, b2 = 'thumb1.' + sd, 'thumb2.' + sd
    a, m, e = L.bh(b1), L.bt(b1), L.bt(b2)
    path = L.catmull([a + V((s * 0.004, 0.012, 0.012)), a, m, e], 12)
    L.tube(p, path, lambda t: L.lerp(0.0125, 0.0092, t), 'skin', [b1, b2, hb], n=12, ref=V((s, 0, 0)),
           round1=3, cap0=True, sharp=8)


# ------------------------------------------------------------------ heads

HEAD_Z0 = 1.488
HEAD_H = 0.315
CRANIUM_C = V((0, 0.012, 1.69))
HEAD_SURF = None

HEADS = {
    # long friendly bean jaw (the reference men)
    'A': dict(W=[(0.0, 0.07), (0.12, 0.068), (0.28, 0.083), (0.44, 0.1), (0.58, 0.108), (0.72, 0.111), (1.0, 0.111)],
              F=[(0.0, -0.07), (0.12, -0.104), (0.3, -0.106), (0.46, -0.1), (0.6, -0.098), (0.8, -0.093), (1.0, -0.086)],
              nose=1.0, chin=0.14, fem=False),
    # softer, rounder jaw (the reference women)
    'B': dict(W=[(0.0, 0.066), (0.12, 0.066), (0.28, 0.08), (0.44, 0.098), (0.58, 0.107), (0.72, 0.111), (1.0, 0.111)],
              F=[(0.0, -0.058), (0.12, -0.09), (0.3, -0.097), (0.46, -0.096), (0.6, -0.096), (0.8, -0.092), (1.0, -0.085)],
              nose=0.86, chin=0.16, fem=True),
    # broad, square jaw (older / sturdier)
    'C': dict(W=[(0.0, 0.08), (0.12, 0.081), (0.28, 0.094), (0.44, 0.104), (0.58, 0.109), (0.72, 0.111), (1.0, 0.111)],
              F=[(0.0, -0.064), (0.12, -0.094), (0.3, -0.1), (0.46, -0.098), (0.6, -0.097), (0.8, -0.092), (1.0, -0.085)],
              nose=1.12, chin=0.12, fem=False),
}
BACK = [(0.0, -0.016), (0.12, 0.004), (0.26, 0.05), (0.42, 0.098), (0.58, 0.12), (0.74, 0.127), (1.0, 0.118)]
DOME = 0.6


def head_shape(v):
    d = HEADS[v]
    W = pchip(d['W'])
    F = pchip(d['F'])
    Bk = pchip(BACK)
    chin = d['chin']

    def cap(s):
        if s > DOME:
            return math.sqrt(max(0.0, 1 - ((s - DOME) / (1 - DOME)) ** 2))
        if s < chin:
            return math.sqrt(max(0.0, 1 - ((chin - s) / chin) ** 2))
        return 1.0

    def at(s):
        # cranium (s > 0.5) is shared by every head so hair and hats fit all of them
        if s >= 0.5:
            w = pchip(HEADS['A']['W'])(s)
            f = pchip(HEADS['A']['F'])(s)
        else:
            k = smooth(0.5, 0.4, s)
            w = L.lerp(pchip(HEADS['A']['W'])(s), W(s), k)
            f = L.lerp(pchip(HEADS['A']['F'])(s), F(s), k)
        b = Bk(s)
        c = cap(s)
        return w * c, (f + b) / 2, (b - f) / 2 * c
    return at


def head_rows(v, n=56, m=44):
    at = head_shape(v)
    rows = []
    ss = []
    for i in range(1, m):
        u = i / m
        # denser near the poles
        s = 0.5 - 0.5 * math.cos(math.pi * u)
        ss.append(s)
    for s in ss:
        w, cy, d = at(s)
        z = HEAD_Z0 + s * HEAD_H
        r = []
        for j in range(n):
            th = TAU * j / n
            x = L.se(math.sin(th), 2.35) * w
            y = cy - L.se(math.cos(th), 2.1) * d
            r.append(V((x, y, z)))
        rows.append(r)
    return rows, ss


def head_weights(p):
    return {'head': 1.0}


def build_head(v, mouth='open'):
    d = HEADS[v]
    name = 'head_%s_%s' % (v, mouth)
    p = L.Part(name, 'head')
    rows, ss = head_rows(v)
    p.grid(rows, 'skin', head_weights, cap0=True, cap1=True)
    surf = L.part_surface(p)
    at = head_shape(v)

    def zs(s):
        return HEAD_Z0 + s * HEAD_H

    def on(x, s, off=0.0):
        loc, nor = surf.front(x, zs(s), off)
        return loc, nor

    # ---- nose: a round bulb on a soft bridge
    k = d['nose']
    loc, nor = on(0.0, 0.45)
    bulb = loc + V((0, -0.012 * k, -0.007))
    L.ellipsoid(p, bulb, (0.022 * k, 0.021 * k, 0.0205 * k), 'skin', head_weights, n=20, m=12)
    loc2, n2 = on(0.0, 0.55)
    top = loc2 - n2 * 0.009
    path = L.catmull([top, top.lerp(bulb, 0.5) + V((0, -0.002, 0)), bulb + V((0, 0.004, 0.006))], 10)
    L.tube(p, path, lambda t: L.lerp(0.0085, 0.017, t * t) * k, 'skin', head_weights, n=16,
           rb=lambda t: L.lerp(0.009, 0.016, t) * k, ref=V((1, 0, 0)), cap0=True, cap1=True)
    # ---- eyes: tall glossy ovals with a catchlight
    for sx in (-1, 1):
        x = sx * 0.041
        loc, nor = on(x, 0.53)
        R = L.basis_from(nor, (sx, 0, 0))
        L.ellipsoid(p, loc - nor * 0.002, (0.0105, 0.0145, 0.0068), 'eye', head_weights, n=18, m=10,
                    rot=L.basis_from(nor, (1, 0, 0)))
        hl = loc + nor * 0.0036 + V((sx * 0.003, 0, 0.0058))
        L.ellipsoid(p, hl, (0.0027, 0.0027, 0.0013), 'eye_hl', head_weights, n=8, m=5, rot=L.basis_from(nor, (1, 0, 0)))
        # brows
        thick = 0.0055 if d['fem'] else 0.0085
        pts = []
        for i in range(11):
            t = i / 10
            xx = sx * L.lerp(0.017, 0.064, t)
            arch = 0.022 * math.sin(math.pi * L.lerp(0.15, 0.95, t)) * (0.55 if not d['fem'] else 0.75)
            sb = 0.632 + arch * 0.9 - 0.012 * t
            q, nq = on(xx, sb, 0.0025)
            pts.append(q)
        L.tube(p, pts, lambda t: 0.0026, 'brow', head_weights, n=10,
               rb=(lambda t: thick * (1.15 - 0.6 * t)) if not d['fem'] else (lambda t: thick * (1.0 - 0.5 * t * t)),
               ref=V((0, -1, 0)), round0=2, round1=2)
        if d['fem']:
            # three little lashes at the outer corner
            for k2 in range(2):
                a = loc + V((sx * (0.006 + 0.003 * k2), 0, 0.009 - 0.002 * k2)) + nor * 0.002
                b = a + V((sx * 0.009, -0.002, 0.004 - 0.002 * k2))
                L.tube(p, [a, a.lerp(b, 0.5) + V((0, 0, 0.001)), b], lambda t: 0.0016 * (1 - 0.7 * t), 'brow', head_weights,
                       n=6, ref=V((0, -1, 0)), round1=1, cap0=True)
    # ---- ears: soft C shapes behind the cheeks
    for sx in (-1, 1):
        s_e = 0.43
        w, cy, dd = at(s_e)
        base = V((sx * w * 0.93, cy + dd * 0.2, zs(s_e)))
        tilt = Matrix.Rotation(sx * math.radians(-14), 3, 'Z') @ Matrix.Rotation(math.radians(-8), 3, 'X')
        pts = []
        for i in range(16):
            a = math.radians(L.lerp(70, 335, i / 15))
            local = V((0, 0.018 * math.cos(a) * -1, 0.026 * math.sin(a)))
            pts.append(base + tilt @ (local + V((sx * 0.007, 0, 0))))
        L.tube(p, pts, lambda t: 0.0068 * (0.8 + 0.4 * math.sin(math.pi * t)), 'skin', head_weights, n=10,
               rb=lambda t: 0.0052, ref=V((sx, 0, 0)), round0=2, round1=2)
        L.ellipsoid(p, base + tilt @ V((sx * 0.002, 0.002, 0)), (0.007, 0.016, 0.022), 'skin', head_weights, n=14, m=8)
    # ---- mouth
    build_mouth(p, surf, zs, mouth, d['fem'])
    return p, surf


def conform_region(p, surf, zs, xs, top, bot, mat, off, cols=22, rows=6):
    """Fill the face region between curves top(x) and bot(x) (in s units), conformed to the face."""
    grid = []
    for i in range(rows + 1):
        r = []
        for j in range(cols + 1):
            x = L.lerp(xs[0], xs[1], j / cols)
            sa, sb = top(x), bot(x)
            s = L.lerp(sa, sb, i / rows)
            loc, nor = surf.front(x, zs(s), off)
            r.append(loc)
        grid.append(r)
    mi = p.mat(mat)
    ids = [[p.add_vert(q, head_weights) for q in r] for r in grid]
    for i in range(rows):
        for j in range(cols):
            # wound to face out of the face (the rows run top to bottom, columns right to left)
            q = (ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1])
            p.faces.append((q, mi, ((0, 0), (0, 1), (1, 1), (1, 0)), True))


def build_mouth(p, surf, zs, kind, fem):
    cz = 0.282
    hw = 0.043 if not fem else 0.038
    if kind == 'open':
        def top(x):
            u = x / hw
            return cz + 0.026 * u * u + 0.004
        def bot(x):
            u = x / hw
            return cz + 0.026 * u * u + 0.004 - 0.07 * max(0.0, 1 - u * u) ** 0.75
        conform_region(p, surf, zs, (-hw, hw), top, bot, 'mouth', 0.0009, cols=26, rows=7)
        th = 0.013

        def tb(x):
            u = x / hw
            return top(x) - th * max(0.0, 1 - u ** 4) ** 0.5
        conform_region(p, surf, zs, (-hw * 0.9, hw * 0.9), lambda x: top(x) - 0.002, tb, 'teeth', 0.0016, cols=22, rows=3)

        def tg_top(x):
            u = x / (hw * 0.55)
            return bot(x) + 0.02 * max(0.0, 1 - u * u) ** 0.6

        conform_region(p, surf, zs, (-hw * 0.55, hw * 0.55), tg_top, lambda x: bot(x) + 0.004, 'tongue', 0.0014, cols=16, rows=3)
        # smile creases at the corners
        for sx in (-1, 1):
            pts = []
            for i in range(6):
                t = i / 5
                x = sx * (hw + 0.002 + 0.004 * t)
                s = top(sx * hw) + 0.004 - 0.022 * t
                loc, _ = surf.front(x, zs(s), 0.001)
                pts.append(loc)
            L.tube(p, pts, lambda t: 0.0016 * (1 - 0.6 * t), 'mouth', head_weights, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
    else:
        # closed smile: one soft line with little corner ticks
        pts = []
        for i in range(15):
            u = -1 + 2 * i / 14
            x = u * hw * 0.85
            s = cz - 0.005 + 0.024 * u * u
            loc, _ = surf.front(x, zs(s), 0.0016)
            pts.append(loc)
        L.tube(p, pts, lambda t: 0.0024 * (0.6 + 0.4 * math.sin(math.pi * t)), 'mouth', head_weights, n=8,
               rb=lambda t: 0.0018, ref=V((0, -1, 0)), round0=1, round1=1)
        for sx in (-1, 1):
            pts = []
            for i in range(4):
                t = i / 3
                x = sx * (hw * 0.85 + 0.003 * t)
                s = cz - 0.005 + 0.024 + 0.006 - 0.012 * t
                loc, _ = surf.front(x, zs(s), 0.0015)
                pts.append(loc)
            L.tube(p, pts, lambda t: 0.0016 * (1 - 0.5 * t), 'mouth', head_weights, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
