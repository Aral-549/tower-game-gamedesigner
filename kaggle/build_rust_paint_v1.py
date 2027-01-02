"""Kaggle run snowy-rust-paint-v1: Rust Brooklyn only, neon WITH snow, close-up detail.

Look = setting T of snowy-rust-neon-snow-v1 (strength 0.85, neon ref 0.4, snow-first short prompts).
Windows overlap and join softly like city_paint_x2_v1. Only windows near the district are painted.
Output: rust/cells/cell_CC_RR.png (same 2048 px grid as the game) + rust/mask/cell_CC_RR.png (255 = painted).
merge_rust_paint_v1.py lays them over the old cells in a new folder; the old paint is not touched.

Run:  python build_rust_paint_v1.py <user>
"""
import json
import math
import sys
from pathlib import Path

import build_rust_neon_snow_v1 as test

HERE = Path(__file__).parent
SLUG, NB = "snowy-rust-paint-v1", "snowy_rust_paint_v1.ipynb"
OUT_DIR = HERE / "rust_paint_v1"
META = json.loads((HERE.parent / "prototype/snowy_anime_godot/city/render_x2/tiles.json").read_text())
PPM = META["tile_w"] / META["tile_m_w"]
POLY = [[555, 585], [850, 557], [935, 660], [905, 800], [642, 828], [521, 728]]     # city_world.gd POLY_PX


def to_px(p):
    """map pixel -> ground point -> canvas pixel (camera: yaw 45, pitch -35)"""
    x, z = (p[0] - 676.0) * 0.4, (p[1] - 440.0) * 0.4
    r = (x - z) * math.sqrt(0.5)
    u = -(x + z) * math.sqrt(0.5) * math.sin(math.radians(35))
    return [(r - META["left"]) * PPM, (META["top"] - u) * PPM]


PTS = [to_px(p) for p in POLY]
CODE = test.CODE.replace("import numpy as np, torch", "import numpy as np, torch, cv2")
CODE = CODE.replace('OUT = Path("/kaggle/working/test")', 'OUT = Path("/kaggle/working/rust")')
CODE = CODE[:CODE.index("TILES = [")] + CODE[CODE.index("GL, GH = "):]

