"""Builds buildings_v1/buildings_v1.ipynb + kernel-metadata.json for Kaggle.

Run: python build_buildings_v1.py <kaggle_username>
Every named Floor 1 building/landmark (CITY_PLAN.md + CHANGES_v3.md rooms):
  iso view (locked iso camera) + 3/4 side view (slightly above, turned, side wall shows),
  plus iso room views for the planned interiors.
Same model as v3 (SDXL base 1.0 + fp16-fix VAE). Style ref = approved v3 tile per
district through IP-Adapter at scale 0.5 (fallback: img2img strength 0.5).
2 candidates per view, auto-scored on Kaggle; best kept. Contact sheets + REVIEW.md
are written in the notebook. Output: /kaggle/working/buildings_v1/.
"""
import base64
import io
import json
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
V3 = HERE.parent / "samples" / "world_v3"
OUT_DIR = HERE / "buildings_v1"
SLUG = "buildings-v1"
NB_NAME = "buildings_v1.ipynb"

REFS = {
    "neon_market": "01_neon_market_noodle_corner.png",
    "tower_row": "05_tower_row_sky_bridge.png",
    "low_docks": "09_low_docks_harbor_shack.png",
    "home_stacks": "10_home_stacks_stacked_apartments.png",
    "old_rail_yard": "15_old_rail_yard_signal_tower.png",
    "room_market": "02_neon_market_stall_alley.png",
    "room_home": "11_home_stacks_lonely_bedroom.png",
    "room_tower": "06_tower_row_lobby.png",
}


def b64_jpeg(path):
    buf = io.BytesIO()
    Image.open(path).convert("RGB").resize((512, 512)).save(buf, "JPEG", quality=85)
    return base64.b64encode(buf.getvalue()).decode()


cells = []


def md(t):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": t.strip("\n")})


def code(t):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": t.strip("\n")})


md("# Buildings v1: iso + 3/4 side view of every Floor 1 building, plus interiors (Kaggle T4)")

code("!pip -q install -U diffusers transformers accelerate safetensors")

code("""
import os, json, time, base64, io, gc
from pathlib import Path
import numpy as np, torch
from PIL import Image, ImageDraw, ImageFilter
assert torch.cuda.is_available(), "No GPU"
T_START = time.time()
OUT = Path("/kaggle/working/buildings_v1")
for d in ("iso", "side", "interiors", "candidates"):
    (OUT / d).mkdir(parents=True, exist_ok=True)
BASE_MODEL = "stabilityai/stable-diffusion-xl-base-1.0"
VAE = "madebyollin/sdxl-vae-fp16-fix"
STEPS, CFG, SEED, IP_SCALE, I2I_STRENGTH = 30, 6.0, 4100, 0.5, 0.5
GPU_LIMIT = 3.6 * 3600   # stop generating past this, keep total under ~4 h
""")

ref_lines = ",\n".join(f'    "{k}": "{b64_jpeg(V3 / f)}"' for k, f in REFS.items())
code("REF_B64 = {\n" + ref_lines + "\n}\nREF_SRC = " + json.dumps(REFS) + "\n"
     "REF = {k: Image.open(io.BytesIO(base64.b64decode(s))).convert('RGB') for k, s in REF_B64.items()}")

