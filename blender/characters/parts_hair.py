"""Hair: a sculpted cap that follows the shared cranium, chunky strand clumps on top, and for longer
styles a drape that falls straight from the widest part of the head. Every style fits every head."""
import math
import random

from mathutils import Vector

import charlib as L
import parts_body as PB
from charlib import V, TAU, pchip, smooth, lerp, clamp

D2R = math.pi / 180.0
SURF = None
C = PB.CRANIUM_C


def init(surface):
    global SURF
    SURF = surface


def hw(p):
    return {'head': 1.0}


def sdir(th, ph):
    """th: degrees around (0 = front, 90 = character's left), ph: degrees of elevation from the cranium centre."""
    t, f = th * D2R, ph * D2R
    return V((math.sin(t) * math.cos(f), -math.cos(t) * math.cos(f), math.sin(f)))


def scalp(th, ph, off=0.0):
    d = sdir(th, ph)
    loc, nor = SURF.cast(C + d * 0.4, -d, 0.6)
    if loc is None:
        loc, nor = SURF.nearest(C + d * 0.12)
    if nor.dot(d) < 0:
        nor = -nor
    return loc + nor * off, nor


def head_radius(th, z):
    """Horizontal distance from the head axis to the skin at height z in direction th (None below the head)."""
    t = th * D2R
    d = V((math.sin(t), -math.cos(t), 0.0))
    o = V((0, C.y, z))
    loc, nor = SURF.cast(o + d * 0.4, -d, 0.6)
    if loc is None:
        return None
    return (loc - o).length


# ------------------------------------------------------------------ cap

def cap(part, line, thick, n=72, rows=22, edge=0.004, mat='hair', bump=None):
    """Hair cap over the scalp above the hairline line(th) (elevation in degrees).
    thick(th, t) gives the thickness, t = 0 at the hairline, 1 at the crown."""
    grid = []
    for i in range(-1, rows + 1):
        r = []
        for j in range(n):
            th = 360.0 * j / n
            a = line(th if th <= 180 else 360 - th)
            if i < 0:
                ph, off = a - 1.2, -0.003
            else:
                t = i / rows
                ph = a + (89.5 - a) * (t ** 0.9)
                k = smooth(0.0, 0.14, t) ** 0.6
                off = lerp(edge, thick(th, t), k)
                if bump:
                    off += bump(th, t)
            q, nor = scalp(th, ph, off)
            r.append(q)
        grid.append(r)
    # rows run up the head: around x up must point out
    part.grid(grid, mat, hw, closed=True, cap1=True, flip=False)


def strand(part, pts_angles, w, h, base_off, mat='hair', n=10, tip=0.0):
    """A clump lying on the scalp: pts_angles is [(th, ph), ...]; w/h/base_off are f(t)."""
    P = []
    N = []
    path = L.catmull([V((a[0], a[1], 0)) for a in pts_angles], 16)
    for k, q in enumerate(path):
        t = k / (len(path) - 1)
        loc, nor = scalp(q.x, q.y, base_off(t) + h(t) * 0.5)
        P.append(loc)
        N.append(nor)
    rows = []
    m = len(P)
    for i in range(m):
        tg = (P[min(i + 1, m - 1)] - P[max(i - 1, 0)]).normalized()
        side = N[i].cross(tg).normalized()
        t = i / (m - 1)
        rows.append(L.ring(P[i], side, N[i], max(w(t), 0.0008), max(h(t) * 0.5, 0.0006), n))
    part.grid(rows, mat, hw, closed=True, cap0=True, cap1=(tip or True), flip=False)


def free_strand(part, pts, w, h, nrm_hint, mat='hair', n=10):
    """A clump along explicit points (for hair that leaves the scalp: tails, locks)."""
    m = len(pts)
    rows = []
    for i in range(m):
        tg = (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)]).normalized()
        nh = nrm_hint(i / (m - 1), pts[i]) if callable(nrm_hint) else nrm_hint
        side = nh.cross(tg)
        side = side.normalized() if side.length > 1e-6 else V((1, 0, 0))
        up = tg.cross(side)
        t = i / (m - 1)
        rows.append(L.ring(pts[i], side, up, max(w(t), 0.0008), max(h(t), 0.0006), n))
    part.grid(rows, mat, hw, closed=True, cap0=True, cap1=True)


def taper(a, b, p=1.0):
    return lambda t: lerp(a, b, t ** p)


