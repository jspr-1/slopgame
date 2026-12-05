"""Clothes: tops (with an optional inner layer), bottoms. Every garment is a loft offset from the shared
body, so all of them fit the one skeleton and swap freely. Material slots:
  top / top2 (inner layer) / trim (buttons, zips, strings) / bottom / belt / metal
"""
import math

from mathutils import Matrix, Vector

import charlib as L
TOPW = None
import parts_body as PB
from charlib import V, TAU, pchip, smooth, clamp, lerp


# ------------------------------------------------------------------ helpers

def centroid(r):
    return sum(r, V()) / len(r)


def lip_rows(r, nb, thk, depth=0.02, closed=True):
    """Rows that roll the end ring r over into an inner surface (r's neighbour ring is nb)."""
    c = centroid(r)
    t = (c - centroid(nb))
    t = t.normalized() if t.length > 1e-8 else V((0, 0, -1))
    mid, inner, deep = [], [], []
    for p in r:
        nin = (c - p)
        nin = nin - t * nin.dot(t)
        nin = nin.normalized() if nin.length > 1e-8 else V()
        mid.append(p + t * thk * 0.55 + nin * thk * 0.5)
        inner.append(p + nin * thk)
        deep.append(p + nin * thk * 1.1 - t * depth)
    return [deep, inner, mid]


def shell(part, rows, mat, bones, lip0=0.0, lip1=0.0, depth0=0.02, depth1=0.02, sharp=4.0, cap0=False, cap1=False):
    rows = list(rows)
    if lip0:
        rows = lip_rows(rows[0], rows[1], lip0, depth0) + rows
    if lip1:
        rows = rows + lip_rows(rows[-1], rows[-2], lip1, depth1)[::-1]
    return part.grid(rows, mat, bones, closed=True, sharp=sharp, cap0=cap0, cap1=cap1)


def loop_tube(part, pts, r, mat, bones, n=10, rb=None, ref=None, sharp=4.0):
    """A tube along a closed loop (piping, ribbed bands, belts)."""
    m = len(pts)
    rows = []
    c = centroid(pts)
    for i in range(m):
        t = pts[(i + 1) % m] - pts[i - 1]
        refv = ref if ref is not None else (pts[i] - c)
        ex, ey = L.perp_frame(t, refv)
        rr = r(i / m) if callable(r) else r
        bb = (rb(i / m) if callable(rb) else rb) if rb is not None else rr
        rows.append(L.ring(pts[i], ex, ey, rr, bb, n))
    rows.append(rows[0])
    part.grid(rows, mat, bones, closed=True, sharp=sharp)


def upper_weights(p):
    if p.z > 1.46:
        return PB.neck_weights(p)
    w = PB.torso_weights(p)
    k = smooth(1.42, 1.47, p.z)
    if k > 0:
        nw = PB.neck_weights(p)
        w = {b: v * (1 - k) for b, v in w.items()}
        for b, v in nw.items():
            w[b] = w.get(b, 0) + v * k
    return w


def torso_rows(prof, z0, z1, nz=26, n=40, open_fn=None, ex_n=2.5):
    rows = []
    for i in range(nz + 1):
        z = lerp(z0, z1, i / nz)
        if open_fn is None:
            rows.append(PB.torso_ring(z, prof, n, ex_n))
        else:
            a = open_fn(z)
            full = []
            for j in range(n):
                th = a + (TAU - 2 * a) * j / (n - 1)
                full.append(th)
            w, d, cy, bu = prof(z)
            r = []
            for th in full:
                x = L.se(math.sin(th), ex_n) * w
                yy = -L.se(math.cos(th), 2.2) * d
                if bu > 0 and math.cos(th) > 0:
                    lobe = math.exp(-((abs(math.sin(th)) * w - 0.062) / 0.045) ** 2)
                    yy -= bu * lobe * math.cos(th) ** 0.5
                r.append(V((x, cy + yy, z)))
            rows.append(r)
    return rows


