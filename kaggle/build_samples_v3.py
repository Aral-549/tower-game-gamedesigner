"""Builds samples_v3/world_samples_v3.ipynb + kernel-metadata.json for Kaggle.

Run: python build_samples_v3.py <kaggle_username>
v3: same dark painted look as v2, now a futuristic cyberpunk city.
Same model (SDXL base 1.0 + fp16-fix VAE), same 15 file names.
Two passes so the camera fix can be compared:
  A = text only, iso words first and repeated, street-level words in the negative.
  B = img2img from a passing v2 iso tile per district (strength 0.7), same prompts.
The v2 init tiles are embedded in the notebook as base64 JPEG (no dataset needed).
"""
import base64
import io
import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
V2 = HERE.parent / "samples" / "world_v2"
OUT_DIR = HERE / "samples_v3"
SLUG = "world-samples-v3b"
NB_NAME = "world_samples_v3.ipynb"

# Passing v2 iso tiles used as img2img starts, one per district.
INIT = {
    "neon_market": "01_neon_market_noodle_corner.png",
    "tower_row": "10_home_stacks_stacked_apartments.png",
    "low_docks": "03_neon_market_rooftop_signs.png",
    "home_stacks": "12_home_stacks_stack_courtyard.png",
    "old_rail_yard": "15_old_rail_yard_signal_tower.png",
}


def b64_jpeg(path):
    buf = io.BytesIO()
    Image.open(path).convert("RGB").resize((512, 512)).save(buf, "JPEG", quality=85)
    return base64.b64encode(buf.getvalue()).decode()


cells = []


def md(text):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": text.strip("\n")})


def code(text):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": text.strip("\n")})


md("""
# World samples v3: v2 painted look, futuristic cyberpunk city (Kaggle T4)

Pass A: text only, iso-first prompt. Pass B: img2img from v2 iso tiles (strength 0.7).
Outputs: `/kaggle/working/samples/A/*.png`, `/kaggle/working/samples/B/*.png`, `summary.json`.
""")

code("""
!pip -q install -U diffusers transformers accelerate safetensors
""")

code("""
import os, json, time, base64, io
from pathlib import Path
import torch
from PIL import Image
assert torch.cuda.is_available(), "No GPU: enable the T4 accelerator"
print(torch.cuda.get_device_name(0))
OUT = Path("/kaggle/working/samples")
(OUT / "A").mkdir(parents=True, exist_ok=True)
(OUT / "B").mkdir(parents=True, exist_ok=True)
BASE_MODEL = "stabilityai/stable-diffusion-xl-base-1.0"
VAE = "madebyollin/sdxl-vae-fp16-fix"
SIZE, STEPS, CFG, SEED, STRENGTH = 1024, 30, 6.0, 2026, 0.7
""")

init_lines = ",\n".join(f'    "{d}": "{b64_jpeg(V2 / f)}"' for d, f in INIT.items())
code("# Init tiles from v2 (passing iso images), base64 JPEG\nINIT_B64 = {\n" + init_lines + "\n}\n"
     "INIT_SRC = " + json.dumps(INIT) + "\n"
     "INIT = {d: Image.open(io.BytesIO(base64.b64decode(s))).convert('RGB').resize((SIZE, SIZE))\n"
     "        for d, s in INIT_B64.items()}\nprint(list(INIT))")

code('''
ISO = ("Elevated isometric three-quarter view from above, camera 30 degrees down, "
       "isometric orthographic projection, parallel lines, no vanishing point, "
       "isometric game art angle, high iso 3/4 view. ")
STYLE = ("Very dark low-key night. Grounded hand-painted 2D illustration of a believable "
         "futuristic cyberpunk city in the year 2090, real-world scale and proportions, "
         "old weathered concrete and brick mixed with chrome and carbon fiber panels, rusted "
         "metal, wet asphalt, grimy glass, thick black cable bundles, thin LED strip edges. "
         "Painterly brush texture in light and shadow, ink-and-wash, subtle thin dark outlines, "
         "film grain, deep navy, indigo and violet shadows, small neon magenta, pink and cyan "
         "accent lights only, quiet melancholic mood. No text, no logo.")
FUTURE = ("Far behind: huge dark mega-towers and arcologies with tiny lit windows, layered "
          "stacked city levels, an elevated maglev rail, small flying cars and drones with "
          "thin light trails, faint holographic ad panels without text, rain haze lit by neon.")
LIGHT = {
    "night": ("One clear key light with soft falloff, painted contact shadows, colored bounce "
              "light, cool rim light, painted reflections on wet ground, haze for depth."),
    "dusk":  ("Late dusk turning to night, deep violet sky, soft lilac rim light, neon coming on, "
              "dim warm windows, thin haze. Dark overall."),
    "rain":  ("Rainy night, neon as key light, painted reflections on wet ground, rain streaks, "
              "darker cyan tint, more haze behind."),
}
NEGATIVE = ("street level, eye level, ground level camera, low angle, one-point perspective, "
            "vanishing point, perspective camera, fisheye, wide angle, "
            "anime, manga, cartoon, chibi, cute, toy, miniature, diorama, low poly, flat "
            "vector, pastel, bright, daylight, orange floor, sunset glow, top-down view, map view, "
            "glossy 3D render, octane, unreal engine, plastic, clean white, "
            "text, letters, words, watermark, logo, brand, signature, border, frame, paper edge, "
            "white margin, cluttered, flat lighting, muddy colors, oversaturated, neon color fill")
''')

