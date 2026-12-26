"""Pack the Kaggle texture sheets (kaggle/textures_v3*/out/tex) into the v3
Godot textures:
  textures/v3/facade_atlas.png  3 x 3 cells, 512 px each (cell order below)
  textures/v3/ground_asphalt.png, textures/v3/ground_paving.png (1024 px)
Pass-2 sheets (textures_v3_p2) replace pass-1 ones of the same name.
Each sheet is graded darker so most of the frame stays near-black (plan doc)
while painted windows / neon stay bright. Sheets are seamless already
(circular conv padding in the notebook); a soft edge blend hides any seam.
Run: python tools/make_atlas_v3.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
KAG = ROOT.parents[1] / "kaggle"
SRC = [KAG / "textures_v3" / "out" / "tex", KAG / "textures_v3_p2" / "out" / "tex"]
OUT = ROOT / "textures" / "v3"
CELLS = ["facade_market", "facade_stacks", "facade_shack", "facade_brick", "facade_tower",
         "facade_alley", "roof_tar", "interior_wall", "ground_paving"]
# gamma (>1 darkens mids), gain, saturation
GRADE = {"default": (1.25, 0.95, 0.95), "ground_asphalt": (1.5, 0.7, 0.75),
         "ground_paving": (1.45, 0.72, 0.75), "facade_alley": (1.35, 0.9, 0.85),
         "facade_stacks": (1.3, 0.92, 0.9), "roof_tar": (1.3, 0.85, 0.85),
         "interior_wall": (1.1, 1.0, 1.0)}


def load(name):
    path = None
    for d in SRC:
        if (d / f"{name}.png").exists():
            path = d / f"{name}.png"
    if path is None:
        raise SystemExit(f"missing sheet {name}")
    return Image.open(path).convert("RGB"), path


def grade(img, name):
    g, k, s = GRADE.get(name, GRADE["default"])
    a = np.asarray(img).astype(np.float32) / 255.0
    lum = (a @ np.array([0.299, 0.587, 0.114], np.float32))[..., None]
    a = lum + (a - lum) * s
    a = np.clip(a, 0, 1) ** g * k
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def seam_blend(img, px=24):
    # Cross-fade each edge with the opposite one (tiny, the sheets already tile).
    a = np.asarray(img).astype(np.float32)
    w = np.linspace(0.5, 0.0, px, dtype=np.float32)
    for i in range(px):
        l, r = a[:, i].copy(), a[:, -1 - i].copy()
        a[:, i] = l * (1 - w[i]) + r * w[i]
        a[:, -1 - i] = r * (1 - w[i]) + l * w[i]
        t, b = a[i].copy(), a[-1 - i].copy()
        a[i] = t * (1 - w[i]) + b * w[i]
        a[-1 - i] = b * (1 - w[i]) + t * w[i]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGB", (1536, 1536))
    for i, name in enumerate(CELLS):
        img, path = load(name)
        cell = seam_blend(grade(img, name)).resize((512, 512), Image.LANCZOS)
        atlas.paste(cell, ((i % 3) * 512, (i // 3) * 512))
        print(i, name, "<-", path.parent.parent.parent.name)
    atlas.save(OUT / "facade_atlas.png")
    for name in ["ground_asphalt", "ground_paving"]:
        img, path = load(name)
        seam_blend(grade(img, name)).save(OUT / f"{name}.png")
        print(name, "<-", path.parent.parent.parent.name)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