code('''
ISO = ("Elevated isometric three-quarter view from above, camera 30 degrees down, turned 45 degrees, "
       "isometric orthographic projection, parallel lines, no vanishing point, isometric game art. ")
SIDE = ("Three-quarter street view of one building, camera slightly above street level looking a little "
        "down, turned 30 degrees so the front facade and part of the side wall are both visible, strong "
        "depth, awnings, balconies, signs, pipes and AC units sticking out from the wall casting shadows. ")
ROOM = ("Elevated isometric cut-away view into a room, camera 30 degrees down, turned 45 degrees, front "
        "walls cut low, two back walls and the floor visible, orthographic, isometric game art. ")
STYLE = ("Very dark low-key night, about 70 percent of the image near-black. Grounded hand-painted 2D "
         "illustration of a believable futuristic cyberpunk city, real-world scale and proportions, "
         "weathered concrete, brick, rusted metal, wet asphalt, grimy glass, chrome panels, cable bundles. "
         "Subtle light brush texture, clean readable shapes and edges, thin dark outlines. Lit windows and "
         "neon signs are crisp and clean with sharp shapes, distinct colors and a tight soft glow, no color "
         "bleeding. Deep navy, indigo and violet shadows. No text, no logo.")
NEG_COMMON = ("anime, manga, cartoon, chibi, cute, toy, miniature, diorama, low poly, pixel art, flat vector, "
              "pastel, bright, daylight, sunset, glossy 3D render, octane, unreal engine, plastic, "
              "text, letters, words, watermark, logo, brand, signature, border, frame, paper edge, white "
              "margin, smeared neon, blurry windows, heavy smudge, color bleeding, muddy colors, oversaturated")
NEG = {
    "iso": "street level, eye level, low angle, vanishing point, fisheye, top-down view, map view, " + NEG_COMMON,
    "side": ("flat front elevation, straight-on facade, orthographic front view, symmetrical front view, "
             "isometric, top-down view, aerial view, fisheye, " + NEG_COMMON),
    "room": "street level, eye level, low angle, vanishing point, fisheye, exterior street, " + NEG_COMMON,
}
TINT = {"neon_market": "Pink and magenta neon light.", "tower_row": "Cold cyan light.",
        "low_docks": "Teal light, rain streaks, wet reflections.", "home_stacks": "Warm amber windows.",
        "old_rail_yard": "Violet lamp light, pale moon."}

# (district, slug, description) -- every named building/landmark on the Floor 1 map
BUILDINGS = [
    ("neon_market", "noodle_corner", "A cramped noodle stall in the ground floor of an old 4-floor concrete corner block, rusted fire stair, steam, counter with stools, one magenta neon ring with made-up glyphs, cables overhead."),
    ("neon_market", "stall_alley", "A 3-floor market building with rows of stalls under torn tarps along its base, cybernetic parts shop fronts, small pink neon tubes, crates, drain pipes."),
    ("neon_market", "rooftop_signs", "A 6-floor market building with a flat roof holding rusted water tanks, the steel back frame of a big ad panel glowing faint magenta, a drone pad and antennas."),
    ("neon_market", "holo_fish_hall", "A 5-floor market hall with a huge glowing hologram koi fish swimming above its roof, steel roof trusses, pink signs, packed shop fronts at street level."),
    ("neon_market", "kiosk_24", "A small one-floor 24-hour corner shop kiosk, roll-up shutter half open, cyan lit fridge glow inside, a vending machine, a flickering pink sign with made-up glyphs."),
    ("tower_row", "empty_plaza_tower", "The base of a dark chrome-and-glass mega-tower over an empty paved plaza, dry fountain with a faint cyan hologram, glass doors at human scale."),
    ("tower_row", "sky_bridge", "Two dark mega-towers joined by an enclosed glass sky bridge, steel trusses with rust streaks, thin cyan LED lines on the rails."),
    ("tower_row", "signal_spire", "The tallest tower of the city, a slim dark steel-and-glass spire with a bright cyan beacon on top, antenna masts, thin cyan window lines."),
    ("low_docks", "wet_pier", "An old wooden and steel pier building on stilts over black harbor water, rusted bollards, crates, a moored hover boat, teal lamp posts."),
    ("low_docks", "harbor_shack", "A small weathered harbor shack on stilts, corrugated metal roof patched with panels, nets and ropes, a satellite dish, oil barrels, one warm window, one teal neon tube."),
    ("low_docks", "harbor_crane", "A huge rusted harbor gantry crane with red warning lights on top, steel lattice legs on a concrete quay, stacked shipping containers below."),
    ("home_stacks", "stacked_apartments", "A tall worn concrete apartment block of stacked modular pods, balconies with rusted rails, AC units, laundry, metal walkways, many small amber windows."),
    ("home_stacks", "stack_apt_1b", "A 12-floor old concrete housing stack with a ground floor door marked by a small faint pink sign, stairwell, e-bikes parked, amber windows above, cables and pipes."),
    ("old_rail_yard", "signal_tower", "An old brick rail signal tower with antennas, vines on the walls, a single violet lamp in the upper window, an iron stair to the door, a rusted carriage nearby."),
    ("old_rail_yard", "maglev_station", "A small abandoned elevated maglev station of rusted steel and cracked concrete, broken glass canopy, a dead rail carriage, faint violet lights, weeds."),
]
INTERIORS = [
    ("room_market", "noodle_corner_room", "Inside the cramped noodle shop, steaming pots, a counter with stools, hanging lamps, menu panels without text, magenta neon ring on the wall, a window to the dark street."),
    ("room_market", "kiosk_24_room", "Inside a tiny 24-hour shop, narrow aisles of shelves with packets, glowing cyan fridges, a counter with a till, pink sign light from the window."),
    ("room_home", "stack_apt_1b_room", "Inside a small cheap apartment, single bed with a rumpled blanket, a desk with a warm amber lamp, a cybernetic arm on a stand, peeling wall panels, a window to the dark city."),
    ("room_tower", "tower_lobby_room", "Inside a dark corporate tower lobby, long stone reception desk, a still security robot, cold cyan light panels on dark marble walls, elevator doors."),
]
JOBS = ([("iso", d, s, t) for d, s, t in BUILDINGS] + [("side", d, s, t) for d, s, t in BUILDINGS]
        + [("room", d, s, t) for d, s, t in INTERIORS])
print(len(JOBS), "views x 2 candidates")
''')