code('''
SCENES = [
    ("neon_market", "noodle_corner", "night",
     "A cramped noodle stall on a street corner of an old concrete block retrofitted with chrome "
     "panels, a rusted fire stair, steam from a pot, a counter with three stools, a small vending "
     "robot beside it, one magenta neon ring with made-up glyphs, LED strip on the awning edge, "
     "cable bundles overhead."),
    ("neon_market", "stall_alley", "rain",
     "A narrow market alley seen from above, rows of stalls under torn tarps and carbon panels, "
     "cybernetic parts shop fronts, small pink neon tubes, a faint hologram figure over one stall, "
     "puddles, crates, drain pipes, thick cable bundles strung across."),
    ("neon_market", "rooftop_signs", "night",
     "A flat concrete rooftop of a market building, rusted water tanks, the steel back frame of a "
     "big holographic ad panel glowing faint magenta, a drone landing pad, antennas, a roof door "
     "at real height, the stacked city falling away below."),
    ("tower_row", "empty_plaza", "night",
     "An empty paved plaza at the foot of dark chrome-and-glass mega-towers, a dry fountain with "
     "a faint cyan hologram figure above it, benches, thin cyan LED lines in the paving, glass "
     "doors at human scale, wet stone."),
    ("tower_row", "sky_bridge", "dusk",
     "An enclosed glass sky bridge between two dark mega-towers high above the city, steel "
     "trusses with rust streaks, thin cyan LED lines along the rails, flying cars with light "
     "trails passing below, a maglev rail under it."),
    ("tower_row", "lobby", "night",
     "Cut-away view into a dark corporate tower lobby, long stone reception desk, a security "
     "robot standing still, cold cyan light panels on dark marble walls, a faint holographic "
     "screen without text, worn polished floor, elevator doors at human scale. Dark interior."),
    ("low_docks", "wet_pier", "rain",
     "An old wooden and steel pier on black harbor water, rusted bollards, stacked crates, a "
     "small moored hover boat with peeling paint, teal LED lamp posts, a cargo drone hovering, "
     "rain streaks, teal reflections in the water."),
    ("low_docks", "cargo_yard", "night",
     "A harbor container yard, stacks of rusted dented shipping containers, an automated gantry "
     "crane with teal LED edges, a cargo drone, cracked wet dark asphalt, chain-link fence, a "
     "guard hut with a lit window, black water beyond."),
    ("low_docks", "harbor_shack", "dusk",
     "A small weathered harbor shack on stilts, corrugated metal roof patched with carbon panels, "
     "nets and ropes, a satellite dish, oil barrels, one warm window, one small teal neon tube, "
     "calm dark water."),
    ("home_stacks", "stacked_apartments", "night",
     "A tall worn concrete apartment block of stacked modular housing pods, balconies with rusted "
     "rails, air conditioner units, laundry, narrow metal walkways, many small amber windows in a "
     "dark facade, thick cable bundles, a faint pink sign at the door."),
    ("home_stacks", "lonely_bedroom", "night",
     "Cut-away view into a small cheap capsule apartment bedroom, single bed with a rumpled "
     "blanket, a desk with a warm amber lamp, a cybernetic arm on a stand, peeling wall panels, a "
     "big window showing the dark mega-city. Mostly dark, one lamp as key light."),
    ("home_stacks", "stack_courtyard", "night",
     "A tight concrete courtyard at the bottom of old stacked apartment blocks, cracked paving, "
     "plants in buckets, parked e-bikes, a vending robot with soft pink glow, doors and a "
     "stairwell at human scale, warm amber windows above, cables and pipes."),
    ("old_rail_yard", "broken_cars", "night",
     "An abandoned rail yard, rusted old maglev carriages lying on weedy rails, broken windows "
     "with faint violet glow, gravel, a fence, tall weeds and vines on the cars, a working maglev "
     "line passing high above."),
    ("old_rail_yard", "overgrown_tracks", "night",
     "Overgrown rail tracks between tall grass and young trees, rusted rails and rotten sleepers, "
     "a toppled signal post with a dead screen, a faint violet glow low in the grass, a concrete "
     "wall with stains."),
    ("old_rail_yard", "signal_tower", "night",
     "An old brick rail signal tower fitted with antennas and a sensor array, vines on the walls, "
     "a single violet lamp in the upper window, an iron stair to the door, a rusted carriage "
     "nearby, gravel and weeds, pale white moon."),
]
assert len(SCENES) == 15
''')

