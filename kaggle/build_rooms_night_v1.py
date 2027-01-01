"""Kaggle run snowy-rooms-night-test-v1 / snowy-rooms-night-v1: rooms repainted in the street style, glass left dark.
Contract: contracts/rooms_night_v1.md

Each room is first graded to night, its glass filled with plain dark blue, then painted over with SDXL (edge ControlNet
keeps every wall and table in place) and the street painting as style guide (style layer only, so no houses appear indoors).

Run:  python build_rooms_night_v1.py data <out_dir> <user>
      python build_rooms_night_v1.py test <user>      6 rooms, 3 strengths, contact.jpg
      python build_rooms_night_v1.py full <user> <strength>
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).parent
GAME = HERE.parent / "prototype/snowy_anime_godot"
DATA = "snowy-rooms-night-v1"
B, L = "01_boroughs/", "03_story_landmarks_and_hero_rooms/"
ROOMS = {
    "00_references/master_style_boys_workshop.jpg": "cramped rusty tinkerer workshop, wooden workbench, robot arm, glowing orange radiator, bunk bed",
    B + "rust_brooklyn/interior_RB_R1.jpg": "poor corrugated tin shack bedroom, patched bed, glowing coil heater, worn rug",
    B + "rust_brooklyn/interior_RB_R2.jpg": "poor rusty tin kitchen, old table and chairs, iron barrel stove glowing",
    B + "rust_brooklyn/interior_RB_R3.jpg": "worn tenement flat, checkered floor, bunk beds, sink, coil heater, old armchair",
    L + "prosthetic_chop_shop_interior.jpg": "back alley prosthetic clinic, surgery chair, lamp, glass cabinet of robot hands",
    B + "steam_seam/interior_SS_R1.jpg": "industrial pipe worker cabin, round steel walls, computer desk, copper pipes, radiator",
    B + "steam_seam/interior_SS_R2.jpg": "two level industrial loft, kitchen below, sofa above, steel stairs, pipes",
    B + "steam_seam/interior_SS_R3.jpg": "dark machine workshop, desk with hologram, glowing furnace grates in the floor, bunk",
    B + "amber_midtown/interior_AM_R1.jpg": "elegant apartment, curved sofa, wooden kitchen counter, plants, polished floor",
    B + "amber_midtown/interior_AM_R2.jpg": "winter garden dining room, trees with lanterns, oval table, wooden floor",
    B + "amber_midtown/interior_AM_R3.jpg": "comfortable captain bedroom, desk, orange bed, armchairs, tiled floor",
    L + "warm_city_robot_repair_bay_interior.jpg": "clean robot repair bay, two repair pods, tool rack, control panel",
    "02_infrastructure_and_vehicles/business_tower_lobby.jpg": "business tower lobby, reception desk, security gate, plants, red benches",
    "02_infrastructure_and_vehicles/business_tower_upper_office.jpg": "business tower office, curved desks, blue screens, kitchen shelf",
    B + "upper_terraces/interior_mothers_quarters_hero.jpg": "quiet sick room, hospital bed with pink blanket, armchair, flowers",
    B + "upper_terraces/interior_UT_R2.jpg": "stone house living room, bookshelves, small fireplace, two armchairs",
    B + "upper_terraces/interior_UT_R3.jpg": "observatory salon, ice fountain, red leather sofa, slate floor",
    B + "dead_queens_frozen_bay/interior_DQ_R1.jpg": "fisherman cabin, round portholes, bunk beds, small iron stove, desk",
    B + "dead_queens_frozen_bay/interior_DQ_R2.jpg": "harbour mess room, green table, stools, coil heater, hanging coats",
    B + "dead_queens_frozen_bay/interior_DQ_R3.jpg": "ship captain cabin, desk with screen, lantern stove, bed, steel floor",
}
TEST = [0, 1, 8, 12, 16, 17]
REFS = ["cell_08_08.jpg", "cell_07_08.jpg", "cell_09_08.jpg"]

CODE = r'''
import glob, json, time
from pathlib import Path
import cv2, numpy as np, torch
from PIL import Image
from diffusers import (AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetImg2ImgPipeline,
                       DPMSolverMultistepScheduler)
assert torch.cuda.is_available()
T0 = time.time()
SRC = Path(glob.glob("/kaggle/input/**/rooms.json", recursive=True)[0]).parent
OUT = Path("/kaggle/working/rooms"); OUT.mkdir(parents=True, exist_ok=True)
ROOMS = json.loads((SRC / "rooms.json").read_text())
W, H = 1344, 768
REF = [Image.open(p).convert("RGB") for p in sorted((SRC / "refs").glob("*.jpg"))]
P2 = ("painterly anime game background, thin ink lines, deep blue winter night, teal shadows, warm orange light pools, "
      "pink and cyan neon glow on the walls, rust and grime, detailed")
NEG = ("daylight, sunlight, bright white walls, beige paper background, people, text, watermark, snow indoors, "
       "blurry, flat colors, 3d render, photo")
def p1(t): return t + ", cutaway room interior at night, isometric view from above, dim warm lamps, dark windows, black background"
cn = ControlNetModel.from_pretrained("diffusers/controlnet-canny-sdxl-1.0", torch_dtype=torch.float16, variant="fp16")
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetImg2ImgPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
for text in [P2, NEG] + [p1(t) for t in ROOMS.values()]:
    n = len(pipe.tokenizer(text).input_ids)
    assert n <= 77, f"{n} tokens, the end would be cut off: {text}"
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale({"up": {"block_0": [0.0, 1.0, 0.0]}})        # style layer only: no houses indoors
pipe.enable_model_cpu_offload()
print("stage=models", round(time.time() - T0), flush=True)
def name(f): return f.replace("/", "__")[:-4]
def prepare(f):
    """(night version with plain dark glass, edges)"""
    a = np.asarray(Image.open(SRC / "src" / (name(f) + ".jpg")).convert("RGB").resize((W, H), Image.LANCZOS)).astype(np.float32) / 255
    g = np.asarray(Image.open(SRC / "glass" / (name(f) + ".png")).convert("L").resize((W, H))).astype(np.float32)[..., None] / 255
    lum = a @ np.array([0.3, 0.59, 0.11], np.float32)
    warm = np.clip((a[..., 0] - a[..., 2] - 0.25) * 3, 0, 1) * np.clip((lum - 0.45) * 4, 0, 1)      # lamps stay lit
    bright = float(np.median(lum))
    k = np.interp(bright, [0.2, 0.7], [0.95, 0.42])                                                     # bright rooms go down most
    night = (a ** np.interp(bright, [0.2, 0.7], [1.0, 1.5])) * k * np.array([0.80, 0.94, 1.14], np.float32)
    n = night * (1 - warm[..., None]) + a * warm[..., None]
    n = n * (1 - g) + np.array([0.05, 0.10, 0.17], np.float32) * g
    gray = cv2.cvtColor((a * 255).astype(np.uint8), cv2.COLOR_RGB2GRAY)
    e = cv2.Canny(cv2.GaussianBlur(gray, (0, 0), 1.0), 60, 150)
    e[cv2.erode(g[..., 0], np.ones((9, 9))) > 0.5] = 0                                                   # nothing drawn in the glass
    return Image.fromarray((n.clip(0, 1) * 255).astype(np.uint8)), Image.fromarray(np.stack([e] * 3, -1))
def paint(f, text, strength, seed):
    img, edge = prepare(f)
    return pipe(prompt=p1(text), prompt_2=P2, negative_prompt=NEG, image=img, control_image=edge, ip_adapter_image=[REF],
                strength=strength, controlnet_conditioning_scale=0.55, control_guidance_end=0.8, num_inference_steps=36,
                guidance_scale=6.5, width=W, height=H, generator=torch.Generator("cpu").manual_seed(seed)).images[0]
'''
TEST_CODE = r'''
files = [list(ROOMS)[i] for i in __TEST__]
SETS = [("A", 0.50), ("B", 0.65), ("C", 0.80)]
sheet = Image.new("RGB", (W * 4 // 2, H // 2 * len(files)))
for i, f in enumerate(files):
    sheet.paste(Image.open(SRC / "src" / (name(f) + ".jpg")).convert("RGB").resize((W // 2, H // 2)), (0, i * H // 2))
    for k, (tag, st) in enumerate(SETS):
        im = paint(f, ROOMS[f], st, 97000 + i); im.save(OUT / f"{name(f)}_{tag}.jpg", quality=94)
        sheet.paste(im.resize((W // 2, H // 2)), ((k + 1) * W // 2, i * H // 2))
        print(f"stage=test {name(f)} {tag} t={round(time.time()-T0)}", flush=True)
sheet.save(OUT / "contact.jpg", quality=90)
print("stage=done", round(time.time() - T0), flush=True)
'''.replace("__TEST__", json.dumps(TEST))


def make_data(out, user):
    import cv2
    import numpy as np
    out = Path(out)
    for d in ("src", "glass", "refs"):
        (out / d).mkdir(parents=True, exist_ok=True)
    for f in ROOMS:
        nm = f.replace("/", "__")[:-4]
        a = cv2.imread(str(GAME / "art" / f))
        w = cv2.imread(str(GAME / "art/_windows" / f))
        d = cv2.GaussianBlur(np.abs(a.astype(int) - w).max(-1).astype(np.uint8), (0, 0), 6)
        m = cv2.morphologyEx((d > 5).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((25, 25)))
        m = cv2.erode(m, np.ones((15, 15)))
        n, lab, st, _ = cv2.connectedComponentsWithStats(m)
        for i in range(1, n):
            if st[i, cv2.CC_STAT_AREA] < m.size * 0.004:
                m[lab == i] = 0
        cv2.imwrite(str(out / "src" / (nm + ".jpg")), a, [1, 95])
        cv2.imwrite(str(out / "glass" / (nm + ".png")), m * 255)
    for r in REFS:
        cv2.imwrite(str(out / "refs" / r), cv2.resize(cv2.imread(str(GAME / "living/paint_rust/cells" / r)), (1024, 1024), interpolation=cv2.INTER_AREA))
    (out / "rooms.json").write_text(json.dumps(ROOMS, indent=1))
    (out / "dataset-metadata.json").write_text(json.dumps({"title": DATA, "id": f"{user}/{DATA}", "licenses": [{"name": "other"}]}, indent=2))
    print("data ready", out, len(ROOMS))


def write_notebook(user, slug, body):
    d = HERE / slug.removeprefix("snowy-").replace("-", "_")
    d.mkdir(exist_ok=True)
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless", CODE, body)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    (d / "notebook.ipynb").write_text(json.dumps(nb, indent=1))
    (d / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{slug}", "title": slug, "code_file": "notebook.ipynb", "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [f"{user}/{DATA}"], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", d)


if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == "test":
        write_notebook(sys.argv[2], "snowy-rooms-night-test-v1", TEST_CODE)
    else:
        sys.exit("full run: to be written once the test is chosen")