def surf_point(prof, z, th, off=0.0, ex_n=2.5):
    w, d, cy, bu = prof(z)
    x = L.se(math.sin(th), ex_n) * (w + off)
    yy = -L.se(math.cos(th), 2.2) * (d + off)
    if bu > 0 and math.cos(th) > 0:
        lobe = math.exp(-((abs(math.sin(th)) * w - 0.062) / 0.045) ** 2)
        yy -= bu * lobe * math.cos(th) ** 0.5
    return V((x, cy + yy, z))


def sleeve(part, s, t1, slack, mat, cuff=0.0, n=20, flare=0.0, roll=0.0):
    """Sleeve on arm s from inside the shoulder to arm parameter t1."""
    path = PB.arm_path(s, 0.0, t1, max(8, int(26 * t1) + 4))
    sl = slack if callable(slack) else (lambda t, k=slack: k)

    def rad(u):
        t = u * t1
        return PB.arm_radius_skin(t) + sl(t) + flare * smooth(0.6, 1.0, u)

    def radb(u):
        t = u * t1
        return PB.arm_radius_skin(t) * (1.08 if t < 0.5 else 0.94) + sl(t) + flare * smooth(0.6, 1.0, u)
    rows = []
    m = len(path)
    for i in range(m):
        tg = path[min(i + 1, m - 1)] - path[max(i - 1, 0)]
        ex, ey = L.perp_frame(tg, V((s, 0, 0)))
        u = i / (m - 1)
        rows.append(L.ring(path[i], ex, ey, rad(u), radb(u), n))
    # dome closing the top inside the shoulder
    tg = (path[1] - path[0]).normalized()
    ex, ey = L.perp_frame(tg, V((s, 0, 0)))
    a, b = rad(0), radb(0)
    dome = []
    for k in range(1, 4):
        ang = (math.pi / 2) * k / 3.6
        dome.append(L.ring(path[0] - tg * math.sin(ang) * a * 0.8, ex, ey, a * math.cos(ang), b * math.cos(ang), n))
    rows = dome[::-1] + rows
    shell(part, rows, mat, PB.arm_weights(s), lip1=roll or 0.006, depth1=0.03, cap0=True)
    if cuff:
        # a ribbed / buttoned cuff band at the end
        r = rows[-1]
        c = centroid(r)
        tgn = (c - centroid(rows[-2])).normalized()
        band0 = [c + (p - c) * 1.0 - tgn * cuff for p in r]
        band1 = [c + (p - c) * 1.0 for p in r]
    return rows


def lapel_piping(part, pts, r, mat, bones):
    L.tube(part, pts, r, mat, bones, n=8, ref=V((0, -1, 0)), round0=1, round1=1)


# ------------------------------------------------------------------ collars

def neck_loop(z, rx=0.05, ry=0.048, cy=0.006, n=28, gap=0.0, front_drop=0.0):
    pts = []
    for j in range(n):
        th = gap + (TAU - 2 * gap) * j / (n - (1 if gap == 0 else 1))
        if gap == 0:
            th = TAU * j / n
        x = math.sin(th) * rx
        y = cy - math.cos(th) * ry
        zz = z - front_drop * max(0.0, math.cos(th)) ** 2
        pts.append(V((x, y, zz)))
    return pts


def crew_collar(part, mat, z=1.478, rx=0.052, ry=0.05, thick=0.0075, drop=0.012):
    loop_tube(part, neck_loop(z, rx, ry, 0.006, 32, front_drop=drop), thick, mat, upper_weights, n=10, rb=thick * 0.8)


def turtleneck(part, mat):
    rows = []
    for i in range(9):
        z = lerp(1.455, 1.565, i / 8)
        k = 1.0 + 0.04 * math.sin(math.pi * i / 8)
        rows.append([V((p.x * k, p.y, z)) for p in neck_loop(z, 0.051, 0.052, 0.008, 32)])
    shell(part, rows, mat, upper_weights, lip1=0.009, depth1=0.03)
    # the fold: a fat roll a third of the way up
    loop_tube(part, neck_loop(1.53, 0.055, 0.056, 0.008, 32), 0.012, mat, upper_weights, n=12, rb=0.009)


