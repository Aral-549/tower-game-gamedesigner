"""Repaints Rust Brooklyn window by window in the ink style, starting at the workshop (contract city_ink_v1).
  paint_ink.py paint [how many]     goes on where it stopped; work is kept in ~/.cache/tower-art/ink
  paint_ink.py cells                finished cells at 4096 px into living/paint_ink
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = Path(__file__).parent
ART = Path.home() / ".cache/tower-art"
WORK = ART / "ink"
LIVING = HERE.parents[1] / "prototype/snowy_anime_godot/living"
SRC, OUT = LIVING / "paint_rust", LIVING / "paint_ink"
C, WW, WH, SX, SY, RAMP = 2048, 1344, 768, 1152, 608, 56
HOME = (12276, 17387)
STRENGTH = 0.54
P = ("thick white snow on roofs, snowy cyberpunk buildings seen from high above, isometric view, rusty metal walls, pink and cyan neon signs, "
     "warm lit windows, icicles, hand drawn 2d anime background art, dip pen ink outlines, flat opaque gouache paint, cross hatching, deep navy shadows, detailed, masterpiece")
N = "photo, 3d render, cgi, realistic, plastic, blurry, haze, text, letters, watermark, signature, frame, pixel art, people, cars, horizon, sky"
ENV = {"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(Path.home()), "GGML_VK_VISIBLE_DEVICES": "1"}

cells = sorted(tuple(int(v) for v in f.stem.split("_")[1:]) for f in (SRC / "cells").glob("*.jpg"))
c0, r0 = min(c for c, _ in cells), min(r for _, r in cells)
W, H = (max(c for c, _ in cells) - c0 + 1) * C, (max(r for _, r in cells) - r0 + 1) * C


def canvas():
    WORK.mkdir(exist_ok=True)
    f = WORK / "canvas.npy"
    if not f.exists():
        a = np.lib.format.open_memmap(f, "w+", np.uint8, (H, W, 3))
        for c, r in cells:
            a[(r - r0) * C:(r - r0 + 1) * C, (c - c0) * C:(c - c0 + 1) * C] = np.asarray(Image.open(SRC / f"cells/cell_{c:02d}_{r:02d}.jpg").convert("RGB"))
        d = np.lib.format.open_memmap(WORK / "done.npy", "w+", np.uint8, (H, W))
        a.flush(), d.flush()
    return np.load(f, mmap_mode="r+"), np.load(WORK / "done.npy", mmap_mode="r+")


def windows():
    hx, hy = HOME[0] - c0 * C - WW // 2, HOME[1] - r0 * C - WH // 2
    have = np.zeros((H // C, W // C), bool)
    for c, r in cells:
        have[r - r0, c - c0] = True
    out = []
    for i in range(-40, 41):
        for j in range(-40, 41):
            x, y = hx + i * SX, hy + j * SY
            if x <= -WW or y <= -WH or x >= W or y >= H:
                continue
            x, y = min(max(x, 0), W - WW), min(max(y, 0), H - WH)
            if any(have[yy // C, xx // C] for yy in (y, y + WH - 1) for xx in (x, x + WW - 1)) and (x, y) not in out:
                out.append((x, y))
    return sorted(out, key=lambda p: (p[0] - hx) ** 2 + 2.5 * (p[1] - hy) ** 2)


def paint(most):
    a, done = canvas()
    todo = [w for w in windows()]
    n = 0
    for k, (x, y) in enumerate(todo):
        sl = np.s_[y:y + WH, x:x + WW]
        old = np.asarray(done[sl]) > 0
        if old.mean() > 0.985 or a[sl].mean() < 4:
            continue
        if n >= most:
            break
        src = np.asarray(a[sl]).copy()
        far = nd.distance_transform_edt(old) if old.any() else np.zeros(old.shape)
        Image.fromarray(src).save(WORK / "in.png")
        cmd = [str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"), "-i", str(WORK / "in.png"), "--strength", str(STRENGTH),
               "-p", P, "-n", N, "-W", str(WW), "-H", str(WH), "--steps", "14", "--cfg-scale", "2.2", "--sampling-method", "dpm++2m", "--scheduler", "karras",
               "-s", str(7 + k), "--vae-tiling", "--clip-on-cpu", "--diffusion-fa", "-o", str(WORK / "out.png")]
        if old.any():
            Image.fromarray(np.where(far > RAMP, 0, 255).astype(np.uint8)).save(WORK / "mask.png")
            cmd += ["--mask", str(WORK / "mask.png")]
        (WORK / "out.png").unlink(missing_ok=True)
        r = subprocess.run(cmd, capture_output=True, text=True, env=ENV)
        if not (WORK / "out.png").exists():
            print("FAILED", k, r.stderr[-400:], flush=True)
            return
        new = np.asarray(Image.open(WORK / "out.png").convert("RGB")).astype(float)
        m = np.clip(1 - far / RAMP, 0, 1)[..., None]
        m = m * m * (3 - 2 * m)
        a[sl] = (new * m + src * (1 - m)).clip(0, 255).astype(np.uint8)
        done[sl] = 255
        a.flush(), done.flush()
        n += 1
        print(f"window {k + 1} of {len(todo)} ok", flush=True)


def to_cells():
    a, done = canvas()
    (OUT / "cells").mkdir(parents=True, exist_ok=True)
    shutil.copy(SRC / "cells.json", OUT / "cells.json")
    stamp = json.loads((WORK / "stamp.json").read_text()) if (WORK / "stamp.json").exists() else {}
    E = 32
    for c, r in cells:
        x, y = (c - c0) * C, (r - r0) * C
        k, full = f"{c:02d}_{r:02d}", int((np.asarray(done[y:y + C, x:x + C:1]) > 0).sum())
        f = OUT / f"cells/cell_{k}.jpg"
        if f.exists() and stamp.get(k) == full:
            continue
        if full == 0:                      # not reached yet: the old paint as it is
            shutil.copy(SRC / f"cells/cell_{k}.jpg", f)
            stamp[k] = full
            (WORK / "stamp.json").write_text(json.dumps(stamp))
            continue
        im = Image.new("RGB", (2 * C, 2 * C))
        Q = C // 2
        for qx in (0, Q):                   # in four pieces: the upscaler takes no bigger ones
            for qy in (0, Q):
                yy, xx = np.clip(np.arange(y + qy - E, y + qy + Q + E), 0, H - 1), np.clip(np.arange(x + qx - E, x + qx + Q + E), 0, W - 1)
                Image.fromarray(np.asarray(a[yy][:, xx])).save(WORK / "up_in.png")
                (WORK / "up.png").unlink(missing_ok=True)
                q = subprocess.run([str(ART / "sd/sd-cli"), "-M", "upscale", "--upscale-model", str(ART / "up/anime6b.pth"), "-i", str(WORK / "up_in.png"), "-o", str(WORK / "up.png")], capture_output=True, text=True, env=ENV)
                if not (WORK / "up.png").exists():
                    print("FAILED", k, q.stderr[-400:], flush=True)
                    return
                im.paste(Image.open(WORK / "up.png").convert("RGB").resize(((Q + 2 * E) * 2,) * 2, Image.LANCZOS).crop((2 * E, 2 * E, 2 * E + 2 * Q, 2 * E + 2 * Q)), (2 * qx, 2 * qy))
        im.save(f, quality=90)
        stamp[k] = full
        (WORK / "stamp.json").write_text(json.dumps(stamp))
        print("cell", k, f"{full / C / C:.0%} new", flush=True)


if sys.argv[1] == "paint":
    paint(int(sys.argv[2]) if len(sys.argv) > 2 else 9999)
else:
    to_cells()
