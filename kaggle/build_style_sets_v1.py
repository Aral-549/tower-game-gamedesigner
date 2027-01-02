"""Kaggle run snowy-style-sets-v1: remake all 37 snowy-city pictures in 3 styles.

Contract: contracts/style_sets_v1.md
Styles: ink (dip-pen ink + gouache), anime (anime film background), arcade (16-bit pixel art).
Each output: 2560x1440 full-bleed scene, same folder + file name as the source.
Sheets (houses, people, props, vehicles) become full street scenes.
Coherence locks per style: one anchor picture (the workshop) as IP-Adapter ref,
same prompt tail, steps, CFG, strength rule and seed rule; arcade shares one palette.

Run:
  python build_style_sets_v1.py data <src_dir> <out_dir>   # dataset folder for Kaggle
  python build_style_sets_v1.py nb <kaggle_user>           # notebook + kernel metadata
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).parent
OUT_DIR = HERE / "style_sets_v1"
SLUG, NB, DATA = "snowy-style-sets-v1", "snowy_style_sets_v1.ipynb", "snowy-src-v1"

# kind: room = keep layout, scene = keep layout, sheet = invent a full street scene around the objects
BORO = {
    "AM": ("amber_midtown", "Amber Midtown, a warm rich district of clean curved ivory towers and amber lights"),
    "DQ": ("dead_queens_frozen_bay", "Dead Queens by the frozen bay, old lighthouses, boat hulls and fishing huts"),
    "RB": ("rust_brooklyn", "Rust Brooklyn, a poor district of rusted metal shacks, chimneys and stair towers"),
    "SS": ("steam_seam", "the Steam Seam, an industrial district of stacked pipes, vents and steam"),
    "UT": ("upper_terraces", "the Upper Terraces, rich cliffside domes with gardens and bridges"),
}
JOBS = [
    ("00_references/master_style_boys_workshop.jpg", "room",
     "a boy's cozy engineer workshop room with a holographic desk, tools on the wall, a bunk bed, a stove, big windows on a snowy spire city"),
    ("00_references/animation_ref_neon_market_corner.jpg", "scene",
     "a dark night street corner of a neon market, small shops with pink and cyan neon, snow on the ground"),
]
for code, (folder, desc) in BORO.items():
    JOBS.append((f"01_boroughs/{folder}/exteriors_{code}_R1_R2_R3.jpg", "sheet",
                 f"three different homes standing side by side along a snowy street in {desc}, sidewalks, lamps, snow drifts"))
    rooms = ["R1", "R2", "R3"] if code != "UT" else ["R2", "R3"]
    for r in rooms:
        JOBS.append((f"01_boroughs/{folder}/interior_{code}_{r}.jpg", "room",
                     f"a walkable single-floor home interior in {desc}, furniture, warm lamp light, big windows on snow"))
JOBS.append(("01_boroughs/upper_terraces/interior_mothers_quarters_hero.jpg", "room",
             "a calm clean bedroom suite of a rich mother, bed, armchair, plants, tall windows on a snowy spire city"))
INFRA = "02_infrastructure_and_vehicles/"
JOBS += [
    (INFRA + "aero_skiff_cockpit_interior.jpg", "scene", "inside the cockpit of a flying car (aero-skiff), seats, dials, a snowy city below"),
    (INFRA + "aero_skiff_sky_dock.jpg", "sheet", "a sky-dock landing tower with a round landing pad on a snowy plaza, a flying car parked"),
    (INFRA + "aero_skiff_variants.jpg", "sheet", "four different hover flying cars parked on a snowy city street"),
    (INFRA + "business_tower_exteriors.jpg", "sheet", "two tall business towers on a snowy downtown plaza, entrances lit amber"),
    (INFRA + "business_tower_lobby.jpg", "room", "a business tower lobby, reception desk, security scanner gate, elevators, plants"),
    (INFRA + "business_tower_upper_office.jpg", "room", "an upper office floor, desks with holographic screens, big windows on snowy spires"),
    (INFRA + "heat_wall_checkpoint.jpg", "sheet", "a huge heat wall with a guarded checkpoint gate across a snowy road, steam vents"),
    (INFRA + "street_props_sheet.jpg", "sheet", "a snowy street corner with a curved street lamp, a brazier, a food stall, a kiosk screen, lockers and a bench"),
]
LAND = "03_story_landmarks_and_hero_rooms/"
JOBS += [
    (LAND + "prosthetic_chop_shop_interior.jpg", "room", "a cold prosthetic limb chop-shop, surgery chair, a glass case of robot arms, tiled floor"),
    (LAND + "tower_clean_exterior.jpg", "scene", "a giant black monolith tower rising from an icy plain, a glowing vertical door slit, blizzard"),
    (LAND + "tower_floor1_white_infinite_space.jpg", "scene", "an endless white void with a small dark door shape far away, soft white fog, bright and empty"),
    (LAND + "warm_city_robot_repair_bay_interior.jpg", "room", "a clean robot repair bay, two robot pods, tool racks, warm lights"),
]
CHAR = "04_characters_and_drones/"
JOBS += [
    (CHAR + "lower_city_npcs_sheet.jpg", "sheet", "five poor lower-city people in heavy winter coats standing in a snowy rusty street"),
    (CHAR + "protagonist_and_moth_sheet.jpg", "sheet", "a young man with messy dark hair and a robot arm in a dark parka, with a small moth drone flying near him, on a snowy street"),
    (CHAR + "warm_city_npcs_and_robots_sheet.jpg", "sheet", "rich warm-city people in long coats, a white humanoid robot and a round drone on a clean snowy plaza"),
]
assert len(JOBS) == 37, len(JOBS)


def make_data(src, out):
    src, out = Path(src), Path(out)
    for rel, _, _ in JOBS:
        (out / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(src / rel, out / rel)
    for f in ("MANIFEST.md", "WORLD_MAP_GRAPH.json"):
        shutil.copy(src / f, out / f)
    (out / "dataset-metadata.json").write_text(json.dumps(
        {"title": DATA, "id": f"{sys.argv[4] if len(sys.argv) > 4 else 'sreebhatia'}/{DATA}",
         "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    print("data ready", out, len(JOBS))


CORE = r'''
import json, time, glob, traceback, shutil
from pathlib import Path
import cv2, numpy as np, torch
from PIL import Image, ImageDraw
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetImg2ImgPipeline,
                       DPMSolverMultistepScheduler)
from transformers import CLIPModel, CLIPProcessor
assert torch.cuda.is_available(), "No GPU"
T0 = time.time(); LIMIT = 10.5 * 3600
import zipfile
_root = Path(glob.glob("/kaggle/input/**/MANIFEST.md", recursive=True)[0]).parent
SRC = Path("/kaggle/working/src")
shutil.copytree(_root, SRC, dirs_exist_ok=True)
for z in SRC.glob("*.zip"):           # dataset folders may arrive zipped
    zipfile.ZipFile(z).extractall(SRC / z.stem if not (SRC / z.stem).exists() else SRC / z.stem)
_miss = [j[0] for j in JOBS if not (SRC / j[0]).exists()]
if _miss:                              # last resort: find by file name anywhere
    _by = {p.name: p for p in SRC.rglob("*.jpg")}
    for rel in _miss:
        (SRC / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(_by[Path(rel).name], SRC / rel)
print("stage=src ok", len(JOBS), "files", flush=True)
OUT = Path("/kaggle/working/out"); OUT.mkdir(parents=True, exist_ok=True)
GW, GH = 1344, 768          # paint size (SDXL bucket, 16:9)
FW, FH = 2560, 1440         # final 2K size
PX = 5                      # arcade: 512x288 pixel grid
print("stage=load_models", flush=True)
cn = ControlNetModel.from_pretrained("diffusers/controlnet-canny-sdxl-1.0", torch_dtype=torch.float16)
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetImg2ImgPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()
cm = CLIPModel.from_pretrained("openai/clip-vit-large-patch14", torch_dtype=torch.float16).cuda().eval()
cp = CLIPProcessor.from_pretrained("openai/clip-vit-large-patch14")
@torch.no_grad()
def emb(img):
    x = cp(images=img, return_tensors="pt")["pixel_values"].cuda().half()
    e = cm.visual_projection(cm.vision_model(pixel_values=x).pooler_output)
    return torch.nn.functional.normalize(e.float(), dim=-1)
# 4x upscaler (Real-ESRGAN); falls back to Lanczos if it cannot load.
UP = None
try:
    import subprocess, sys
    subprocess.run([sys.executable, "-m", "pip", "-q", "install", "spandrel"], check=True)
    import spandrel, urllib.request
    urllib.request.urlretrieve("https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth", "/kaggle/working/esr.pth")
    UP = spandrel.ModelLoader().load_from_file("/kaggle/working/esr.pth").model.cuda().eval().half()
    print("stage=upscaler ok", flush=True)
except Exception as e:
    print("stage=upscaler fallback lanczos", e, flush=True)
@torch.no_grad()
def upscale(img):
    if UP is None:
        return img.resize((FW, FH), Image.LANCZOS)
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
    return Image.fromarray(a).resize((FW, FH), Image.LANCZOS)
def canny(img):
    e = cv2.Canny(np.asarray(img.convert("L")), 50, 140)
    return Image.fromarray(np.stack([e] * 3, -1))
def paper_to_ground(img):
    """Sheets: blank cream paper -> soft snowy ground + sky gradient, so the scene fills the frame."""
    a = np.asarray(img).astype(np.float32)
    paper = (a.min(-1) > 200) & (a.max(-1) - a.min(-1) < 40)
    h = a.shape[0]
    grad = np.linspace(0, 1, h)[:, None, None]
    sky = np.array([150, 165, 185.0]) * (1 - grad) + np.array([225, 230, 238.0]) * grad
    a[paper] = np.broadcast_to(sky, a.shape)[paper]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))
'''

STYLES = r'''
STYLES = {
  "ink": dict(
    tail=" Hand-drawn dip-pen ink lines and matte opaque gouache on cold-press watercolor paper texture, "
         "storybook illustration, cohesive muted palette of snow blue, warm amber and rust, soft shading.",
    neg="photo, 3d render, glossy, anime, pixel art, neon overload, blurry, text, letters, watermark, border, frame, blank background"),
  "anime": dict(
    tail=" Anime film background art, clean thin lineart, cel shading with soft gradients, painted sky, "
         "crisp light, vivid but cohesive palette of icy blue, warm amber and pink lights, high detail.",
    neg="photo, 3d render, realistic, ink wash, paper texture, pixel art, blurry, deformed, text, letters, watermark, border, frame, blank background"),
  "arcade": dict(
    tail=" 16-bit arcade video game pixel art, crisp hard pixels, limited palette, bold dark outlines, "
         "dithered shading, retro SNES era game screen, cohesive palette of ice blue, purple and amber.",
    neg="photo, 3d render, realistic, smooth gradients, blurry, painterly, ink, text, letters, watermark, border, frame, blank background, HUD, UI"),
}
HEAD = {"room": "Isometric cutaway view of ", "scene": "Full screen game scene of ",
        "sheet": "Full screen isometric game scene, a complete environment filling the whole frame: "}
SET = {"room": dict(strength=0.72, cn=0.55), "scene": dict(strength=0.72, cn=0.5),
       "sheet": dict(strength=0.9, cn=0.35)}
ARCADE_PAL = None
def pixelate(img):
    global ARCADE_PAL
    small = img.resize((FW // PX, FH // PX), Image.BOX)
    if ARCADE_PAL is None:
        ARCADE_PAL = small.quantize(48, method=Image.Quantize.MEDIANCUT)
    q = small.quantize(palette=ARCADE_PAL, dither=Image.Dither.NONE).convert("RGB")
    return q.resize((FW, FH), Image.NEAREST)
'''

RUN = r'''
ANCHOR = {}
log = []
def paint(style, job, tr, idx):
    rel, kind, subj = job
    st, k = STYLES[style], SET[kind]
    src = Image.open(SRC / rel).convert("RGB").resize((GW, GH), Image.LANCZOS)
    init = paper_to_ground(src) if kind == "sheet" else src
    anchor = ANCHOR.get(style)
    pipe.set_ip_adapter_scale(0.0 if anchor is None else 0.4)
    seed = 50000 + 1000 * tr + 37 * idx + {"ink": 1, "anime": 2, "arcade": 3}[style]
    img = pipe(prompt=HEAD[kind] + subj + "." + st["tail"] + " Snowy cyberpunk tower city world.",
               negative_prompt=st["neg"], image=init, control_image=canny(src),
               ip_adapter_image=anchor if anchor is not None else src,
               strength=k["strength"], controlnet_conditioning_scale=k["cn"], num_inference_steps=32,
               guidance_scale=6.5, width=GW, height=GH,
               generator=torch.Generator("cpu").manual_seed(seed)).images[0]
    if style == "ink" or style == "anime":
        big = upscale(img)
    else:
        big = pixelate(img)
    if anchor is None and tr == 1:
        ANCHOR[style] = img
    sim = float((emb(img) @ emb(ANCHOR[style]).T).item()) if style in ANCHOR else 1.0
    return big, {"seed": seed, "sim_to_anchor": round(sim, 4)}
for tr in (1, 2):
    for style in STYLES:
        for idx, job in enumerate(JOBS):
            if time.time() - T0 > LIMIT:
                break
            rel = job[0]
            dst = OUT / style / ("" if tr == 1 else "_try2") / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            t = time.time()
            try:
                big, rec = paint(style, job, tr, idx)
                assert big.size == (FW, FH)
                big.save(dst, quality=93)
                log.append(dict(style=style, tr=tr, file=rel, kind=job[1], ok=True, secs=round(time.time() - t), **rec))
            except Exception as e:
                traceback.print_exc()
                log.append(dict(style=style, tr=tr, file=rel, kind=job[1], ok=False, err=str(e)[:300]))
            (OUT / "summary.json").write_text(json.dumps(log, indent=1))
            print(f"stage=paint try={tr} style={style} {idx} {rel} {log[-1].get('secs')} total={round(time.time()-T0)}", flush=True)
print("stage=paint done", sum(r["ok"] for r in log), "ok of", len(log), flush=True)
'''

SHEETS = r'''
for style in STYLES:
    for f in ("MANIFEST.md", "WORLD_MAP_GRAPH.json"):
        shutil.copy(SRC / f, OUT / style / f)
    for sub, name in (("", "contact.jpg"), ("_try2", "contact_try2.jpg")):
        picks = [OUT / style / sub / j[0] for j in JOBS if (OUT / style / sub / j[0]).exists()]
        if not picks:
            continue
        cols, cw, ch = 6, 320, 200
        sheet = Image.new("RGB", (cols * cw, ((len(picks) + cols - 1) // cols) * ch), (12, 12, 20))
        d = ImageDraw.Draw(sheet)
        for k, p in enumerate(picks):
            im = Image.open(p).convert("RGB"); im.thumbnail((cw - 4, ch - 20))
            x, y = (k % cols) * cw + 2, (k // cols) * ch + 2
            sheet.paste(im, (x, y)); d.text((x, y + ch - 18), p.name[:44], fill=(220, 220, 220))
        sheet.save(OUT / style / name, quality=88)
shutil.rmtree(SRC, ignore_errors=True)
Path("/kaggle/working/esr.pth").unlink(missing_ok=True)
print("stage=sheets done", round(time.time() - T0), flush=True)
'''


def write_notebook(user):
    cells = []

    def code(t):
        cells.append({"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")})

    code("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless")
    code("JOBS = " + json.dumps(JOBS, indent=0))
    code(CORE)
    code(STYLES)
    code(RUN)
    code(SHEETS)
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [f"{user}/{DATA}"], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB, len(JOBS), "jobs x 3 styles x 2 tries")


if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(sys.argv[2], sys.argv[3])
    else:
        write_notebook(sys.argv[2])