PAINT = r'''
M = json.loads((SRC / "tiles.json").read_text())
TW, TH, C, R = M["tile_w"], M["tile_h"], M["cols"], M["rows"]
PTS = np.array(__PTS__, np.float32); PPM = __PPM__; CELL = 2048
WW, WH, SX, SY, RAMP = 1344, 768, 1024, 576, 120
LIMIT = 10.5 * 3600
# the district on screen: its ground outline, raised by the building height, with a margin the camera can see
up = PTS - np.array([0, 30 * PPM], np.float32)
hull = cv2.convexHull(np.concatenate([PTS, up])).reshape(-1, 2)
mid = hull.mean(0); hull = mid + (hull - mid) * (1 + 14 * PPM / np.linalg.norm(hull - mid, axis=1, keepdims=True))
x0a, y0a = np.floor(hull.min(0) / [TW, TH]).astype(int); x1a, y1a = np.ceil(hull.max(0) / [TW, TH]).astype(int)
c0, r0, c1, r1 = max(0, x0a), max(0, y0a), min(C, x1a), min(R, y1a)
X0, Y0, W, H = c0 * TW, r0 * TH, (c1 - c0) * TW, (r1 - r0) * TH
color = np.zeros((H, W, 3), np.uint8); depth = np.zeros((H, W), np.float32)
for r in range(r0, r1):
    for c in range(c0, c1):
        yy, xx = (r - r0) * TH, (c - c0) * TW
        color[yy:yy+TH, xx:xx+TW] = np.asarray(Image.open(SRC / f"tiles/c_{c:02d}_{r:02d}.jpg").convert("RGB"))
        d = np.asarray(Image.open(SRC / f"tiles/d_{c:02d}_{r:02d}.png").convert("RGB")).astype(np.float32)
        depth[yy:yy+TH, xx:xx+TW] = (d[..., 0] + d[..., 1] / 255.0) / 254.0
valid = depth > 0.002
want = np.zeros((H // 16, W // 16), np.uint8)
cv2.fillPoly(want, [((hull - [X0, Y0]) / 16).astype(np.int32)], 1)
xs = list(range(0, W - WW + 1, SX)); xs += [W - WW] if xs[-1] != W - WW else []
ys = list(range(0, H - WH + 1, SY)); ys += [H - WH] if ys[-1] != H - WH else []
todo = [(x, y) for y in ys for x in xs if want[y//16:(y+WH)//16, x//16:(x+WW)//16].mean() > 0.06 and valid[y:y+WH, x:x+WW].mean() > 0.01]
print("stage=load canvas", W, H, "at", X0, Y0, "windows", len(todo), flush=True)
canvas = color.copy(); painted = np.zeros((H, W), bool)
pipe.set_ip_adapter_scale(0.4)
for n, (x0, y0) in enumerate(todo):
    if time.time() - T0 > LIMIT:
        print("stage=paint out of time at", n, flush=True); break
    sl = np.s_[y0:y0+WH, x0:x0+WW]
    v, p, d = valid[sl], painted[sl], depth[sl]
    dist = cv2.distanceTransform(p.astype(np.uint8), cv2.DIST_L2, 5) if p.any() else np.zeros(p.shape, np.float32)
    mask = Image.fromarray(np.where(p & (dist > RAMP), 0, 255).astype(np.uint8))
    dn = np.where(v, (d - GL) / max(GH - GL, 1e-4) * 0.9 + 0.1, 0.0)
    ctrl = Image.fromarray((np.stack([dn] * 3, -1) * 255).clip(0, 255).astype(np.uint8))
    img = pipe(prompt=P1, prompt_2=P2, negative_prompt=NEG, image=Image.fromarray(canvas[sl]), mask_image=mask,
               control_image=ctrl, ip_adapter_image=NEON, strength=0.85, controlnet_conditioning_scale=0.45,
               control_guidance_end=0.7, num_inference_steps=32, guidance_scale=6.5, width=WW, height=WH,
               generator=torch.Generator("cpu").manual_seed(95000 + n)).images[0]
    a = np.where(p, np.clip(1.0 - dist / RAMP, 0, 1), 1.0)[..., None]
    canvas[sl] = (canvas[sl].astype(np.float32) * (1 - a) + np.asarray(img).astype(np.float32) * a).clip(0, 255).astype(np.uint8)
    painted[sl] = True
    print(f"stage=paint {n+1}/{len(todo)} t={round(time.time()-T0)}", flush=True)
Image.fromarray(canvas[::4, ::4]).save(OUT / "preview_small.jpg", quality=90)
(OUT / "cells").mkdir(exist_ok=True); (OUT / "mask").mkdir(exist_ok=True)
for cr in range(Y0 // CELL, (Y0 + H + CELL - 1) // CELL):
    for cc in range(X0 // CELL, (X0 + W + CELL - 1) // CELL):
        cell = np.zeros((CELL, CELL, 3), np.uint8); mk = np.zeros((CELL, CELL), np.uint8)
        ya, yb, xa, xb = max(cr*CELL, Y0), min((cr+1)*CELL, Y0+H), max(cc*CELL, X0), min((cc+1)*CELL, X0+W)
        cell[ya-cr*CELL:yb-cr*CELL, xa-cc*CELL:xb-cc*CELL] = canvas[ya-Y0:yb-Y0, xa-X0:xb-X0]
        mk[ya-cr*CELL:yb-cr*CELL, xa-cc*CELL:xb-cc*CELL] = painted[ya-Y0:yb-Y0, xa-X0:xb-X0] * 255
        if mk.any():
            Image.fromarray(cell).save(OUT / "cells" / f"cell_{cc:02d}_{cr:02d}.png", compress_level=3)
            Image.fromarray(mk).save(OUT / "mask" / f"cell_{cc:02d}_{cr:02d}.png")
print("stage=done", round(time.time() - T0), flush=True)
'''.replace("__PTS__", json.dumps(PTS)).replace("__PPM__", repr(PPM))


def main(user):
    test.SLUG, test.NB, test.OUT_DIR, test.CODE, test.TEST = SLUG, NB, OUT_DIR, CODE, PAINT
    test.main(user)


if __name__ == "__main__":
    main(sys.argv[1])
