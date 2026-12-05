"""Tileable fabric textures for the characters (grey height maps + pattern masks).

    python3 make_cloth_textures.py <out_dir>

h_*  height maps (white = raised thread). The cloth shader lifts its normal and a little shading from them.
p_*  pattern masks (white = second colour): pinstripe, stripes, check, floral, dots.
UVs on every garment are in metres (u around the body, v along it), so the shader picks a tile size per
texture and patterns keep the same scale on every part.
"""
import os
import sys

import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(5)
y, x = np.mgrid[0:N, 0:N] / N          # 0..1, tileable coordinates


def noise(scale_px, seed=0):
    r = np.random.default_rng(seed)
    f = r.standard_normal((N, N)) + 1j * r.standard_normal((N, N))
    ky = np.fft.fftfreq(N)[:, None]
    kx = np.fft.fftfreq(N)[None, :]
    k = np.sqrt(kx ** 2 + ky ** 2)
    f *= np.exp(-(k * scale_px) ** 2)
    out = np.real(np.fft.ifft2(f))
    out -= out.min()
    return out / (out.max() + 1e-9)


def norm(a):
    a = a - a.min()
    return a / (a.max() + 1e-9)


def save(a, path):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'L').save(path)


def weave(threads=24):
    u, v = x * threads, y * threads
    warp = 0.5 + 0.5 * np.cos(2 * np.pi * u)
    weft = 0.5 + 0.5 * np.cos(2 * np.pi * v)
    over = (np.floor(u) + np.floor(v)) % 2
    h = np.where(over > 0, warp ** 0.6 * (0.6 + 0.4 * np.sin(np.pi * (v % 1))), weft ** 0.6 * (0.6 + 0.4 * np.sin(np.pi * (u % 1))))
    return norm(h * 0.8 + noise(6, 1) * 0.2 + noise(60, 2) * 0.15)


def knit(cols=16, rows=24):
    """Stockinette: columns of little V loops."""
    u, v = x * cols, y * rows
    fu, fv = u % 1, v % 1
    side = np.where(fu < 0.5, 1, -1)
    # each loop leg slants toward the column centre
    d = np.abs((fu - 0.5) - side * 0.22 * (fv - 0.5) * 2) - 0.25
    leg = np.clip(1 - np.abs(d) / 0.25, 0, 1) ** 0.7
    dip = np.clip(1 - np.abs(fu - 0.5) / 0.06, 0, 1)
    h = leg * (0.7 + 0.3 * np.sin(np.pi * fv)) - dip * 0.4
    return norm(h + noise(5, 3) * 0.25)


def rib(cols=22):
    u = x * cols
    h = (0.5 + 0.5 * np.cos(2 * np.pi * u)) ** 0.8
    return norm(h * 0.85 + knit(cols * 2, 40) * 0.25 + noise(8, 4) * 0.1)


def twill(lines=40):
    t = (x + y) * lines
    h = (0.5 + 0.5 * np.cos(2 * np.pi * t)) ** 0.7
    h = h * (0.8 + 0.2 * (0.5 + 0.5 * np.cos(2 * np.pi * (x - y) * lines * 1.0)))
    slub = noise(3, 6) * 0.25 + noise(40, 7) * 0.25
    return norm(h * 0.7 + slub)


def wool(lines=56):
    t = (x - y) * lines
    h = 0.5 + 0.5 * np.cos(2 * np.pi * t)
    return norm(h * 0.35 + noise(3, 8) * 0.45 + noise(25, 9) * 0.3)


def fleece():
    return norm(noise(4, 10) * 0.6 + noise(20, 11) * 0.5 + noise(70, 12) * 0.4)


def leather():
    cells = noise(9, 13)
    grain = np.abs(cells - 0.5) * 2
    return norm(1 - grain ** 0.5 * 0.7 + noise(3, 14) * 0.2)


