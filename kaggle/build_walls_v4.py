"""Kaggle run city-walls-v4: flat, front-on painted walls in the style of the
buildings_v1 side pictures. A drawn flat layout guide keeps the wall straight
(v3 sheets came out tilted); IP-Adapter copies the paint style of the reference.

Run: python build_walls_v4.py <kaggle_user> <folder with buildings_v1 side/*.png>
"""
import base64, io, json, random, sys
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).parent
OUT_DIR = HERE / "walls_v4"
SLUG, NB = "city-walls-v4", "city_walls_v4.ipynb"
S = 1024
PINK, CYAN, AMBER = (255, 46, 154), (46, 230, 240), (255, 180, 92)


def guide(kind, seed):
    r = random.Random(seed)
    base = {"market": (52, 34, 66), "stacks": (48, 40, 58), "shack": (26, 46, 54),
            "brick": (50, 32, 52), "tower": (22, 26, 48), "alley": (40, 30, 52),
            "roof": (28, 26, 40), "room": (52, 34, 40)}[kind]
    im = Image.new("RGB", (S, S), base)
    d = ImageDraw.Draw(im)
    for _ in range(260):                      # patchy wear
        x, y, w, h = r.randrange(S), r.randrange(S), r.randrange(20, 120), r.randrange(10, 70)
        k = r.uniform(0.8, 1.2)
        d.rectangle([x, y, x + w, y + h], fill=tuple(int(c * k) for c in base))
    if kind == "roof":
        for _ in range(9):
            x, y = r.randrange(40, 880), r.randrange(40, 880)
            d.rectangle([x, y, x + r.randrange(60, 130), y + r.randrange(60, 130)], fill=(52, 52, 66), outline=(8, 8, 18), width=6)
        return im
    if kind == "shack":
        for x in range(0, S, 34):
            d.line([x, 0, x, S], fill=(14, 28, 36), width=8)
    shop = kind in ("market", "alley", "room")
    rows = [60, 300, 540] if shop else [50, 300, 550, 800]
    cols = [70, 320, 570, 820]
    for y in rows:
        d.rectangle([0, y + 195, S, y + 215], fill=(14, 12, 26))            # ledge
        for x in cols:
            if kind == "shack" and r.random() < 0.5:
                continue
            lit = r.random() < 0.38
            col = r.choice([AMBER, AMBER, PINK, CYAN]) if lit else (16, 20, 38)
            d.rectangle([x, y + 30, x + 140, y + 175], fill=col, outline=(8, 6, 16), width=10)
            d.line([x + 70, y + 30, x + 70, y + 175], fill=(8, 6, 16), width=7)
            d.line([x, y + 90, x + 140, y + 90], fill=(8, 6, 16), width=7)
    if shop:
        y = 780
        d.rectangle([0, y, S, y + 40], fill=(16, 12, 28))
        for x, col in ((40, AMBER), (380, (24, 24, 40)), (700, r.choice([PINK, CYAN]))):
            d.rectangle([x, y + 60, x + 270, S], fill=col, outline=(8, 6, 16), width=12)
        for x, col in ((90, PINK), (640, CYAN)):
            d.rectangle([x, y - 10, x + 260, y + 45], fill=col, outline=(8, 6, 16), width=6)
    for x in (r.randrange(20, 60), r.randrange(500, 540)):                  # pipes
        d.line([x, 0, x, S], fill=(10, 10, 22), width=16)
    return im


def b64(im, size):
    buf = io.BytesIO()
    im.convert("RGB").resize(size).save(buf, "JPEG", quality=72)
    return base64.b64encode(buf.getvalue()).decode()


