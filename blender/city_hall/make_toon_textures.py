"""Cartoon textures for the City Hall restyle: big pillowed blocks, soft clean colour, no grain.

Run: python3 make_toon_textures.py <out_dir>
Every texture tiles. Blocks are "pillowed": a soft light top edge, a soft dark lower edge and a
rounded mortar line, so flat walls read as chunky, hand-made stone even from far away.
"""
import os
import sys

import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(11)


def noise(scale_px, n=N):
    f = rng.standard_normal((n, n)) + 1j * rng.standard_normal((n, n))
    ky = np.fft.fftfreq(n)[:, None]
    kx = np.fft.fftfreq(n)[None, :]
    k = np.sqrt(kx ** 2 + ky ** 2)
    f *= np.exp(-(k * scale_px) ** 2)
    out = np.real(np.fft.ifft2(f))
    out -= out.min()
    return out / (out.max() + 1e-9)


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


def save(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(path)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def pillow_blocks(rows, cols_per_row, base, mortar, tone=0.06, round_px=10, line_px=2.5, top_light=0.07,
                  offset=0.5, jitter=0.0, n=N):
    """Running-bond blocks. Returns RGB float array (n, n, 3). Row 0 is the image top (= top of the wall)."""
    img = np.zeros((n, n, 3), np.float32)
    rh = n / rows
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    r = np.floor(yy / rh).astype(int)
    fy = yy - r * rh
    off = (r % 2) * offset
    bw = n / cols_per_row
    xs = (xx / bw + off)
    c = np.floor(xs).astype(int)
    fx = (xs - c) * bw
    d_left, d_right = fx, bw - fx
    d_top, d_bot = fy, rh - fy
    dmin = np.minimum(np.minimum(d_left, d_right), np.minimum(d_top, d_bot))
    # per block tone
    key = (r * 131 + (c % cols_per_row) * 17) % 997
    tones = 1 + (np.random.default_rng(5).random(997) - 0.5) * 2 * tone
    t = tones[key]
    col = base[None, None, :] * t[..., None]
    # pillow: dark toward the lower and right edges, light along the top edge
    pill = smooth(0, round_px, dmin)
    col = col * (0.88 + 0.12 * pill)[..., None]
    col = col * (1 + top_light * (1 - smooth(0, round_px * 1.2, d_top)))[..., None]
    col = col * (1 - top_light * 0.8 * (1 - smooth(0, round_px * 1.3, d_bot)))[..., None]
    m = 1 - smooth(line_px * 0.5, line_px * 1.6, dmin)
    col = col * (1 - m[..., None]) + mortar[None, None, :] * m[..., None]
    soft = noise(90)
    col *= (0.975 + 0.05 * soft)[..., None]
    return col


def limestone(out):
    # 2.4 m tile: 4 courses of 0.6 m, blocks 1.2 m long
    col = pillow_blocks(4, 2, hexc('#efcf9e'), hexc('#c9a675'), tone=0.04, round_px=14, line_px=3.0, top_light=0.06)
    save(col, os.path.join(out, 'limestone.png'))


def brick(out):
    # 1.2 m tile: 16 courses of 7.5 cm, bricks 30 cm long (cartoon proportions: chunky)
    col = pillow_blocks(16, 4, hexc('#d9805a'), hexc('#efd9c2'), tone=0.07, round_px=5, line_px=2.6, top_light=0.09)
    save(col, os.path.join(out, 'brick.png'))


def paving(out):
    # 2 m tile, 4 x 4 slabs of 50 cm, soft lavender grey
    col = pillow_blocks(4, 4, hexc('#d9d4cf'), hexc('#b7b0ad'), tone=0.035, round_px=10, line_px=2.4, top_light=0.0, offset=0.5)
    save(col, os.path.join(out, 'paving.png'))


def sidewalk(out):
    # 2 m tile, 2 x 2 big slabs
    col = pillow_blocks(2, 2, hexc('#cfcdd2'), hexc('#a9a6ae'), tone=0.02, round_px=14, line_px=2.6, top_light=0.0, offset=0.0)
    save(col, os.path.join(out, 'sidewalk.png'))


def grass(out):
    base = hexc('#86b750')
    dark = hexc('#6c9e44')
    light = hexc('#9cc65e')
    n1 = noise(70)
    n2 = noise(22)
    col = base[None, None, :] * np.ones((N, N, 1), np.float32)
    col = col * (1 - smooth(0.45, 0.8, n1)[..., None] * 0.6) + dark * (smooth(0.45, 0.8, n1)[..., None] * 0.6)
    col = col * (1 - smooth(0.6, 0.9, n2)[..., None] * 0.35) + light * (smooth(0.6, 0.9, n2)[..., None] * 0.35)
    save(col, os.path.join(out, 'grass.png'))


def plaster(out):
    base = hexc('#f7efe2')
    n = noise(60)
    col = base[None, None, :] * (0.985 + 0.03 * n)[..., None]
    save(col, os.path.join(out, 'plaster.png'))


def gravel(out):
    base = hexc('#e3d6bf')
    col = base[None, None, :] * np.ones((N, N, 1), np.float32)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    for _ in range(900):
        cx, cy, r = rng.random() * N, rng.random() * N, 3 + rng.random() * 5
        dx = (xx - cx + N / 2) % N - N / 2
        dy = (yy - cy + N / 2) % N - N / 2
        d = np.sqrt(dx * dx + dy * dy)
        m = smooth(r, r - 2, d)
        shade = 0.92 + 0.12 * rng.random()
        pc = base[None, None, :] * (shade * (1.04 - 0.08 * smooth(-r, r, dy)))[..., None]
        col = col * (1 - m[..., None] * 0.6) + pc * (m[..., None] * 0.6)
    save(col, os.path.join(out, 'gravel.png'))


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for f in (limestone, brick, paving, sidewalk, grass, plaster, gravel):
        f(out)
        print('wrote', f.__name__)
