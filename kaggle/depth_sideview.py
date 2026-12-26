"""Make the opaque depth layers for the side view from the Kaggle paintings.

Run: python depth_sideview.py [dst_dir]
Owner ask (2026-12-26): real depth, no see-through layers. Every layer is opaque inside
its shape. Atmospheric depth is baked per layer as colour only (no blur, so windows and
signs stay crisp):
  far  = darker, hazier, bluer
  mid  = some haze
  near = more contrast (gamma), little haze, neon kept
  street, foreground = full contrast; foreground near-black
Fog bands are baked opaque into the lower part of far/mid/near (no translucent cards).
Haze is reduced on bright (emissive) pixels.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter, ImageOps

from cutout_sideview import GUIDES, cut, roofline, seam, wrap_filter

HERE = Path(__file__).parent
RAW = HERE.parent / "samples" / "sideview_v1" / "raw"

# name: (painting, mask, flip, gamma, haze amount, haze colour, blur px, fog band)
# fog band = (start row fraction, end row fraction, max amount): an opaque mist baked
# into the lower part of the layer, so a misty strip shows just above the next layer.
# Owner feedback 2026-12-26: no blur at all (emissives stay crisp), nothing see-through.
PLAN = {
    "sky":    ("L0_c", None, False, 1.6, 0.10, (8, 9, 28), 0.0, None),
    "far":    ("L1_c", "L1", False, 1.4, 0.55, (22, 25, 62), 0.0, (0.45, 0.80, 0.45)),
    "mid":    ("L2_c", "L2", False, 1.45, 0.35, (34, 32, 74), 0.0, (0.40, 0.75, 0.45)),
    "near":   ("L2p_d", "L2p", False, 1.6, 0.08, (26, 22, 56), 0.0, (0.45, 0.70, 0.30)),
    "street": ("L3p_e", "L3p", False, 1.35, 0.0, (0, 0, 0), 0.0, None),
    "fg":     ("L4_b", "L4", False, 1.0, 0.55, (10, 9, 22), 0.0, None),
    "fg_near": ("L4_a", "L4", True, 1.0, 0.7, (6, 6, 14), 0.0, None),  # passing silhouettes
}
FOG_COL = np.array([0.20, 0.19, 0.38], np.float32)


def grade(rgba, gamma, haze, haze_col, blur, fog=None):
    a = np.asarray(rgba, np.float32)
    rgb, al = a[..., :3] / 255.0, a[..., 3:]
    lum0 = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    emissive = np.clip((lum0 - 0.45) / 0.25, 0, 1)[..., None]  # windows, signs
    rgb = np.power(rgb, gamma)
    rgb = rgb * (1 - haze * (1 - 0.6 * emissive)) + np.array(haze_col, np.float32) / 255.0 * haze * (1 - 0.6 * emissive)
    if fog:
        h = rgb.shape[0]
        y = np.arange(h, dtype=np.float32)[:, None, None] / h
        f0, f1, amt = fog
        k = np.clip((y - f0) / (f1 - f0), 0, 1)
        k = k * k * (3 - 2 * k) * amt * (1 - 0.5 * emissive)
        rgb = rgb * (1 - k) + FOG_COL * k
    out = np.dstack([rgb * 255, al]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    if blur:
        # blur with wrap so the seam stays clean (pad, blur, crop)
        p = 32
        w, h = im.size
        big = Image.new("RGBA", (w + 2 * p, h))
        big.paste(im.crop((w - p, 0, w, h)), (0, 0))
        big.paste(im, (p, 0))
        big.paste(im.crop((0, 0, p, h)), (w + p, 0))
        im = big.filter(ImageFilter.GaussianBlur(blur)).crop((p, 0, p + w, h))
    return im


def main():
    dst = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parent / "samples" / "sideview_v1" / "depth"
    dst.mkdir(parents=True, exist_ok=True)
    if len(sys.argv) > 2:
        for k, stem in json.loads(sys.argv[2]).items():
            PLAN[k] = (stem,) + PLAN[k][1:]
    report = {}
    for name, (stem, layer, flip, gamma, haze, hcol, blur, fog) in PLAN.items():
        if "+" in stem:  # run 6: shopfront variants chained A|B|C, each cut with its own guide mask
            parts = []
            for s in stem.split("+"):
                m = Image.open(GUIDES / f"L3q{s.split('_')[1][0]}_mask.png").convert("L")
                r = cut(Image.open(RAW / f"{s}.png").convert("RGB"), m)
                r, g, b, al = r.split()
                parts.append(Image.merge("RGBA", (r, g, b, al.point(lambda v: 255 if v >= 128 else 0))))
            # each variant tiles with itself, so at a join the left tile's own wrap (its first
            # columns) and the right tile's own wrap (its last columns) both continue seamlessly;
            # crossfade those two opaque continuations: narrow in the alley, wider on the street
            arr = [np.asarray(p, np.float32) for p in parts]
            wt = arr[0].shape[1]
            out_a = [a.copy() for a in arr]
            for i in range(len(arr)):
                L, R = arr[i], arr[(i + 1) % len(arr)]
                for y0, y1, b in ((0, 740, 80), (740, L.shape[0], 220)):
                    lnat = np.concatenate([L[y0:y1, wt - b:], L[y0:y1, :b]], 1)
                    rnat = np.concatenate([R[y0:y1, wt - b:], R[y0:y1, :b]], 1)
                    k = np.linspace(0, 1, 2 * b, dtype=np.float32)[None, :, None]
                    mix = lnat * (1 - k) + rnat * k
                    mix[..., 3] = np.where(mix[..., 3] >= 128, 255, 0)
                    out_a[i][y0:y1, wt - b:] = mix[:, :b]
                    out_a[(i + 1) % len(arr)][y0:y1, :b] = mix[:, b:]
            parts = [Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA") for a in out_a]
            rgba = Image.new("RGBA", (sum(p.width for p in parts), parts[0].height))
            x0 = 0
            for p in parts:
                rgba.paste(p, (x0, 0)); x0 += p.width
            out = grade(rgba, gamma, haze, hcol, blur, fog)
            out.save(dst / f"{name}.png")
            alpha = np.asarray(out.getchannel("A"), np.float32) / 255
            lum = np.asarray(out.convert("L"), np.float32)
            report[name] = dict(src=stem, mean_lum=round(float(lum[alpha > 0.5].mean()), 1),
                                solid_share_of_shape=round(float((alpha[alpha > 0.02] > 0.98).mean()), 3),
                                seam=seam(out))
            print(name, report[name])
            continue
        img = Image.open(RAW / f"{stem}.png").convert("RGB")
        if layer is None:
            rgba = img.convert("RGBA")
        else:
            mask = Image.open(GUIDES / f"{layer}_mask.png").convert("L")
            if layer == "L3":
                mask = Image.fromarray(np.minimum(np.asarray(mask), roofline(*mask.size)))
            if name == "fg_near":  # only the low street junk passes close to the camera
                m = np.asarray(mask).copy()
                m[:850] = 0
                mask = Image.fromarray(m)
            rgba = cut(img, mask)  # opaque inside the shape, no see-through
            # owner: nothing translucent; alpha is binary (crisp cut edge)
            r, g, b, al = rgba.split()
            rgba = Image.merge("RGBA", (r, g, b, al.point(lambda v: 255 if v >= 128 else 0)))
        if flip:
            rgba = ImageOps.mirror(rgba)
        out = grade(rgba, gamma, haze, hcol, blur, fog)
        out.save(dst / f"{name}.png")
        lum = np.asarray(out.convert("L"), np.float32)
        alpha = np.asarray(out.getchannel("A"), np.float32) / 255
        solid = float((alpha[alpha > 0.02] > 0.98).mean())
        report[name] = dict(src=stem, flip=flip, gamma=gamma, haze=haze, blur=blur,
                            mean_lum=round(float(lum[alpha > 0.5].mean()), 1),
                            solid_share_of_shape=round(solid, 3), seam=seam(out))
        print(name, report[name])
    (dst / "depth_report.json").write_text(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
