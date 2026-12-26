"""Builds textures_v3/city_textures_v3.ipynb + kernel-metadata.json for Kaggle.

Run: python build_textures_v3.py <kaggle_username>
Painted texture sheets for the Godot iso city (city_walk_godot v3):
facades (front elevation, tile left/right), wet ground, sidewalk, roof.
Model: SDXL base 1.0 + fp16-fix VAE (non-anime, same as the approved v3 refs).
img2img from crops of the approved refs (v3 01,02,03,09,15; v2 01,12,15), so the
palette and brush strokes follow them. Conv padding is set to circular, so every
sheet tiles seamlessly.
"""
import base64
import io
import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
SAMPLES = HERE.parent / "samples"
OUT_DIR = HERE / "textures_v3"
SLUG = "city-textures-v3"
NB_NAME = "city_textures_v3.ipynb"

# Approved refs and the crop (l, t, r, b as fractions) used as the init image.
REFS = {
    "v3_01": ("world_v3/01_neon_market_noodle_corner.png", (0.15, 0.2, 0.85, 0.75)),
    "v3_02": ("world_v3/02_neon_market_stall_alley.png", (0.1, 0.1, 0.9, 0.7)),
    "v3_03": ("world_v3/03_neon_market_rooftop_signs.png", (0.2, 0.1, 0.85, 0.65)),
    "v3_09": ("world_v3/09_low_docks_harbor_shack.png", (0.15, 0.05, 0.85, 0.7)),
    "v3_15": ("world_v3/15_old_rail_yard_signal_tower.png", (0.1, 0.1, 0.9, 0.8)),
    "v2_01": ("world_v2/01_neon_market_noodle_corner.png", (0.1, 0.15, 0.9, 0.8)),
    "v2_12": ("world_v2/12_home_stacks_stack_courtyard.png", (0.1, 0.05, 0.9, 0.8)),
    "v2_15": ("world_v2/15_old_rail_yard_signal_tower.png", (0.1, 0.1, 0.9, 0.8)),
    "v3_01_ground": ("world_v3/01_neon_market_noodle_corner.png", (0.0, 0.7, 0.5, 1.0)),
    "v3_02_ground": ("world_v3/02_neon_market_stall_alley.png", (0.3, 0.5, 0.9, 1.0)),
}


# Pass 2 (`python build_textures_v3.py <user> 2`): redo the sheets that drifted
# to an iso view or got too bright, seeded from the good front-on pass-1 sheets.
PASS = int(sys.argv[2]) if len(sys.argv) > 2 else 1
P1 = HERE / "textures_v3" / "out" / "tex"
REDO = {"facade_alley": ("p1_market", 0.74), "facade_stacks": ("p1_shack", 0.78),
        "facade_tower": ("p1_market", 0.8), "ground_asphalt": ("p1_roof", 0.7),
        "ground_paving": ("p1_roof", 0.72)}
if PASS == 2:
    SLUG = "city-textures-v3-p2"
    OUT_DIR = HERE / "textures_v3_p2"
    SAMPLES = P1
    REFS = {"p1_market": ("facade_market.png", (0, 0, 1, 1)),
            "p1_shack": ("facade_shack.png", (0, 0, 1, 1)),
            "p1_roof": ("roof_tar.png", (0, 0, 1, 1))}


def b64_crop(path, box):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    im = im.crop((int(box[0] * w), int(box[1] * h), int(box[2] * w), int(box[3] * h)))
    buf = io.BytesIO()
    im.resize((512, 512)).save(buf, "JPEG", quality=80)
    return base64.b64encode(buf.getvalue()).decode()


cells = []


def md(text):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": text.strip("\n")})


def code(text):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": text.strip("\n")})


md("""
# City texture sheets v3 (Kaggle T4)
Seamless painted facade / ground / roof sheets for the Godot iso city.
Outputs: `/kaggle/working/tex/*.png` + `summary.json`.
""")

code("""
!pip -q install -U diffusers transformers accelerate safetensors
""")

code("""
import os, json, time, base64, io, gc
from pathlib import Path
import torch
from PIL import Image
assert torch.cuda.is_available(), "No GPU"
OUT = Path("/kaggle/working/tex"); OUT.mkdir(parents=True, exist_ok=True)
BASE_MODEL = "stabilityai/stable-diffusion-xl-base-1.0"
VAE = "madebyollin/sdxl-vae-fp16-fix"
SIZE, STEPS, CFG, SEED = 1024, 30, 6.5, 3030
""")

ref_lines = ",\n".join(f'    "{k}": "{b64_crop(SAMPLES / p, box)}"' for k, (p, box) in REFS.items())
code("REF_B64 = {\n" + ref_lines + "\n}\n"
     "REF = {k: Image.open(io.BytesIO(base64.b64decode(s))).convert('RGB').resize((SIZE, SIZE))\n"
     "       for k, s in REF_B64.items()}\nprint(list(REF))")

