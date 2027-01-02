"""TEST RUN snowy-rust-neon-snow-v1: neon city WITH snow, 6 close-up Rust Brooklyn windows.

User, 2026-12-31: "Snow should definitely be there go with neon like city".
Fault found in the log of snowy-snow-test-v1 (v3 and x2-v1 share the prompt): CLIP reads 77 tokens
and every snow word sat after the cut, so the painter was never told about snow.
Here: short prompts with snow first, one for each SDXL text encoder, and the run stops if either
is too long. The neon ref (which has no snow) is turned down from 0.8.
Settings, side by side: guide | P (strength 0.65, ref 0.4) | Q (0.75, 0.4) | R (0.75, 0.6) | T (0.85, 0.4)

Run:  python build_rust_neon_snow_v1.py <user>
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).parent
SLUG, NB = "snowy-rust-neon-snow-v1", "snowy_rust_neon_snow_v1.ipynb"
OUT_DIR = HERE / "rust_neon_snow_v1"
LO, HI = json.loads((HERE / "city_paint_x2_depth_range.json").read_text())

CODE = r'''
import glob, json, time
from pathlib import Path
import numpy as np, torch
from PIL import Image
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetInpaintPipeline,
                       DPMSolverMultistepScheduler)
assert torch.cuda.is_available()
T0 = time.time()
SRC = Path(glob.glob("/kaggle/input/**/tiles.json", recursive=True)[0]).parent
OUT = Path("/kaggle/working/test"); OUT.mkdir(parents=True, exist_ok=True)
NEON = Image.open(glob.glob("/kaggle/input/**/neon_ref.jpg", recursive=True)[0]).convert("RGB")
TILES = [(11, 23), (12, 24), (13, 24), (11, 21), (13, 22), (10, 25)]   # col, row; the last has water
GL, GH = __LO__, __HI__
P1 = ("heavy fresh white snow covering every roof, ledge and sidewalk, snowy cyberpunk slum at night, "
      "rusty brick towers, pink and cyan neon signs, warm orange windows, neon glow on snow, isometric view from above")
P2 = ("painterly anime game background, thin ink lines, deep blue winter night, thick snow drifts, icy road "
      "reflecting neon, pink and cyan shop lights, warm lit windows, rust and grime, detailed")
NEG = ("bare roofs, wet rain, daylight, people, cars, text, watermark, horizontal stripes, grid lines, "
       "warped windows, blurry, flat colors, 3d render, photo")
cn = ControlNetModel.from_pretrained("diffusers/controlnet-depth-sdxl-1.0", torch_dtype=torch.float16, variant="fp16")
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetInpaintPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
for name, text in (("P1", P1), ("P2", P2), ("NEG", NEG)):
    n = len(pipe.tokenizer(text).input_ids)
    print("stage=tokens", name, n, flush=True)
    assert n <= 77, f"{name} is {n} tokens; the end would be cut off"
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.enable_model_cpu_offload()
print("stage=models", round(time.time() - T0), flush=True)
'''.replace("__LO__", repr(LO)).replace("__HI__", repr(HI))

TEST = r'''
SETS = [("P", 0.65, 0.4), ("Q", 0.75, 0.4), ("R", 0.75, 0.6), ("T", 0.85, 0.4)]
WW, WH = 1344, 768
full = Image.new("L", (WW, WH), 255)
rows = []
for i, (c, r) in enumerate(TILES):
    src = Image.open(SRC / f"tiles/c_{c:02d}_{r:02d}.jpg").convert("RGB")
    d = np.asarray(Image.open(SRC / f"tiles/d_{c:02d}_{r:02d}.png").convert("RGB")).astype(np.float32)
    d = (d[..., 0] + d[..., 1] / 255.0) / 254.0
    dn = np.where(d > 0.002, (d - GL) / max(GH - GL, 1e-4) * 0.9 + 0.1, 0.0)
    ctrl = Image.fromarray((np.stack([dn] * 3, -1) * 255).clip(0, 255).astype(np.uint8))
    row = Image.new("RGB", (WW * 5, WH)); row.paste(src, (0, 0))
    for k, (tag, st, ip) in enumerate(SETS):
        pipe.set_ip_adapter_scale(ip)
        img = pipe(prompt=P1, prompt_2=P2, negative_prompt=NEG, image=src, mask_image=full, control_image=ctrl,
                   ip_adapter_image=NEON, strength=st, controlnet_conditioning_scale=0.45, control_guidance_end=0.7,
                   num_inference_steps=32, guidance_scale=6.5, width=WW, height=WH,
                   generator=torch.Generator("cpu").manual_seed(94000 + i)).images[0]
        img.save(OUT / f"c{c:02d}_{r:02d}_{tag}.jpg", quality=93)
        row.paste(img, ((k + 1) * WW, 0))
        print(f"stage=test {c}_{r} {tag} t={round(time.time()-T0)}", flush=True)
    rows.append(row.resize((WW * 5 // 2, WH // 2)))
sheet = Image.new("RGB", (WW * 5 // 2, WH // 2 * len(rows)))
for k, x in enumerate(rows):
    sheet.paste(x, (0, k * WH // 2))
sheet.save(OUT / "contact.jpg", quality=90)
print("stage=done", round(time.time() - T0), flush=True)
'''


def main(user):
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors", CODE, TEST)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True,
        "dataset_sources": [f"{user}/snowy-city-tiles-x2-v1", f"{user}/snowy-iso-ref-v1"],
        "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


if __name__ == "__main__":
    main(sys.argv[1])
