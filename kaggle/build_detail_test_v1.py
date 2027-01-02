"""TEST RUN snowy-detail-test-v1: can a detail pass make the 2x-stretched v3 cells sharp enough for 4K?

Input dataset <user>/snowy-detail-cells-v1: 10 game cells (2048 px) from v3, lines already removed.
Each cell is redrawn at the SAME size in 1024 px tiles (256 px overlap, soft joins) with the
SDXL tile ControlNet, which keeps shapes and colours and only adds small detail.
Two strengths: L (0.3, light) and M (0.45, medium). Saves cell_*_L.jpg, cell_*_M.jpg and
crop_*.jpg = 768 px crops at 100 % side by side: before | L | M.

Run:
  python build_detail_test_v1.py data <cells_dir> <out_dir> <user> <cell names...>
  python build_detail_test_v1.py nb <user>
"""
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import build_city_paint_v3 as v3  # noqa: E402

HERE = Path(__file__).parent
OUT_DIR = HERE / "detail_test_v1"
SLUG, NB, DATA = "snowy-detail-test-v1", "snowy_detail_test_v1.ipynb", "snowy-detail-cells-v1"

CODE = r'''
import glob, time
from pathlib import Path
import numpy as np, torch
from PIL import Image
from diffusers import AutoencoderKL, ControlNetModel, StableDiffusionXLControlNetImg2ImgPipeline, DPMSolverMultistepScheduler
assert torch.cuda.is_available()
T0 = time.time()
SRC = sorted(glob.glob("/kaggle/input/**/cell_*.jpg", recursive=True))
OUT = Path("/kaggle/working/detail"); OUT.mkdir(parents=True, exist_ok=True)
NEON = Image.open(glob.glob("/kaggle/input/**/neon_ref.jpg", recursive=True)[0]).convert("RGB")
TAIL = __TAIL__
PROMPT = ("highly detailed isometric cyberpunk city at night, crisp sharp details, fine textures, "
          "snow on roofs and ledges, neon signs, wet stone streets." + TAIL)
NEG = "blurry, soft, smeared, horizontal lines, stripes, cute, cartoon, chibi, text, watermark, " + __NEG__
cn = ControlNetModel.from_pretrained("xinsir/controlnet-tile-sdxl-1.0", torch_dtype=torch.float16)
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetImg2ImgPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.5)
pipe.enable_model_cpu_offload()
T, S = 1024, 768
ramp = np.minimum(np.linspace(0, 1, T), np.linspace(1, 0, T)) * 2
ramp = np.clip(ramp * (T / 256), 0, 1) + 1e-3
wt = (ramp[:, None] * ramp[None, :])[..., None]
def detail(img, st, seed):
    a = np.asarray(img).astype(np.float32); Hh, Ww = a.shape[:2]
    acc = np.zeros_like(a); wsum = np.zeros((Hh, Ww, 1), np.float32)
    for y in sorted(set(list(range(0, Hh - T + 1, S)) + [Hh - T])):
        for x in sorted(set(list(range(0, Ww - T + 1, S)) + [Ww - T])):
            t = Image.fromarray(a[y:y+T, x:x+T].astype(np.uint8))
            o = pipe(prompt=PROMPT, negative_prompt=NEG, image=t, control_image=t, ip_adapter_image=NEON,
                     strength=st, controlnet_conditioning_scale=0.9, num_inference_steps=30, guidance_scale=6.0,
                     width=T, height=T, generator=torch.Generator("cpu").manual_seed(seed + x + 7 * y)).images[0]
            acc[y:y+T, x:x+T] += np.asarray(o).astype(np.float32) * wt
            wsum[y:y+T, x:x+T] += wt
    return Image.fromarray((acc / wsum).clip(0, 255).astype(np.uint8))
for i, f in enumerate(SRC):
    name = Path(f).stem
    src = Image.open(f).convert("RGB")
    outs = [src]
    for tag, st in (("L", 0.3), ("M", 0.45)):
        o = detail(src, st, 5000 + i * 97)
        o.save(OUT / f"{name}_{tag}.jpg", quality=93); outs.append(o)
        print(f"stage=detail {i} {tag} t={round(time.time()-T0)}", flush=True)
    # 100 % crop from the busiest part of the cell
    g = np.asarray(src.convert("L")).astype(np.float32)
    best, bx, by = -1, 0, 0
    for y in range(0, 2048 - 768 + 1, 256):
        for x in range(0, 2048 - 768 + 1, 256):
            s = g[y:y+768, x:x+768].std()
            if s > best:
                best, bx, by = s, x, y
    row = Image.new("RGB", (768 * 3, 768))
    for k, o in enumerate(outs):
        row.paste(o.crop((bx, by, bx + 768, by + 768)), (k * 768, 0))
    row.save(OUT / f"crop_{name}.jpg", quality=92)
print("stage=done", round(time.time() - T0), flush=True)
'''


def make_data(cells, out, user, *names):
    cells, out = Path(cells), Path(out)
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    for n in names:
        shutil.copy(cells / f"{n}.jpg", out / f"{n}.jpg")
    (out / "dataset-metadata.json").write_text(json.dumps(
        {"title": DATA, "id": f"{user}/{DATA}", "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    print("data ready", out, len(names))


def write_notebook(user):
    tail = v3.CODE.split("TAIL = ", 1)[1].split("\nNEG = ", 1)[0]
    neg = v3.CODE.split("NEG = ", 1)[1].split("\ncn = ", 1)[0]
    code = CODE.replace("__TAIL__", tail).replace("__NEG__", neg)
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors", code)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True,
        "dataset_sources": [f"{user}/{DATA}", f"{user}/{STYLE_DATA}"],
        "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


STYLE_DATA = v3.STYLE_DATA

if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(*sys.argv[2:])
    else:
        write_notebook(sys.argv[2])