def lens(a, k=0.25):
    """Width that swells from the root then tapers to a point."""
    return lambda t: a * (min(1.0, (t + 0.08) / k) ** 0.5) * (1 - t) ** 0.7


# ------------------------------------------------------------------ drape (bob, long hair)

def drape(part, th_max, z_end, thick=0.018, n=40, rows=18, flare=0.0, curl=0.012, mat='hair', front_len=None, ph_top=22.0):
    """Hair falling around the back and sides, from the scalp at ph_top down to z_end(th).
    th_max: how far round towards the face it reaches (degrees from the back)."""
    cols = []
    for j in range(n):
        th = 180.0 - th_max + 2 * th_max * j / (n - 1)
        th = th % 360.0
        top, nor = scalp(th, ph_top, thick)
        t = th * D2R
        d = V((math.sin(t), -math.cos(t), 0.0))
        o_top = V((0, C.y, top.z))
        r_top = (top - o_top).dot(d)
        ze = z_end(th if th <= 180 else 360 - th)
        col = []
        rmax = r_top
        for i in range(rows + 1):
            u = i / rows
            z = lerp(top.z, ze, u)
            hr = head_radius(th, z)
            r = (hr + thick) if hr is not None else 0.0
            rmax = max(rmax, r)
            rr = rmax + flare * u * u - curl * smooth(0.82, 1.0, u)
            o = V((0, C.y, z))
            col.append(o + d * rr)
        cols.append(col)
    # outer grid: rows = height, columns around
    outer = [[cols[j][i] for j in range(n)] for i in range(rows + 1)]
    inner = []
    for i in range(rows + 1):
        r = []
        for j in range(n):
            q = cols[j][i]
            o = V((0, C.y, q.z))
            r.append(o + (q - o) * (1 - thick * 0.9 / max((q - o).length, 1e-4)))
        inner.append(r)
    # make a closed sheet: outer down, roll at the bottom, inner up
    bottom_mid = []
    for j in range(n):
        q, qi = outer[-1][j], inner[-1][j]
        bottom_mid.append((q + qi) / 2 + V((0, 0, -thick * 0.45)))
    seq = outer + [bottom_mid] + inner[::-1]
    # rows of seq are rings along the columns (open): build as an open grid, then pipe the side edges
    part.grid(seq, mat, hw, closed=False, flip=True)
    for j in (0, n - 1):
        pts = [outer[i][j].lerp(inner[i][j], 0.5) for i in range(rows + 1)]
        L.tube(part, pts, thick * 0.5, mat, hw, n=8, ref=V((0, 0, 1)), round0=1, round1=2)
    return outer


def drape_strands(part, outer, every=3, w=0.012, h=0.008, mat='hair'):
    rows = len(outer)
    n = len(outer[0])
    for j in range(1, n - 1, every):
        pts = []
        for i in range(rows):
            q = outer[i][j]
            o = V((0, C.y, q.z))
            pts.append(q + (q - o).normalized() * (h * 0.4))
        free_strand(part, pts, lambda t: w * (1 - 0.6 * smooth(0.7, 1.0, t)), lambda t: h * 0.5 * (1 - 0.5 * t),
                    lambda t, q: V((q.x, q.y - C.y, 0)).normalized(), mat, n=8)


# ------------------------------------------------------------------ styles

def male_line(front=36.0, temple=26.0, side=6.0, back=-30.0):
    f = pchip([(0, front), (35, temple), (70, side + 4), (95, side), (125, -6.0), (150, back + 8), (180, back)])
    return f


