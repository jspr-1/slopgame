"""Tileable textures for the cargo kit (albedo only, sRGB PNG), written with numpy + PIL.

Each texture covers TILE metres (see SCALE) so UVs in metres line up across parts.
Run: python textures.py   ->  assets/buildings/cargo/textures/*.png
"""
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
N = 256
# metres covered by one texture repeat
SCALE = {"clad_sage": 2.0, "clad_silver": 2.0, "clad_pale": 2.0, "clad_ochre": 2.0, "brick_buff": 2.0,
         "roof_metal": 2.0, "shutter": 1.0, "solar": 2.0, "curtain": 2.0, "gravel": 4.0, "apron": 4.0,
         "paving": 2.0, "map_board": 1.0, "dock_mark": 1.0}


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def noise(seed, scale=1.0, octaves=3):
    rng = np.random.default_rng(seed)
    out = np.zeros((N, N), np.float32)
    amp = 1.0
    for o in range(octaves):
        k = 4 * 2 ** o
        g = rng.standard_normal((k, k)).astype(np.float32)
        img = Image.fromarray(g).resize((N, N), Image.BICUBIC)
        out += np.asarray(img) * amp
        amp *= 0.5
    out /= np.abs(out).max() + 1e-6
    return out * scale


def save(name, rgb):
    os.makedirs(OUT, exist_ok=True)
    a = np.clip(rgb, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, name + ".png"))


def shade(base, lum):
    return base[None, None, :] * lum[..., None]


def corrugated(name, col, ribs=8, depth=0.12, horizontal=False, seed=1):
    x = np.linspace(0, 1, N, endpoint=False)
    wave = 0.5 + 0.5 * np.sin(x * ribs * 2 * np.pi)
    lum = 1.0 - depth + depth * 1.15 * np.where(wave > 0.5, 1.0, wave * 2)
    lum = np.tile(lum[None, :], (N, 1)) if not horizontal else np.tile(lum[:, None], (1, N))
    lum *= 1.0 + noise(seed, 0.03)
    save(name, shade(hexc(col), lum))