def hair():
    # long grooves across u (strands run along v)
    return norm(noise(3, 15)[:, :1].repeat(N, 1).T * 0 + (0.5 + 0.5 * np.cos(2 * np.pi * x * 18 + noise(40, 16) * 6)) * 0.7 + noise(2, 17) * 0.3)


def pinstripe(n=10, w=0.035):
    d = np.abs(((x * n) % 1) - 0.5)
    return (d < w).astype(np.float32) * 0.9 + 0.0


def stripes(n=6, w=0.3):
    d = np.abs(((x * n) % 1) - 0.5)
    return np.clip((w - d) * 60, 0, 1)


def check(n=6):
    a = np.clip((0.18 - np.abs(((x * n) % 1) - 0.5)) * 40, 0, 1)
    b = np.clip((0.18 - np.abs(((y * n) % 1) - 0.5)) * 40, 0, 1)
    thin_a = np.clip((0.03 - np.abs(((x * n * 2 + 0.5) % 1) - 0.5)) * 60, 0, 1)
    thin_b = np.clip((0.03 - np.abs(((y * n * 2 + 0.5) % 1) - 0.5)) * 60, 0, 1)
    return np.clip(0.55 * a + 0.55 * b + 0.35 * thin_a + 0.35 * thin_b, 0, 1)


def floral(count=7):
    """Hibiscus-style flowers: five round petals and a small centre, scattered on a torus."""
    m = np.zeros((N, N), np.float32)
    r = np.random.default_rng(21)
    pts = []
    while len(pts) < count:
        p = r.random(2)
        if all(min(abs(p[0] - q[0]), 1 - abs(p[0] - q[0])) ** 2 + min(abs(p[1] - q[1]), 1 - abs(p[1] - q[1])) ** 2 > 0.07 for q in pts):
            pts.append(p)
    for (cx, cy) in pts:
        dx = (x - cx + 0.5) % 1 - 0.5
        dy = (y - cy + 0.5) % 1 - 0.5
        rad = np.sqrt(dx * dx + dy * dy)
        ang = np.arctan2(dy, dx) + r.random() * 6.28
        R0 = 0.085 + r.random() * 0.03
        petal = R0 * (0.62 + 0.38 * np.abs(np.cos(ang * 2.5)) ** 0.7)
        flower = np.clip((petal - rad) * 400, 0, 1)
        centre = np.clip((R0 * 0.16 - rad) * 400, 0, 1)
        vein = np.clip((0.012 - np.abs(np.sin(ang * 2.5 + 1.57)) * rad) * 300, 0, 1) * (rad < petal * 0.8)
        m = np.maximum(m, flower * (1 - centre) * (1 - 0.6 * vein))
    # small leaves between
    for k in range(count * 2):
        cx, cy = r.random(2)
        dx = (x - cx + 0.5) % 1 - 0.5
        dy = (y - cy + 0.5) % 1 - 0.5
        a = r.random() * 3.14
        u = dx * np.cos(a) + dy * np.sin(a)
        v = -dx * np.sin(a) + dy * np.cos(a)
        leaf = np.clip((1 - (u / 0.045) ** 2 - (v / 0.016) ** 2) * 6, 0, 1)
        m = np.maximum(m, leaf * 0.85)
    return m


def dots(n=10, rr=0.18):
    dx = ((x * n) % 1) - 0.5
    dy = ((y * n) % 1) - 0.5
    return np.clip((rr - np.sqrt(dx * dx + dy * dy)) * 40, 0, 1)


def main():
    out = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else sys.argv[1]
    os.makedirs(out, exist_ok=True)
    maps = {
        'h_weave': weave(), 'h_knit': knit(), 'h_rib': rib(), 'h_twill': twill(), 'h_wool': wool(),
        'h_fleece': fleece(), 'h_leather': leather(), 'h_hair': hair(),
        'p_pinstripe': pinstripe(), 'p_stripes': stripes(), 'p_check': check(), 'p_floral': floral(), 'p_dots': dots(),
    }
    for k, a in maps.items():
        save(a, os.path.join(out, k + '.png'))
    print('wrote', len(maps))


main()
