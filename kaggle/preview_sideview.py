"""Offline frame check for the side-view street: renders what the Godot camera sees at
many scroll positions, without starting Godot (host memory is tight).

The Godot scene (prototype/sideview_godot/scripts/main.gd) uses unshaded painted cards
that face a camera which only slides in x, so each card maps to the screen by a plain
scale + offset. This script does the same maths. It also applies the same colour grade
as shaders/grade.gdshader. Not drawn here: player, rain, door marker, glow bloom.
Keep LAYERS / FRAME_H in sync with main.gd.

Run: python preview_sideview.py <art_dir> <out_dir> [n_positions]
Prints the near-black share of each frame (luminance < 0.12).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

FRAME_H = 14.0
D0 = FRAME_H / (2.0 * 0.26795)
SW, SH = 1920, 1080
LAYERS = [  # name, z, fill, bottom  (same as main.gd)
    ("sky", -600.0, 1.16, -0.06), ("far", -260.0, 0.95, -0.02), ("mid", -120.0, 0.90, -0.08),
    ("near", -45.0, 0.92, -0.24), ("street", 0.0, 0.78, 0.0), ("fg", 8.0, 1.0, 0.0),
    ("fg_near", 14.0, 1.0, -0.04),
]


def grade(c):
    l = c @ np.array([0.299, 0.587, 0.114], np.float32)
    c = c + (l[..., None] - c) * 0.08
    c = c * np.array([0.98, 0.95, 1.04], np.float32)
    shadow = np.array([0.043, 0.055, 0.141], np.float32)
    k = np.clip((l + 0.15) / 0.5, 0, 1)
    k = k * k * (3 - 2 * k)
    m = (k * 0.12 + 0.88)[..., None]
    c = shadow + (c - shadow) * m
    c = c / (1.0 + c * 0.18) * 1.14
    yy, xx = np.mgrid[0:SH, 0:SW]
    d = np.hypot(xx / SW - 0.5, yy / SH - 0.5)
    v = np.clip((d - 0.42) / 0.43, 0, 1)
    v = v * v * (3 - 2 * v)
    return np.clip(c * (1 - v * 0.32)[..., None], 0, 1)


def main():
    art, out = Path(sys.argv[1]), Path(sys.argv[2])
    n = int(sys.argv[3]) if len(sys.argv) > 3 else 8
    out.mkdir(parents=True, exist_ok=True)
    tiles = {}
    for name, z, fill, bottom in LAYERS:
        im = Image.open(art / f"{name}.png").convert("RGBA")
        h = int(round(fill * SH))
        tiles[name] = np.asarray(im.resize((int(round(h * im.width / im.height)), h), Image.LANCZOS),
                                 np.float32) / 255.0
    st = Image.open(art / "street.png")
    street_tile = FRAME_H * 0.78 * st.width / st.height  # 9216 px wide = 3 shopfront variants
    shares = []
    for i in range(n):
        cam_x = street_tile * (i + 0.37) / n * 1.0 + 3.0
        frame = np.zeros((SH, SW, 3), np.float32)
        for name, z, fill, bottom in LAYERS:
            t = tiles[name]
            th, tw = t.shape[:2]
            fh = FRAME_H * (D0 - z) / D0
            off = int(round(cam_x / fh * SH - SW / 2)) % tw
            reps = -(-(SW + off) // tw) + 1
            strip = np.concatenate([t] * reps, axis=1)[:, off:off + SW]
            top = int(round(SH - bottom * SH - th))
            y0, y1 = max(top, 0), min(top + th, SH)
            part = strip[y0 - top:y1 - top]
            a = part[..., 3:]
            frame[y0:y1] = frame[y0:y1] * (1 - a) + part[..., :3] * a
        g = grade(frame)
        lum = g @ np.array([0.299, 0.587, 0.114], np.float32)
        share = float((lum < 0.12).mean())
        shares.append(share)
        Image.fromarray((g * 255).astype(np.uint8)).resize((960, 540), Image.LANCZOS).save(
            out / f"frame_{i:02d}.png")
        print(f"frame {i:02d} cam_x={cam_x:6.1f} m near-black={share:.0%}", flush=True)
    sheet = Image.new("RGB", (1920, 540 * ((n + 1) // 2)))
    for i in range(n):
        sheet.paste(Image.open(out / f"frame_{i:02d}.png"), ((i % 2) * 960, (i // 2) * 540))
    sheet.save(out / "frames_sheet.png")
    print("mean near-black", f"{np.mean(shares):.0%}")


if __name__ == "__main__":
    main()
