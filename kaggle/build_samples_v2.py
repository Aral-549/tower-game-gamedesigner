"""Builds samples_v2/world_samples_v2.ipynb + kernel-metadata.json for Kaggle.

Run: python build_samples_v2.py <kaggle_username>
v2: grounded, non-anime style (STYLE_BIBLE.md section 10, 2026-12-25).
Text to image only, no IP-Adapter. Same 15 file names as v1, scenes rewritten.
Base model: SDXL base 1.0 (general, painterly capable) + fp16-fix VAE.
Long prompts are encoded in 75-token chunks so the full style block is not cut
at CLIP's 77-token limit.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).parent
OUT_DIR = HERE / "samples_v2"
SLUG = "world-samples-v2"
NB_NAME = "world_samples_v2.ipynb"

cells = []


def md(text):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": text.strip("\n")})


def code(text):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": text.strip("\n")})


md("""
# World samples v2: 15 grounded mood tests, 3 per district (Kaggle T4)

Text-to-image only. Style blocks from `STYLE_BIBLE.md` section 10 (grounded rewrite).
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

BASE_MODEL = "stabilityai/stable-diffusion-xl-base-1.0"   # general model, no anime models
VAE = "madebyollin/sdxl-vae-fp16-fix"
SIZE = int(os.environ.get("SAMPLE_SIZE", "1024"))
STEPS = 30
CFG = 6.0
SEED = 2026
""")

code("""
# 3. Prompt blocks (STYLE and NEGATIVE verbatim from STYLE_BIBLE.md section 10)
STYLE = ("Very dark low-key night. Grounded hand-painted 2D illustration of a believable "
         "city, isometric orthographic view, real-world scale and proportions, realistic "
         "materials: weathered concrete, rusted metal, wet asphalt, grimy glass, cables, "
         "worn signage. Lived-in, aged, used. Painterly brush texture in light and shadow, "
         "subtle thin dark outlines, heavy uniform film grain, deep navy, indigo and violet "
         "shadows, small neon magenta, pink and cyan lights, pale moon light, quiet "
         "melancholic mood, detailed but uncluttered. No watermark, no logo, no text.")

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

NEGATIVE = ("anime, manga, cartoon, chibi, cute, toy, miniature, diorama, low poly, flat "
            "vector, pastel, bright, daylight, top-down view, map view, clean white, "
            "glossy 3D render, plastic, specular highlights, text, letters, watermark, logo, "
            "signature, cluttered, busy background, flat lighting, muddy colors, "
            "oversaturated, perspective camera, fisheye, low angle")
""")

code("""
# 4. Scenes: same 15 file names as v1, rewritten grounded. 2 dusk, 2 rain, rest night.
ISO = "Isometric three-quarter view from above at 30 degrees, not top-down. "
SCENES = [
    ("neon_market", "noodle_corner", "night",
     "Cramped noodle stall on a street corner under a rusted steel fire stair, steam from a "
     "dented pot, a worn counter with three stools, one empty, a person-sized doorway behind, "
     "cracked wet asphalt, one magenta neon sign with made-up glyphs on stained concrete, warm "
     "amber bulb over the counter, sagging cables overhead, a street lamp, moon behind towers."),
    ("neon_market", "stall_alley", "rain",
     "Narrow market alley between old concrete buildings, shuttered and open stalls under "
     "torn tarps on rusted poles, a few small pink neon tubes, puddles in potholes, wooden "
     "fruit crates, drain pipes, a street lamp, door-sized shop fronts, rain dripping off tarps."),
    ("neon_market", "rooftop_signs", "night",
     "Flat concrete rooftop of a five-storey market building, rusted water tanks, the steel "
     "back frame of a big neon sign with a small magenta glow at its edge, a plastic chair, "
     "an antenna, roof door and parapet at real height, tar patches, dim city lights below."),
    ("tower_row", "empty_plaza", "night",
     "Empty paved plaza at the foot of tall dark glass office towers, a dry stone fountain, "
     "granite benches, thin cold cyan light strips along the paving, a few street lamps, "
     "glass entrance doors at human scale, grimy wet stone, moon reflected in the glass."),
    ("tower_row", "sky_bridge", "dusk",
     "Enclosed glass sky bridge between two dark office towers twenty floors above the street, "
     "steel trusses with rust streaks, dusty glass, thin cyan light lines along the rails, one "
     "bench inside, the street with tiny lit cars far below, low violet sky behind."),
    ("tower_row", "lobby", "night",
     "Inside a dark, quiet office tower lobby seen from above, long stone reception desk, a "
     "single lamp, cold cyan light panels on dark marble walls, worn polished floor with dim "
     "reflections, revolving door, elevator doors at human scale, a potted tree, moon light "
     "through tall dirty windows. Dark interior, not a clean white building."),
    ("low_docks", "wet_pier", "rain",
     "Old wooden pier on black harbor water, warped planks, rusted iron bollards, stacked "
     "weathered cargo crates, a small moored fishing boat with peeling paint, teal lamp posts "
     "at human height, rain streaks, teal reflections in puddles and water."),
    ("low_docks", "cargo_yard", "night",
     "Container yard at the harbor at night, stacks of rusted dented shipping containers, a "
     "tall gantry crane, one teal floodlight on a pole, cracked wet asphalt with oil stains, "
     "a forklift, chain-link fence, a small guard hut with a lit window, black water beyond. "
     "Seen at an angle with visible container sides, not a flat map."),
    ("low_docks", "harbor_shack", "dusk",
     "Small weathered harbor shack on wooden stilts, corrugated metal roof with rust, fishing "
     "nets and ropes, oil barrels, a door and a small window with warm light, one small teal "
     "neon sign with made-up glyphs, calm dark water, low violet dusk sky."),
    ("home_stacks", "stacked_apartments", "night",
     "Tall worn concrete apartment block at night, water-stained walls, small balconies with "
     "rusted rails, air conditioner units, laundry on lines, narrow metal walkways and "
     "stairs, many small warm amber windows in a dark facade, a faint pink sign at the street "
     "door, a street lamp. Dark navy walls, not pastel."),
    ("home_stacks", "lonely_bedroom", "night",
     "Cut-away small cheap apartment bedroom at night, single bed with rumpled blanket, worn "
     "carpet, desk with a warm amber lamp, peeling wallpaper, posters without text, a big "
     "window with the dark city and a pale moon. Mostly dark, one lamp as key light."),
    ("home_stacks", "stack_courtyard", "night",
     "Tight concrete courtyard at the bottom of old apartment blocks at night, cracked "
     "paving, potted plants in buckets, parked bicycles, a vending machine with soft pink "
     "glow, ground-floor doors and a stairwell at human scale, warm amber windows above, "
     "drain pipes and wires. Dark and quiet, not pastel."),
    ("old_rail_yard", "broken_cars", "night",
     "Abandoned rail yard at night, rusted old train carriages on weedy tracks, broken windows "
     "with faint violet glow, gravel, a rusted fence, a lamp post, tall weeds and vines on the "
     "cars. Seen at an angle with carriage sides visible, not a flat map. Moon behind clouds."),
    ("old_rail_yard", "overgrown_tracks", "night",
     "Overgrown railway tracks curving between tall grass and young trees, rusted rails and "
     "rotten sleepers, a toppled signal post, faint violet glow in the grass, one distant "
     "magenta lamp, concrete wall with stains."),
    ("old_rail_yard", "signal_tower", "night",
     "Old brick rail signal tower beside a rusted turntable, vines on the walls, a single "
     "violet lamp in the upper window, an iron stair to the door, a rusted carriage parked "
     "nearby, gravel and weeds, quiet moonlit night."),
]
assert len(SCENES) == 15
""")

code("""
# 5. Pipeline (fp16, CPU offload to fit the T4)
from diffusers import AutoencoderKL, StableDiffusionXLPipeline, DPMSolverMultistepScheduler
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
pipe = StableDiffusionXLPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype,
                                                 variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config,
                                                         use_karras_sigmas=True)
