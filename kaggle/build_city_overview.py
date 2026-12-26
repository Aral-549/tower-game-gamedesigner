"""Builds city_overview/city_overview.ipynb + kernel-metadata.json for Kaggle.

Run: python build_city_overview.py <kaggle_username>
One iso aerial painting of the whole city (CITY_PLAN.md), 6 candidates, 1536x1024.
Camera looks SOUTH, downhill: Tower Row near (bottom), Neon Market middle,
Low Docks + bay + moon far (top). So east (Home Stacks) is on the LEFT, west (Rail Yard) on the RIGHT.
  T1, T2: text only.
  G1, G2: img2img strength 0.8 from a crude painted layout guide (drawn here with PIL).
  R1, R2: img2img strength 0.5 from T1, style words first (v3 review suggestion).
Same model and speed fix as build_samples_v3.py.
"""
import base64
import io
import json
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).parent
OUT_DIR = HERE / "city_overview"
SLUG = "city-overview-v1"
NB_NAME = "city_overview.ipynb"
W, H = 1536, 1024


def layout_guide():
    """Crude painted layout: far bay + moon at top, districts in their places, towers near."""
    rnd = random.Random(7)
    im = Image.new("RGB", (W, H), (8, 10, 24))
    d = ImageDraw.Draw(im)
    # sky + moon over the bay (far, top)
    d.rectangle([0, 0, W, 150], fill=(14, 16, 40))
    d.ellipse([700, 30, 800, 130], fill=(220, 225, 235))
    # bay water with moon glint
    d.rectangle([0, 150, W, 300], fill=(10, 22, 38))
    d.rectangle([735, 160, 765, 300], fill=(90, 110, 130))
    # Low Docks strip: piers, cranes, teal
    d.rectangle([0, 290, W, 380], fill=(14, 30, 34))
    for x in range(60, W, 160):
        d.rectangle([x, 230, x + 60, 300], fill=(16, 40, 44))
        d.line([x + 20, 300, x + 20, 200, x + 90, 200], fill=(40, 70, 70), width=6)
        d.ellipse([x + 15, 192, x + 27, 204], fill=(200, 30, 30))
        d.ellipse([x, 330, x + 14, 344], fill=(40, 200, 190))
    # middle band: Home Stacks left (east), Neon Market center, Rail Yard right (west)
    for _ in range(40):  # home stacks: tall-ish blocks, amber windows
        x, y = rnd.randint(0, 420), rnd.randint(380, 640)
        h = rnd.randint(60, 150)
        d.rectangle([x, y - h, x + 50, y], fill=(22, 18, 26))
        for wy in range(y - h + 8, y - 4, 14):
            if rnd.random() < 0.5:
                d.rectangle([x + 8, wy, x + 16, wy + 6], fill=(230, 150, 50))
    for _ in range(90):  # neon market: dense low blocks, pink
        x, y = rnd.randint(470, 1060), rnd.randint(400, 680)
        d.rectangle([x, y - rnd.randint(20, 60), x + 34, y], fill=(30, 14, 30))
        if rnd.random() < 0.4:
            d.rectangle([x + 4, y - 18, x + 26, y - 12], fill=(240, 50, 160))
    # big holo fish over the market
    d.ellipse([640, 340, 900, 430], outline=(250, 90, 200), width=6)
    d.polygon([(900, 385), (960, 345), (960, 425)], outline=(250, 90, 200))
    # rail yard: flat, wide, violet, tracks
    d.rectangle([1100, 420, W, 680], fill=(18, 14, 30))
    for y in range(440, 680, 30):
        d.line([1100, y, W, y - 40], fill=(70, 50, 110), width=3)
    d.rectangle([1300, 380, 1330, 470], fill=(30, 24, 40))
    d.ellipse([1305, 372, 1325, 392], fill=(170, 90, 255))
    # Tower Row near (bottom): tall cyan mega-towers + Signal Spire
    d.rectangle([0, 680, W, H], fill=(12, 16, 28))
    for x in range(30, W, 170):
        top = rnd.randint(640, 740)
        d.rectangle([x, top, x + 70, H], fill=(16, 24, 40))
        d.line([x, top, x, H], fill=(60, 210, 240), width=3)
        for wy in range(top + 10, H, 22):
            if rnd.random() < 0.3:
                d.rectangle([x + 20, wy, x + 60, wy + 3], fill=(80, 200, 230))
    d.rectangle([1180, 600, 1225, H], fill=(18, 28, 46))
    d.polygon([(1180, 600), (1202, 530), (1225, 600)], fill=(18, 28, 46))
    d.ellipse([1192, 520, 1212, 540], fill=(90, 240, 255))
    # maglev ring
    d.ellipse([120, 330, W - 120, 760], outline=(150, 160, 190), width=5)
    im = im.filter(ImageFilter.GaussianBlur(3))
    return im


