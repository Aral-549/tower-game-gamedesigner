"""Kaggle run snowy-city-paint-v3: same city, painted in the user's isometric neon-corner ref
(dark teal night, wet stone streets, pink/cyan neon, warm shop light, mature painterly look) PLUS snow.
Runs beside v2 (anime); v2 is left alone.

v2 notes:
(animation_ref_neon_market_corner: dark wet streets, pink and cyan neon, warm glowing ramen bars
and convenience stores, soft painted anime). v1 used each area's exterior sheet as style
ref and came out like a flat wood carving; v2 uses the neon market ref for every window,
keeps the area sheet only as a second, weaker ref.

Contract: contracts/paintover_city_v1.md
Input dataset <user>/snowy-city-tiles-v1:
  tiles/c_CC_RR.jpg (colour), tiles/d_CC_RR.png (packed depth), tiles.json, refs/<area>.jpg
Steps: stitch tiles -> one big colour + depth canvas -> paint left-to-right, top-to-bottom
in overlapping windows (each keeps what its neighbours already painted, soft join)
-> 2x upscale -> cut into 2048 px cells for the game.

Run:
  python build_city_paint_v1.py data <render_dir> <art_dir> <out_dir> <user>
  python build_city_paint_v1.py nb <user>
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).parent
OUT_DIR = HERE / "city_paint_v3"
SLUG, NB, DATA = "snowy-city-paint-v3", "snowy_city_paint_v3.ipynb", "snowy-city-tiles-v1"
STYLE_DATA = "snowy-iso-ref-v1"
REFS = {
    "rust_brooklyn": "01_boroughs/rust_brooklyn/exteriors_RB_R1_R2_R3.jpg",
    "steam_seam": "01_boroughs/steam_seam/exteriors_SS_R1_R2_R3.jpg",
    "amber_midtown": "01_boroughs/amber_midtown/exteriors_AM_R1_R2_R3.jpg",
    "upper_terraces": "01_boroughs/upper_terraces/exteriors_UT_R1_R2_R3.jpg",
    "dead_queens_frozen_bay": "01_boroughs/dead_queens_frozen_bay/exteriors_DQ_R1_R2_R3.jpg",
    "tower_core": "03_story_landmarks_and_hero_rooms/tower_clean_exterior.jpg",
}

CODE = r'''
import glob, json, time, subprocess, sys
from pathlib import Path
import numpy as np, torch, cv2
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetInpaintPipeline,
                       DPMSolverMultistepScheduler)
assert torch.cuda.is_available()
T0 = time.time(); LIMIT = 9.0 * 3600
SRC = Path(glob.glob("/kaggle/input/**/tiles.json", recursive=True)[0]).parent
OUT = Path("/kaggle/working/city"); (OUT / "cells").mkdir(parents=True, exist_ok=True)
M = json.loads((SRC / "tiles.json").read_text())
TW, TH, C, R = M["tile_w"], M["tile_h"], M["cols"], M["rows"]
W, H = C * TW, R * TH
def srgb_to_lin(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
color = np.zeros((H, W, 3), np.uint8)
depth = np.zeros((H, W), np.float32)
area = {}
for r in range(R):
    for c in range(C):
        color[r*TH:(r+1)*TH, c*TW:(c+1)*TW] = np.asarray(Image.open(SRC / f"tiles/c_{c:02d}_{r:02d}.jpg").convert("RGB"))
        d = np.asarray(Image.open(SRC / f"tiles/d_{c:02d}_{r:02d}.png").convert("RGB")).astype(np.float32)
        # the shader pre-undid Godot's sRGB step, so the PNG holds the packed bytes: R = whole, G = part
        hi = d[..., 0]; lo = d[..., 1] / 255.0
        depth[r*TH:(r+1)*TH, c*TW:(c+1)*TW] = (hi + lo) / 254.0
        area[(c, r)] = M["tiles"][f"{c}_{r}"]
valid = depth > 0.002
print("stage=stitch", W, H, "valid", round(float(valid.mean()), 3), flush=True)
Image.fromarray(color).resize((W // 8, H // 8)).save(OUT / "guide_color_small.jpg")
Image.fromarray((depth * 255).clip(0, 255).astype(np.uint8)).resize((W // 8, H // 8)).save(OUT / "guide_depth_small.png")
REFS = {p.stem: Image.open(p).convert("RGB") for p in (SRC / "refs").glob("*.jpg")}
NEON = Image.open(glob.glob("/kaggle/input/**/neon_ref.jpg", recursive=True)[0]).convert("RGB")
LOOK = {
  "rust_brooklyn": "Rust Brooklyn, a poor district of stacked rusted tin shacks, half-dome huts and tall stair towers, chimneys, wires",
  "steam_seam": "the Steam Seam, an industrial district of stacked steel pipe blocks, smokestacks with white steam, gantries",
  "amber_midtown": "Amber Midtown, a rich district of curved ivory terrace towers with glowing domes, tall business towers, a sky dock",
  "upper_terraces": "the Upper Terraces, stone observatory domes, stepped terraces with pine trees, pillar houses joined by bridges",
  "dead_queens_frozen_bay": "Dead Queens by the frozen bay, blue lighthouses, round boat-hull houses, A-frame fishing huts on stilts, ice",
  "tower_core": "a snowy plaza before a giant black monolith tower with a glowing vertical door slit, dark ice spires",
}
TAIL = (" Isometric view from above at night, moody painterly cyberpunk game art, detailed digital painting, "
        "dark navy and violet shadows, wet reflective streets with pink and cyan neon reflections, glowing pink and cyan neon tubes "
        "on shop fronts, warm orange light spilling from ramen bars and convenience store windows, vending machines, "
        "thin dark lineart, soft painterly shading, moody mature gritty atmosphere, grime and wear, realistic proportions, "
        "deep teal and navy night palette, heavy fresh snow piled on roofs, ledges, awnings and sidewalk edges, snow drifts against walls, slushy wet stone road reflecting neon, gently falling snowflakes, cold breath of winter, cohesive dark palette, high detail.")
NEG = ("cute, cartoon, chibi, anime, cel shading, kids game, toy town, summer, no snow, bright saturated colors, daylight, bright sky, flat colors, wood carving, woodcut, engraving, hatching, stripes, plank texture everywhere, "
       "photo, 3d render, low poly, plain boxes, blurry, deformed, text, letters, watermark, border, frame, people, cars, ui")
cn = ControlNetModel.from_pretrained("diffusers/controlnet-depth-sdxl-1.0", torch_dtype=torch.float16, variant="fp16")
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetInpaintPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
from diffusers.utils import load_image  # noqa
pipe.set_ip_adapter_scale(0.8)
pipe.enable_model_cpu_offload()
print("stage=models", round(time.time() - T0), flush=True)
'''

PAINT = r'''
WW, WH, SX, SY, RAMP = 1344, 768, 1024, 576, 120
canvas = color.copy()
painted = np.zeros((H, W), bool)
xs = list(range(0, W - WW + 1, SX)); xs += [W - WW] if xs[-1] != W - WW else []
ys = list(range(0, H - WH + 1, SY)); ys += [H - WH] if ys[-1] != H - WH else []
log = []
n = 0
for y0 in ys:
    for x0 in xs:
        if time.time() - T0 > LIMIT:
            break
        v = valid[y0:y0+WH, x0:x0+WW]
        if v.mean() < 0.01:
            continue
        cx, cy = (x0 + WW // 2) // TW, (y0 + WH // 2) // TH
        ar = area.get((min(cx, C - 1), min(cy, R - 1)), "rust_brooklyn")
        p = painted[y0:y0+WH, x0:x0+WW]
        if p.any():
            dist = cv2.distanceTransform(p.astype(np.uint8), cv2.DIST_L2, 5)
        else:
            dist = np.zeros(p.shape, np.float32)
        keep = p & (dist > RAMP)
        mask = Image.fromarray(np.where(keep, 0, 255).astype(np.uint8))
        d = depth[y0:y0+WH, x0:x0+WW]
        lo, hi = (float(d[v].min()), float(d[v].max())) if v.any() else (0.0, 1.0)
        dn = np.where(v, (d - lo) / max(hi - lo, 1e-4) * 0.9 + 0.1, 0.0)
        ctrl = Image.fromarray((np.stack([dn] * 3, -1) * 255).clip(0, 255).astype(np.uint8))
        img = pipe(prompt=f"{LOOK[ar]}.{TAIL}", negative_prompt=NEG,
                   image=Image.fromarray(canvas[y0:y0+WH, x0:x0+WW]), mask_image=mask, control_image=ctrl,
                   ip_adapter_image=NEON, strength=0.96,
                   controlnet_conditioning_scale=0.6, num_inference_steps=32, guidance_scale=6.5,
                   width=WW, height=WH, generator=torch.Generator("cpu").manual_seed(91000 + n)).images[0]
        new = np.asarray(img).astype(np.float32)
        a = np.where(p, np.clip(1.0 - dist / RAMP, 0, 1), 1.0)[..., None]
        old = canvas[y0:y0+WH, x0:x0+WW].astype(np.float32)
        canvas[y0:y0+WH, x0:x0+WW] = (old * (1 - a) + new * a).clip(0, 255).astype(np.uint8)
        painted[y0:y0+WH, x0:x0+WW] = True
        log.append({"x": x0, "y": y0, "area": ar, "n": n})
        n += 1
        print(f"stage=paint {n} x={x0} y={y0} {ar} t={round(time.time()-T0)}", flush=True)
        if n % 40 == 0:
            Image.fromarray(canvas).resize((W // 4, H // 4)).save(OUT / "progress_small.jpg")
(OUT / "paint_log.json").write_text(json.dumps(log))
Image.fromarray(canvas).resize((W // 4, H // 4)).save(OUT / "preview_small.jpg", quality=90)
Image.fromarray(canvas).save(OUT / "paint_1x.jpg", quality=93)
print("stage=paint done", n, round(time.time() - T0), flush=True)
'''

UPSCALE = r'''
UP = None
try:
    subprocess.run([sys.executable, "-m", "pip", "-q", "install", "spandrel"], check=True)
    import spandrel, urllib.request
    urllib.request.urlretrieve("https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.1/RealESRGAN_x2plus.pth", "/kaggle/working/esr2.pth")
    UP = spandrel.ModelLoader().load_from_file("/kaggle/working/esr2.pth").model.cuda().eval().half()
except Exception as e:
    print("stage=upscaler fallback", e, flush=True)
CELL = 2048
GW, GH = W * 2, H * 2
cols, rows = (GW + CELL - 1) // CELL, (GH + CELL - 1) // CELL
@torch.no_grad()
def up_region(x0, y0, w, h):
    """2x of canvas[y0:y0+h, x0:x0+w] with a margin so tiles join cleanly."""
    P = 16
    xa, ya = max(0, x0 - P), max(0, y0 - P)
    xb, yb = min(W, x0 + w + P), min(H, y0 + h + P)
    src = canvas[ya:yb, xa:xb]
    if UP is None:
        big = cv2.resize(src, ((xb - xa) * 2, (yb - ya) * 2), interpolation=cv2.INTER_LANCZOS4)
    else:
        t = torch.from_numpy(src).permute(2, 0, 1)[None].half().cuda() / 255
        big = (UP(t)[0].clamp(0, 1).permute(1, 2, 0).float().cpu().numpy() * 255).round().astype(np.uint8)
    oy, ox = (y0 - ya) * 2, (x0 - xa) * 2
    return big[oy:oy + h * 2, ox:ox + w * 2]
for r in range(rows):
    for c in range(cols):
        x0, y0 = c * CELL // 2, r * CELL // 2
        w, h = min(CELL // 2, W - x0), min(CELL // 2, H - y0)
        cell = np.zeros((CELL, CELL, 3), np.uint8)
        cell[:h * 2, :w * 2] = up_region(x0, y0, w, h)
        Image.fromarray(cell).save(OUT / "cells" / f"cell_{c:02d}_{r:02d}.jpg", quality=90)
    print(f"stage=upscale row {r+1}/{rows} t={round(time.time()-T0)}", flush=True)
meta = dict(M); meta.pop("tiles", None)
meta.update({"cell": CELL, "cell_cols": cols, "cell_rows": rows, "px_w": GW, "px_h": GH,
             "m_w": M["tile_m_w"] * C, "m_h": M["tile_m_h"] * R})
(OUT / "cells.json").write_text(json.dumps(meta, indent=1))
Path("/kaggle/working/esr2.pth").unlink(missing_ok=True)
print("stage=done", round(time.time() - T0), flush=True)
'''


def make_data(render, art, out, user):
    render, art, out = Path(render), Path(art), Path(out)
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(render / "tiles", out / "tiles")
    shutil.copy(render / "tiles.json", out / "tiles.json")
    (out / "refs").mkdir()
    for k, rel in REFS.items():
        shutil.copy(art / rel, out / "refs" / f"{k}.jpg")
    (out / "dataset-metadata.json").write_text(json.dumps(
        {"title": DATA, "id": f"{user}/{DATA}", "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    print("data ready", out)


def write_notebook(user):
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless",
                       CODE, PAINT, UPSCALE)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True,
        "dataset_sources": [f"{user}/{DATA}", f"{user}/{STYLE_DATA}"], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(*sys.argv[2:6])
    else:
        write_notebook(sys.argv[2])