if os.environ.get("SEQ_OFFLOAD") == "1":
    pipe.enable_sequential_cpu_offload()
else:
    pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()   # diffusers 0.43 dropped pipe.enable_vae_slicing()
print("Pipeline ready")
""")

code("""
# 5b. Long prompt encoding: 75-token chunks per CLIP encoder, concatenated.
# SDXL truncates at 77 tokens; the style block alone is longer than that.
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

def embeds(prompt, negative):
    c = max(n_chunks(prompt), n_chunks(negative))
    pe, pp = encode_long(prompt, c)
    ne, npool = encode_long(negative, c)
    return dict(prompt_embeds=pe, pooled_prompt_embeds=pp,
                negative_prompt_embeds=ne, negative_pooled_prompt_embeds=npool)

_t = embeds(STYLE, NEGATIVE)
print({k: tuple(v.shape) for k, v in _t.items()})
""")

code("""
# 6. Generate
log = []
for i, (district, slug, variant, scene) in enumerate(SCENES, start=1):
    prompt = f"{STYLE} {ISO}{scene} {LIGHT[variant]}"
    seed = SEED + i
    t0 = time.time()
    img = pipe(**embeds(prompt, NEGATIVE), num_inference_steps=STEPS,
               guidance_scale=CFG, width=SIZE, height=SIZE,
               generator=torch.Generator("cpu").manual_seed(seed)).images[0]
    secs = round(time.time() - t0, 1)
    name = f"{i:02d}_{district}_{slug}"
    img.save(OUT / f"{name}.png")
    rec = {"file": f"{name}.png", "district": district, "variant": variant, "seed": seed,
           "seconds": secs, "size": SIZE, "steps": STEPS, "cfg": CFG, "model": BASE_MODEL,
           "vae": VAE, "prompt": prompt, "negative": NEGATIVE}
    (OUT / f"{name}.json").write_text(json.dumps(rec, indent=2))
    log.append(rec)
    print(f"{name}: {secs}s")
""")

code("""
# 7. Contact sheet (5 rows by district x 3 cols) + summary
from PIL import Image
W = 384
sheet = Image.new("RGB", (3 * W, 5 * W), (11, 14, 36))
for k, r in enumerate(log):
    sheet.paste(Image.open(OUT / r["file"]).resize((W, W)), ((k % 3) * W, (k // 3) * W))
sheet.save(OUT / "contact_sheet.png")
summary = {"images": len(log), "avg_seconds": round(sum(r["seconds"] for r in log) / len(log), 1),
           "model": BASE_MODEL}
(OUT / "summary.json").write_text(json.dumps({"summary": summary, "log": log}, indent=2))
print(summary)
""")

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "nvidiaTeslaT4", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}

OUT_DIR.mkdir(exist_ok=True)
(OUT_DIR / NB_NAME).write_text(json.dumps(nb, indent=1), encoding="utf-8")
print("wrote", OUT_DIR / NB_NAME)

user = sys.argv[1] if len(sys.argv) > 1 else "YOUR_KAGGLE_USERNAME"
meta = {"id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB_NAME,
        "language": "python", "kernel_type": "notebook", "is_private": True,
        "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [], "competition_sources": [], "kernel_sources": []}
(OUT_DIR / "kernel-metadata.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
print("wrote", OUT_DIR / "kernel-metadata.json", "id", meta["id"])