code('''
from diffusers import (AutoencoderKL, StableDiffusionXLPipeline,
                       StableDiffusionXLImg2ImgPipeline, DPMSolverMultistepScheduler)
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
pipe = StableDiffusionXLPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype,
                                                 variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config,
                                                         use_karras_sigmas=True)
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()
print("ready")
''')

code('''
# Long prompt encoding in 75-token chunks (SDXL cuts at 77).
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
                pooled = out.text_embeds   # first chunk = ISO words, so pooled carries the camera
        hidden.append(torch.cat(hs, dim=1))
    return torch.cat(hidden, dim=-1).to(dtype), pooled.to(dtype)

def embeds(prompt, negative):
    c = max(n_chunks(prompt), n_chunks(negative))
    pe, pp = encode_long(prompt, c)
    ne, npool = encode_long(negative, c)
    return dict(prompt_embeds=pe, pooled_prompt_embeds=pp,
                negative_prompt_embeds=ne, negative_pooled_prompt_embeds=npool)
''')

code('''
log = []
def run_pass(p, runner):
  for i, (district, slug, variant, scene) in enumerate(SCENES, start=1):
    # ISO first, scene next, ISO again, then style/future/light.
    prompt = f"{ISO}{scene} {ISO}{STYLE} {FUTURE} {LIGHT[variant]}"
    name = f"{i:02d}_{district}_{slug}"
    seed = SEED + i
    e = embeds(prompt, NEGATIVE)
    if True:
        g = torch.Generator("cpu").manual_seed(seed)
        t0 = time.time()
        if p == "A":
            img = runner(**e, num_inference_steps=STEPS, guidance_scale=CFG,
                         width=SIZE, height=SIZE, generator=g).images[0]
        else:
            img = runner(**e, image=INIT[district], strength=STRENGTH,
                         num_inference_steps=STEPS, guidance_scale=CFG, generator=g).images[0]
        secs = round(time.time() - t0, 1)
        img.save(OUT / p / f"{name}.png")
        rec = {"file": f"{name}.png", "pass": p, "district": district, "variant": variant,
               "seed": seed, "seconds": secs, "steps": STEPS, "cfg": CFG, "model": BASE_MODEL,
               "vae": VAE, "prompt": prompt, "negative": NEGATIVE,
               "init": INIT_SRC[district] if p == "B" else None,
               "strength": STRENGTH if p == "B" else None}
        (OUT / p / f"{name}.json").write_text(json.dumps(rec, indent=2))
        log.append(rec)
        print(p, name, secs, flush=True)
  (OUT / "summary.json").write_text(json.dumps(log, indent=2))

run_pass("A", pipe)
# Fresh img2img pipeline with its own offload hooks (from_pipe on an offloaded pipe was very slow).
import gc
i2i = StableDiffusionXLImg2ImgPipeline(**pipe.components)
del pipe; gc.collect(); torch.cuda.empty_cache()
i2i.remove_all_hooks()
i2i.enable_model_cpu_offload()
pipe = i2i   # embeds() reads tokenizers/encoders from `pipe`
run_pass("B", i2i)
print("done", len(log))
''')

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "nvidiaTeslaT4", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}

OUT_DIR.mkdir(exist_ok=True)
(OUT_DIR / NB_NAME).write_text(json.dumps(nb, indent=1), encoding="utf-8")
user = sys.argv[1] if len(sys.argv) > 1 else "YOUR_KAGGLE_USERNAME"
meta = {"id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB_NAME,
        "language": "python", "kernel_type": "notebook", "is_private": True,
        "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [], "competition_sources": [], "kernel_sources": []}
(OUT_DIR / "kernel-metadata.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
print("wrote", OUT_DIR / NB_NAME, "id", meta["id"])