code('''
from diffusers import AutoencoderKL, StableDiffusionXLPipeline, StableDiffusionXLImg2ImgPipeline, DPMSolverMultistepScheduler
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
pipe = StableDiffusionXLPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
MODE = "ip_adapter"
try:
    pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
    pipe.set_ip_adapter_scale(IP_SCALE)
except Exception as ex:
    print("IP-Adapter failed, fallback img2img:", ex)
    MODE = "img2img"
    pipe = StableDiffusionXLImg2ImgPipeline(**pipe.components)
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()
print("ready", MODE)

def n_chunks(text):
    return max(1, -(-len(pipe.tokenizer(text, add_special_tokens=False).input_ids) // 75))

@torch.no_grad()
def encode_long(text, chunks):
    hidden, pooled = [], None
    for tok, enc, second in ((pipe.tokenizer, pipe.text_encoder, False), (pipe.tokenizer_2, pipe.text_encoder_2, True)):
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
    pe, pp = encode_long(prompt, c); ne, npool = encode_long(negative, c)
    return dict(prompt_embeds=pe, pooled_prompt_embeds=pp, negative_prompt_embeds=ne, negative_pooled_prompt_embeds=npool)
''')

code('''
log = []
for j, (view, key, slug, desc) in enumerate(JOBS):
    if time.time() - T_START > GPU_LIMIT:
        print("GPU time limit hit, stopping at", j); break
    district = key if view != "room" else None
    cam = {"iso": ISO, "side": SIDE, "room": ROOM}[view]
    tint = TINT.get(district, "Dark interior, one or two light sources as key light.")
    prompt = f"{cam}{desc} {cam}{STYLE} {tint}"
    w, h = (1024, 1024) if view != "side" else (1152, 896)
    e = embeds(prompt, NEG[view])
    ref = REF[key]
    for c in range(2):
        seed = SEED + 10 * j + c
        g = torch.Generator("cpu").manual_seed(seed)
        t0 = time.time()
        if MODE == "ip_adapter":
            img = pipe(**e, ip_adapter_image=ref, num_inference_steps=STEPS, guidance_scale=CFG,
                       width=w, height=h, generator=g).images[0]
        else:
            img = pipe(**e, image=ref.resize((w, h)), strength=I2I_STRENGTH, num_inference_steps=STEPS,
                       guidance_scale=CFG, generator=g).images[0]
        name = f"{view}_{slug}_c{c}.png"
        img.save(OUT / "candidates" / name)
        log.append({"file": name, "view": view, "slug": slug, "cand": c, "seed": seed,
                    "seconds": round(time.time() - t0, 1), "ref": REF_SRC[key], "mode": MODE,
                    "prompt": prompt, "negative": NEG[view]})
        print(name, log[-1]["seconds"], flush=True)
GEN_SECONDS = round(time.time() - T_START)
(OUT / "summary.json").write_text(json.dumps(log, indent=2))
del pipe; gc.collect(); torch.cuda.empty_cache()
''')

