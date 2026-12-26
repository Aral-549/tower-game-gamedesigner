"""Builds world_refs.ipynb for Kaggle. Run: python build_notebook.py"""
import json
from pathlib import Path

cells = []


def md(text):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": text.strip("\n")})


def code(text):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": text.strip("\n")})


md("""
# World Refs: locked-style iso paint-over (Kaggle T4)

Makes reference images in the locked style from `STYLE_BIBLE.md`.

**Before you run:**
1. Settings (right panel) -> Accelerator -> **GPU T4 x1**. Internet -> **On**.
2. Add-ons -> Secrets -> `HF_TOKEN` (optional, the models are public).
3. Optional inputs: Add Input -> upload a dataset with this layout:
   ```
   style-refs/   ref_01.png, ref_02.png ...        (approved style refs)
   spots/<spot>/guides/depth.png, lines.png         (Blender renders)
   ```
   With no guides, the notebook runs **mood tests** (text only).
4. Edit the **Job** cell, then Run All.

Outputs land in `/kaggle/working/out/` and a zip at `/kaggle/working/out.zip`.
""")

code("""
# 1. Install (about 2 min)
!pip -q install -U diffusers transformers accelerate safetensors controlnet_aux opencv-python-headless
""")

code("""
# 1b. Import check: fail fast on a version clash
import diffusers, transformers, accelerate
from diffusers import StableDiffusionXLPipeline, StableDiffusionXLControlNetPipeline
print("diffusers", diffusers.__version__, "| transformers", transformers.__version__,
      "| accelerate", accelerate.__version__)
""")

code("""
# 2. Settings and paths
import os, json, time, glob, random
from pathlib import Path

try:
    from kaggle_secrets import UserSecretsClient
    os.environ["HF_TOKEN"] = UserSecretsClient().get_secret("HF_TOKEN")
    print("HF_TOKEN loaded from Kaggle Secrets")
except Exception:
    print("No HF_TOKEN secret, using public downloads")

IN_ROOT = None
for d in glob.glob("/kaggle/input/*"):
    if os.path.isdir(os.path.join(d, "style-refs")) or os.path.isdir(os.path.join(d, "spots")):
        IN_ROOT = Path(d)
print("Input dataset:", IN_ROOT)

OUT = Path("/kaggle/working/out")
OUT.mkdir(parents=True, exist_ok=True)

BASE_MODEL = "cagliostrolab/animagine-xl-3.1"        # locked: do not switch
VAE = "madebyollin/sdxl-vae-fp16-fix"
CN_DEPTH = "diffusers/controlnet-depth-sdxl-1.0"
CN_LINES = "xinsir/controlnet-canny-sdxl-1.0"
IPA_REPO, IPA_SUB, IPA_FILE = "h94/IP-Adapter", "sdxl_models", "ip-adapter_sdxl.bin"
""")

code("""
# 3. Locked prompt blocks (copied from STYLE_BIBLE.md, section 10)
STYLE = ("Moody low-key anime illustration, isometric orthographic view, clean thin dark "
         "line art, soft cel shading with gentle gradients, visible painted brush texture in "
         "light and shadow, heavy uniform film grain, deep navy, indigo and violet shadows, "
         "neon magenta, pink and cyan glow, pale moon light, quiet melancholic mood, "
         "detailed but uncluttered. No watermark, no logo, no text.")

LIGHT = {
    "night": ("Hand-painted cinematic lighting: one clear key light (moon, neon sign, window or "
              "lamp) with soft falloff, painted contact shadows, colored bounce light from nearby "
              "surfaces, cool rim light, painted reflections on wet ground, glass and metal, "
              "light haze for depth. Simplify unimportant props and background detail."),
    "dusk":  ("Early dusk, low violet sky light from behind, soft lilac rim light, few neon signs "
              "on, warm windows, thin warm haze, painted soft shadows, faint sky reflections."),
    "rain":  ("Rainy night, neon as key light, strong painted reflections on wet ground, rain "
              "streaks, darker cyan tint, more haze in the background."),
    "base":  ("Flat even ambient light, no cast shadows, no strong highlights, neon off, "
              "same colors and shapes."),
}

NEGATIVE = ("glossy 3D render, photorealistic, plastic, specular highlights, text, letters, "
            "watermark, logo, signature, cluttered, busy background, flat lighting, muddy "
            "colors, oversaturated, perspective camera, fisheye, low angle, lowres, bad anatomy")
""")