def build_hair(style):
    p = L.Part('hair_' + style, 'hair')
    rnd = random.Random(hash(style) & 0xffff)
    if style == 'short':
        line = male_line()
        cap(p, line, lambda th, t: 0.006 + 0.012 * smooth(0.1, 0.6, t) * (1 - 0.4 * abs(math.sin(th * D2R)) ** 3), edge=0.004)
        # side part at th = 32 (character's left); clumps comb over to the right and back
        for k in range(9):
            a0 = 28 - k * 2
            ph0 = lerp(38, 70, k / 8)
            th_end = -lerp(70, 140, k / 8)
            pts = [(32 + k * 6, ph0 - 8), (10 + k * 3, ph0 + 8), (-30 - k * 4, ph0 + 4), (th_end, lerp(22, 30, k / 8))]
            strand(p, pts, lens(0.024 - 0.001 * k, 0.2), lambda t: 0.012 * (1 - t) ** 0.5, taper(0.008, 0.004))
        for k in range(6):
            th0 = 40 + k * 9
            strand(p, [(th0, 45), (th0 + 20, 34), (th0 + 45, 22)], lens(0.02, 0.25), lambda t: 0.01 * (1 - t) ** 0.5, taper(0.006, 0.003))
        # front fringe lifted a little
        strand(p, [(14, 34), (0, 42), (-20, 48), (-50, 46)], lens(0.03, 0.2), lambda t: 0.016 * (1 - t) ** 0.5, taper(0.01, 0.006))
    elif style == 'quiff':
        line = male_line(front=38, temple=30, side=10)
        cap(p, line, lambda th, t: 0.004 + 0.008 * smooth(0.2, 0.7, t), edge=0.003)
        # big swept-up front: clumps from the front hairline, up and back over the crown
        for k in range(13):
            th0 = lerp(-40, 40, k / 12)
            lift_ = 0.026 * (1 - (abs(th0) / 50) ** 2)
            pts = [(th0, 35), (th0, 52), (th0 * 0.9, 72), (180 - th0 * 1.1, 80), (180 - th0 * 1.3, 58)]
            strand(p, pts, lens(0.03, 0.12), lambda t: 0.013 * (1 - t) ** 0.4 + 0.004,
                   lambda t, l=lift_: 0.006 + l * math.sin(math.pi * min(1.0, t * 1.7 + 0.15)) * (1 - t * 0.6))
    elif style == 'curly':
        line = male_line(front=34, temple=26, side=2, back=-28)
        cap(p, line, lambda th, t: 0.014, edge=0.006)
        balls = []
        for k in range(150):
            th = rnd.uniform(0, 360)
            a = line(th if th <= 180 else 360 - th)
            u = rnd.random() ** 0.8
            ph = a + 2 + (88 - a) * u
            balls.append((th, ph))
        for (th, ph) in balls:
            top = smooth(10, 70, ph)
            r = lerp(0.016, 0.024, top) * rnd.uniform(0.85, 1.12)
            q, nor = scalp(th, ph, 0.012 + r * lerp(0.5, 1.1, top))
            L.ellipsoid(p, q, (r, r, r * 0.95), 'hair', hw, n=12, m=8, rot=L.basis_from(nor, (0, 0, 1)) if abs(nor.z) < 0.95 else None)
    elif style == 'messy':
        line = male_line(front=40, temple=28, side=6)
        cap(p, line, lambda th, t: 0.008 + 0.01 * smooth(0.2, 0.7, t), edge=0.004)
        for k in range(16):
            th0 = rnd.uniform(-60, 60)
            ph0 = rnd.uniform(55, 85)
            pts = [(th0 + 180 * (ph0 > 82), ph0), (th0 * 0.9, lerp(ph0, 40, 0.5)), (th0 * 0.8 + rnd.uniform(-8, 8), 30)]
            strand(p, pts, lens(0.024, 0.2), lambda t: 0.014 * (1 - t) ** 0.6, taper(0.008, 0.012))
        for k in range(12):
            th0 = rnd.uniform(60, 300)
            pts = [(th0, 70), (th0 + rnd.uniform(-10, 10), 45), (th0 + rnd.uniform(-10, 10), 20)]
            strand(p, pts, lens(0.026, 0.2), lambda t: 0.012 * (1 - t) ** 0.6, taper(0.007, 0.004))
    elif style == 'buzz':
        cap(p, male_line(front=38, temple=30, side=8, back=-26), lambda th, t: 0.0035, edge=0.0015)
    elif style in ('bob', 'long', 'ponytail', 'bun', 'pixie'):
        fline = pchip([(0, 40), (30, 34), (60, 22), (85, 10), (110, 0), (150, -20), (180, -28)])
        if style == 'pixie':
            cap(p, fline, lambda th, t: 0.008 + 0.012 * smooth(0.2, 0.7, t), edge=0.004)
            for k in range(12):
                th0 = lerp(-20, 80, k / 11)
                pts = [(th0 + 120, 80), (th0 + 40, 60), (th0 - 10, 42), (th0 - 30, 32)]
                strand(p, pts, lens(0.026, 0.2), lambda t: 0.014 * (1 - t) ** 0.5, taper(0.01, 0.006))
            for k in range(10):
                th0 = lerp(100, 260, k / 9)
                strand(p, [(th0, 75), (th0, 40), (th0, 5)], lens(0.026, 0.2), lambda t: 0.01 * (1 - t) ** 0.5, taper(0.006, 0.003))
        elif style in ('ponytail', 'bun'):
            cap(p, fline, lambda th, t: 0.007 + 0.004 * smooth(0.3, 0.8, t), edge=0.004)
            tie_ph = 22 if style == 'ponytail' else 72
            tie_th = 180
            # strands combed from the hairline to the tie point
            for k in range(22):
                th0 = 360.0 * k / 22
                a = fline(th0 if th0 <= 180 else 360 - th0)
                mid_th = th0 if abs(((th0 + 180) % 360) - 180) < 150 else th0
                pts = [(th0, a + 1), (lerp(th0, tie_th if th0 < 180 else 180 + (th0 - 180) * 0.2, 0.5), lerp(a, tie_ph, 0.5) + 14),
                       (tie_th + (th0 - 180) * 0.06, tie_ph - 2)]
                if abs(th0 - 180) < 30:
                    pts = [(th0, a + 1), (th0, lerp(a, tie_ph, 0.5)), (tie_th + (th0 - 180) * 0.1, tie_ph - 2)]
                strand(p, pts, lambda t: 0.024 * (1 - 0.55 * t), lambda t: 0.009 * (1 - 0.3 * t), taper(0.006, 0.01), n=8)
            tie_p, tie_n = scalp(tie_th, tie_ph, 0.014)
            L.ellipsoid(p, tie_p, (0.03, 0.022, 0.03), 'hair2', hw, n=14, m=8, rot=L.basis_from(tie_n, (1, 0, 0)))
            if style == 'ponytail':
                base = tie_p + tie_n * 0.012
                pts = [base, base + V((0, 0.05, -0.03)), base + V((0, 0.07, -0.11)), base + V((0, 0.06, -0.2))]
                pts = L.catmull(pts, 14)
                for k in range(5):
                    off = V((math.cos(k * 1.3) * 0.012, math.sin(k * 1.3) * 0.008, 0))
                    free_strand(p, [q + off * (1 - i / 13) for i, q in enumerate(pts)],
                                lambda t: 0.022 * math.sin(math.pi * min(1, 0.15 + t * 0.9)) ** 0.6 * (1 - 0.7 * t),
                                lambda t: 0.016 * (1 - 0.7 * t), V((0, 1, 0)))
            else:
                bun_c = tie_p + tie_n * 0.035
                L.ellipsoid(p, bun_c, (0.048, 0.044, 0.04), 'hair', hw, n=20, m=12, rot=L.basis_from(tie_n, (1, 0, 0)))
                for k in range(7):
                    a = TAU * k / 7
                    R = L.basis_from(tie_n, (1, 0, 0))
                    pts = [bun_c + R @ V((math.cos(a + u * 2.2) * 0.04 * (1 - u * 0.4), math.sin(a + u * 2.2) * 0.037 * (1 - u * 0.4), 0.02 + u * 0.022)) for u in (0, 0.33, 0.66, 1.0)]
                    free_strand(p, L.catmull(pts, 10), lambda t: 0.014 * (1 - 0.6 * t), lambda t: 0.008 * (1 - 0.5 * t),
                                lambda t, q, c=bun_c: (q - c).normalized())
        else:
            # bob / long: cap + drape + fringe
            cap(p, fline, lambda th, t: 0.012 + 0.006 * smooth(0.3, 0.8, t), edge=0.005)
            if style == 'bob':
                zend = pchip([(60, 1.53), (90, 1.545), (180, 1.56)])
                outer = drape(p, 118, zend, thick=0.02, curl=0.016, flare=0.004)
            else:
                zend = pchip([(60, 1.36), (90, 1.38), (180, 1.36)])
                outer = drape(p, 116, zend, thick=0.02, curl=0.008, flare=0.028)
            drape_strands(p, outer, every=3, w=0.016, h=0.01)
            # side-swept fringe from a part at th = 40
            for k in range(8):
                th0 = lerp(36, -50, k / 7)
                pts = [(42, 62 + k), (20 - k * 2, 52), (th0, 38), (th0 * 1.25 - 20, 24)]
                strand(p, pts, lens(0.028, 0.2), lambda t: 0.014 * (1 - t) ** 0.5, taper(0.012, 0.008))
            for k in range(6):
                th0 = lerp(50, 110, k / 5)
                strand(p, [(48, 66), (th0, 40), (th0 + 8, 18)], lens(0.026, 0.2), lambda t: 0.012 * (1 - t) ** 0.5, taper(0.012, 0.01))
    return p
