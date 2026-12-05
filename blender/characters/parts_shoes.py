"""Shoes: chunky cartoon footwear lofted heel to toe. Materials: shoe / sole / shoe2 (accents, laces)."""
import math

from mathutils import Vector

import charlib as L
from charlib import V, TAU, pchip, smooth, lerp

Y_HEEL = 0.07
Y_TOE = -0.215
SCALE = 1.12


def shoe_weights(s):
    sd = 'L' if s > 0 else 'R'

    def f(p):
        k = smooth(-0.075, -0.115, p.y)
        w = {'foot.' + sd: 1 - k, 'toe.' + sd: k}
        ks = smooth(0.12, 0.17, p.z)
        if ks > 0:
            w = {b: v * (1 - ks) for b, v in w.items()}
            w['shin.' + sd] = ks
        return w
    return f


STYLES = {
    # w: half width; h: upper height above the sole top; sole: thickness; toe: toe spring
    'sneaker': dict(w=[(0, 0.036), (0.1, 0.043), (0.35, 0.046), (0.62, 0.053), (0.82, 0.051), (0.95, 0.042), (1, 0.03)],
                    h=[(0, 0.078), (0.12, 0.088), (0.3, 0.086), (0.48, 0.06), (0.7, 0.045), (0.9, 0.036), (1, 0.02)],
                    sole=0.032, toe=0.012, length=1.0),
    'runner': dict(w=[(0, 0.036), (0.1, 0.043), (0.35, 0.045), (0.62, 0.052), (0.82, 0.05), (0.95, 0.04), (1, 0.03)],
                   h=[(0, 0.08), (0.12, 0.09), (0.3, 0.086), (0.48, 0.058), (0.7, 0.042), (0.9, 0.032), (1, 0.018)],
                   sole=0.036, toe=0.018, length=1.0),
    'oxford': dict(w=[(0, 0.034), (0.1, 0.04), (0.35, 0.042), (0.62, 0.048), (0.82, 0.045), (0.95, 0.034), (1, 0.022)],
                   h=[(0, 0.068), (0.12, 0.074), (0.3, 0.074), (0.48, 0.052), (0.7, 0.038), (0.9, 0.03), (1, 0.016)],
                   sole=0.018, toe=0.01, length=1.03),
    'loafer': dict(w=[(0, 0.035), (0.1, 0.042), (0.35, 0.044), (0.62, 0.05), (0.82, 0.048), (0.95, 0.038), (1, 0.026)],
                   h=[(0, 0.055), (0.12, 0.058), (0.3, 0.062), (0.48, 0.05), (0.7, 0.04), (0.9, 0.031), (1, 0.017)],
                   sole=0.022, toe=0.01, length=1.0),
    'boot': dict(w=[(0, 0.037), (0.1, 0.043), (0.35, 0.045), (0.62, 0.05), (0.82, 0.048), (0.95, 0.038), (1, 0.026)],
                 h=[(0, 0.1), (0.12, 0.1), (0.3, 0.1), (0.48, 0.062), (0.7, 0.044), (0.9, 0.034), (1, 0.018)],
                 sole=0.022, toe=0.008, length=0.98, shaft=0.2, heel=0.035),
    'workboot': dict(w=[(0, 0.039), (0.1, 0.046), (0.35, 0.048), (0.62, 0.055), (0.82, 0.054), (0.95, 0.045), (1, 0.032)],
                     h=[(0, 0.1), (0.12, 0.1), (0.3, 0.1), (0.48, 0.07), (0.7, 0.052), (0.9, 0.042), (1, 0.024)],
                     sole=0.034, toe=0.01, length=1.02, shaft=0.175),
    'flat': dict(w=[(0, 0.033), (0.1, 0.039), (0.35, 0.041), (0.62, 0.047), (0.82, 0.044), (0.95, 0.034), (1, 0.022)],
                 h=[(0, 0.045), (0.12, 0.048), (0.3, 0.05), (0.48, 0.04), (0.7, 0.034), (0.9, 0.028), (1, 0.014)],
                 sole=0.014, toe=0.008, length=1.0, heel=0.03),
}


