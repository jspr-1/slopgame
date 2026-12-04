"""Tileable game textures for the residential kit (numpy only, no Blender needed).

Every texture covers 1 m x 1 m of surface (UVs are in metres), so modules that sit on a
whole-metre grid join without seams. Each finish writes <name>_a.png (albedo, sRGB) and
<name>_n.png (OpenGL normal map). Run:  python blender/residential/textures.py
"""
import os
import sys
import zlib
import struct
import numpy as np

N = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "buildings", "residential", "textures")


# ------------------------------------------------------------------ helpers

def png(path, img):
    img = np.clip(img * 255.0 + 0.5, 0, 255).astype(np.uint8)
    h, w, c = img.shape
    raw = b"".join(b"\x00" + img[y].tobytes() for y in range(h))
    ct = {3: 2, 4: 6}[c]
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0))
    data += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(data)


def noise(rng, scale, n=N):
    """Tileable smooth noise: random spectrum limited to low frequencies (period n)."""
    f = np.fft.fftfreq(n) * n
    fx, fy = np.meshgrid(f, f)
    r = np.sqrt(fx ** 2 + fy ** 2)
    amp = np.exp(-(r / scale) ** 2) * (r > 0)
    ph = rng.uniform(0, 2 * np.pi, (n, n))
    z = np.real(np.fft.ifft2(amp * np.exp(1j * ph)))
    z -= z.min()
    return z / max(z.max(), 1e-9)


def fbm(rng, base=4, octaves=4):
    out = np.zeros((N, N))
    w = 1.0
    tot = 0
    for o in range(octaves):
        out += noise(rng, base * 2 ** o) * w
        tot += w
        w *= 0.5
    return out / tot


def col(hexs):
    h = hexs.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def srgb_mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * N * strength / 512.0
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * N * strength / 512.0
    # image rows grow downward = -V; OpenGL normal maps want +Y up the texture
    nx, ny, nz = -dx, dy, np.ones_like(h)
    l = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    return np.stack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5], -1)


YY, XX = np.mgrid[0:N, 0:N] / N   # v (down), u (right), each 0..1 across 1 m


def save(name, alb, h, strength):
    png(os.path.join(OUT, name + "_a.png"), alb)
    png(os.path.join(OUT, name + "_n.png"), normal_from_height(h, strength))


# ------------------------------------------------------------------ patterns

def bricks(name, base, mortar, var, seed, rows=13, cols=4, joint=0.010, dark=0.12):
    rng = np.random.default_rng(seed)
    v = YY * rows
    row = np.floor(v).astype(int)
    u = XX * cols + (row % 2) * 0.5
    ci = np.floor(u).astype(int) % cols
    fu, fv = u - np.floor(u), v - row
    ju, jv = joint * cols, joint * rows
    edge = np.minimum(np.minimum(fu, 1 - fu) / ju, np.minimum(fv, 1 - fv) / jv)
    brick = np.clip(edge - 0.5, 0, 1)
    tone = rng.uniform(-1, 1, (rows, cols))[row % rows, ci]
    tone2 = rng.uniform(0, 1, (rows, cols))[row % rows, ci]
    grit = fbm(rng, 40, 3)
    c = base[None, None] * (1 + var * tone[..., None]) * (0.92 + 0.16 * grit[..., None])
    c = srgb_mix(c, c * (1 - dark), (tone2 > 0.85).astype(float))
    m = mortar[None, None] * (0.9 + 0.2 * grit[..., None])
    alb = srgb_mix(m, c, brick)
    h = brick * (0.8 + 0.2 * grit)
    save(name, alb, h, 3.0)


def boards(name, base, var, seed, n=5, vertical=True, batten=False, gap=0.008, grain=1.0):
    rng = np.random.default_rng(seed)
    a, b = (XX, YY) if vertical else (YY, XX)
    t = a * n
    i = np.floor(t).astype(int) % n
    f = t - np.floor(t)
    g = gap * n
    groove = np.clip(np.minimum(f, 1 - f) / g - 0.3, 0, 1)
    tone = rng.uniform(-1, 1, n)[i]
    streak = noise(rng, 6)
    gr = np.sin((a * n * 9 + streak * 2.5 + b * 0.7 + i * 1.7) * np.pi) * 0.5 + 0.5
    fine = fbm(rng, 60, 2)
    c = base[None, None] * (1 + var * tone[..., None]) * (0.9 + 0.1 * grain * gr[..., None]) * (0.92 + 0.14 * fine[..., None])
    h = groove * (0.9 + 0.1 * gr)
    if batten:
        bw = 0.06 * n
        bf = np.minimum(np.abs(f - 0.0), np.abs(1 - f))
        bat = np.clip((bw / 2 - bf * 1.0) / 0.01 / n, 0, 1)
        c = srgb_mix(c, base[None, None] * 0.82, bat * 0.7)
        h = np.maximum(h, bat * 1.4)
    if not vertical:
        # lap siding: each board darker at its lower edge
        lap = f
        c = c * (0.82 + 0.18 * lap[..., None])
        h = lap * groove
    alb = srgb_mix(c * 0.45, c, groove)
    save(name, alb, h, 3.0)


