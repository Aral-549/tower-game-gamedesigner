"""Kaggle run city-facades-v4: one unique painted front for EVERY street face
of EVERY building on the floor-1 map, all in ONE locked style.

Two problems this fixes:
  1. v3 reused 9 sheets, so every street looked the same.
  2. Paintings did not match the 3D boxes: painted windows, neon, curved and
     flat parts landed in the wrong places ("amalgamation").
     Now Godot renders each real 3D front first (tools/render_fronts.gd). The
     painter paints OVER that render: ControlNet (canny edges) holds every
     window, sign, ledge and door where the 3D ones are.

What each building is (shop, wall, upper-floor parts, neon, tags) lives in ONE
sheet the owner can edit:
    prototype/city_walk_godot/data/buildings_sheet.csv
First run writes it; later runs read it. Edit a row, run again.

Consistency locks (same for every picture): one style ref (buildings_v1
side/noodle_corner, the owner's best), same model, ControlNet, IP-Adapter
scale, strength, steps, CFG, style text and seed rule. Weak pictures (far from
the style ref, or too bright / too dark) are redone once with a new seed.

Run:
  python build_facades_v4.py sheet <buildings.json>          # write the sheet
  python build_facades_v4.py nb <kaggle_user> <style_ref.png>  # notebook from the sheet
The Godot fronts go to Kaggle as dataset <user>/city-fronts-v4.
"""
import base64
import csv
import io
import json
import random
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
ROOT = HERE.parent
SHEET = ROOT / "prototype" / "city_walk_godot" / "data" / "buildings_sheet.csv"
OUT_DIR = HERE / "facades_v4"
SLUG, NB = "city-facades-v4", "city_facades_v4.ipynb"
GROUND_H, FLOOR_H = 3.8, 3.2

SHOPS = ["noodle bar", "ramen counter", "cyber limb repair shop", "pawn shop behind wire mesh", "tiny tea house",
         "late night pharmacy", "coin arcade", "laundromat", "tailor shop", "fish stall", "electronics stall",
         "dumpling shop", "dim bar", "karaoke box", "back street clinic", "e-bike repair garage", "print shop",
         "barber shop", "herb shop", "flower stall", "butcher", "phone repair booth", "vending machine wall",
         "capsule hotel entrance", "pachinko hall", "convenience store", "bakery", "tattoo parlor",
         "noodle factory loading door", "used book stall", "spare parts shop", "soup kitchen", "lantern shop",
         "shoe repair booth", "game cafe", "fortune teller booth", "key cutting booth", "rice shop",
         "battery swap station", "closed shop with rusted shutter"]
MATERIALS = ["concrete", "brick", "tile", "metal", "plaster", "green tile", "steel panel", "wood", "concrete block",
             "soot brick"]
MAT_TEXT = {"concrete": "stained grey concrete", "brick": "dark red brick", "tile": "cracked white tile cladding",
            "metal": "rusted corrugated metal", "plaster": "flaking painted plaster", "green tile": "old green ceramic tiles",
            "steel panel": "dented steel panels", "wood": "weathered wooden boards",
            "concrete block": "patched concrete blocks", "soot brick": "soot-dark brick with concrete bands"}
TAG_MAT = {"brick": "concrete", "soot brick": "concrete", "plaster": "concrete", "concrete block": "concrete",
           "tile": "concrete", "green tile": "concrete", "metal": "metal", "steel panel": "metal", "wood": "wood",
           "concrete": "concrete"}
UPPER = ["laundry balconies", "fire stair", "air conditioners", "bay windows", "window cages", "plant pots",
         "satellite dishes", "blade sign", "billboard frame", "pipe runs", "sagging cables", "roof water tanks",
         "boarded windows", "roof shack", "drying fish lines", "neon ring sign"]
NEON = {"pink neon": "magenta, pink", "amber stall": "amber, pink", "alley": "dim pink, dim cyan",
        "shop": "cyan, pink", "gap": "one dim tube", "": "magenta, cyan"}
COLS = ["id", "kind", "floors", "width_m", "depth_m", "height_m", "zone", "district", "material", "shop",
        "upper_1", "upper_2", "neon", "light_response", "interactive", "layer", "paint_z", "paint_x", "notes"]


