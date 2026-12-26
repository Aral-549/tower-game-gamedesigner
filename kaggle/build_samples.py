"""Builds samples/world_samples.ipynb + kernel-metadata.json for Kaggle.

Run: python build_samples.py <kaggle_username>
Mood-test only (text to image, no ControlNet, no IP-Adapter). 15 scenes, 3 per district.
STYLE / LIGHT / NEGATIVE are the same locked blocks as build_notebook.py.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).parent
OUT_DIR = HERE / "samples"
SLUG = "world-samples-v1"

cells = []


def md(text):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": text.strip("\n")})


def code(text):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": text.strip("\n")})


md("""
# World samples v1: 15 mood tests, 3 per district (Kaggle T4)

Text-to-image only. Locked style blocks from `STYLE_BIBLE.md`.
Outputs: `/kaggle/working/samples/*.png` + `.json`, `contact_sheet.png`, `summary.json`.
""")

code("""
# 1. Install
!pip -q install -U diffusers transformers accelerate safetensors
""")

code("""
# 1b. Import check: fail fast on a version clash
import diffusers, transformers, accelerate
from diffusers import StableDiffusionXLPipeline
print("diffusers", diffusers.__version__, "| transformers", transformers.__version__,
      "| accelerate", accelerate.__version__)
""")

code("""
# 2. Settings
import os, json, time
from pathlib import Path
import torch
print("CUDA:", torch.cuda.is_available(), torch.cuda.get_device_name(0) if torch.cuda.is_available() else "")
assert torch.cuda.is_available(), "No GPU: enable the T4 accelerator"

OUT = Path("/kaggle/working/samples")
OUT.mkdir(parents=True, exist_ok=True)

BASE_MODEL = "cagliostrolab/animagine-xl-3.1"        # locked: do not switch
VAE = "madebyollin/sdxl-vae-fp16-fix"
SIZE = int(os.environ.get("SAMPLE_SIZE", "1024"))
STEPS = 28
CFG = 6.0
SEED = 2026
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
}

NEGATIVE = ("glossy 3D render, photorealistic, plastic, specular highlights, text, letters, "
            "watermark, logo, signature, cluttered, busy background, flat lighting, muddy "
            "colors, oversaturated, perspective camera, fisheye, low angle, lowres, bad anatomy")
""")

code("""
# 4. Scenes: 3 per district, 2 dusk, 2 rain, rest night
ISO = "Isometric orthographic view from 30 degrees above, no people in focus. "
SCENES = [
    ("neon_market", "noodle_corner", "night",
     "Small noodle stall in a street corner under a metal stair, steam rising from a pot, three "
     "stools, one empty, wet street, magenta and pink neon sign with made-up glyphs on the wall, "
     "warm amber lamp over the counter, cables overhead, full moon behind towers."),
    ("neon_market", "stall_alley", "rain",
     "Narrow market alley of closed and open stalls under tarps, hanging magenta and pink neon "
     "lanterns, puddles reflecting magenta light, crates of fruit, rain on the tarps."),
    ("neon_market", "rooftop_signs", "night",
     "Market rooftop block with water tanks and the back of a large magenta neon sign frame, "
     "pink glow spilling on the roof, a lone chair and a small antenna, city lights below."),
    ("tower_row", "empty_plaza", "night",
     "Rich empty plaza between tall glass towers, cold cyan neon strips along the paving, a "
     "smooth stone fountain switched off, pale moon white light on glass, nobody around."),
    ("tower_row", "sky_bridge", "dusk",
     "Glass sky bridge linking two corporate towers high above the street, thin cold cyan light "
     "lines along the rails, a single bench inside, low violet sky behind."),
    ("tower_row", "lobby", "night",
     "Tall quiet tower lobby with a long reception desk, cold cyan light panels, polished dark "
     "floor with painted reflections, a lone potted tree, moon white light from tall windows."),
    ("low_docks", "wet_pier", "rain",
     "Wet wooden pier on black water, teal neon lamp posts, stacked cargo crates, a moored small "
     "boat, rain streaks, teal and cyan reflections in the puddles and water."),
    ("low_docks", "cargo_yard", "night",
     "Cargo container yard by the water, a tall crane, teal floodlight on stacked containers, "
     "wet asphalt, a lone forklift, cyan buoy lights out at sea, moon over the bay."),
    ("low_docks", "harbor_shack", "dusk",
     "Small harbor shack on stilts with fishing nets, a teal neon sign with made-up glyphs, "
     "ropes and barrels on the deck, calm water, low violet dusk sky."),
    ("home_stacks", "stacked_apartments", "night",
     "Tall stacked apartment block of small boxy homes, many warm amber windows, laundry lines, "
     "metal walkways and stairs, a faint pink neon sign at the base, moon above."),
    ("home_stacks", "lonely_bedroom", "night",
     "Small lonely bedroom interior cut away, single bed with rumpled blanket, desk with a warm "
     "amber lamp, posters without text, big window showing the city lights and a full moon."),
    ("home_stacks", "stack_courtyard", "night",
     "Tiny courtyard at the bottom of stacked apartments, warm amber windows on every floor, "
     "potted plants, bicycles, a vending machine with soft pink glow, quiet night."),
    ("old_rail_yard", "broken_cars", "night",
     "Abandoned rail yard with broken old train cars on rusted tracks, violet glow from cracked "
     "windows, weeds and vines growing through, moon behind clouds."),
    ("old_rail_yard", "overgrown_tracks", "night",
     "Overgrown railway tracks curving between tall grass and small trees, a toppled signal "
     "post, faint violet glow lights in the grass, one rare magenta lamp far away."),
    ("old_rail_yard", "signal_tower", "night",
     "Old rail signal tower beside a turntable, vines on the walls, a single violet lamp inside, "
     "rusted train car parked nearby, quiet moonlit night."),
]
assert len(SCENES) == 15
""")

code("""
# 5. Pipeline (fp16, CPU offload to fit the T4)
from diffusers import AutoencoderKL, StableDiffusionXLPipeline, EulerAncestralDiscreteScheduler
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
pipe = StableDiffusionXLPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype)
pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
if os.environ.get("SEQ_OFFLOAD") == "1":
    pipe.enable_sequential_cpu_offload()
