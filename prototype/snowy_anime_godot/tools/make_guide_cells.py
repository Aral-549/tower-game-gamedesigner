"""Make city/guide/ cells from the plain renders, same layout as the Kaggle paint cells.
Lets the game run (and the alignment be checked) before the painting arrives.
Run: uvx --with pillow python tools/make_guide_cells.py
"""
import json
from pathlib import Path

from PIL import Image

Image.MAX_IMAGE_PIXELS = None
ROOT = Path(__file__).resolve().parent.parent
R = ROOT / "city/render"
OUT = ROOT / "city/guide"
(OUT / "cells").mkdir(parents=True, exist_ok=True)
M = json.loads((R / "tiles.json").read_text())
TW, TH, C, RW = M["tile_w"], M["tile_h"], M["cols"], M["rows"]
W, H = C * TW, RW * TH
canvas = Image.new("RGB", (W, H))
for r in range(RW):
    for c in range(C):
        canvas.paste(Image.open(R / f"tiles/c_{c:02d}_{r:02d}.jpg"), (c * TW, r * TH))
CELL = 2048
cols, rows = (W * 2 + CELL - 1) // CELL, (H * 2 + CELL - 1) // CELL
half = CELL // 2
for r in range(rows):
    for c in range(cols):
        part = canvas.crop((c * half, r * half, c * half + half, r * half + half)).resize((CELL, CELL), Image.LANCZOS)
        part.save(OUT / "cells" / f"cell_{c:02d}_{r:02d}.jpg", quality=88)
meta = {k: v for k, v in M.items() if k != "tiles"}
meta.update({"cell": CELL, "cell_cols": cols, "cell_rows": rows, "px_w": W * 2, "px_h": H * 2,
             "m_w": M["tile_m_w"] * C, "m_h": M["tile_m_h"] * RW})
(OUT / "cells.json").write_text(json.dumps(meta, indent=1))
canvas.resize((W // 8, H // 8)).save(OUT / "guide_small.jpg")
print("guide cells", cols, "x", rows)
