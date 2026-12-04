"""Tileable stylized textures for the City Hall (soft, low-contrast, painterly).

Run: python3 make_textures.py <out_dir>
Every texture tiles seamlessly (noise is built in Fourier space, grids align to the edges).
"""
import sys, os
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(7)


def noise(scale_px, n=N, aniso=(1.0, 1.0)):
    """Periodic smooth noise in [0,1]; scale_px ~ feature size in pixels."""
    f = rng.standard_normal((n, n)) + 1j * rng.standard_normal((n, n))
    ky = np.fft.fftfreq(n)[:, None] * aniso[1]
    kx = np.fft.fftfreq(n)[None, :] * aniso[0]
    k = np.sqrt(kx ** 2 + ky ** 2)
    sigma = 1.0 / scale_px
    f *= np.exp(-(k / sigma) ** 2)
    out = np.real(np.fft.ifft2(f))
    out -= out.min()
    out /= out.max() + 1e-9
    return out


def hexc(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


def mix(a, b, t):
    t = t[..., None]
    return a * (1 - t) + b * t


def save(arr, path):
    arr = np.clip(arr, 0, 1)
    Image.fromarray((arr * 255).astype(np.uint8)).save(path)


def oak(out):
    # vertical grain (v axis = along the board), soft and pale
    base = hexc('#dfc29a')
    dark = hexc('#b9936a')
    light = hexc('#e8d3b3')
    g1 = noise(3, aniso=(1.0, 0.04))
    g2 = noise(14, aniso=(1.0, 0.12))
    g3 = noise(60)
    grain = 0.55 * g1 + 0.45 * g2
    lines = (np.sin(grain * 140.0) * 0.5 + 0.5) ** 3
    t = 0.35 * lines + 0.4 * g3
    col = mix(base, dark, np.clip(t, 0, 1) * 0.55)
    col = mix(col, light, np.clip(g2 - 0.55, 0, 1) * 0.9)
    # board seams every 1/4 of the tile (boards 25 cm on a 1 m tile)
    x = np.arange(N)
    seam = (np.abs(((x / (N / 4.0)) % 1.0) - 0.0) < 0.006) | (np.abs(((x / (N / 4.0)) % 1.0) - 1.0) < 0.006)
    col[:, seam] *= 0.86
    save(col, os.path.join(out, 'oak.png'))


def plaster(out):
    base = hexc('#f4eadc')
    n = noise(40) * 0.6 + noise(6) * 0.4
    col = mix(base * 0.97, base * 1.02, n)
    save(col, os.path.join(out, 'plaster.png'))


def terrazzo(out):
    # 1 m tile = 2x2 slabs of 50 cm? Use 2 slabs of 1 m across a 2 m tile: grid at half
    base = hexc('#f0e6d4')
    n = noise(50)
    col = mix(base * 0.98, base * 1.02, n)
    # speckles
    for c, cnt, r in ((hexc('#b9ad97'), 2600, 1.2), (hexc('#8f9f8c'), 700, 1.4), (hexc('#f8f4ec'), 2000, 1.0), (hexc('#c79f7a'), 500, 1.3)):
        ys = rng.integers(0, N, cnt); xs = rng.integers(0, N, cnt)
        for y, x in zip(ys, xs):
            rr = int(r + rng.random() * 1.5)
            col[max(0, y - rr):y + rr, max(0, x - rr):x + rr] = c
    # slab joints at the tile edge and middle (tile = 2 m -> 1 m slabs)
    for k in (0, N // 2):
        col[k:k + 2, :] *= 0.9
        col[:, k:k + 2] *= 0.9
    save(col, os.path.join(out, 'terrazzo.png'))


def sage_stone(out):
    # stacked horizontal stone courses (1 m tile, 8 courses of 12.5 cm), sage green
    base = hexc('#91a58d')
    n = noise(24)
    col = mix(base * 0.93, base * 1.05, n)
    y = np.arange(N)
    course = (y // (N // 8))
    shade = (rng.random(8) - 0.5) * 0.08
    col *= (1 + shade[course])[:, None, None]
    # offsets per course: stone lengths
    for c in range(8):
        y0 = c * (N // 8)
        col[y0:y0 + 3, :] *= 0.82
        off = rng.integers(0, N)
        for j in range(3):
            x = (off + j * (N // 3) + rng.integers(-30, 30)) % N
            col[y0:y0 + N // 8, x:x + 2] *= 0.86
    fine = noise(2.5)
    col *= (0.97 + 0.06 * fine)[..., None]
    save(col, os.path.join(out, 'sage_stone.png'))


def marble(out):
    base = hexc('#f1ebe0')
    vein = hexc('#b3a58c')
    col = mix(base, base * 0.95, np.clip(noise(140) * 1.2 - 0.3, 0, 1))
    v = np.abs(np.sin((noise(300) * 2.0 + noise(60) * 0.8) * np.pi))
    veins = np.clip(1.0 - v * 12.0, 0, 1) ** 1.5
    col = mix(col, vein, veins * 0.45)
    col = mix(col, base * 1.02, noise(10) * 0.2)
    save(col, os.path.join(out, 'marble.png'))


def granite(out):
    base = hexc('#45484b')
    n = noise(30)
    col = mix(base * 0.9, base * 1.12, n)
    sp = rng.random((N, N))
    col[sp > 0.985] *= 1.45
    col[sp < 0.01] *= 0.7
    save(col, os.path.join(out, 'granite.png'))


def paving(out):
    # 2 m tile, 60x? Use 4x4 slabs of 50 cm with stretcher offset rows
    base = hexc('#d4cfc5')
    col = np.ones((N, N, 3), np.float32) * base
    s = N // 4
    for r in range(4):
        off = (s // 2) * (r % 2)
        for c in range(5):
            x0 = c * s - off
            tone = 1 + (rng.random() - 0.5) * 0.07
            xs = np.arange(x0, x0 + s) % N
            col[r * s:(r + 1) * s, xs] *= tone
            col[r * s:(r + 1) * s, xs[:2]] *= 0.82
        col[r * s:r * s + 2, :] *= 0.82
    col *= (0.96 + 0.06 * noise(8))[..., None]
    save(col, os.path.join(out, 'paving.png'))


def gravel(out):
    base = hexc('#a19e97')
    col = mix(base * 0.85, base * 1.12, noise(1.6) * 0.7 + noise(10) * 0.3)
    save(col, os.path.join(out, 'gravel.png'))


def grass(out):
    a = hexc('#7f9f5a'); b = hexc('#9bb86c'); c = hexc('#6e8f4f')
    n1 = noise(60); n2 = noise(5)
    col = mix(a, b, n1)
    col = mix(col, c, np.clip(n2 - 0.5, 0, 1) * 1.2)
    save(col, os.path.join(out, 'grass.png'))


def sedum(out):
    a = hexc('#8a9a5c'); b = hexc('#b4935e'); c = hexc('#a7b86a')
    n1 = noise(20); n2 = noise(3)
    col = mix(a, c, n2)
    col = mix(col, b, np.clip(n1 - 0.55, 0, 1) * 1.5)
    save(col, os.path.join(out, 'sedum.png'))


def deck(out):
    # outdoor decking: boards along u, 8 per meter, darker warm wood
    base = hexc('#b08a62')
    g = noise(3, aniso=(0.04, 1.0))
    col = mix(base * 0.92, base * 1.06, g)
    y = np.arange(N)
    seam = (y % (N // 8)) < 3
    col[seam, :] *= 0.6
    save(col, os.path.join(out, 'deck.png'))


def fabric(out):
    base = hexc('#7f9b84')
    n = noise(1.2)
    col = mix(base * 0.94, base * 1.04, n)
    save(col, os.path.join(out, 'fabric.png'))


def limestone(out):
    # warm sandy limestone ashlar: 2.4 m tile, 2 blocks across x 4 courses (1.2 x 0.6 m)
    base = hexc('#e6cdb0')
    col = np.ones((N, N, 3), np.float32) * base
    col = mix(col * 0.96, col * 1.03, noise(60))
    col = mix(col, col * 0.93, np.clip(noise(8) - 0.55, 0, 1) * 1.4)
    rows = 4
    s_ = N // rows
    for r in range(rows):
        off = (N // 4) * (r % 2)
        for c in range(3):
            x0 = c * (N // 2) - off
            tone = 1 + (rng.random() - 0.5) * 0.06
            xs = np.arange(x0, x0 + N // 2) % N
            col[r * s_:(r + 1) * s_][:, xs] *= tone
            col[r * s_:(r + 1) * s_][:, xs[:2]] *= 0.88
        col[r * s_:r * s_ + 2, :] *= 0.88
    fine = noise(1.5)
    col *= (0.975 + 0.05 * fine)[..., None]
    save(col, os.path.join(out, 'limestone.png'))


def stone_floor(out):
    # cream stone tiles 80 cm (tile 1.6 m = 2x2 tiles), soft variation
    base = hexc('#eadcc6')
    col = np.ones((N, N, 3), np.float32) * base
    col = mix(col * 0.97, col * 1.02, noise(40))
    h = N // 2
    for i in range(2):
        for j in range(2):
            col[i * h:(i + 1) * h, j * h:(j + 1) * h] *= 1 + (rng.random() - 0.5) * 0.05
    for k in (0, h):
        col[k:k + 2, :] *= 0.9
        col[:, k:k + 2] *= 0.9
    save(col, os.path.join(out, 'stone_floor.png'))


def sage_marble(out):
    base = hexc('#a9bca2')
    vein = hexc('#dfe7d6')
    dark = hexc('#8ba487')
    col = mix(base, dark, np.clip(noise(120) * 1.3 - 0.35, 0, 1) * 0.8)
    v = np.abs(np.sin((noise(280) * 2.2 + noise(50) * 0.9) * np.pi))
    veins = np.clip(1.0 - v * 11.0, 0, 1) ** 1.5
    col = mix(col, vein, veins * 0.35)
    col = mix(col, base * 1.03, noise(14) * 0.2)
    save(col, os.path.join(out, 'sage_marble.png'))


def displays(out):
    # 3x2 atlas of department displays: planning parcels, finance bars, works roads,
    # community calendar, economy market plan, environment river
    from PIL import ImageDraw
    W, H = 1536, 1024
    im = Image.new('RGB', (W, H), (245, 239, 226))
    d = ImageDraw.Draw(im)
    cw, ch = W // 3, H // 2
    paper = (246, 240, 228); sage = (150, 178, 140); sand = (226, 205, 170); oak = (205, 170, 120)
    river = (120, 170, 200); ink = (120, 110, 95); rust = (190, 120, 90); green = (170, 195, 130)
    r = np.random.default_rng(3)
    for k in range(6):
        x0, y0 = (k % 3) * cw, (k // 3) * ch
        d.rectangle([x0, y0, x0 + cw - 1, y0 + ch - 1], fill=paper)
        m = 28
        X0, Y0, X1, Y1 = x0 + m, y0 + m, x0 + cw - m, y0 + ch - m
        if k == 0:   # planning: parcel map
            for i in range(9):
                for j in range(7):
                    px = X0 + i * (X1 - X0) / 9; py = Y0 + j * (Y1 - Y0) / 7
                    c = [sand, green, paper, sand, sage][int(r.integers(0, 5))]
                    d.rectangle([px + 3, py + 3, px + (X1 - X0) / 9 - 3, py + (Y1 - Y0) / 7 - 3], fill=c, outline=ink, width=1)
            d.line([X0, Y1 - 40, X1, Y0 + 60], fill=river, width=18)
        elif k == 1:  # finance: bars and a line
            for i in range(8):
                hgt = 60 + r.integers(0, 300)
                bx0 = X0 + 20 + i * 52
                d.rectangle([bx0, Y1 - hgt, bx0 + 34, Y1], fill=[sage, oak][i % 2])
            pts = [(X0 + 37 + i * 52, Y1 - 120 - 25 * i + r.integers(-20, 20)) for i in range(8)]
            d.line(pts, fill=rust, width=6)
            d.line([X0, Y1, X1, Y1], fill=ink, width=3)
        elif k == 2:  # public works: roads
            d.rectangle([X0, Y0, X1, Y1], fill=(236, 226, 205))
            for t in range(5):
                y = Y0 + 40 + t * 85
                d.line([X0, y, X1, y + r.integers(-40, 40)], fill=(255, 255, 255), width=14)
                d.line([X0, y, X1, y + r.integers(-40, 40)], fill=ink, width=2)
            for t in range(4):
                x = X0 + 60 + t * 110
                d.line([x, Y0, x + r.integers(-30, 30), Y1], fill=(255, 255, 255), width=12)
            d.line([X0 + 30, Y1 - 30, X1 - 30, Y0 + 30], fill=rust, width=16)
        elif k == 3:  # community: calendar
            for i in range(7):
                for j in range(5):
                    px = X0 + i * (X1 - X0) / 7; py = Y0 + 40 + j * (Y1 - Y0 - 40) / 5
                    c = paper if r.random() > 0.3 else [sage, oak, sand, rust][int(r.integers(0, 4))]
                    d.rectangle([px + 4, py + 4, px + (X1 - X0) / 7 - 4, py + (Y1 - Y0 - 40) / 5 - 4], fill=c, outline=ink, width=1)
            d.rectangle([X0, Y0, X1, Y0 + 30], fill=sage)
        elif k == 4:  # economy: market plan
            d.ellipse([X0 + 120, Y0 + 80, X1 - 120, Y1 - 80], fill=sand, outline=ink, width=3)
            for i in range(10):
                a = i / 10 * 6.283
                cx, cy = (X0 + X1) / 2 + 150 * np.cos(a), (Y0 + Y1) / 2 + 110 * np.sin(a)
                d.rectangle([cx - 22, cy - 16, cx + 22, cy + 16], fill=[rust, sage, oak][i % 3])
            d.ellipse([(X0 + X1) / 2 - 30, (Y0 + Y1) / 2 - 30, (X0 + X1) / 2 + 30, (Y0 + Y1) / 2 + 30], fill=green)
        else:  # environment: river map
            d.rectangle([X0, Y0, X1, Y1], fill=(222, 232, 200))
            for t in range(30):
                cx, cy = X0 + r.integers(0, X1 - X0), Y0 + r.integers(0, Y1 - Y0)
                d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], fill=green)
            pts = [(X0 + i * (X1 - X0) / 12, (Y0 + Y1) / 2 + 80 * np.sin(i * 0.8)) for i in range(13)]
            d.line(pts, fill=river, width=26)
        d.rectangle([x0 + 10, y0 + 10, x0 + cw - 11, y0 + ch - 11], outline=(255, 255, 255), width=6)
    im.save(os.path.join(out, 'displays.png'))


if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for fn in (limestone, stone_floor, sage_marble, displays, oak, plaster, terrazzo, sage_stone, marble, granite, paving, gravel, grass, sedum, deck, fabric):
        fn(out)
    print('ok')