def main():
    user, ref_dir = sys.argv[1], Path(sys.argv[2])
    jobs = [  # name, guide kind, style ref, prompt
        ("facade_market", "market", "noodle_corner", "old concrete market block, shop windows and shutters at the bottom, neon tube signs, cables, pipes, air conditioners"),
        ("facade_stacks", "stacks", "stacked_apartments", "worn concrete apartment block, rows of small windows, balcony rails, laundry, air conditioners, drain pipes"),
        ("facade_shack", "shack", "harbor_shack", "rusted corrugated metal and plank wall, patched panels, small barred windows, ropes, pipes"),
        ("facade_brick", "brick", "signal_tower", "old dark brick wall, arched windows, iron pipes, grime streaks"),
        ("facade_tower", "tower", "kiosk_24", "dark concrete and steel high rise wall, grid of windows, vents, thin neon strips"),
        ("facade_alley", "alley", "stall_alley", "back alley wall, metal doors, junction boxes, thick cable bundles, pipes, ladders, small neon signs"),
        ("roof_tar", "roof", "harbor_shack", "flat tar roof seen from straight above, patched sheets, vents, puddles"),
        ("interior_wall", "room", "noodle_corner", "inside wall of a cramped noodle shop, shelves with jars and bowls, tiles, warm light"),
    ]
    refs = {k: b64(Image.open(ref_dir / f"{k}.png"), (384, 384)) for k in {j[2] for j in jobs}}
    guides = {j[0]: b64(guide(j[1], 40 + i), (S, S)) for i, j in enumerate(jobs)}
    OUT_DIR.mkdir(exist_ok=True)
    for i, j in enumerate(jobs):
        guide(j[1], 40 + i).save(OUT_DIR / f"guide_{j[0]}.png")
    cells = []
    code = lambda t: cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                                   "outputs": [], "source": t.strip("\n")})
    code("!pip -q install -U diffusers transformers accelerate safetensors")
    code("JOBS = " + json.dumps(jobs) + "\nREFS = " + json.dumps(refs) + "\nGUIDES = " + json.dumps(guides))
    code('''
import base64, io, json, time
from pathlib import Path
import torch
from PIL import Image
from diffusers import AutoencoderKL, StableDiffusionXLImg2ImgPipeline, DPMSolverMultistepScheduler
assert torch.cuda.is_available(), "No GPU"
OUT = Path("/kaggle/working/tex"); OUT.mkdir(parents=True, exist_ok=True)
load = lambda s: Image.open(io.BytesIO(base64.b64decode(s))).convert("RGB")
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLImg2ImgPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.45)
for m in list(pipe.unet.modules()) + list(pipe.vae.modules()):
    if isinstance(m, torch.nn.Conv2d):
        m.padding_mode = "circular"
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing()
''')
    code('''
HEAD = "perfectly flat straight-on front view of a wall, orthographic, all lines horizontal and vertical, wall fills the frame. "
STYLE = " hand-painted 2D illustration, thin dark ink outlines, subtle brush texture, dark cyberpunk night, violet and navy shadows, magenta and cyan neon, crisp lit windows"
NEG = "perspective, isometric, tilted, diagonal, angled view, corner of building, sky, street, horizon, people, photo, 3d render, anime, cartoon, blurry, text, letters, watermark, frame, border"
log = []
for i, (name, kind, ref, scene) in enumerate(JOBS):
    for c in range(2):
        t0 = time.time()
        img = pipe(prompt=HEAD + scene + "." + STYLE, negative_prompt=NEG, image=load(GUIDES[name]),
                   ip_adapter_image=load(REFS[ref]), strength=0.68, num_inference_steps=36, guidance_scale=6.5,
                   generator=torch.Generator("cpu").manual_seed(4000 + 10 * i + c)).images[0]
        img.save(OUT / f"{name}_c{c}.png")
        log.append({"file": f"{name}_c{c}.png", "ref": ref, "seconds": round(time.time() - t0, 1)})
        (OUT / "summary.json").write_text(json.dumps(log, indent=2))
        print(name, c, log[-1]["seconds"], flush=True)
''')
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


if __name__ == "__main__":
    main()