def shingles(name, base, var, seed, rows=6):
    rng = np.random.default_rng(seed)
    v = YY * rows
    row = np.floor(v).astype(int)
    widths = []
    edges = np.zeros((rows, N))
    tone = np.zeros((N, N))
    h = np.zeros((N, N))
    for r in range(rows):
        cuts = np.sort(rng.uniform(0, 1, rng.integers(5, 8)))
        sel = row == r
        u = XX[sel]
        k = np.searchsorted(cuts, u) % len(cuts)
        d = np.min(np.abs(u[:, None] - np.concatenate([cuts - 1, cuts, cuts + 1])[None]), 1)
        tones = rng.uniform(-1, 1, len(cuts))
        tone[sel] = tones[k]
        fv = (v - row)[sel]
        h[sel] = np.clip(d * N / 2.5, 0, 1) * (0.4 + 0.6 * fv)
    fine = fbm(rng, 50, 2)
    c = base[None, None] * (1 + var * tone[..., None]) * (0.88 + 0.2 * fine[..., None])
    c *= (0.65 + 0.35 * h[..., None])
    save(name, c, h, 3.0)


def render(name, base, seed, rough=1.0):
    rng = np.random.default_rng(seed)
    big = fbm(rng, 3, 3)
    fine = fbm(rng, 90, 3)
    c = base[None, None] * (0.95 + 0.07 * big[..., None]) * (0.96 + 0.06 * fine[..., None])
    save(name, c, fine * rough, 1.5)


