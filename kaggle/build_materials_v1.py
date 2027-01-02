"""Kaggle run snowy-materials-v1: hand-painted, seamless material textures for everything that is not in the city painting
(flying cars, clothes, benches, barriers, stalls, doors, and the street seen through buildings).

Each material is painted in SDXL with wrap-around convolutions (so the edges join), 3 tries each, then enlarged 2x
to 2048 px with Real-ESRGAN (padded by wrapping, so it stays seamless). The game tints them, so colours are kept neutral.
Output: mat/<name>_<try>.png (2048), mat/sheet.jpg (each shown 2x2 so a bad seam is visible).

Also paints 5 building walls (contracts/building_walls_v1.md): walls/<name>_<try>_dark|lit.jpg, masks, walls/sheet.jpg

Run:  python build_materials_v1.py <user>
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).parent
SLUG, NB = "snowy-materials-v1", "snowy_materials_v1.ipynb"
OUT_DIR = HERE / "materials_v1"
MATS = {
    "hull": "flat light grey painted spaceship hull plating, thin dark panel seams, small rivets, scratches, chipped paint edges, few vents",
    "machine": "dark gunmetal machine plating, bolts, grilles, cables in grooves, oil stains",
    "quilt": "light grey quilted winter puffer jacket fabric, horizontal stitched channels, soft folds, stitches",
    "wool": "light grey chunky knitted wool, cable knit rows",
    "canvas": "light grey heavy canvas trouser cloth, folds, seams, worn creases",
    "leather": "light brown worn leather, creases, stitching lines, scuffs",
    "wood": "old wooden planks, painted grain, nails, frost in the gaps",
    "concrete": "light grey worn concrete, cracks, chips, frost patches",
    "rustwall": "corrugated rusty metal wall sheets, patched panels, bolts, streaks of rust, frost",
    "road": "dark wet asphalt street with thin ice, cracks, frozen puddles, small stones",
    "snow": "fresh snow surface, soft wind ripples, small drifts, pale blue shadows",
    "hair": "light grey anime hair strands, vertical flowing locks, thin dark lines",
}
CODE = r'''
import subprocess, sys, time, urllib.request
from pathlib import Path
import numpy as np, torch
from PIL import Image
from diffusers import StableDiffusionXLPipeline, AutoencoderKL, DPMSolverMultistepScheduler
assert torch.cuda.is_available()
T0 = time.time(); OUT = Path("/kaggle/working/mat"); OUT.mkdir(exist_ok=True)
MATS = __MATS__
HEAD = "seamless flat texture, "
TAIL = ", hand painted anime game texture, thin ink lines, top view, even light, fills the frame"
NEG = "object, scene, person, perspective, horizon, strong shadow, vignette, border, text, logo, photo, blurry, noise, neon"
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0", vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
for net in (pipe.unet, pipe.vae):
    for m in net.modules():
        if isinstance(m, torch.nn.Conv2d):
            m.padding_mode = "circular"
pipe.enable_model_cpu_offload()
for k, t in MATS.items():
    n = len(pipe.tokenizer(HEAD + t + TAIL).input_ids); assert n <= 77, (k, n)
raw = {}
for i, (k, t) in enumerate(MATS.items()):
    for j in range(3):
        raw[(k, j)] = pipe(HEAD + t + TAIL, negative_prompt=NEG, width=1024, height=1024, num_inference_steps=32, guidance_scale=6.5,
                           generator=torch.Generator("cpu").manual_seed(7000 + i * 10 + j)).images[0]
        print(f"stage=paint {k} {j} t={round(time.time()-T0)}", flush=True)
# ================= building walls: contracts/building_walls_v1.md =================
import cv2
from diffusers import ControlNetModel, StableDiffusionXLControlNetPipeline, StableDiffusionXLInpaintPipeline
WOUT = Path("/kaggle/working/walls"); WOUT.mkdir(exist_ok=True)
# name: (text, window half width, half height, ledge under each floor, pipes, panels)  in parts of a 256 px cell
WALLS = {
    "rust_brick": ("snow on ledges, dark red brick wall with rusty steel plates, angular smart glass windows, metal frames, icicles", 0.40, 0.25, "pod", 0, 0),
    "steam_pipes": ("snow on pipes and ledges, riveted grey steel plates, copper steam pipes, long ribbon windows, rust streaks", 0.50, 0.18, "ribbon", 1, 1),
    "ivory_tower": ("snow on ledges, smooth ivory white panels, thin gold trim, tall narrow glass slots", 0.10, 0.40, "slot", 0, 1),
    "stone_terrace": ("snow on ledges, blue grey concrete slabs, angular smart glass windows, frost in the joints", 0.40, 0.31, "pod", 0, 1),
    "harbour_metal": ("snow on ledges, teal painted metal sheets, peeling paint, long ribbon windows, bolts, vents", 0.50, 0.22, "ribbon", 1, 1),
}
WHEAD = "seamless flat futuristic cyberpunk facade, front view, "
WTAIL = ", hand painted anime background, ink outlines, even flat light, dark windows"
WNEG = "wooden window, cross bars, old house, arch, curtains, perspective, sky, street, person, sunlight, neon, glow, strong shadow, text, logo, photo, blurry, noise, vignette, border"
LIT = "lit futuristic room seen through glass, hologram screens, light strips, blinds, silhouettes, hand painted anime background, ink outlines"
def guide(w, h, kind, pipes, panels):
    n = 1024; d = np.full((n, n), 150, np.uint8); m = np.zeros((n, n), np.uint8)
    if panels:
        for k in range(0, n, 256):
            cv2.line(d, (k, 0), (k, n), 138, 4); cv2.line(d, (0, k + 128), (n, k + 128), 138, 3)
    def shape(x, y, a, b, c):        # box with the top left and bottom right corners cut, as in air.gdshader
        return np.array([(x - a + c, y - b), (x + a, y - b), (x + a, y + b - c), (x + a - c, y + b), (x - a, y + b), (x - a, y - b + c)], np.int32)
    for r in range(4):
        cv2.rectangle(d, (0, r * 256 + 236), (n, r * 256 + 250), 215, -1)
        for c in range(4):
            x, y = c * 256 + 128, r * 256 + 118; a, b = int(w * 256), int(h * 256)
            cut = {"pod": 46, "ribbon": 0, "slot": 24}[kind]; e = 0 if kind == "ribbon" else 12
            cv2.fillPoly(d, [shape(x, y, a + e, b + 12, cut)], 190)
            cv2.fillPoly(d, [shape(x, y, a, b, cut)], 70); cv2.fillPoly(m, [shape(x, y, a, b, cut)], 255)
            if kind == "ribbon": cv2.line(d, (x - 128, y - b), (x - 128, y + b), 150, 7); cv2.line(m, (x - 128, y - b), (x - 128, y + b), 0, 7)
    if pipes:
        for x in (4, 516):
            for i in range(-11, 12): cv2.line(d, ((x + i) % n, 0), ((x + i) % n, n), int(180 + 60 * (1 - (i / 11) ** 2) ** .5), 1)
    return Image.fromarray(np.stack([d] * 3, -1)), Image.fromarray(m)
pipe.remove_all_hooks(); torch.cuda.empty_cache()
cn = ControlNetModel.from_pretrained("diffusers/controlnet-depth-sdxl-1.0", torch_dtype=torch.float16, variant="fp16")
for m in cn.modules():
    if isinstance(m, torch.nn.Conv2d): m.padding_mode = "circular"
parts = {k: v for k, v in pipe.components.items()}
wp = StableDiffusionXLControlNetPipeline(**parts, controlnet=cn); wp.enable_model_cpu_offload()
dark, masks = {}, {}
for i, (k, (t, w, h, le, pi, pa)) in enumerate(WALLS.items()):
    n = len(wp.tokenizer(WHEAD + t + WTAIL).input_ids); assert n <= 77, (k, n)
    g, masks[k] = guide(w, h, le, pi, pa); g.save(WOUT / f"{k}_depth.png"); masks[k].resize((4096, 4096)).save(WOUT / f"{k}_mask.png")
    for j in range(3):
        dark[(k, j)] = wp(WHEAD + t + WTAIL, negative_prompt=WNEG, image=g, controlnet_conditioning_scale=0.75, control_guidance_end=0.8,
                          width=1024, height=1024, num_inference_steps=34, guidance_scale=6.5,
                          generator=torch.Generator("cpu").manual_seed(8100 + i * 10 + j)).images[0]
        print(f"stage=wall {k} {j} t={round(time.time()-T0)}", flush=True)
wp.remove_all_hooks(); del wp, cn; torch.cuda.empty_cache()
ip = StableDiffusionXLInpaintPipeline(**parts); ip.enable_model_cpu_offload()
lit = {}
for (k, j), im in dark.items():
    a = ip(prompt=LIT, negative_prompt="dark, empty, text, logo, photo, blurry, person close up", image=im, mask_image=masks[k], strength=0.82,
           width=1024, height=1024, num_inference_steps=32, guidance_scale=6.5, generator=torch.Generator("cpu").manual_seed(8500 + j)).images[0]
    soft = np.asarray(masks[k].resize((1024, 1024))).astype(np.float32)[..., None] / 255
    lit[(k, j)] = Image.fromarray((np.asarray(a.convert("RGB")) * soft + np.asarray(im.convert("RGB")) * (1 - soft)).astype(np.uint8))   # equal outside the glass
    print(f"stage=lit {k} {j} t={round(time.time()-T0)}", flush=True)
ip.remove_all_hooks(); del ip, parts
del pipe; torch.cuda.empty_cache()
subprocess.run([sys.executable, "-m", "pip", "-q", "install", "spandrel"], check=True)
import spandrel
w = "/kaggle/working/esr2.pth"
urllib.request.urlretrieve("https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.1/RealESRGAN_x2plus.pth", w)
UP = spandrel.ModelLoader().load_from_file(w).model.cuda().eval().half()
sheet = Image.new("RGB", (3 * 512, len(MATS) * 512))
for (k, j), im in raw.items():
    a = np.pad(np.asarray(im.convert("RGB")), ((32, 32), (32, 32), (0, 0)), mode="wrap")
    with torch.no_grad():
        o = UP(torch.from_numpy(a).permute(2, 0, 1)[None].half().cuda() / 255)[0].clamp(0, 1).permute(1, 2, 0).float().cpu().numpy()
    big = Image.fromarray((o[64:-64, 64:-64] * 255).round().astype(np.uint8)); big.save(OUT / f"{k}_{j}.png")
    s = big.resize((256, 256))
    for q in range(4):
        sheet.paste(s, (j * 512 + (q % 2) * 256, list(MATS).index(k) * 512 + (q // 2) * 256))
sheet.save(OUT / "sheet.jpg", quality=90); Path(w).unlink()
w4 = "/kaggle/working/esr4.pth"
urllib.request.urlretrieve("https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.2.4/RealESRGAN_x4plus_anime_6B.pth", w4)
UP4 = spandrel.ModelLoader().load_from_file(w4).model.cuda().eval().half()
def big4(im):
    a = np.pad(np.asarray(im.convert("RGB")), ((32, 32), (32, 32), (0, 0)), mode="wrap"); out = np.zeros((4096, 4096, 3), np.uint8)
    for y in range(0, 1024, 512):
        for x in range(0, 1024, 512):
            t = torch.from_numpy(a[y:y + 576, x:x + 576].copy()).permute(2, 0, 1)[None].half().cuda() / 255
            with torch.no_grad(): o = UP4(t)[0].clamp(0, 1).permute(1, 2, 0).float().cpu().numpy()
            out[y * 4:y * 4 + 2048, x * 4:x * 4 + 2048] = (o[128:-128, 128:-128] * 255).round()
    return Image.fromarray(out)
ws = Image.new("RGB", (6 * 400, len(WALLS) * 400))
for (k, j), im in dark.items():
    for q, (nm, v) in enumerate((("dark", im), ("lit", lit[(k, j)]))):
        b = big4(v); b.save(WOUT / f"{k}_{j}_{nm}.jpg", quality=94); s = b.resize((200, 200), Image.LANCZOS)
        for z in range(4): ws.paste(s, ((j * 2 + q) * 400 + (z % 2) * 200, list(WALLS).index(k) * 400 + (z // 2) * 200))
ws.save(WOUT / "sheet.jpg", quality=92); Path(w4).unlink()
print("stage=done", round(time.time() - T0), flush=True)
'''.replace("__MATS__", json.dumps(MATS))


def main(user):
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors", CODE)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "dataset_sources": [], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


if __name__ == "__main__":
    main(sys.argv[1])