def build_shoes(style):
    st = STYLES[style]
    p = L.Part('shoes_' + style, 'shoes')
    W0 = pchip(st['w'])
    H0 = pchip(st['h'])
    W = lambda u: W0(u) * SCALE
    H = lambda u: H0(u) * SCALE
    sole = st['sole']
    toe = st['toe']
    heel = st.get('heel', 0.0)
    y0, y1 = Y_HEEL, Y_HEEL + (Y_TOE - Y_HEEL) * st['length']
    for s in (1, -1):
        cx0 = s * L.FOOT_X
        wts = shoe_weights(s)
        ns = 30
        up_rows, sole_rows = [], []

        def cap(u):
            a = 1.0
            if u < 0.08:
                a = math.sqrt(max(0.0, 1 - ((0.08 - u) / 0.08) ** 2))
            if u > 0.9:
                a = math.sqrt(max(0.0, 1 - ((u - 0.9) / 0.1) ** 2))
            return max(a, 0.0)

        def lift(u):
            return toe * smooth(0.78, 1.0, u) ** 1.5 + 0.004 * smooth(0.12, 0.0, u)

        def zsole(u):
            # heel block lifts the heel end of the sole top
            return sole + heel * smooth(0.45, 0.25, u)
        us = [0.5 - 0.5 * math.cos(math.pi * i / ns) for i in range(1, ns)]
        for u in us:
            y = lerp(y0, y1, u)
            c = cap(u)
            w = W(u) * c
            h = H(u) * c ** 0.7
            cx = cx0 - s * 0.006 * smooth(0.5, 1.0, u)
            zt = zsole(u) + lift(u)
            r = []
            for j in range(28):
                th = TAU * j / 28            # 0 = top
                x = L.se(math.sin(th), 2.6) * w
                if math.cos(th) >= 0:
                    z = zt - 0.004 + L.se(math.cos(th), 2.2) * (h + 0.004)
                else:
                    z = zt - 0.004 + math.cos(th) * 0.006
                r.append(V((cx + s * x, y, z)))
            if s < 0:
                r = r[::-1]
            up_rows.append(r)
            # sole: rounded slab, a touch wider
            ws = (W(u) + 0.006) * c
            r2 = []
            zb = lift(u) * 0.9
            for j in range(24):
                th = TAU * j / 24
                x = L.se(math.sin(th), 4.0) * ws
                z = zb + (zt - zb) * (0.5 + 0.5 * L.se(math.cos(th), 4.0)) + 0.002
                r2.append(V((cx + s * x, y, z)))
            if s < 0:
                r2 = r2[::-1]
            sole_rows.append(r2)
        # rows run heel->toe (-Y): flip so normals face out
        p.grid(up_rows, 'shoe', wts, closed=True, cap0=True, cap1=True, flip=True)
        p.grid(sole_rows, 'sole', wts, closed=True, cap0=True, cap1=True, flip=True)
        if heel:
            hy0, hy1 = y0 - 0.002, y0 - 0.075
            rows = []
            for k in range(6):
                z = lerp(0.0, sole + heel - 0.004, k / 5)
                r = L.ring(V((cx0, (hy0 + hy1) / 2 + 0.004, z)), V((1, 0, 0)), V((0, 1, 0)), 0.03, 0.036, 18, 3.0)
                rows.append(r)
            p.grid(rows, 'sole', wts, closed=True, cap0=True, cap1=True)
        # collar around the ankle opening
        ccy = lerp(y0, y1, 0.2)
        ztop = zsole(0.2) + H(0.2) + 0.006
        if 'shaft' in st:
            rows = []
            for k in range(6):
                z = lerp(ztop - 0.04, st['shaft'], k / 5)
                rows.append(L.ring(V((cx0, 0.012, z)), V((1, 0, 0)), V((0, 1, 0)), 0.044 - 0.004 * k / 5, 0.05 - 0.006 * k / 5, 24))
            from parts_clothes import shell
            shell(p, rows, 'shoe', wts, lip1=0.005, depth1=0.03)
        else:
            pts = []
            for j in range(24):
                th = TAU * j / 24
                pts.append(V((cx0 + math.sin(th) * 0.04, 0.014 - math.cos(th) * 0.05, ztop - 0.012 * max(0, -math.cos(th)) + 0.006 * max(0, math.cos(th)))))
            from parts_clothes import loop_tube
            loop_tube(p, pts, 0.009 if style in ('sneaker', 'runner') else 0.005, 'shoe', wts, n=8)
        # laces / straps across the instep
        if style in ('sneaker', 'runner', 'oxford', 'workboot'):
            nl = {'sneaker': 4, 'runner': 4, 'oxford': 3, 'workboot': 5}[style]
            for k in range(nl):
                u = lerp(0.3, 0.52, k / max(1, nl - 1))
                y = lerp(y0, y1, u)
                zt = zsole(u) + lift(u) + H(u) + 0.002
                hw = W(u) * 0.48
                pts = [V((cx0 - hw, y + 0.004, zt - 0.006)), V((cx0, y - 0.002, zt + 0.003)), V((cx0 + hw, y + 0.004, zt - 0.006))]
                L.tube(p, L.catmull(pts, 7), 0.0032, 'shoe2', wts, n=6, ref=V((0, 0, 1)), round0=1, round1=1)
            # tongue
            u = 0.24
            tz = zsole(u) + H(u) + 0.004
            L.ellipsoid(p, V((cx0, lerp(y0, y1, 0.26), tz)), (0.022, 0.03, 0.009), 'shoe', wts, n=14, m=8)
        if style in ('sneaker', 'runner'):
            # toe cap and a heel tab in the accent colour
            for (u, zz, rad) in ((0.97, 0.0, 0.0),):
                pass
            hy = y0 + 0.003
            L.ellipsoid(p, V((cx0, hy, sole + 0.045)), (0.018, 0.008, 0.03), 'shoe2', wts, n=12, m=8)
            # side swoosh-free stripe
            pts = []
            for k in range(9):
                u = lerp(0.18, 0.62, k / 8)
                y = lerp(y0, y1, u)
                z = zsole(u) + 0.022 + 0.018 * math.sin(math.pi * k / 8)
                pts.append(V((cx0 + s * (W(u) + 0.0015), y, z)))
            L.tube(p, pts, 0.0028, 'shoe2', wts, n=6, rb=0.007, ref=V((s, 0, 0)), round0=1, round1=1)
        if style == 'oxford':
            # toe cap seam
            pts = []
            for k in range(13):
                a = lerp(-1.0, 1.0, k / 12)
                u = 0.78 - 0.05 * (1 - a * a)
                y = lerp(y0, y1, u)
                zt = zsole(u) + lift(u)
                x = a * W(u) * 1.0
                zz = zt + H(u) * (0.25 + 0.7 * (1 - abs(a)) ** 0.5)
                pts.append(V((cx0 + x, y, zz)))
            L.tube(p, pts, 0.0018, 'shoe', wts, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
        if style == 'loafer':
            # moc toe stitch and a strap
            pts = []
            for k in range(13):
                a = lerp(-1.0, 1.0, k / 12)
                u = 0.5 + 0.38 * (1 - a * a) ** 0.6
                y = lerp(y0, y1, u)
                zt = zsole(u) + lift(u)
                pts.append(V((cx0 + a * W(u) * 0.62, y, zt + H(u) * (0.55 + 0.42 * (1 - abs(a))))))
            L.tube(p, pts, 0.0022, 'shoe2', wts, n=6, ref=V((0, -1, 0)), round0=1, round1=1)
    return p