def shirt_collar(part, mat, open_front=False, wide=1.0, z=1.468):
    """Folded shirt collar: band around the neck, falling leaves that point down the chest."""
    n = 26
    a0 = 0.35 if not open_front else 0.7
    rows = []
    for j in range(n):
        u = j / (n - 1)
        th = a0 + (TAU - 2 * a0) * u
        front = max(0.0, math.cos(th))          # 1 at the front tips
        tip = smooth(0.55, 1.0, front)
        cx, cy = math.sin(th), -math.cos(th)
        rin = 0.05
        # cross-section in (radial r, height z): band up, fold, leaf down and out
        sec = [(rin, z), (rin + 0.002, z + 0.04 - 0.012 * front), (rin + 0.012, z + 0.046 - 0.012 * front),
               (rin + 0.03 * wide + 0.02 * tip, z + 0.004 - 0.03 * tip), (rin + 0.022 * wide + 0.03 * tip, z - 0.01 - 0.045 * tip)]
        if open_front:
            sec[-1] = (sec[-1][0] + 0.02 * tip, sec[-1][1] + 0.01 * tip)
        prof = []
        for (r, zz) in sec:
            prof.append(V((cx * r * 1.04, 0.006 + cy * r, zz)))
        # give it thickness: walk the section out and back
        back = [q + (V((cx, cy, 0)) * 0.004) + V((0, 0, 0.0)) for q in prof[::-1]]
        rows.append(prof + back)
    part.grid(rows, mat, upper_weights, closed=True, cap0=True, cap1=True)


# ------------------------------------------------------------------ tops

def top_w(p):
    return PB.torso_weights(p, True, 0.3)


