"""Kaggle run snowy-city-paint-x2-v1-p<part>: the whole city painted CLOSER, for real 4K detail.

Guide: Godot tiles rendered with each tile covering half the metres (render_city.gd -- tiles2),
so the painter sees 2x detail. No upscale step: the painted canvas is cut straight into
2048 px game cells (same pixel size as before, but every pixel is painted, not stretched).
Look: setting B of snowy-snow-test-v1 (no stripes, keeps snow, matches the user's iso ref):
  global depth (not per-window), strength 0.8, depth ControlNet 0.45 until 70 % of steps,
  IP-Adapter 0.8 on the user's iso neon ref, the snow prompt.
Too slow for one run, so the city is cut into 2 bands of cell rows (part 0 top, part 1 bottom).
Each part also paints OVERLAP px past its edge; stitch_x2.py fades the bands together.

Run:
  python build_city_paint_x2_v1.py data <render_x2_dir> <out_dir> <user>
  python build_city_paint_x2_v1.py nb <user>
"""
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import build_city_paint_v3 as v3  # noqa: E402

HERE = Path(__file__).parent
DATA = "snowy-city-tiles-x2-v1"
STYLE_DATA = v3.STYLE_DATA
CELL, OVERLAP = 2048, 768

CODE = r'''
import glob, json, time, gc
from pathlib import Path
import numpy as np, torch, cv2
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetInpaintPipeline,
                       DPMSolverMultistepScheduler)
assert torch.cuda.is_available()
PART, CELL, OVERLAP = __PART__, __CELL__, __OVERLAP__
T0 = time.time(); LIMIT = 11.3 * 3600
SRC = Path(glob.glob("/kaggle/input/**/tiles.json", recursive=True)[0]).parent
OUT = Path("/kaggle/working/city"); (OUT / "cells").mkdir(parents=True, exist_ok=True)
M = json.loads((SRC / "tiles.json").read_text())
TW, TH, C, R = M["tile_w"], M["tile_h"], M["cols"], M["rows"]
W, H = C * TW, R * TH
crows = (H + CELL - 1) // CELL
MID = (crows // 2) * CELL
# this part's band of canvas rows: [B0, B1) is kept, plus OVERLAP past the inner edge
B0, B1 = (0, min(H, MID + OVERLAP)) if PART == 0 else (max(0, MID - OVERLAP), H)
r0, r1 = B0 // TH, (B1 + TH - 1) // TH
Y0 = r0 * TH                                   # canvas row of the first loaded tile row
BH = (r1 - r0) * TH
color = np.zeros((BH, W, 3), np.uint8)
depth = np.zeros((BH, W), np.float16)
area = {}
for r in range(r0, r1):
    for c in range(C):
        yy = (r - r0) * TH
        color[yy:yy+TH, c*TW:(c+1)*TW] = np.asarray(Image.open(SRC / f"tiles/c_{c:02d}_{r:02d}.jpg").convert("RGB"))
        d = np.asarray(Image.open(SRC / f"tiles/d_{c:02d}_{r:02d}.png").convert("RGB")).astype(np.float32)
        depth[yy:yy+TH, c*TW:(c+1)*TW] = ((d[..., 0] + d[..., 1] / 255.0) / 254.0).astype(np.float16)
        area[(c, r)] = M["tiles"][f"{c}_{r}"]
valid = depth > 0.002
gl, gh = __GLO__, __GHI__
print("stage=load part", PART, "band", B0, B1, "canvas", W, BH, flush=True)
NEON = Image.open(glob.glob("/kaggle/input/**/neon_ref.jpg", recursive=True)[0]).convert("RGB")
LOOK = __LOOK__
TAIL = __TAIL__
SNOW = (" Thick white snow blankets every roof, ledge, awning and sidewalk, snow banks along the curbs, "
        "frozen puddles, snowflakes falling through the neon light.")
NEG = __NEG__
cn = ControlNetModel.from_pretrained("diffusers/controlnet-depth-sdxl-1.0", torch_dtype=torch.float16, variant="fp16")
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetInpaintPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.8)
pipe.enable_model_cpu_offload()
print("stage=models", round(time.time() - T0), flush=True)
'''

