"""Join the two bands of snowy-city-paint-x2-v1 into one set of game cells.

  python stitch_x2.py <part0_city_dir> <part1_city_dir> <out_cells_dir>
Rows above MID-OVERLAP come from part 0, rows below MID+OVERLAP from part 1; in between the
two paintings fade into each other line by line. Writes cell_CC_RR.jpg + cells.json.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

p0, p1, out = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
out.mkdir(parents=True, exist_ok=True)
m0 = json.loads((p0 / "cells.json").read_text())
m1 = json.loads((p1 / "cells.json").read_text())
CELL, MID = m0["cell"], m0["mid"]
OV = MID - m1["band"][0]
for cr in range(m0["cell_rows"]):
    y = cr * CELL + np.arange(CELL)
    w1 = np.clip((y - (MID - OV)) / (2 * OV), 0, 1)[:, None, None]  # 0 = part 0, 1 = part 1
    for cc in range(m0["cell_cols"]):
        name = f"cell_{cc:02d}_{cr:02d}"
        a = p0 / "cells" / f"{name}.png"
        b = p1 / "cells" / f"{name}.png"
        A = np.asarray(Image.open(a).convert("RGB")).astype(np.float32) if a.exists() else None
        B = np.asarray(Image.open(b).convert("RGB")).astype(np.float32) if b.exists() else None
        if A is None:
            img = B
        elif B is None:
            img = A
        else:
            img = A * (1 - w1) + B * w1
        Image.fromarray(img.clip(0, 255).astype(np.uint8)).save(out / f"{name}.jpg", quality=95)
meta = {k: v for k, v in m0.items() if k not in ("part", "band")}
(out.parent / "cells.json").write_text(json.dumps(meta, indent=1))
print("stitched", m0["cell_cols"], "x", m0["cell_rows"])