def b64_jpeg(img):
    buf = io.BytesIO()
    img.convert("RGB").save(buf, "JPEG", quality=88)
    return base64.b64encode(buf.getvalue()).decode()


cells = []


def md(t):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": t.strip("\n")})


def code(t):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": t.strip("\n")})


md("# City overview v1: iso aerial of the whole city (Kaggle T4)")
code("!pip -q install -U diffusers transformers accelerate safetensors")
code("""
import json, time, base64, io, gc
from pathlib import Path
import torch
from PIL import Image
assert torch.cuda.is_available(), "No GPU"
print(torch.cuda.get_device_name(0))
OUT = Path("/kaggle/working/city"); OUT.mkdir(parents=True, exist_ok=True)
BASE_MODEL = "stabilityai/stable-diffusion-xl-base-1.0"
VAE = "madebyollin/sdxl-vae-fp16-fix"
W, H, STEPS, CFG = 1536, 1024, 30, 6.0
""")
guide = layout_guide()
OUT_DIR.mkdir(exist_ok=True)
guide.save(OUT_DIR / "layout_guide.png")
code(f'GUIDE = Image.open(io.BytesIO(base64.b64decode("{b64_jpeg(guide)}"))).convert("RGB").resize((W, H))\n'
     'GUIDE.save(OUT / "layout_guide.png")')

code('''
ISO = ("High elevated aerial view of an entire city, camera 35 degrees down, three-quarter "
       "isometric view, orthographic, parallel lines, no vanishing point, whole city in frame. ")
STYLE = ("Very dark low-key night. Grounded hand-painted 2D illustration of a believable "
         "futuristic cyberpunk city in the year 2090, real-world scale and proportions, "
         "weathered concrete, chrome and carbon fiber panels, rusted metal, wet asphalt, grimy "
         "glass, cable bundles, thin LED strip edges. Painterly brush texture, ink-and-wash, "
         "subtle thin dark outlines, film grain, deep navy, indigo and violet shadows, neon only "
         "as small accent lights, quiet melancholic mood, rain haze. No text, no logo. ")
LAYOUT = ("The city sits in a valley sloping down away from the camera to a dark bay. "
          "Near the camera at the bottom, on the hilltop: a row of very tall dark glass and steel "
          "mega-towers with cold cyan lights and one tallest spire with a cyan beacon, glass sky "
          "bridges between towers. In the middle center: a dense packed neon market of low "
          "buildings with pink and magenta lights, a huge translucent hologram fish swimming above "
          "it. Middle left: tall stacked concrete apartment blocks with many small warm amber "
          "windows. Middle right: a flat dark old rail yard with rusted tracks and an old signal "
          "tower with a violet lamp. Far, at the top: low docks on stilts with teal lamps and "
          "harbor cranes with red lights on the bay shore, black bay water, a pale full moon low "
          "over the bay with its reflection. An elevated maglev rail ring loops through all districts. ")
NEGATIVE = ("street level, eye level, low angle, one-point perspective, vanishing point, fisheye, "
            "anime, manga, cartoon, chibi, cute, toy, miniature, tilt-shift, diorama, floating "
            "island, low poly, flat vector, pastel, bright, daylight, sunset, top-down view, map "
            "view, satellite view, glossy 3D render, octane, unreal engine, plastic, "
            "text, letters, words, watermark, logo, signature, border, frame, paper edge, white "
            "margin, green grass, flat lighting, muddy colors, oversaturated, neon color fill")
TEXT_PROMPT = ISO + LAYOUT + ISO + STYLE
STYLE_FIRST = STYLE + ISO + LAYOUT
''')

