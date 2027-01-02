"""Lay the new Rust Brooklyn cells over the old city paint, in a NEW folder (the old cells are only read).

  python merge_rust_paint_v1.py <downloaded rust folder> <city/paint> <out folder>
"""
import shutil
import sys
from pathlib import Path

import cv2
import numpy as np

new, old, out = (Path(a) for a in sys.argv[1:4])
(out / "cells").mkdir(parents=True, exist_ok=True)
shutil.copy(old / "cells.json", out / "cells.json")
for f in sorted((new / "cells").glob("*.png")):
    a, m = cv2.imread(str(f)), cv2.imread(str(new / "mask" / f.name), 0)
    b = cv2.imread(str(old / "cells" / (f.stem + ".jpg")))
    b = np.zeros_like(a) if b is None else cv2.resize(b, (2048, 2048))
    # fade over 96 px at the outer edge of the painted area (cell borders do not count as an edge)
    d = cv2.distanceTransform(cv2.copyMakeBorder(m, 1, 1, 1, 1, cv2.BORDER_REPLICATE), cv2.DIST_L2, 5)[1:-1, 1:-1]
    k = np.clip(d / 96.0, 0, 1)[..., None]
    cv2.imwrite(str(out / "cells" / (f.stem + ".jpg")), (a * k + b * (1 - k)).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 91])
print("cells", len(list((out / "cells").glob("*.jpg"))))