def panels(name, col, rows=4, seed=2):
    lum = np.ones((N, N), np.float32) * (1.0 + noise(seed, 0.025))
    step = N // rows
    for r in range(rows):
        lum[r * step:r * step + 2, :] *= 0.8
        lum[r * step + 2:r * step + 4, :] *= 1.05
    for i in range(0, N, N // 2):
        lum[:, i:i + 1] *= 0.88
    save(name, shade(hexc(col), lum))


def boards(name, col, n=10, seed=3):
    lum = np.ones((N, N), np.float32)
    w = N // n
    rng = np.random.default_rng(seed)
    for i in range(n):
        lum[:, i * w:(i + 1) * w] *= 0.93 + 0.1 * rng.random()
        lum[:, i * w:i * w + 2] *= 0.72
    lum *= 1.0 + noise(seed, 0.05, 4)
    save(name, shade(hexc(col), lum))


def brick(name, col, mortar="#e6dccb", seed=4):
    rgb = np.zeros((N, N, 3), np.float32)
    rgb[:] = hexc(mortar)
    rng = np.random.default_rng(seed)
    courses = 30            # 2 m / 30 = 6.7 cm courses
    ch = N / courses
    bw = N / 9.0
    base = hexc(col)
    for r in range(courses):
        y0 = int(r * ch)
        y1 = int((r + 1) * ch) - 1
        off = (bw / 2) if r % 2 else 0
        x = -off
        while x < N:
            x0, x1 = int(max(0, x)), int(min(N, x + bw - 1))
            if x1 > x0:
                c = base * (0.88 + 0.2 * rng.random())
                rgb[y0:y1, x0:x1] = c
            x += bw
    rgb *= (1.0 + noise(seed, 0.04))[..., None]
    save(name, rgb)


def shutter(name, col="#71767e", seed=5):
    y = np.linspace(0, 1, N, endpoint=False)
    slat = 0.5 + 0.5 * np.cos(y * 12 * 2 * np.pi)
    lum = 0.86 + 0.18 * slat
    lum = np.tile(lum[:, None], (1, N)) * (1.0 + noise(seed, 0.02))
    save(name, shade(hexc(col), lum))


def solar(name):
    rgb = np.zeros((N, N, 3), np.float32)
    rgb[:] = hexc("#d9dde2")             # aluminium frame
    cells = 6
    s = N // cells
    for i in range(cells):
        for j in range(cells):
            c = hexc("#2c3e66") * (0.92 + 0.12 * ((i + j) % 2))
            rgb[j * s + 2:(j + 1) * s - 2, i * s + 2:(i + 1) * s - 2] = c
            rgb[j * s + s // 2, i * s + 2:(i + 1) * s - 2] = hexc("#5b6f97")
    save(name, rgb)


def curtain(name, col="#56688f", seed=6):
    x = np.linspace(0, 1, N, endpoint=False)
    folds = 0.5 + 0.5 * np.sin(x * 11 * 2 * np.pi + 0.6 * np.sin(x * 3 * 2 * np.pi))
    lum = 0.88 + 0.16 * folds
    lum = np.tile(lum[None, :], (N, 1))
    lum[:, ::64] *= 0.75                 # seams
    lum *= 1.0 + noise(seed, 0.02)
    save(name, shade(hexc(col), lum))


def gravel(name, seed=7):
    rng = np.random.default_rng(seed)
    base = hexc("#b9ad93")
    lum = 0.9 + 0.12 * rng.random((N, N)).astype(np.float32) + noise(seed, 0.06, 4)
    save(name, shade(base, lum))


def apron(name, seed=8):
    lum = 1.0 + noise(seed, 0.05, 4)
    lum[:, ::128] *= 0.86                 # concrete joints every 2 m
    lum[::128, :] *= 0.86
    save(name, shade(hexc("#b8b6b0"), lum))


def paving(name, seed=9):
    rgb = np.zeros((N, N, 3), np.float32)
    rng = np.random.default_rng(seed)
    s = N // 2
    for i in range(2):
        for j in range(2):
            c = hexc("#dcdbd6") if (i + j) % 3 else hexc("#d3d2cc")
            rgb[j * s:(j + 1) * s, i * s:(i + 1) * s] = c * (0.97 + 0.05 * rng.random())
    rgb[::s, :] *= 0.82
    rgb[:, ::s] *= 0.82
    save(name, rgb)


def map_board(name):
    img = Image.new("RGB", (N, N), "#eef0ea")
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, N - 1, N - 1], outline="#3a3f4a", width=6)
    d.polygon([(20, 200), (90, 150), (160, 170), (236, 90), (236, 236), (20, 236)], fill="#cfe3c2")   # fields
    d.ellipse([170, 20, 236, 70], fill="#bcd6e6")                                                  # lake
    d.line([(10, 128), (246, 128)], fill="#8a8f99", width=8)                                       # main road
    d.line([(80, 10), (80, 246)], fill="#8a8f99", width=6)
    d.line([(170, 10), (170, 246)], fill="#8a8f99", width=6)
    d.line([(80, 128), (170, 60), (236, 60)], fill="#e8a33d", width=4)                             # routes
    d.line([(170, 128), (200, 200), (236, 220)], fill="#3d8a6a", width=4)
    for (x, y, c) in [(80, 128, "#d24b3e"), (170, 60, "#e8a33d"), (200, 200, "#3d8a6a"), (236, 60, "#e8a33d")]:
        d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=c, outline="#ffffff", width=2)
    img.save(os.path.join(OUT, name + ".png"))


def dock_mark(name):
    img = Image.new("RGB", (N, N), "#5f6166")
    img.save(os.path.join(OUT, name + ".png"))


def build_all():
    os.makedirs(OUT, exist_ok=True)
    corrugated("clad_sage", "#8b9f70", ribs=10, depth=0.16)
    corrugated("clad_silver", "#b6bcc3", ribs=10, depth=0.14, seed=11)
    panels("clad_pale", "#dfe1e0")
    boards("clad_ochre", "#c99433")
    brick("brick_buff", "#d4a96d")
    corrugated("roof_metal", "#5a5f67", ribs=4, depth=0.12, seed=12)
    shutter("shutter")
    solar("solar")
    curtain("curtain")
    gravel("gravel")
    apron("apron")
    paving("paving")
    map_board("map_board")


if __name__ == "__main__":
    build_all()
    print("textures ->", OUT)
