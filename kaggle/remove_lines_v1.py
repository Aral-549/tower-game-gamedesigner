"""Take the level lines out of painted city cells. Runs locally, no AI.

Why they exist: the painter follows a depth picture with 256 steps, so flat ground becomes level stairs and it inks them.
Why this is safe: the camera is turned 45 degrees, so real street, roof and wall edges are never level on screen.
How: on ground and flat roofs only (known from the 3D depth), keep thin things (upright top hat), of those only the long
level ones (sideways opening), and subtract them.

  python remove_lines_v1.py <folder with original cells> <out folder> [cell name part]
"""
import json
import sys
from pathlib import Path

import cv2
import numpy as np

SRC, OUT = Path(sys.argv[1]), Path(sys.argv[2])
ONLY = sys.argv[3] if len(sys.argv) > 3 else ""
C, H = 2048, 320                 # cell size, how much of the neighbours is seen
THICK, LONG, SEEN, GAP = 41, 121, 48, 11   # pixels; 70 px = 1 m
G = 0.25                         # how much the depth of flat ground changes over 24 px upright (measured)
TILES = Path(__file__).parent.parent / "prototype/snowy_anime_godot/city/render_x2"
M = json.loads((TILES / "tiles.json").read_text())
TW, TH = M["tile_w"], M["tile_h"]


def bar(w, h):
    return np.ones((h, w), np.uint8)


def depth(x0, y0, w, h):
    """fine part of the depth, 0..1 (it wraps round). The render saved it through the screen brightness curve; undone here"""
    d = np.zeros((h, w), np.float32)
    for r in range(max(0, y0 // TH), (y0 + h - 1) // TH + 1):
        for c in range(max(0, x0 // TW), (x0 + w - 1) // TW + 1):
            i = cv2.imread(str(TILES / f"tiles/d_{c:02d}_{r:02d}.png"))
            if i is None:
                continue
            g = i[..., 1] / 255.0
            i = np.where(g <= 0.0031308, g * 12.92, 1.055 * np.power(np.maximum(g, 1e-9), 1 / 2.4) - 0.055)
            ya, yb, xa, xb = max(r*TH, y0), min((r+1)*TH, y0+h), max(c*TW, x0), min((c+1)*TW, x0+w)
            d[ya-y0:yb-y0, xa-x0:xb-x0] = i[ya-r*TH:yb-r*TH, xa-c*TW:xb-c*TW]
    return d


def flat_up(d):
    """255 where the surface is ground or a flat roof: depth changes upright at the ground's rate and not sideways"""
    k = 12
    turn = lambda a: (a + 0.5) % 1.0 - 0.5
    dx = turn(np.roll(d, -k, 1) - np.roll(d, k, 1))
    dy = turn(np.roll(d, -k, 0) - np.roll(d, k, 0))
    ok = (np.abs(dx) < 0.05) & (np.abs(dy - G) < 0.07)
    m = cv2.morphologyEx(ok.astype(np.uint8) * 255, cv2.MORPH_OPEN, bar(5, 5))
    # the test needs 12 px on both sides, so it stops short of every edge: grow back most of it
    return cv2.dilate(m, bar(17, 17))


def thin(img, m, bright):
    """thin things in upright direction, looking only at pixels of the surface itself"""
    a = img if bright else 255 - img
    e = cv2.erode(np.where(m > 0, a, 255).astype(np.uint8), bar(1, THICK))
    o = cv2.dilate(np.where(m > 0, e, 0).astype(np.uint8), bar(1, THICK))
    return np.where(m > 0, cv2.subtract(a, o), 0).astype(np.uint8)


def level(r, m):
    """the long level part; it may run on behind a building, but SEEN px of it must be visible"""
    wide = cv2.morphologyEx(cv2.dilate(r, bar(1, 5)), cv2.MORPH_CLOSE, bar(GAP, 1))
    seen = cv2.morphologyEx(np.where(m > 0, wide, 0).astype(np.uint8), cv2.MORPH_OPEN, bar(SEEN, 1))
    e = cv2.erode(np.where(m > 0, wide, 255).astype(np.uint8), bar(LONG, 1))
    long = cv2.dilate(np.where(m > 0, e, e).astype(np.uint8), bar(LONG, 1))
    return np.minimum(np.minimum(cv2.GaussianBlur(np.minimum(seen, long), (15, 1), 0), r), 255).astype(np.uint8)


def clean(img, d):
    m = np.repeat(flat_up(d)[..., None], 3, 2)
    was = img
    for _ in range(3):
        img = cv2.subtract(img, level(thin(img, m, True), m))
        img = cv2.add(img, level(thin(img, m, False), m))
    # where a line was taken out, melt the leftover patch into its surroundings (never across the surface's edge)
    k = cv2.absdiff(img, was).max(2)
    k = cv2.GaussianBlur(cv2.dilate((k > 12).astype(np.uint8) * 255, bar(3, 5)), (0, 0), 3).astype(np.float32) / 255 * (m[..., 0] > 0)
    w = (m[..., :1] > 0).astype(np.float32)
    soft = cv2.GaussianBlur(img * w, (0, 0), 5) / np.maximum(cv2.GaussianBlur(w, (0, 0), 5), 1e-3)[..., None]
    k = (k * 0.6)[..., None]
    return (img * (1 - k) + soft * k).clip(0, 255).astype(np.uint8)


def load(x, y):
    p = SRC / f"cell_{x:02d}_{y:02d}.jpg"
    return cv2.imread(str(p)) if p.exists() else None


OUT.mkdir(parents=True, exist_ok=True)
for f in sorted(SRC.glob("cell_*.jpg")):
    if ONLY not in f.name:
        continue
    x, y = int(f.stem[5:7]), int(f.stem[8:10])
    me = load(x, y)
    big = cv2.copyMakeBorder(me, H, H, H, H, cv2.BORDER_REPLICATE)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            n = load(x + dx, y + dy) if dx or dy else None
            if n is None or n.shape != me.shape:
                continue
            ys = {-1: (slice(0, H), slice(C - H, C)), 0: (slice(H, H + C), slice(0, C)), 1: (slice(H + C, None), slice(0, H))}[dy]
            xs = {-1: (slice(0, H), slice(C - H, C)), 0: (slice(H, H + C), slice(0, C)), 1: (slice(H + C, None), slice(0, H))}[dx]
            big[ys[0], xs[0]] = n[ys[1], xs[1]]
    out = clean(big, depth(x * C - H, y * C - H, C + 2 * H, C + 2 * H))[H:H + C, H:H + C]
    cv2.imwrite(str(OUT / f.name), out, [cv2.IMWRITE_JPEG_QUALITY, 92])
    print(f.name, "changed", round(float(np.abs(out.astype(int) - me).mean()), 2), flush=True)