code('''
# Auto-score: CLIP match to the wanted look/camera minus banned looks, plus darkness/neon/border checks.
from transformers import CLIPModel, CLIPProcessor
cm = CLIPModel.from_pretrained("openai/clip-vit-large-patch14", torch_dtype=torch.float16).cuda().eval()
cp = CLIPProcessor.from_pretrained("openai/clip-vit-large-patch14")
GOOD = {"iso": "isometric view from above of a dark painted cyberpunk building at night, crisp neon windows",
        "side": "three-quarter angled view of a building showing front and side wall, dark painted cyberpunk night",
        "room": "isometric cut-away view of a dark room interior, painted cyberpunk"}
BAD = ["anime cartoon illustration", "pixel art", "text and letters", "flat front view of a facade",
       "blurry smeared painting", "bright daylight scene", "paper border frame"]

@torch.no_grad()
def clip_score(img, view):
    texts = [GOOD[view]] + BAD
    inp = cp(text=texts, images=img, return_tensors="pt", padding=True).to("cuda")
    out = cm(**{k: (v.half() if v.dtype == torch.float32 else v) for k, v in inp.items()})
    p = out.logits_per_image.softmax(-1)[0].float().cpu().numpy()
    return float(p[0])

def stats(img):
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255
    lum = a @ np.array([0.299, 0.587, 0.114])
    mx, mn = a.max(-1), a.min(-1)
    sat = (mx - mn) / (mx + 1e-4)
    dark = float((lum < 0.15).mean())
    neon = float(((lum > 0.5) & (sat > 0.45)).mean())
    edge = np.concatenate([lum[:12].ravel(), lum[-12:].ravel(), lum[:, :12].ravel(), lum[:, -12:].ravel()])
    border = float(edge.std() < 0.02 and edge.mean() > 0.3)
    g = np.asarray(img.convert("L").filter(ImageFilter.FIND_EDGES)).astype(np.float32)
    crisp = float(g[lum > 0.5].mean() / 255) if (lum > 0.5).any() else 0.0
    return dark, neon, border, crisp

rows = {}
for r in log:
    img = Image.open(OUT / "candidates" / r["file"])
    dark, neon, border, crisp = stats(img)
    cs = clip_score(img, r["view"])
    score = cs + 0.6 * (1 - abs(dark - 0.7) / 0.7) + (0.3 if 0.005 < neon < 0.12 else 0) + 0.5 * crisp - border
    r.update(clip=round(cs, 3), dark=round(dark, 2), neon=round(neon, 3), crisp=round(crisp, 3),
             border=border, score=round(score, 3))
    k = (r["view"], r["slug"])
    if k not in rows or score > rows[k]["score"]:
        rows[k] = r
sub = {"iso": "iso", "side": "side", "room": "interiors"}
for (view, slug), r in rows.items():
    Image.open(OUT / "candidates" / r["file"]).save(OUT / sub[view] / f"{slug}.png")
    r["pass"] = bool(r["clip"] >= 0.35 and 0.45 <= r["dark"] <= 0.9 and not r["border"])
(OUT / "scores.json").write_text(json.dumps(log, indent=2))

def sheet(view, name):
    items = [(s, r) for (v, s), r in rows.items() if v == view]
    if not items: return
    tw, th, cols = 384, 384 if view != "side" else 299, 3
    rws = -(-len(items) // cols)
    S = Image.new("RGB", (cols * tw, rws * (th + 24)), (10, 12, 24))
    d = ImageDraw.Draw(S)
    for i, (s, r) in enumerate(items):
        x, y = (i % cols) * tw, (i // cols) * (th + 24)
        S.paste(Image.open(OUT / sub[view] / f"{s}.png").resize((tw, th)), (x, y + 24))
        d.text((x + 6, y + 6), f"{s} c{r['cand']} sc {r['score']} {'PASS' if r['pass'] else 'FAIL'}", fill=(230, 230, 240))
    S.save(OUT / name)
sheet("iso", "contact_iso.png"); sheet("side", "contact_side.png"); sheet("room", "contact_interiors.png")

TOTAL = round(time.time() - T_START)
L = ["# buildings_v1 review", "",
     f"Model: SDXL base 1.0 + fp16-fix VAE. Style refs: approved v3 tiles via {MODE} "
     f"({'scale' if MODE == 'ip_adapter' else 'strength'} 0.5). 2 candidates per view, best kept by auto-score.",
     f"GPU time: generation {GEN_SECONDS // 60} min, total {TOTAL // 60} min (Kaggle T4).", "",
     "Pass rule (auto): CLIP look/camera match >= 0.35, dark share 0.45-0.9, no border. Owner eye check still needed.", "",
     "| View | Building | Pick | Score | CLIP | Dark | Neon | Result |", "|---|---|---|---|---|---|---|---|"]
for (view, slug), r in sorted(rows.items()):
    L.append(f"| {view} | {slug} | c{r['cand']} | {r['score']} | {r['clip']} | {r['dark']} | {r['neon']} | {'pass' if r['pass'] else 'fail'} |")
n_pass = sum(r["pass"] for r in rows.values())
L += ["", f"Views: {len(rows)} of {len(JOBS)}. Auto-pass: {n_pass}. Fail: {len(rows) - n_pass}.",
      "Files: iso/, side/, interiors/ (picks), candidates/ (all), contact_*.png, scores.json, summary.json."]
(OUT / "REVIEW.md").write_text("\\n".join(L), encoding="utf-8")
print("\\n".join(L))
''')

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "nvidiaTeslaT4", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}
OUT_DIR.mkdir(exist_ok=True)
(OUT_DIR / NB_NAME).write_text(json.dumps(nb, indent=1), encoding="utf-8")
user = sys.argv[1] if len(sys.argv) > 1 else "YOUR_KAGGLE_USERNAME"
meta = {"id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB_NAME, "language": "python",
        "kernel_type": "notebook", "is_private": True, "enable_gpu": True, "enable_internet": True,
        "machine_shape": "NvidiaTeslaT4", "dataset_sources": [], "competition_sources": [], "kernel_sources": []}
(OUT_DIR / "kernel-metadata.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
print("wrote", OUT_DIR / NB_NAME, "id", meta["id"])