PAINT = r'''
WW, WH, SX, SY, RAMP = 1344, 768, 1024, 576, 120
canvas = color.copy()
painted = np.zeros(valid.shape, bool)
xs = list(range(0, W - WW + 1, SX)); xs += [W - WW] if xs[-1] != W - WW else []
lo_y, hi_y = B0 - Y0, B1 - Y0
ys = list(range(max(0, lo_y - WH // 2), max(1, hi_y - WH + 1), SY))
ys += [min(BH - WH, hi_y - WH // 2)] if ys[-1] < hi_y - WH else []
# part 1 paints bottom-up so its top (the overlap) is painted last, next to part 0's work
if PART == 1:
    ys = ys[::-1]
n = 0; log = []
for y0 in ys:
    for x0 in xs:
        if time.time() - T0 > LIMIT:
            break
        v = valid[y0:y0+WH, x0:x0+WW]
        if v.mean() < 0.01:
            continue
        cx, cy = (x0 + WW // 2) // TW, (Y0 + y0 + WH // 2) // TH
        ar = area.get((min(cx, C - 1), min(max(cy, r0), r1 - 1)), "rust_brooklyn")
        p = painted[y0:y0+WH, x0:x0+WW]
        dist = cv2.distanceTransform(p.astype(np.uint8), cv2.DIST_L2, 5) if p.any() else np.zeros(p.shape, np.float32)
        mask = Image.fromarray(np.where(p & (dist > RAMP), 0, 255).astype(np.uint8))
        d = depth[y0:y0+WH, x0:x0+WW].astype(np.float32)
        dn = np.where(v, (d - gl) / max(gh - gl, 1e-4) * 0.9 + 0.1, 0.0)
        ctrl = Image.fromarray((np.stack([dn] * 3, -1) * 255).clip(0, 255).astype(np.uint8))
        img = pipe(prompt=f"{LOOK[ar]}.{TAIL}{SNOW}", negative_prompt=NEG,
                   image=Image.fromarray(canvas[y0:y0+WH, x0:x0+WW]), mask_image=mask, control_image=ctrl,
                   ip_adapter_image=NEON, strength=0.8, controlnet_conditioning_scale=0.45, control_guidance_end=0.7,
                   num_inference_steps=32, guidance_scale=6.5, width=WW, height=WH,
                   generator=torch.Generator("cpu").manual_seed(93000 + PART * 100000 + n)).images[0]
        new = np.asarray(img).astype(np.float32)
        a = np.where(p, np.clip(1.0 - dist / RAMP, 0, 1), 1.0)[..., None]
        old = canvas[y0:y0+WH, x0:x0+WW].astype(np.float32)
        canvas[y0:y0+WH, x0:x0+WW] = (old * (1 - a) + new * a).clip(0, 255).astype(np.uint8)
        painted[y0:y0+WH, x0:x0+WW] = True
        log.append({"x": x0, "y": Y0 + y0, "area": ar, "n": n}); n += 1
        print(f"stage=paint {n}/{len(xs)*len(ys)} x={x0} y={Y0+y0} {ar} t={round(time.time()-T0)}", flush=True)
        if n % 50 == 0:
            Image.fromarray(canvas[::8, ::8]).save(OUT / "progress_small.jpg")
(OUT / "paint_log.json").write_text(json.dumps(log))
Image.fromarray(canvas[::4, ::4]).save(OUT / "preview_small.jpg", quality=90)
# cut the band into game cells; rows inside the overlap are saved whole, the stitcher fades them
cols = (W + CELL - 1) // CELL
for cr in range(B0 // CELL, (B1 + CELL - 1) // CELL):
    for cc in range(cols):
        cell = np.zeros((CELL, CELL, 3), np.uint8)
        ya, yb = max(cr * CELL, Y0), min((cr + 1) * CELL, Y0 + BH)
        xa, xb = cc * CELL, min((cc + 1) * CELL, W)
        if yb > ya:
            cell[ya - cr * CELL:yb - cr * CELL, :xb - xa] = canvas[ya - Y0:yb - Y0, xa:xb]
        Image.fromarray(cell).save(OUT / "cells" / f"cell_{cc:02d}_{cr:02d}.png", compress_level=3)
meta = dict(M); meta.pop("tiles", None)
meta.update({"cell": CELL, "cell_cols": cols, "cell_rows": crows, "px_w": W, "px_h": H,
             "m_w": M["tile_m_w"] * C, "m_h": M["tile_m_h"] * R, "part": PART, "band": [B0, B1], "mid": MID})
(OUT / "cells.json").write_text(json.dumps(meta, indent=1))
print("stage=done", n, round(time.time() - T0), flush=True)
'''