def build_top(kind, fit, inner=None):
    """kind: tee, longsleeve, turtleneck, sweater, shirt, shirt_short, polo, hoodie, blazer, cardigan, camp."""
    name = 'top_%s%s_%s' % (kind, ('_' + inner) if inner else '', fit)
    p = L.Part(name, 'top')
    hides = ['body_torso_m', 'body_torso_f']
    long_sleeve = kind in ('longsleeve', 'turtleneck', 'sweater', 'shirt', 'hoodie', 'blazer', 'cardigan')
    if long_sleeve:
        hides.append('body_arms')
    loose = {'hoodie': 0.024, 'sweater': 0.018, 'cardigan': 0.02, 'blazer': 0.022, 'camp': 0.018}.get(kind, 0.014)
    hem = {'tee': 0.90, 'polo': 0.9, 'longsleeve': 0.9, 'turtleneck': 0.92, 'sweater': 0.9, 'shirt': 0.88, 'shirt_short': 0.88,
           'hoodie': 0.87, 'blazer': 0.86, 'cardigan': 0.88, 'camp': 0.9}[kind]
    if fit == 'f':
        hem += 0.02

    def add(z):
        a = loose
        a += 0.008 * smooth(1.0, hem, z)          # a little blouse at the hem
        if kind == 'blazer':
            a += 0.008 * smooth(1.34, 1.42, z)    # shoulder pads
        return a

    prof0 = PB.torso_profile(fit, 0.0)

    def prof(z):
        w, d, c, b = prof0(z)
        a = add(z)
        # near the neck the slack fades so the shirt hugs the collar line
        a *= 1.0 - 0.75 * smooth(1.44, 1.49, z)
        return w + a, d + a, c, b
    open_fn = None
    if kind in ('blazer', 'cardigan', 'camp'):
        zb = {'blazer': 1.08, 'cardigan': 1.02, 'camp': 0.9}[kind]
        top_a = {'blazer': 0.72, 'cardigan': 0.62, 'camp': 0.5}[kind]
        bot_a = {'blazer': 0.3, 'cardigan': 0.1, 'camp': 0.12}[kind]

        def open_fn(z, zb=zb, top_a=top_a, bot_a=bot_a):
            if z >= zb:
                return lerp(0.05, top_a, smooth(zb, 1.47, z) ** 0.8)
            return lerp(0.05, bot_a, smooth(zb, hem, z))
    rows = torso_rows(prof, hem, 1.485, 28, 44, open_fn)
    if open_fn is None:
        shell(p, rows, 'top', top_w, lip0=0.007, depth0=0.03)
    else:
        p.grid(rows, 'top', top_w, closed=False)
        # rolled front edges and hem
        for side in (0, -1):
            edge = [r[side] for r in rows]
            L.tube(p, edge, 0.0055, 'top', top_w, n=8, ref=V((0, -1, 0)), round0=1, round1=1)
        hem_pts = rows[0]
        L.tube(p, hem_pts, 0.006, 'top', top_w, n=8, ref=V((0, 0, -1)), round0=1, round1=1)
        build_inner(p, fit, inner or 'tee', hem, kind)
    # sleeves
    sl_t = {'tee': 0.27, 'polo': 0.28, 'shirt_short': 0.3, 'camp': 0.32}.get(kind, 0.985)
    for s in (1, -1):
        slack = (lambda t: 0.011 + 0.006 * smooth(0.0, 0.3, t)) if long_sleeve else (lambda t: 0.012 + 0.004 * smooth(0.0, 0.2, t))
        if kind in ('hoodie', 'sweater'):
            slack = lambda t: 0.014 + 0.008 * smooth(0.0, 0.3, t) + 0.004 * smooth(0.75, 0.95, t)
        if kind == 'blazer':
            slack = lambda t: 0.013 + 0.008 * smooth(0.0, 0.3, t)
        rows_s = sleeve(p, s, sl_t, slack, 'top', flare=0.006 if not long_sleeve else 0.0, roll=0.006)
        if long_sleeve:
            # cuff: a band at the wrist (ribbed on knits, an inner shirt cuff peeking out of jackets)
            path = PB.arm_path(s, 0.9, 0.995, 6)
            if kind in ('blazer',):
                path2 = PB.arm_path(s, 0.95, 1.0, 5)
                L.tube(p, path2, lambda t: 0.031, 'top2', PB.arm_weights(s), n=16, ref=V((s, 0, 0)), cap0=False, cap1=False)
                rr = [L.ring(q, *L.perp_frame(path2[-1] - path2[-2], V((s, 0, 0))), 0.031, 0.031, 16) for q in path2[-1:]]
            elif kind in ('hoodie', 'sweater', 'turtleneck', 'cardigan'):
                L.tube(p, path, lambda t: 0.034 + 0.002 * math.sin(math.pi * t), 'top', PB.arm_weights(s), n=18,
                       ref=V((s, 0, 0)), round1=1, cap0=True)
            elif kind == 'shirt':
                L.tube(p, path, lambda t: 0.035, 'top', PB.arm_weights(s), n=18, ref=V((s, 0, 0)), round1=1, cap0=True)
    # collars and details
    if kind in ('tee',):
        crew_collar(p, 'top', thick=0.007)
    elif kind == 'longsleeve':
        crew_collar(p, 'top', thick=0.0075)
    elif kind == 'sweater':
        crew_collar(p, 'top', thick=0.01, drop=0.006)
        hem_band(p, prof, hem, 'top')
    elif kind == 'turtleneck':
        turtleneck(p, 'top')
    elif kind in ('shirt', 'shirt_short'):
        shirt_collar(p, 'top')
        placket(p, prof, hem, 'top', 'trim', fit)
        if fit == 'm':
            pocket_patch(p, prof, 0.035, 1.3, 'top')
    elif kind == 'polo':
        shirt_collar(p, 'top', wide=0.8)
        placket(p, prof, 1.33, 'top', 'trim', fit, buttons=2)
    elif kind == 'hoodie':
        hood(p, 'top')
        hem_band(p, prof, hem, 'top')
        kangaroo(p, prof, 'top')
        for sx in (-1, 1):
            a = V((sx * 0.032, -0.07, 1.44))
            pts = [a, a + V((sx * 0.004, -0.012, -0.06)), a + V((sx * 0.006, -0.016, -0.14))]
            pts = [surf_point(prof, q.z, math.atan2(q.x, -q.y), 0.004) if q.z < 1.42 else q for q in pts]
            L.tube(p, L.catmull(pts, 8), 0.0035, 'trim', upper_weights, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
            L.ellipsoid(p, pts[-1] + V((0, -0.002, -0.006)), (0.005, 0.005, 0.009), 'trim', top_w, n=8, m=6)
    elif kind == 'blazer':
        lapels(p, prof, open_fn, 1.08, 'top')
        pocket_flap(p, prof, 1.0, 0.85, 'top')
        pocket_flap(p, prof, 1.0, -0.85, 'top')
        breast_pocket(p, prof, 1.3, 0.62 if True else 0, 'top')
        button(p, surf_point(prof, 1.065, 0.1, 0.006), 'trim')
    elif kind == 'cardigan':
        for k in range(5):
            z = lerp(1.0, 1.2, k / 4) if k < 5 else 0
            if z < 1.02:
                continue
            button(p, surf_point(prof, z, open_fn(z) + 0.05, 0.005), 'trim', r=0.007)
        hem_band(p, prof, hem, 'top', open_fn=open_fn)
    elif kind == 'camp':
        shirt_collar(p, 'top', open_front=True, wide=1.1)
    return p, hides


def hem_band(p, prof, hem, mat, open_fn=None):
    rows = []
    for k in range(4):
        z = hem + 0.012 + 0.012 * k
        if open_fn is None:
            rows.append(PB.torso_ring(z, lambda zz: tuple(v + (0.003 if i < 2 else 0) for i, v in enumerate(prof(zz))), 44))
    if rows:
        shell(p, rows, mat, top_w)


def build_inner(p, fit, inner, hem, kind):
    """Inner layer seen in the V of a jacket: a shell slightly inside the jacket, plus its collar."""
    prof0 = PB.torso_profile(fit, 0.0)

    def prof(z):
        w, d, c, b = prof0(z)
        a = 0.012 * (1.0 - 0.6 * smooth(1.44, 1.49, z))
        return w + a, d + a, c, b
    z0 = max(hem + 0.02, 0.9)
    rows = torso_rows(prof, z0, 1.485, 22, 36)
    shell(p, rows, 'top2', top_w)
    if inner == 'turtle':
        turtleneck(p, 'top2')
    elif inner == 'shirt':
        shirt_collar(p, 'top2')
        placket(p, prof, z0, 'top2', 'trim2', fit, buttons=4)
    elif inner == 'tie':
        shirt_collar(p, 'top2')
        tie(p, prof)
    else:
        crew_collar(p, 'top2', thick=0.006, drop=0.03 if fit == 'f' else 0.012)


def placket(p, prof, z0, mat, btn_mat, fit, buttons=6):
    z1 = 1.455
    pts = [surf_point(prof, lerp(z0 + 0.01, z1, k / 14), 0.0, 0.002) for k in range(15)]
    L.tube(p, pts, 0.004, mat, top_w, n=8, rb=0.012, ref=V((0, -1, 0)), round0=1, round1=1)
    for k in range(buttons):
        z = lerp(z1 - 0.03, z0 + 0.06, k / max(1, buttons - 1))
        button(p, surf_point(prof, z, 0.0, 0.0055), btn_mat, r=0.0055)


def button(p, c, mat, r=0.0075):
    L.ellipsoid(p, c, (r, r * 0.5, r), mat, top_w if c.z < 1.44 else upper_weights, n=12, m=6)


def pocket_patch(p, prof, th0, z0, mat):
    for sx in (1,):
        pts = []
        for (a, z) in ((th0 + 0.15, z0 + 0.05), (th0 + 0.55, z0 + 0.05), (th0 + 0.55, z0 - 0.04), (th0 + 0.15, z0 - 0.04)):
            pts.append(surf_point(prof, z, a, 0.002))
        L.tube(p, pts, 0.0025, mat, top_w, n=6, ref=V((0, -1, 0)), round0=1, round1=1)


def breast_pocket(p, prof, z, th, mat):
    pts = [surf_point(prof, z + 0.004 * k / 6, th + 0.32 * k / 6, 0.003) for k in range(7)]
    L.tube(p, pts, 0.004, mat, top_w, n=6, rb=0.009, ref=V((0, -1, 0)), round0=1, round1=1)


def pocket_flap(p, prof, z, th, mat):
    rows = []
    for k in range(7):
        a = th + (0.42 if th > 0 else -0.42) * k / 6
        top = surf_point(prof, z, a, 0.004)
        bot = surf_point(prof, z - 0.035, a, 0.006)
        rows.append([top, bot, bot + V((0, 0, 0)) + (bot - top).cross(V((0, 0, 1))).normalized() * 0.0, top])
    pts = [surf_point(prof, z - 0.006, th + (0.42 if th > 0 else -0.42) * k / 8, 0.006) for k in range(9)]
    L.tube(p, pts, 0.006, mat, top_w, n=8, rb=0.017, ref=V((0, -1, 0)), round0=1, round1=1)


def lapels(p, prof, open_fn, zb, mat):
    """Notched lapels folded back along the V, plus the roll collar round the back of the neck."""
    for side in (1, -1):
        rows = []
        n = 14
        for k in range(n + 1):
            u = k / n
            z = lerp(1.455, zb + 0.005, u)
            a = open_fn(z)
            width = 0.33 * (1 - u) ** 0.9 + 0.02
            if u < 0.12:
                width *= 0.6 + 0.4 * (u / 0.12)      # the notch at the top
            edge = surf_point(prof, z, side * a, 0.004)
            mid = surf_point(prof, z, side * (a + width * 0.5), 0.007)
            out = surf_point(prof, z + 0.012 * (1 - u), side * (a + width), 0.005)
            rows.append([edge, mid, out])
        # thickness: duplicate under
        under = [[q - (q - V((0, 0.0, q.z))).normalized() * 0.003 for q in r[::-1]] for r in rows]
        rows2 = [r + u2 for r, u2 in zip(rows, under)]
        p.grid(rows2, mat, top_w, closed=True, cap0=True, cap1=True)
    # roll collar at the back of the neck
    pts = []
    for j in range(17):
        th = lerp(0.62, TAU - 0.62, j / 16)
        x = math.sin(th) * 0.064
        y = 0.008 - math.cos(th) * 0.062
        pts.append(V((x, y, 1.47 + 0.012 * (1 - abs(math.cos(th))))))
    L.tube(p, pts, 0.012, mat, upper_weights, n=10, rb=0.016, ref=V((0, 0, 1)), round0=2, round1=2)


def hood(p, mat):
    pts = []
    for j in range(19):
        th = lerp(0.75, TAU - 0.75, j / 18)
        back = (1 - math.cos(th)) / 2      # 0 at the front tips, 1 at the back
        x = math.sin(th) * (0.075 + 0.01 * back)
        y = 0.01 - math.cos(th) * (0.07 + 0.03 * back)
        pts.append(V((x, y, 1.465 + 0.03 * back)))
    L.tube(p, pts, lambda t: 0.018 + 0.03 * math.sin(math.pi * t) ** 2, mat, upper_weights, n=14,
           rb=lambda t: 0.016 + 0.018 * math.sin(math.pi * t) ** 2, ref=V((0, 0, 1)), round0=3, round1=3)


def kangaroo(p, prof, mat):
    rows = []
    for k in range(6):
        z = lerp(0.95, 1.1, k / 5)
        half = lerp(0.62, 0.46, k / 5)
        r = []
        for j in range(9):
            a = lerp(-half, half, j / 8)
            r.append(surf_point(prof, z, a, 0.006 * math.sin(math.pi * (j / 8)) ** 0.5 + 0.001))
        rows.append(r)
    p.grid(rows, mat, top_w, closed=False)
    for side in (1, -1):
        pts = [rows[k][0 if side < 0 else -1] for k in range(6)]
        L.tube(p, pts, 0.004, mat, top_w, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
    pts = rows[-1]
    L.tube(p, pts, 0.004, mat, top_w, n=6, ref=V((0, 0, 1)), round0=1, round1=1)


def tie(p, prof):
    knot = surf_point(prof, 1.455, 0.0, 0.012)
    L.ellipsoid(p, knot, (0.013, 0.01, 0.016), 'tie', upper_weights, n=12, m=8)
    rows = []
    for k in range(12):
        z = lerp(1.44, 1.1, k / 11)
        w = lerp(0.012, 0.03, smooth(0, 0.8, k / 11))
        c = surf_point(prof, z, 0.0, 0.006)
        rows.append([c + V((-w, 0, 0)), c + V((0, -0.004, 0)), c + V((w, 0, 0)), c + V((0, 0.003, 0))])
    tip = surf_point(prof, 1.07, 0.0, 0.006)
    p.grid(rows, 'tie', top_w, closed=True, cap0=True)
    L.tube(p, [rows[-1][1].lerp(rows[-1][3], 0.5), tip], 0.006, 'tie', top_w, n=8, rb=0.002, ref=V((1, 0, 0)), round1=2)


# ------------------------------------------------------------------ bottoms

def pelvis_rows(add, z0, z1, n=40, nz=8):
    prof = PB.torso_profile('m', add)
    return torso_rows(prof, z0, z1, nz, n), prof


def build_bottom(kind):
    """kind: trousers, jeans, wide, joggers, shorts, skirt, skirt_midi."""
    name = 'bottom_' + kind
    p = L.Part(name, 'bottom')
    hides = []
    waist = 1.0
    if kind in ('trousers', 'jeans', 'wide', 'joggers', 'shorts'):
        add = 0.014 if kind != 'joggers' else 0.018
        rows, prof = pelvis_rows(add, 0.86, waist)
        shell(p, rows, 'bottom', PB.torso_weights, lip1=0.006, depth1=0.02, cap0=True)
        # waistband
        loop_tube(p, PB.torso_ring(waist - 0.018, lambda z: tuple(v + (add + 0.003 if i < 2 else 0) for i, v in enumerate(PB.torso_profile('m')(z))), 44),
                  0.014, 'bottom', PB.torso_weights, n=8, rb=0.004)
        t1 = {'shorts': 0.4, 'wide': 0.975, 'joggers': 0.95}.get(kind, 0.955)
        if kind != 'shorts':
            hides.append('body_legs')
        for s in (1, -1):
            def slack(t, kind=kind):
                if kind == 'wide':
                    return 0.02 + 0.032 * smooth(0.25, 1.0, t)
                if kind == 'joggers':
                    return 0.024 - 0.012 * smooth(0.8, 0.95, t)
                if kind == 'jeans':
                    return 0.013 + 0.004 * smooth(0.6, 1.0, t)
                if kind == 'shorts':
                    return 0.022 + 0.012 * t
                return 0.015 + 0.006 * smooth(0.55, 1.0, t)
            path = PB.leg_path(s, 0.0, t1, max(10, int(30 * t1) + 4))
            m = len(path)
            rws = []
            for i in range(m):
                tg = path[min(i + 1, m - 1)] - path[max(i - 1, 0)]
                ex, ey = L.perp_frame(tg, V((s, 0, 0)))
                t = t1 * i / (m - 1)
                r = PB.leg_radius_skin(t) + slack(t)
                rb = PB.leg_radius_skin(t) * (1.05 if 0.55 < t < 0.85 else 1.0) + slack(t)
                c = path[i]
                if kind != 'shorts' and t > 0.97:
                    # the break: hem sits on the shoe, a touch lower at the back
                    c = c + V((0, 0.004, -0.01 * smooth(0.93, 1.0, t)))
                rws.append(L.ring(c, ex, ey, r, rb, 22))
            shell(p, rws, 'bottom', PB.leg_weights(s), lip1=0.006 if kind != 'joggers' else 0.0, depth1=0.03, cap0=True)
            if kind == 'joggers':
                cp = PB.leg_path(s, 0.93, 0.99, 6)
                L.tube(p, cp, lambda t: 0.033, 'bottom', PB.leg_weights(s), n=20, ref=V((s, 0, 0)), round1=1, cap0=True)
            if kind in ('trousers', 'wide'):
                # pressed crease down the front of each leg
                cr = []
                for i in range(2, m - 2):
                    t = t1 * i / (m - 1)
                    c = path[i]
                    r = PB.leg_radius_skin(t) + slack(t)
                    cr.append(c + V((0, -1, 0)) * (r + 0.0005))
                L.tube(p, cr, 0.0018, 'bottom', PB.leg_weights(s), n=6, ref=V((1, 0, 0)), round0=1, round1=1)
        # pockets and fly
        for s in (1, -1):
            pts = [surf_point(prof, waist - 0.02, s * 0.62, 0.002), surf_point(prof, waist - 0.075, s * 0.95, 0.002)]
            L.tube(p, L.catmull([pts[0], pts[0].lerp(pts[1], 0.5) + V((0, -0.004, 0)), pts[1]], 6), 0.0022, 'bottom', PB.torso_weights,
                   n=6, ref=V((0, -1, 0)), round0=1, round1=1)
        fly = [surf_point(prof, lerp(waist - 0.03, 0.89, k / 5), 0.06 * smooth(0.6, 1, k / 5), 0.0015) for k in range(6)]
        L.tube(p, fly, 0.0018, 'bottom', PB.torso_weights, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
        if kind == 'jeans':
            for s in (1, -1):
                # back pockets
                pts = [surf_point(prof, z, a, 0.0025) for (a, z) in ((s * 2.5, 0.985), (s * 2.95, 0.985), (s * 2.9, 0.915), (s * 2.7, 0.9), (s * 2.55, 0.92))]
                L.tube(p, pts + pts[:1], 0.002, 'bottom', PB.torso_weights, n=6, ref=V((0, 1, 0)))
    else:
        # skirts: one loft around both legs, flaring to the hem
        hem_z = 0.5 if kind == 'skirt' else 0.32
        rows = []
        nz = 18
        for i in range(nz + 1):
            z = lerp(waist, hem_z, i / nz)
            u = i / nz
            w0, d0, c0, _ = PB.torso_profile('f', 0.016)(min(z, 1.0)) if z > 0.84 else PB.torso_profile('f', 0.016)(0.84)
            if kind == 'skirt':
                w = max(w0, 0.152 + 0.006 * u) if z < 0.93 else w0 + 0.004
                d = max(d0, 0.098 + 0.004 * u) if z < 0.93 else d0 + 0.004
                pleat = 0.0
            else:
                w = max(w0, 0.15) + 0.075 * smooth(0, 1, u) ** 1.3 + 0.01
                d = max(d0, 0.1) + 0.06 * smooth(0, 1, u) ** 1.3 + 0.01
                pleat = 0.006 * smooth(0.1, 1.0, u)
            r = []
            n = 64
            for j in range(n):
                th = TAU * j / n
                wave = 1.0 + pleat * math.sin(th * 18) * 3.0
                r.append(V((math.sin(th) * w * wave, c0 + 0.006 - math.cos(th) * d * wave, z)))
            rows.append(r)

        def skirt_w(q):
            z = q.z
            k = smooth(0.95, 0.75, z) * (0.85 if kind == 'skirt' else 0.6)
            side = smooth(-0.05, 0.05, q.x)
            w = PB.torso_weights(q) if z > 0.84 else {'hips': 1.0}
            w = {b: v * (1 - k) for b, v in w.items()}
            if k > 0:
                w['thigh.L'] = w.get('thigh.L', 0) + k * side
                w['thigh.R'] = w.get('thigh.R', 0) + k * (1 - side)
            return w
        shell(p, rows, 'bottom', skirt_w, lip1=0.005, depth1=0.04)
        loop_tube(p, PB.torso_ring(waist - 0.015, PB.torso_profile('f', 0.02), 44), 0.014, 'bottom', PB.torso_weights, n=8, rb=0.004)
    return p, hides


def build_belt(kind='leather'):
    p = L.Part('acc_belt', 'acc')
    prof = PB.torso_profile('m', 0.02)
    loop_tube(p, PB.torso_ring(0.975, prof, 48), 0.016, 'belt', PB.torso_weights, n=8, rb=0.0045)
    c = surf_point(prof, 0.975, 0.0, 0.006)
    rows = []
    for k in range(4):
        rows.append(L.ring(c + V((0, -0.002 * k, 0)), V((1, 0, 0)), V((0, 0, 1)), 0.02 - 0.002 * (k == 3), 0.017 - 0.002 * (k == 3), 16, 4.0))
    p.grid(rows, 'metal', PB.torso_weights, closed=True, cap1=True)
    return p
