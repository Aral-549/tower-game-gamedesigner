"""Match the painted street cells' colours and light to the anime room pictures.
LAB mean/std transfer (per channel), measured over all rooms vs all street cells,
blended 75% so the street keeps some of its own contrast. Originals stay in
city/paint/cells_orig/. Run: uvx --with pillow --with numpy --with scikit-image python tools/match_palette.py
"""
from pathlib import Path
import numpy as np
from PIL import Image
from skimage import color

ROOT = Path(__file__).resolve().parent.parent
CELLS = ROOT / "city/paint/cells"
ORIG = ROOT / "city/paint/cells_orig"
ROOMS = sorted((ROOT / "art/_windows").rglob("*.jpg"))
AMOUNT = 0.75


def lab(p, size=512):
    im = Image.open(p).convert("RGB")
    im.thumbnail((size, size))
    return color.rgb2lab(np.asarray(im) / 255.0).reshape(-1, 3)


ORIG.mkdir(exist_ok=True)
for p in CELLS.glob("*.jpg"):
    if not (ORIG / p.name).exists():
        (ORIG / p.name).write_bytes(p.read_bytes())
src_files = sorted(ORIG.glob("*.jpg"))
tgt = np.concatenate([lab(p) for p in ROOMS])
src = np.concatenate([lab(p, 256) for p in src_files])
src = src[src[:, 0] > 2]                       # ignore black padding
ms, ss = src.mean(0), src.std(0) + 1e-6
mt, st = tgt.mean(0), tgt.std(0)
print("street L a b", ms.round(1), "rooms", mt.round(1))
for p in src_files:
    a = np.asarray(Image.open(p).convert("RGB")) / 255.0
    L = color.rgb2lab(a)
    pad = L[..., 0] < 1
    M = (L - ms) / ss * st + mt
    M = L * (1 - AMOUNT) + M * AMOUNT
    out = (color.lab2rgb(M).clip(0, 1) * 255).round().astype(np.uint8)
    out[pad] = 0
    Image.fromarray(out).save(CELLS / p.name, quality=90)
print("matched", len(src_files))