code('''
from diffusers import (AutoencoderKL, StableDiffusionXLPipeline,
                       StableDiffusionXLImg2ImgPipeline, DPMSolverMultistepScheduler)
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
pipe = StableDiffusionXLPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype,
                                                 variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing(); pipe.vae.enable_tiling()
print("ready")

def n_chunks(text):
    return max(1, -(-len(pipe.tokenizer(text, add_special_tokens=False).input_ids) // 75))

@torch.no_grad()
def encode_long(text, chunks):
    hidden, pooled = [], None
    for tok, enc, second in ((pipe.tokenizer, pipe.text_encoder, False),
                             (pipe.tokenizer_2, pipe.text_encoder_2, True)):
        ids = tok(text, add_special_tokens=False).input_ids
        parts = [ids[i:i + 75] for i in range(0, len(ids), 75)] or [[]]
        parts += [[]] * (chunks - len(parts))
        hs = []
        for p in parts:
            row = [tok.bos_token_id] + p + [tok.eos_token_id]
            row += [tok.pad_token_id] * (77 - len(row))
            out = enc(torch.tensor([row], device="cuda"), output_hidden_states=True)
            hs.append(out.hidden_states[-2])
            if second and pooled is None:
                pooled = out.text_embeds
        hidden.append(torch.cat(hs, dim=1))
    return torch.cat(hidden, dim=-1).to(dtype), pooled.to(dtype)

def embeds(prompt):
    c = max(n_chunks(prompt), n_chunks(NEGATIVE))
    pe, pp = encode_long(prompt, c); ne, npool = encode_long(NEGATIVE, c)
    return dict(prompt_embeds=pe, pooled_prompt_embeds=pp,
                negative_prompt_embeds=ne, negative_pooled_prompt_embeds=npool)

log = []
def save(name, img, **rec):
    img.save(OUT / f"{name}.png")
    rec.update(file=f"{name}.png", steps=STEPS, cfg=CFG, model=BASE_MODEL, vae=VAE, negative=NEGATIVE)
    log.append(rec); (OUT / "summary.json").write_text(json.dumps(log, indent=2))
    print(name, rec["seconds"], flush=True)
''')

code('''
for i, seed in ((1, 3101), (2, 3102)):
    g = torch.Generator("cpu").manual_seed(seed); t0 = time.time()
    img = pipe(**embeds(TEXT_PROMPT), num_inference_steps=STEPS, guidance_scale=CFG,
               width=W, height=H, generator=g).images[0]
    save(f"T{i}_text", img, mode="text", seed=seed, prompt=TEXT_PROMPT,
         seconds=round(time.time() - t0, 1))
''')

code('''
i2i = StableDiffusionXLImg2ImgPipeline(**pipe.components)
del pipe; gc.collect(); torch.cuda.empty_cache()
i2i.remove_all_hooks(); i2i.enable_model_cpu_offload()
pipe = i2i
T1 = Image.open(OUT / "T1_text.png").convert("RGB")
jobs = [("G1_guide", GUIDE, 0.8, 3201, TEXT_PROMPT), ("G2_guide", GUIDE, 0.8, 3202, TEXT_PROMPT),
        ("R1_refine", T1, 0.5, 3301, STYLE_FIRST), ("R2_refine", T1, 0.5, 3302, STYLE_FIRST)]
for name, init, strength, seed, prompt in jobs:
    g = torch.Generator("cpu").manual_seed(seed); t0 = time.time()
    img = i2i(**embeds(prompt), image=init, strength=strength, num_inference_steps=STEPS,
              guidance_scale=CFG, generator=g).images[0]
    save(name, img, mode="img2img", init=("layout_guide" if init is GUIDE else "T1_text"),
         strength=strength, seed=seed, prompt=prompt, seconds=round(time.time() - t0, 1))
print("done", len(log))
''')

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "nvidiaTeslaT4", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}
(OUT_DIR / NB_NAME).write_text(json.dumps(nb, indent=1), encoding="utf-8")
user = sys.argv[1] if len(sys.argv) > 1 else "YOUR_KAGGLE_USERNAME"
meta = {"id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB_NAME, "language": "python",
        "kernel_type": "notebook", "is_private": True, "enable_gpu": True, "enable_internet": True,
        "machine_shape": "NvidiaTeslaT4", "dataset_sources": [], "competition_sources": [],
        "kernel_sources": []}
(OUT_DIR / "kernel-metadata.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
print("wrote", OUT_DIR / NB_NAME, "id", meta["id"])