code("""
# 4. Job: edit this cell
SPOT = "noodle_corner"
DISTRICT = "neon_market"
SCENE = ("Small noodle stall in a street corner under a metal stair, late night, steam rising "
         "from a pot, three stools, one empty, wet street, magenta neon sign on the wall, warm "
         "amber lamp over the counter, closed shop shutter next door, amber window above, "
         "cables overhead, two towers and a full moon behind.")
VARIANTS = ["night", "dusk"]      # any of: night, dusk, rain, base
N_PER_VARIANT = 4
SEED = 1234                       # same seed across variants keeps shapes close
SIZE = 1024                       # 1024 is safe on T4; upscale later
STEPS = 28
CFG = 6.0
DEPTH_STRENGTH = 0.8              # raise if the iso angle drifts
LINES_STRENGTH = 0.5
STYLE_REF_STRENGTH = 0.6          # IP-Adapter weight for style refs
""")

code("""
# 5. Load inputs
from PIL import Image

def load_rgb(p, size):
    return Image.open(p).convert("RGB").resize((size, size), Image.LANCZOS)

guide_dir = IN_ROOT / "spots" / SPOT / "guides" if IN_ROOT else None
depth_img = lines_img = None
if guide_dir and (guide_dir / "depth.png").exists():
    depth_img = load_rgb(guide_dir / "depth.png", SIZE)
    if (guide_dir / "lines.png").exists():
        lines_img = load_rgb(guide_dir / "lines.png", SIZE)
MODE = "paintover" if depth_img is not None else "mood_test"

style_refs = []
if IN_ROOT and (IN_ROOT / "style-refs").exists():
    style_refs = [load_rgb(p, 512) for p in sorted((IN_ROOT / "style-refs").glob("*.png"))][:3]

print("Mode:", MODE, "| depth:", depth_img is not None, "| lines:", lines_img is not None,
      "| style refs:", len(style_refs))
""")

code("""
# 6. Build pipeline (fp16, CPU offload to fit the T4)
import torch
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLPipeline,
                       StableDiffusionXLControlNetPipeline, EulerAncestralDiscreteScheduler)

dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)

if MODE == "paintover":
    cns, cn_imgs, cn_scales = [ControlNetModel.from_pretrained(CN_DEPTH, torch_dtype=dtype)], [depth_img], [DEPTH_STRENGTH]
    if lines_img is not None:
        cns.append(ControlNetModel.from_pretrained(CN_LINES, torch_dtype=dtype))
        cn_imgs.append(lines_img); cn_scales.append(LINES_STRENGTH)
    pipe = StableDiffusionXLControlNetPipeline.from_pretrained(
        BASE_MODEL, vae=vae, controlnet=cns if len(cns) > 1 else cns[0], torch_dtype=dtype)
else:
    pipe = StableDiffusionXLPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype)

pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)

if style_refs:
    pipe.load_ip_adapter(IPA_REPO, subfolder=IPA_SUB, weight_name=IPA_FILE)
    pipe.set_ip_adapter_scale(STYLE_REF_STRENGTH)

pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()   # diffusers 0.43 dropped pipe.enable_vae_slicing()
print("Pipeline ready")
""")

code("""
# 7. Quick auto-check against the reject list (rough, not a replacement for your eye)
import numpy as np

PALETTE_DARK = np.array([[11,14,36],[28,31,74],[58,44,107],[110,90,158]], dtype=float)

def check(img):
    a = np.asarray(img.convert("RGB"), dtype=float)
    lum = a.mean(axis=2)
    flat = a.reshape(-1, 3)[::37]
    dist = np.min(np.linalg.norm(flat[:, None, :] - PALETTE_DARK[None], axis=2), axis=1)
    dark_share = float((dist < 60).mean())
    issues = []
    if lum.mean() > 110: issues.append("too bright (not low-key)")
    if lum.std() < 28: issues.append("flat lighting")
    if dark_share < 0.45: issues.append("off palette")
    return issues, {"mean_lum": round(float(lum.mean()), 1), "contrast": round(float(lum.std()), 1),
                    "palette_share": round(dark_share, 2)}
""")

