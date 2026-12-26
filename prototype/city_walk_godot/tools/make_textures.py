"""Crop brush-stroke detail from the approved reference paintings into
tileable grayscale textures for the prototype shaders.

Run:  python tools/make_textures.py   (from prototype/city_walk_godot)
Output: textures/paint_wall.png, textures/paint_ground.png, textures/paint_fine.png
Each is 512 px, gray around 0.5: only the stroke detail is kept (high-pass),
color comes from the palette in the shader.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SAMPLES = ROOT.parents[1] / "samples"
OUT = ROOT / "textures"
OUT.mkdir(exist_ok=True)

# (source, crop box in px of the 1024 image, blur radius for the high-pass)
CROPS = {
    "paint_wall": [("world_v3/04_tower_row_empty_plaza.png", (120, 300, 520, 700), 18),
                   ("world_v3/09_low_docks_harbor_shack.png", (380, 420, 780, 820), 18)],
    "paint_ground": [("world_v3/07_low_docks_wet_pier.png", (100, 640, 500, 1000), 22),
                     ("world_v3/01_neon_market_noodle_corner.png", (80, 680, 480, 1000), 22)],
    "paint_fine": [("world_v3/15_old_rail_yard_signal_tower.png", (330, 300, 650, 620), 6),
                   ("world_v3/12_home_stacks_stack_courtyard.png", (60, 300, 380, 620), 6)],
}


def highpass(path: str, box, radius: int) -> np.ndarray:
    im = Image.open(SAMPLES / path).convert("L").crop(box).resize((512, 512), Image.LANCZOS)
    a = np.asarray(im, dtype=np.float32) / 255.0
    b = np.asarray(im.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255.0
    d = a - b
    return d / (d.std() + 1e-6)


def tileable(a: np.ndarray) -> np.ndarray:
    # Blend with a half-shifted copy; the window hides the copy's seams.
    h, w = a.shape
    b = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    y = np.sin(np.linspace(0, np.pi, h))[:, None]
    x = np.sin(np.linspace(0, np.pi, w))[None, :]
    m = np.clip((x * y) * 1.6, 0, 1)
    out = a * m + b * (1 - m)
    return out / (out.std() + 1e-6)


def strokes(seed: int, n: int, length, width, angle_jitter: float) -> np.ndarray:
    """Tileable layer of tapered brush dabs, all near one direction (0 = along u)."""
    from PIL import ImageDraw
    rng = np.random.default_rng(seed)
    im = Image.new("L", (512, 512), 128)
    dr = ImageDraw.Draw(im, "L")
    for _ in range(n):
        cx, cy = rng.uniform(0, 512, 2)
        ln = rng.uniform(*length)
        wd = rng.uniform(*width)
        a = rng.normal(0.0, angle_jitter)
        g = int(np.clip(rng.normal(128, 38), 30, 225))
        ca, sa = np.cos(a), np.sin(a)
        pts = []
        for t, half in ((-0.5, 0.15), (-0.3, 0.5), (0.0, 0.5), (0.35, 0.45), (0.5, 0.1)):
            pts.append((t * ln, half * wd))
        poly = pts + [(x, -y) for x, y in reversed(pts)]
        for ox in (-512, 0, 512):
            for oy in (-512, 0, 512):
                dr.polygon([(cx + ox + x * ca - y * sa, cy + oy + x * sa + y * ca) for x, y in poly], fill=g)
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    a = np.asarray(im, dtype=np.float32) / 255.0
    return (a - a.mean()) / (a.std() + 1e-6)


def save(name: str, t: np.ndarray, k=0.17) -> None:
    t = np.clip(0.5 + t * k, 0, 1)
    Image.fromarray((t * 255).astype(np.uint8), "L").save(OUT / f"{name}.png")
    print("wrote", OUT / f"{name}.png")


for name, srcs in CROPS.items():
    acc = sum(highpass(*s) for s in srcs) / len(srcs)
    t = tileable(acc)
    # Soften so no real objects (windows, stairs) read from the crop: keep its
    # paint grain only, then lay synthetic dabs over it.
    soft = np.asarray(Image.fromarray(((np.clip(0.5 + t * 0.17, 0, 1)) * 255).astype(np.uint8))
                      .filter(ImageFilter.GaussianBlur(2.2)), dtype=np.float32) / 255.0
    soft = (soft - soft.mean()) / (soft.std() + 1e-6)
    if name == "paint_wall":
        s = strokes(3, 2600, (40, 110), (7, 16), 0.18)
    elif name == "paint_ground":
        s = strokes(5, 2600, (50, 140), (8, 20), 0.25)
    else:
        s = strokes(9, 4200, (14, 40), (3, 7), 0.6)
    save(name, s * 0.7 + soft * 0.45)
