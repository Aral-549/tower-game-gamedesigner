"""Cut the painted side-view layers out of their flat key background.

Run: python cutout_sideview.py <src_dir> <pick_json_or_'guides'> [dst_dir]
  src_dir: folder with L0_a.png, L0_b.png, ... (Kaggle output), or the guides folder.
  picks:   JSON like {"L0":"L0_a", ...}; or 'guides' to make placeholders from the guides.
Alpha = shape mask from the guide (eroded core always solid) + colour key in a thin
edge band (pixels close to the flat key colour go clear); edge pixels take the darkest
nearby colour, so no pink halo is left (reads as an ink edge). For L1/L2, pixels inside
the shape that are almost exactly the key colour go see-through as well. All filters wrap left/right so the tiling seam stays clean.
Writes RGBA PNGs L0..L4.png (L0 opaque) and a seam report.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).parent
GUIDES = HERE.parent / "samples" / "sideview_v1" / "guides"
KEY = np.array([176, 88, 136], np.float32)
PADX = 24


def wrap_filter(a, flt):
    """Apply a PIL filter to a uint8 2D array with left/right wrap."""
    p = np.concatenate([a[:, -PADX:], a, a[:, :PADX]], axis=1)
    out = np.asarray(Image.fromarray(p).filter(flt))
    return out[:, PADX:-PADX]


def cut(img, mask, key_core=False):
    rgb = np.asarray(img.convert("RGB"), np.float32)
    m = np.asarray(mask.convert("L").resize(img.size))
    core = wrap_filter(m, ImageFilter.MinFilter(9)) > 127
    near = wrap_filter(m, ImageFilter.MaxFilter(13)) > 127
    dist = np.linalg.norm(rgb - KEY, axis=2)
    keyed = np.clip((dist - 22.0) / 40.0, 0, 1)
    a = np.where(core, 1.0, np.where(near, keyed, 0.0))
    a8 = wrap_filter((a * 255).astype(np.uint8), ImageFilter.GaussianBlur(0.8)).astype(np.float32) / 255
    # inside the shape, only pixels almost exactly the key colour go see-through
    # (haze the model painted over a far block); everything else stays solid
    if key_core:
        # far layers: dark paint = building, light haze = see-through, lit windows stay
        lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
        body = np.clip((112.0 - lum) / 55.0, 0, 1)
        lights = np.clip((dist - 90.0) / 40.0, 0, 1)
        a_in = np.maximum(body, lights)
        a_in = wrap_filter((a_in * 255).astype(np.uint8), ImageFilter.GaussianBlur(1.2)) / 255.0
        a8 = np.where(near, np.minimum(np.where(core, 1.0, a8), a_in), 0.0)
        core = core & (a8 > 0.98)
    else:
        a8 = np.where(core, 1.0, a8)
    # edge band: take the darkest colour nearby, so key-coloured fringes become a dark
    # ink edge (matches the ink-line style) instead of a pink halo
    u8 = rgb.astype(np.uint8)
    dark = np.dstack([wrap_filter(u8[..., i], ImageFilter.MinFilter(7)) for i in range(3)])
    keep = core | (key_core & (wrap_filter(m, ImageFilter.MinFilter(5)) > 127))
    col = np.where(keep[..., None], rgb, dark.astype(np.float32))
    out = np.dstack([col, a8 * 255]).round().astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def roofline(w, h, seed=3):
    """L3 keeps only low shophouse fronts: cut its tall upper floors along a stepped
    roofline (y 470-585), so the mid buildings (L2) show behind. Blocks sum to w,
    so the cut wraps cleanly."""
    rnd = np.random.default_rng(seed)
    m = np.zeros((h, w), np.uint8)
    x = 0
    while x < w:
        bw = int(rnd.integers(220, 440))
        bw = w - x if w - x < 260 else bw
        top = int(rnd.integers(470, 586))
        m[top:, x:x + bw] = 255
        if rnd.random() < 0.5:  # a small rooftop box or water tank
            bx = x + int(rnd.integers(20, max(21, bw - 80)))
            m[top - int(rnd.integers(24, 50)):top, bx:bx + int(rnd.integers(30, 60))] = 255
        x += bw
    return m


def seam(im):
    a = np.asarray(im.convert("RGBA"), np.float32)
    edge = np.abs(a[:, 0] - a[:, -1]).mean()
    inner = np.abs(a[:, 1:] - a[:, :-1]).mean()
    return round(float(edge), 2), round(float(inner), 2)


def main():
    src = Path(sys.argv[1])
    picks = sys.argv[2]
    dst = Path(sys.argv[3]) if len(sys.argv) > 3 else HERE.parent / "samples" / "sideview_v1"
    dst.mkdir(parents=True, exist_ok=True)
    if picks == "guides":
        names = {f"L{i}": f"L{i}_guide" for i in range(5)}
    else:
        names = json.loads(picks)
    report = {}
    for layer, stem in names.items():
        img = Image.open(src / f"{stem}.png").convert("RGB")
        if layer == "L0":
            out = img.convert("RGBA")
        else:
            mask = Image.open(GUIDES / f"{layer}_mask.png").convert("L")
            if layer == "L3":
                mask = Image.fromarray(np.minimum(np.asarray(mask), roofline(*mask.size)))
            out = cut(img, mask, key_core=layer in ("L1", "L2"))
        out.save(dst / f"{layer}.png")
        report[layer] = {"from": stem, "seam_edge_vs_inner": seam(out)}
        print(layer, stem, report[layer]["seam_edge_vs_inner"])
    (dst / "cutout_report.json").write_text(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