def depth_range(render):
    """Global depth min/max over all tiles, so both parts use the same depth scale."""
    import numpy as np
    from PIL import Image
    lo, hi = 1e9, -1e9
    for f in sorted((Path(render) / "tiles").glob("d_*.png")):
        d = np.asarray(Image.open(f).convert("RGB")).astype(np.float32)
        z = (d[..., 0] + d[..., 1] / 255.0) / 254.0
        z = z[z > 0.002]
        if z.size:
            lo, hi = min(lo, float(z.min())), max(hi, float(z.max()))
    return lo, hi


def make_data(render, out, user):
    render, out = Path(render), Path(out)
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(render / "tiles", out / "tiles")
    shutil.copy(render / "tiles.json", out / "tiles.json")
    lo, hi = depth_range(render)
    (out / "depth_range.json").write_text(json.dumps([lo, hi]))
    shutil.copy(out / "depth_range.json", HERE / "city_paint_x2_depth_range.json")
    (out / "dataset-metadata.json").write_text(json.dumps(
        {"title": DATA, "id": f"{user}/{DATA}", "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    print("data ready", out, lo, hi)


def write_notebook(user):
    lo, hi = json.loads((HERE / "city_paint_x2_depth_range.json").read_text())
    neg = v3.CODE.split("NEG = ", 1)[1].split("\ncn = ", 1)[0]
    tail = v3.CODE.split("TAIL = ", 1)[1].split("\nNEG = ", 1)[0]
    look = v3.CODE.split("LOOK = ", 1)[1].split("\n}", 1)[0] + "\n}"
    for part in (0, 1):
        code = (CODE.replace("__PART__", str(part)).replace("__CELL__", str(CELL))
                .replace("__OVERLAP__", str(OVERLAP)).replace("__GLO__", repr(lo)).replace("__GHI__", repr(hi))
                .replace("__LOOK__", look).replace("__TAIL__", tail).replace("__NEG__", neg))
        slug, nb_name = f"snowy-city-paint-x2-v1-p{part}", f"snowy_city_paint_x2_v1_p{part}.ipynb"
        d = HERE / f"city_paint_x2_v1_p{part}"
        cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
                 for t in ("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless",
                           code, PAINT)]
        nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
              "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
        d.mkdir(exist_ok=True)
        (d / nb_name).write_text(json.dumps(nb, indent=1))
        (d / "kernel-metadata.json").write_text(json.dumps({
            "id": f"{user}/{slug}", "title": slug, "code_file": nb_name, "language": "python", "kernel_type": "notebook",
            "is_private": True, "enable_gpu": True, "enable_internet": True,
            "dataset_sources": [f"{user}/{DATA}", f"{user}/{STYLE_DATA}"],
            "competition_sources": [], "kernel_sources": []}, indent=2))
        print("wrote", d / nb_name)


if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(*sys.argv[2:5])
    else:
        write_notebook(sys.argv[2])