code('''
STYLE = ("Very dark low-key night. Grounded hand-painted 2D digital painting, visible thick brush "
         "strokes and palette-knife texture, ink-and-wash, dense believable detail at real-world "
         "scale, weathered concrete, brick, rusted corrugated metal, wet grime, rain stains, "
         "deep navy, indigo and violet shadows, magenta and cyan neon glow pools, warm amber lit "
         "windows. Gritty cyberpunk city, quiet melancholic mood. No text, no letters.")
FACADE = ("Flat straight-on front elevation of a building facade, orthographic, no perspective, "
          "the wall fills the whole frame edge to edge, seamless texture sheet. ")
GROUND = ("Seamless texture seen straight from above, top-down orthographic, fills the frame, "
          "no horizon, no buildings. ")
NEGATIVE = ("anime, manga, cartoon, chibi, cute, toy, miniature, diorama, low poly, flat vector, "
            "pastel, bright, daylight, sky, horizon, perspective, vanishing point, people, "
            "glossy 3D render, octane, plastic, clean, text, letters, words, watermark, logo, "
            "signature, border, frame, white margin, blurry, muddy colors, oversaturated")

# name, init ref, strength, prompt
JOBS = [
    ("facade_market", "v3_01", 0.82, FACADE + "Ground-floor noodle shop and stalls with roller "
     "shutters and lit glass, torn awnings, hanging magenta and cyan neon tube signs with made-up "
     "glyph shapes, cable bundles, pipes, AC units, two dark upper floors with amber windows."),
    ("facade_stacks", "v2_12", 0.82, FACADE + "Old stacked apartment block, rows of small amber lit "
     "windows, balconies with rusted rails, laundry, air conditioner units, drain pipes, cables, "
     "stained concrete, faint pink glow."),
    ("facade_shack", "v3_09", 0.82, FACADE + "Weathered rusted corrugated metal and wooden plank "
     "wall, patched panels, a small barred window with warm light, pipes, ropes, oil stains, "
     "a thin teal neon tube."),
    ("facade_brick", "v2_15", 0.82, FACADE + "Old dark brick wall with arched windows glowing "
     "violet and green, iron pipes, a fire escape, vines, posters peeling, grime streaks."),
    ("facade_tower", "v3_03", 0.82, FACADE + "Dark concrete and steel mid-rise facade, grid of "
     "windows mostly dark, a few lit cyan and amber, thin magenta LED strip edges, vents, a big "
     "dim holographic ad frame, cables."),
    ("facade_alley", "v3_02", 0.82, FACADE + "Back-alley wall crowded with junction boxes, thick "
     "cable bundles, pipes, vents, ladders, small pink and cyan neon signs, metal doors, crates "
     "stacked against it."),
    ("ground_asphalt", "v3_01_ground", 0.78, GROUND + "Wet dark cracked asphalt street with "
     "puddles reflecting magenta and cyan neon, worn lane paint, manhole cover, oil sheen, rain "
     "ripples, painted brush strokes."),
    ("ground_paving", "v3_02_ground", 0.78, GROUND + "Wet worn concrete sidewalk tiles and "
     "cobbles, cracks, grime, drain grates, small puddles with pink and cyan reflections."),
    ("roof_tar", "v3_03", 0.8, GROUND + "Dark tar and gravel flat rooftop, patched sheets, rusty "
     "vents, puddles, cables, faint violet light."),
    ("interior_wall", "v2_01", 0.8, FACADE + "Inside wall of a cramped noodle shop, warm amber "
     "light, tiled lower half, shelves with bowls and jars, menu boards without text, steam "
     "stains, a small magenta neon tube."),
]
''')

if PASS == 2:
    code("REDO = " + json.dumps(REDO) + "\n"
         "NEGATIVE += ', isometric, aerial view, seen from above, bird eye view, rooftops, cel shading, thick outlines, comic'\n"
         "JOBS = [(n, REDO[n][0], REDO[n][1], p.replace('neon', 'dim neon')) for (n, r, s, p) in JOBS if n in REDO]\n"
         "print([j[0] for j in JOBS])")

code('''
from diffusers import AutoencoderKL, StableDiffusionXLImg2ImgPipeline, DPMSolverMultistepScheduler
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
pipe = StableDiffusionXLImg2ImgPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype,
                                                        variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
# Seamless: circular padding in every conv of the unet and vae.
for m in list(pipe.unet.modules()) + list(pipe.vae.modules()):
    if isinstance(m, torch.nn.Conv2d):
        m.padding_mode = "circular"
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()
print("ready")
''')

code('''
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

log = []
for i, (name, ref, strength, scene) in enumerate(JOBS):
    prompt = scene + " " + STYLE
    e = embeds(prompt, NEGATIVE)
    g = torch.Generator("cpu").manual_seed(SEED + i)
    t0 = time.time()
    img = pipe(**e, image=REF[ref], strength=strength, num_inference_steps=STEPS,
               guidance_scale=CFG, generator=g).images[0]
    img.save(OUT / f"{name}.png")
    rec = {"file": f"{name}.png", "ref": ref, "strength": strength, "seed": SEED + i,
           "seconds": round(time.time() - t0, 1), "model": BASE_MODEL, "prompt": prompt,
           "negative": NEGATIVE}
    log.append(rec)
    (OUT / "summary.json").write_text(json.dumps(log, indent=2))
    print(name, rec["seconds"], flush=True)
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