def write_sheet(bjson):
    blds = json.loads(Path(bjson).read_text())
    used, rows = set(), []
    for b in blds:
        stage = b["stage"] or b["h"] < GROUND_H + 1.0
        floors = 1 if stage else max(1, round((b["h"] - 0.6 - GROUND_H) / FLOOR_H) + 1)
        r = random.Random(7000 + b["id"])
        for _ in range(300):
            shop, mat = r.choice(SHOPS), r.choice(MATERIALS)
            ups = sorted(r.sample(UPPER, 2)) if floors > 1 else ["", ""]
            if (shop, mat, tuple(ups)) not in used:
                used.add((shop, mat, tuple(ups)))
                break
        if b["place"] == "noodle":
            shop, mat = "noodle bar (Noodle Corner)", "brick"
        rows.append({"id": b["id"], "kind": "stage" if stage else "tall", "floors": floors,
                     "width_m": round(b["w"], 1), "depth_m": round(b["d"], 1), "height_m": round(b["h"], 1),
                     "zone": b["zone"], "district": "neon_market", "material": mat, "shop": shop,
                     "upper_1": ups[0], "upper_2": ups[1], "neon": NEON.get(b["zone"], NEON[""]),
                     "light_response": "emissive" if b["place"] else "bounce",
                     "interactive": "enter" if b["place"] else "false", "layer": "MG_",
                     "paint_z": "yes", "paint_x": "yes", "notes": ""})
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    with SHEET.open("w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=COLS)
        w.writeheader()
        w.writerows(rows)
    print("wrote", SHEET, len(rows), "buildings,", len(used), "unique mixes")


def describe(row):
    mat = MAT_TEXT.get(row["material"], row["material"])
    if int(row["floors"]) > 1:
        ups = " and ".join(u for u in (row["upper_1"], row["upper_2"]) if u)
        s = f"A {row['floors']}-floor old building of {mat}. Ground floor: a {row['shop']}."
        if ups:
            s += f" Upper floors with {ups}."
    else:
        s = f"A one-floor shop front of {mat}: a {row['shop']}, awning, sign box."
    return s + f" Neon: {row['neon']}." + (f" {row['notes']}" if row["notes"] else "")


def write_notebook(user, ref):
    with SHEET.open() as f:
        rows = list(csv.DictReader(f))
    jobs = []
    for row in rows:
        for face in ("z", "x"):
            if row[f"paint_{face}"].strip().lower() == "yes":
                jobs.append({"id": int(row["id"]), "face": face, "desc": describe(row)})
    buf = io.BytesIO()
    Image.open(ref).convert("RGB").resize((448, 448)).save(buf, "JPEG", quality=85)
    ref_b64 = base64.b64encode(buf.getvalue()).decode()
    cells = []

    def code(t):
        cells.append({"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")})

    code("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless")
    code("JOBS = " + json.dumps(jobs) + "\nREF_B64 = " + json.dumps(ref_b64))
    code('''
import base64, io, json, math, time, glob
from pathlib import Path
import cv2, numpy as np, torch
from PIL import Image
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetImg2ImgPipeline,
                       DPMSolverMultistepScheduler)
from transformers import CLIPModel, CLIPProcessor
assert torch.cuda.is_available(), "No GPU"
T0 = time.time(); LIMIT = 8.5 * 3600
FRONTS = Path(glob.glob("/kaggle/input/**/fronts.json", recursive=True)[0]).parent
OUT = Path("/kaggle/working/facades"); (OUT / "cand").mkdir(parents=True, exist_ok=True)
REF = Image.open(io.BytesIO(base64.b64decode(REF_B64))).convert("RGB")
cn = ControlNetModel.from_pretrained("diffusers/controlnet-canny-sdxl-1.0", torch_dtype=torch.float16)
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetImg2ImgPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.55)
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()
cm = CLIPModel.from_pretrained("openai/clip-vit-large-patch14", torch_dtype=torch.float16).cuda().eval()
cp = CLIPProcessor.from_pretrained("openai/clip-vit-large-patch14")
@torch.no_grad()
def emb(img):
    x = cp(images=img, return_tensors="pt")["pixel_values"].cuda().half()
    e = cm.visual_projection(cm.vision_model(pixel_values=x).pooler_output)
    return torch.nn.functional.normalize(e.float(), dim=-1)
REF_E = emb(REF)
RES = [(1536, 640), (1344, 768), (1216, 832), (1024, 1024), (832, 1216), (768, 1344), (640, 1536)]
def fit(img):
    a = img.width / img.height
    return min(RES, key=lambda s: abs(math.log(s[0] / s[1]) - math.log(a)))
def canny(img):
    e = cv2.Canny(np.asarray(img.convert("L")), 40, 120)
    return Image.fromarray(np.stack([e] * 3, -1))
def dark_share(img):
    return float((np.asarray(img.convert("L")).astype(np.float32) / 255 < 0.15).mean())
''')
    code('''
STYLE = (" Very dark low-key night, about 70 percent near-black. Grounded hand-painted 2D illustration of a "
         "believable cyberpunk city, real-world scale, weathered materials, grime, rain stains. Thin dark ink outlines, "
         "subtle light brush texture, clean readable shapes. Lit windows and neon signs crisp and clean, tight soft "
         "glow, no color bleeding. Deep navy, indigo and violet shadows. Made-up glyphs only, no readable text.")
HEAD = "Flat straight-on front view of one building facade, orthographic, the facade fills the frame. "
NEG = ("perspective, tilted, angled view, sky, street, people, photo, 3d render, glossy, anime, manga, cartoon, chibi, "
       "toy, pastel, bright, daylight, blurry, smeared, heavy brush, text, letters, logo, watermark, frame, border, paper")
def paint(j, seed):
    src = Image.open(FRONTS / f"front_{j['id']:03d}_{j['face']}.png").convert("RGB")
    W, H = fit(src)
    init = src.resize((W, H), Image.LANCZOS)
    img = pipe(prompt=HEAD + j["desc"] + STYLE, negative_prompt=NEG, image=init, control_image=canny(init),
               ip_adapter_image=REF, strength=0.78, controlnet_conditioning_scale=0.7, num_inference_steps=28,
               guidance_scale=6.5, width=W, height=H, generator=torch.Generator("cpu").manual_seed(seed)).images[0]
    img = img.resize(src.size, Image.LANCZOS)
    sim, dk = float((emb(img) @ REF_E.T).item()), dark_share(img)
    return img, {"sim": round(sim, 4), "dark": round(dk, 3),
                 "score": round(sim - 0.6 * max(0, 0.45 - dk) - 0.6 * max(0, dk - 0.88), 4)}
log = []
for i, j in enumerate(JOBS):
    if time.time() - T0 > LIMIT:
        print("time limit, stop at", i); break
    name = f"f{j['id']:03d}_{j['face']}.png"
    img, rec = paint(j, 61000 + 10 * j["id"] + (j["face"] == "x"))
    img.save(OUT / name)
    log.append(dict(j, file=name, seed_try=0, **rec))
    (OUT / "summary.json").write_text(json.dumps(log, indent=1))
    print(i, name, rec, round(time.time() - T0), flush=True)
# Redo the weakest once (same locks, new seed), keep the better one.
sims = sorted(r["score"] for r in log)
cut = sims[len(sims) // 2] - 0.05 if sims else 0
for r in log:
    if time.time() - T0 > LIMIT:
        break
    if r["score"] < cut or not (0.45 <= r["dark"] <= 0.88):
        img, rec = paint(r, 71000 + 10 * r["id"] + (r["face"] == "x"))
        if rec["score"] > r["score"]:
            Image.open(OUT / r["file"]).save(OUT / "cand" / r["file"])
            img.save(OUT / r["file"]); r.update(rec, seed_try=1)
        print("redo", r["file"], rec, flush=True)
(OUT / "summary.json").write_text(json.dumps(log, indent=1))
''')
    code('''
picks = sorted(OUT.glob("f*_z.png"))
cols, cw, ch = 8, 256, 192
sheet = Image.new("RGB", (cols * cw, ((len(picks) + cols - 1) // cols) * ch), (10, 10, 20))
for k, p in enumerate(picks):
    im = Image.open(p).convert("RGB"); im.thumbnail((cw - 4, ch - 4))
    sheet.paste(im, ((k % cols) * cw + 2, (k // cols) * ch + 2))
sheet.save(OUT / "contact_z.png")
print("done", len(log), round(time.time() - T0))
''')
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [f"{user}/city-fronts-v4"], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB, len(jobs), "fronts")


if __name__ == "__main__":
    if sys.argv[1] == "sheet":
        write_sheet(sys.argv[2])
    else:
        write_notebook(sys.argv[2], sys.argv[3])