def rubble(name, base, var, seed, cells=26, mortar=None):
    rng = np.random.default_rng(seed)
    pts = rng.uniform(0, 1, (cells, 2))
    pts[:, 1] = (np.arange(cells) // 5 + rng.uniform(0.1, 0.9, cells)) / ((cells + 4) // 5)
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    idx = np.zeros((N, N), int)
    for k, (px, py) in enumerate(pts):
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                dx = (XX - px - ox) * 0.8
                dy = (YY - py - oy) * 1.4
                d = np.sqrt(dx * dx + dy * dy)
                closer = d < d1
                d2 = np.where(closer, d1, np.minimum(d2, d))
                idx = np.where(closer, k, idx)
                d1 = np.where(closer, d, d1)
    edge = np.clip((d2 - d1) * 30 - 0.2, 0, 1)
    tone = rng.uniform(-1, 1, cells)[idx]
    grit = fbm(rng, 50, 3)
    c = base[None, None] * (1 + var * tone[..., None]) * (0.88 + 0.2 * grit[..., None])
    mortar = base * 0.72 if mortar is None else mortar
    alb = srgb_mix(mortar[None, None] * (0.9 + 0.1 * grit[..., None]), c, edge)
    h = edge * (0.6 + 0.4 * np.sqrt(np.clip(d2 - d1, 0, 1) * 4))
    save(name, alb, h, 4.0)


def panels(name, base, seed, pw=1.0, ph=0.5, joint=0.008, var=0.03, stack=True):
    rng = np.random.default_rng(seed)
    nx, ny = int(round(1 / pw)), int(round(1 / ph))
    v = YY * ny
    row = np.floor(v).astype(int)
    u = XX * nx + (0 if stack else (row % 2) * 0.5)
    ci = np.floor(u).astype(int) % nx
    fu, fv = u - np.floor(u), v - row
    edge = np.minimum(np.minimum(fu, 1 - fu) / (joint * nx), np.minimum(fv, 1 - fv) / (joint * ny))
    p = np.clip(edge - 0.5, 0, 1)
    tone = rng.uniform(-1, 1, (ny, nx))[row % ny, ci]
    grit = fbm(rng, 70, 3)
    c = base[None, None] * (1 + var * tone[..., None]) * (0.95 + 0.08 * grit[..., None])
    alb = srgb_mix(c * 0.6, c, p)
    save(name, alb, p, 2.5)


def tiles(name, base, seed, cols=10, rows=3, var=0.08):
    rng = np.random.default_rng(seed)
    u, v = XX * cols, YY * rows
    ci, ri = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - ci, v - ri
    edge = np.minimum(np.minimum(fu, 1 - fu) / 0.06, np.minimum(fv, 1 - fv) / 0.02)
    p = np.clip(edge - 0.4, 0, 1)
    tone = rng.uniform(-1, 1, (rows, cols))[ri % rows, ci % cols]
    glaze = np.sin(fu * np.pi) ** 0.5
    c = base[None, None] * (1 + var * tone[..., None]) * (0.9 + 0.15 * glaze[..., None])
    alb = srgb_mix(np.ones(3) * 0.75, c, p)
    save(name, alb, p * (0.7 + 0.3 * glaze), 2.0)


def ribs(name, base, seed, n=5, rib=0.03):
    rng = np.random.default_rng(seed)
    f = (XX * n) % 1.0
    r = np.clip(1 - np.abs(f - 0.5) / (rib * n / 2), 0, 1)
    streak = fbm(rng, 20, 3)
    c = base[None, None] * (0.94 + 0.08 * streak[..., None]) * (1 + 0.12 * r[..., None])
    h = r + 0.02 * streak
    save(name, c, h, 3.0)


def clay_roof(name, base, seed, rows=4, cols=5):
    rng = np.random.default_rng(seed)
    v = YY * rows
    row = np.floor(v).astype(int)
    u = XX * cols + (row % 2) * 0.0
    ci = np.floor(u).astype(int)
    fu, fv = u - ci, v - row
    wave = np.sin(fu * np.pi) ** 0.7                 # rounded pantile profile
    lap = np.clip(fv * 1.3, 0, 1)                    # lower edge overlaps the next course
    tone = rng.uniform(-1, 1, (rows, cols))[row % rows, ci % cols]
    moss = np.clip(fbm(rng, 6, 3) * 1.6 - 0.95, 0, 1) * (1 - wave) * 0.6
    c = base[None, None] * (1 + 0.12 * tone[..., None]) * (0.6 + 0.4 * wave[..., None]) * (0.75 + 0.25 * lap[..., None])
    c = srgb_mix(c, col("6f7a3a"), moss)
    h = wave * 0.7 + lap * 0.5
    save(name, c, h, 4.0)


def slates(name, base, seed, rows=5, cols=4, moss=0.0):
    rng = np.random.default_rng(seed)
    v = YY * rows
    row = np.floor(v).astype(int)
    u = XX * cols + (row % 2) * 0.5
    ci = np.floor(u).astype(int) % cols
    fu, fv = u - np.floor(u), v - row
    edge = np.clip(np.minimum(fu, 1 - fu) / 0.03, 0, 1)
    lap = np.clip(fv * 1.2, 0, 1)
    tone = rng.uniform(-1, 1, (rows, cols))[row % rows, ci]
    c = base[None, None] * (1 + 0.15 * tone[..., None]) * (0.7 + 0.3 * lap[..., None]) * (0.6 + 0.4 * edge[..., None])
    if moss > 0:
        m = np.clip(fbm(rng, 5, 4) * 1.8 - 0.8, 0, 1) * moss
        speck = (fbm(rng, 80, 2) > 0.62).astype(float) * moss * 0.6
        c = srgb_mix(c, col("7d8440") * (0.8 + 0.3 * fbm(rng, 60, 2)[..., None]), np.clip(m + speck, 0, 1))
    save(name, c, lap * 0.6 + edge * 0.4, 3.5)


def wood(name, base, seed):
    rng = np.random.default_rng(seed)
    warp = noise(rng, 5)
    g = np.sin((XX * 18 + warp * 0.8) * np.pi * 2) * 0.5 + 0.5
    fine = fbm(rng, 80, 2)
    c = base[None, None] * (0.85 + 0.15 * g[..., None]) * (0.95 + 0.08 * fine[..., None])
    save(name, c, g * 0.3, 1.0)


def cobbles(name, base, seed, n=8):
    rng = np.random.default_rng(seed)
    v = YY * n
    row = np.floor(v).astype(int)
    u = XX * n + (row % 2) * 0.5
    ci = np.floor(u).astype(int) % n
    fu, fv = u - np.floor(u), v - row
    d = np.sqrt(((fu - 0.5) / 0.5) ** 2 + ((fv - 0.5) / 0.5) ** 2)
    dome = np.clip(1.05 - d ** 3, 0, 1)
    tone = rng.uniform(-1, 1, (n, n))[row % n, ci]
    grit = fbm(rng, 60, 2)
    c = base[None, None] * (1 + 0.14 * tone[..., None]) * (0.55 + 0.45 * dome[..., None]) * (0.92 + 0.12 * grit[..., None])
    save(name, c, dome, 4.0)


def ground(name, base, alt, seed, blades=False):
    rng = np.random.default_rng(seed)
    a = fbm(rng, 5, 4)
    b = fbm(rng, 90, 2)
    c = srgb_mix(base[None, None] * np.ones((N, N, 3)), alt[None, None] * np.ones((N, N, 3)), np.clip(a * 1.4 - 0.2, 0, 1))
    c *= (0.85 + 0.3 * b[..., None])
    save(name, c, b, 2.0 if blades else 1.0)


# ------------------------------------------------------------------ the library

FINISHES = {
    # Nordic Gables: board-and-batten sage, ochre clapboard, blue-grey shingle
    "ng_batten_green": lambda: boards("ng_batten_green", col("6f7f5a"), 0.05, 11, n=4, batten=True),
    "ng_clap_ochre": lambda: boards("ng_clap_ochre", col("c99a45"), 0.04, 12, n=6, vertical=False),
    "ng_shingle_blue": lambda: shingles("ng_shingle_blue", col("6f8197"), 0.09, 13),
    # Garden Courts: white render, yellow render, weathered grey timber
    "gc_render_white": lambda: render("gc_render_white", col("ece6da"), 21),
    "gc_render_yellow": lambda: render("gc_render_yellow", col("e3c978"), 22),
    "gc_timber_grey": lambda: boards("gc_timber_grey", col("a29b90"), 0.08, 23, n=6, grain=0.45),
    # Brick Market Streets: yellow, brown and red brick
    "bm_brick_yellow": lambda: bricks("bm_brick_yellow", col("c8a055"), col("d9cdb3"), 0.08, 31),
    "bm_brick_brown": lambda: bricks("bm_brick_brown", col("6b3d2e"), col("a89a88"), 0.10, 32),
    "bm_brick_red": lambda: bricks("bm_brick_red", col("a8553a"), col("cfc2ae"), 0.10, 33),
    # Village Farmsteads: charred timber, cream rubble stone, red barn boards
    "vf_timber_black": lambda: boards("vf_timber_black", col("3a3430"), 0.12, 41, n=5, grain=2.0),
    "vf_stone_cream": lambda: rubble("vf_stone_cream", col("ddd0b0"), 0.07, 42),
    "vf_barn_red": lambda: boards("vf_barn_red", col("8e3a2c"), 0.08, 43, n=5, batten=True),
    # Downtown Terrace Blocks: cream stone panels, grey standing metal, olive tile
    "dt_panel_cream": lambda: panels("dt_panel_cream", col("ddd2bc"), 51),
    "dt_metal_grey": lambda: ribs("dt_metal_grey", col("8c8a86"), 52),
    "dt_tile_olive": lambda: tiles("dt_tile_olive", col("71804a"), 53),
}

SHARED = {
    "roof_clay": lambda: clay_roof("roof_clay", col("b4583a"), 61),
    "roof_seam": lambda: ribs("roof_seam", col("4b4e52"), 62, n=2, rib=0.02),
    "roof_slate_moss": lambda: slates("roof_slate_moss", col("5d5a52"), 63, moss=0.55),
    "roof_slate": lambda: slates("roof_slate", col("53575c"), 64),
    "roof_flat": lambda: render("roof_flat", col("5d5c58"), 65, 2.0),
    "timber": lambda: wood("timber", col("a8743e"), 71),
    "stone": lambda: render("stone", col("d8ccb2"), 72, 0.6),
    "brick_garden": lambda: bricks("brick_garden", col("a65a3d"), col("cbbfa9"), 0.10, 73),
    "cobble": lambda: cobbles("cobble", col("9c958a"), 81),
    "paving": lambda: panels("paving", col("bdb6aa"), 82, pw=0.5, ph=0.5, joint=0.01, var=0.05),
    "grass": lambda: ground("grass", col("6e9443"), col("8aa651"), 83, True),
    "soil": lambda: ground("soil", col("6b5138"), col("7d6246"), 84),
    "gravel": lambda: cobbles("gravel", col("b9ae98"), 85, n=24),
}


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for k, fn in {**FINISHES, **SHARED}.items():
        if only and k not in only:
            continue
        fn()
        print("texture", k)