code("""
# 8. Generate: N per variant, auto-check, redo failures once
def run_one(variant, seed):
    prompt = f"{SCENE} {STYLE} {LIGHT[variant]}"
    kw = dict(prompt=prompt, negative_prompt=NEGATIVE, num_inference_steps=STEPS,
              guidance_scale=CFG, width=SIZE, height=SIZE,
              generator=torch.Generator("cpu").manual_seed(seed))
    if MODE == "paintover":
        kw["image"] = cn_imgs if len(cn_imgs) > 1 else cn_imgs[0]
        kw["controlnet_conditioning_scale"] = cn_scales if len(cn_scales) > 1 else cn_scales[0]
    if style_refs:
        kw["ip_adapter_image"] = [style_refs]
    return pipe(**kw).images[0], prompt

log = []
for variant in VARIANTS:
    vdir = OUT / DISTRICT / SPOT / variant
    vdir.mkdir(parents=True, exist_ok=True)
    for i in range(N_PER_VARIANT):
        seed = SEED + i
        t0 = time.time()
        img, prompt = run_one(variant, seed)
        issues, stats = check(img)
        redone = False
        if issues:
            seed2 = seed + 1000
            img2, _ = run_one(variant, seed2)
            issues2, stats2 = check(img2)
            if len(issues2) < len(issues):
                img, seed, issues, stats, redone = img2, seed2, issues2, stats2, True
        secs = round(time.time() - t0, 1)
        name = f"{SPOT}_{variant}_{i+1:02d}.png"
        img.save(vdir / name)
        rec = {"file": str(vdir / name), "spot": SPOT, "district": DISTRICT, "variant": variant,
               "mode": MODE, "seed": seed, "redone": redone, "issues": issues, "stats": stats,
               "seconds": secs, "model": BASE_MODEL, "prompt": prompt, "negative": NEGATIVE}
        (vdir / name.replace(".png", ".json")).write_text(json.dumps(rec, indent=2))
        log.append(rec)
        print(f"{name}: {secs}s, issues={issues or 'none'}{' (redone)' if redone else ''}")
""")

code("""
# 9. Contact sheet + summary
import math
from IPython.display import display

def sheet(paths, cols=4, w=384):
    ims = [Image.open(p).resize((w, w)) for p in paths]
    rows = math.ceil(len(ims) / cols)
    s = Image.new("RGB", (cols * w, rows * w), (11, 14, 36))
    for k, im in enumerate(ims):
        s.paste(im, ((k % cols) * w, (k // cols) * w))
    return s

for variant in VARIANTS:
    ps = [r["file"] for r in log if r["variant"] == variant]
    if ps:
        sh = sheet(ps)
        sh.save(OUT / DISTRICT / SPOT / f"sheet_{variant}.png")
        print(variant); display(sh)

n = len(log)
summary = {
    "images": n,
    "avg_seconds": round(sum(r["seconds"] for r in log) / max(n, 1), 1),
    "needed_redo": sum(r["redone"] for r in log),
    "still_flagged": sum(bool(r["issues"]) for r in log),
}
(OUT / DISTRICT / SPOT / "summary.json").write_text(json.dumps({"summary": summary, "log": log}, indent=2))
print(summary)
""")

code("""
# 10. Zip for download (right panel -> Output -> out.zip)
!cd /kaggle/working && zip -qr out.zip out && ls -lh out.zip
""")

md("""
## After the run
- Keep the good ones: move them into `spots/<district>/<spot>/<variant>/` in your project.
- Each PNG has a `.json` next to it with prompt, seed and checks, for Astra's `NOTE.md`.
- Auto-check is rough. You still judge style drift and the camera angle by eye.
- To make light variants match, keep `SEED` and the guides the same and change only `VARIANTS`.
""")

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "gpu", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}

out = Path(__file__).with_name("world_refs.ipynb")
out.write_text(json.dumps(nb, indent=1), encoding="utf-8")
print("wrote", out)