else:
    pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()   # diffusers 0.43 dropped pipe.enable_vae_slicing()
print("Pipeline ready")
""")

code("""
# 6. Generate
log = []
for i, (district, slug, variant, scene) in enumerate(SCENES, start=1):
    prompt = f"{ISO}{scene} {STYLE} {LIGHT[variant]}"
    seed = SEED + i
    t0 = time.time()
    img = pipe(prompt=prompt, negative_prompt=NEGATIVE, num_inference_steps=STEPS,
               guidance_scale=CFG, width=SIZE, height=SIZE,
               generator=torch.Generator("cpu").manual_seed(seed)).images[0]
    secs = round(time.time() - t0, 1)
    name = f"{i:02d}_{district}_{slug}"
    img.save(OUT / f"{name}.png")
    rec = {"file": f"{name}.png", "district": district, "variant": variant, "seed": seed,
           "seconds": secs, "size": SIZE, "steps": STEPS, "cfg": CFG, "model": BASE_MODEL,
           "prompt": prompt, "negative": NEGATIVE}
    (OUT / f"{name}.json").write_text(json.dumps(rec, indent=2))
    log.append(rec)
    print(f"{name}: {secs}s")
""")

code("""
# 7. Contact sheet (5 rows by district x 3 cols) + summary
from PIL import Image
from IPython.display import display
W = 384
sheet = Image.new("RGB", (3 * W, 5 * W), (11, 14, 36))
for k, r in enumerate(log):
    sheet.paste(Image.open(OUT / r["file"]).resize((W, W)), ((k % 3) * W, (k // 3) * W))
sheet.save(OUT / "contact_sheet.png")
display(sheet)
summary = {"images": len(log), "avg_seconds": round(sum(r["seconds"] for r in log) / len(log), 1)}
(OUT / "summary.json").write_text(json.dumps({"summary": summary, "log": log}, indent=2))
print(summary)
""")

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "nvidiaTeslaT4", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}

OUT_DIR.mkdir(exist_ok=True)
(OUT_DIR / "world_samples.ipynb").write_text(json.dumps(nb, indent=1), encoding="utf-8")
print("wrote", OUT_DIR / "world_samples.ipynb")

user = sys.argv[1] if len(sys.argv) > 1 else "YOUR_KAGGLE_USERNAME"
meta = {"id": f"{user}/{SLUG}", "title": SLUG, "code_file": "world_samples.ipynb",
        "language": "python", "kernel_type": "notebook", "is_private": True,
        "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [], "competition_sources": [], "kernel_sources": []}
(OUT_DIR / "kernel-metadata.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
print("wrote", OUT_DIR / "kernel-metadata.json", "id", meta["id"])
