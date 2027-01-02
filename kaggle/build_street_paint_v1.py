"""Kaggle run snowy-street-paint-v1: paint the hidden 3D street render in the anime style.

Contract: contracts/paintover_street_v1.md
Input dataset <user>/snowy-street-v1: color.png, depth.png (2880x768), style_ref.jpg.
Paints left to right in 3 overlapping windows (1344x768). Each new window keeps the
painted overlap of the one before (inpaint), then a soft blend hides the join.
Output: street_paint_t1.png, street_paint_t2.png at 5400x1440.

Run:
  python build_street_paint_v1.py data <render_dir> <style_ref.jpg> <out_dir> <user>
  python build_street_paint_v1.py nb <user>
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).parent
OUT_DIR = HERE / "street_paint_v1"
SLUG, NB, DATA = "snowy-street-paint-v1", "snowy_street_paint_v1.ipynb", "snowy-street-v1"

CODE = r'''
import glob, json, time, subprocess, sys
from pathlib import Path
import numpy as np, torch
from PIL import Image
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetInpaintPipeline,
                       DPMSolverMultistepScheduler)
assert torch.cuda.is_available()
T0 = time.time()
SRC = Path(glob.glob("/kaggle/input/**/depth.png", recursive=True)[0]).parent
OUT = Path("/kaggle/working"); OUT.mkdir(exist_ok=True)
COLOR = Image.open(SRC / "color.png").convert("RGB")
DEPTH = Image.open(SRC / "depth.png").convert("RGB")
REF = Image.open(SRC / "style_ref.jpg").convert("RGB")
W, H = COLOR.size
WW, OV, RAMP = 1344, 576, 160
xs = list(range(0, W - WW + 1, WW - OV))
if xs[-1] != W - WW: xs.append(W - WW)
print("stage=load", W, H, xs, flush=True)
cn = ControlNetModel.from_pretrained("diffusers/controlnet-depth-sdxl-1.0", torch_dtype=torch.float16, variant="fp16")
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetInpaintPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.55)
pipe.enable_model_cpu_offload()
PROMPT = ("Anime film background art, side view of a snowy poor street in Rust Brooklyn, rusted tin shacks, "
          "a half-dome hut, a tall brick stair tower, a small shop with an awning, warm amber lit windows, "
          "street lamps, deep snow on roofs and sidewalks, a cold blue city skyline behind, evening light, "
          "clean thin lineart, cel shading with soft gradients, high detail, cohesive icy blue and amber palette.")
NEG = ("photo, 3d render, low poly, plain boxes, flat colors, blurry, deformed, text, letters, watermark, "
       "border, frame, people, characters, cars")
UP = None
try:
    subprocess.run([sys.executable, "-m", "pip", "-q", "install", "spandrel"], check=True)
    import spandrel, urllib.request
    urllib.request.urlretrieve("https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth", "/kaggle/working/esr.pth")
    UP = spandrel.ModelLoader().load_from_file("/kaggle/working/esr.pth").model.cuda().eval().half()
except Exception as e:
    print("stage=upscaler fallback", e, flush=True)
@torch.no_grad()
def upscale(img, size):
    if UP is None:
        return img.resize(size, Image.LANCZOS)
    x = torch.from_numpy(np.asarray(img)).permute(2, 0, 1)[None].half().cuda() / 255
    out = torch.zeros(1, 3, img.height * 4, img.width * 4, dtype=torch.half, device="cuda")
    T, P = 384, 16
    for y in range(0, img.height, T):
        for x0 in range(0, img.width, T):
            ya, xa = max(0, y - P), max(0, x0 - P)
            yb, xb = min(img.height, y + T + P), min(img.width, x0 + T + P)
            o = UP(x[:, :, ya:yb, xa:xb])
            oy, ox = (y - ya) * 4, (x0 - xa) * 4
            h, w = min(T, img.height - y) * 4, min(T, img.width - x0) * 4
            out[:, :, y * 4:y * 4 + h, x0 * 4:x0 * 4 + w] = o[:, :, oy:oy + h, ox:ox + w]
    a = (out[0].clamp(0, 1).permute(1, 2, 0).float().cpu().numpy() * 255).round().astype(np.uint8)
    return Image.fromarray(a).resize(size, Image.LANCZOS)
log = []
for tr, seed in ((1, 81001), (2, 81777)):
    canvas = np.asarray(COLOR).astype(np.float32)
    for k, x0 in enumerate(xs):
        crop = Image.fromarray(canvas[:, x0:x0 + WW].clip(0, 255).astype(np.uint8))
        m = np.full((H, WW), 255, np.uint8)
        keep = 0 if k == 0 else (xs[k - 1] + WW) - x0 - RAMP   # painted columns to keep
        if keep > 0: m[:, :keep] = 0
        img = pipe(prompt=PROMPT, negative_prompt=NEG, image=crop, mask_image=Image.fromarray(m),
                   control_image=DEPTH.crop((x0, 0, x0 + WW, H)), ip_adapter_image=REF,
                   strength=1.0 if k == 0 else 0.99, controlnet_conditioning_scale=0.7,
                   num_inference_steps=34, guidance_scale=6.5, width=WW, height=H,
                   generator=torch.Generator("cpu").manual_seed(seed + k)).images[0]
        new = np.asarray(img).astype(np.float32)
        a = np.ones(WW, np.float32)
        if k > 0:
            a[:keep] = 0
            a[keep:keep + RAMP] = np.linspace(0, 1, RAMP)
        canvas[:, x0:x0 + WW] = canvas[:, x0:x0 + WW] * (1 - a[None, :, None]) + new * a[None, :, None]
        print(f"stage=paint try={tr} window={k} x={x0} t={round(time.time()-T0)}", flush=True)
    low = Image.fromarray(canvas.clip(0, 255).astype(np.uint8))
    low.save(OUT / f"street_paint_t{tr}_low.png")
    big = upscale(low, (5400, 1440))
    big.save(OUT / f"street_paint_t{tr}.png")
    log.append({"try": tr, "seed": seed, "size": big.size, "windows": xs})
(OUT / "summary.json").write_text(json.dumps(log, indent=1))
Path("/kaggle/working/esr.pth").unlink(missing_ok=True)
print("stage=done", round(time.time() - T0), flush=True)
'''


def make_data(render, ref, out, user):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    for f in ("color.png", "depth.png"):
        shutil.copy(Path(render) / f, out / f)
    shutil.copy(ref, out / "style_ref.jpg")
    (out / "dataset-metadata.json").write_text(json.dumps(
        {"title": DATA, "id": f"{user}/{DATA}", "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    print("data ready", out)


def write_notebook(user):
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors", CODE.strip("\n"))]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [f"{user}/{DATA}"], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(*sys.argv[2:6])
    else:
        write_notebook(sys.argv[2])
