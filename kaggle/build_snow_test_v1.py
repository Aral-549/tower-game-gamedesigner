"""TEST RUN snowy-snow-test-v1: 10 windows only, to fix two v3 faults before a full repaint.

v3 faults seen: (1) no snow, though the Godot guide is snowy; (2) open ground and ice
came out as smeared horizontal stripes.
Causes guessed: strength 0.96 wipes the guide's snow; depth was stretched per window,
so flat ground became a steep ramp that the depth ControlNet drew as stacked ledges.
Each window is painted alone from the guide in 3 settings and saved side by side:
  guide | A (str 0.65, global depth 0.45) | B (str 0.8, global depth 0.45) | C (str 0.8, edge guide)

Run:  python build_snow_test_v1.py nb <user>
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import build_city_paint_v3 as v3  # noqa: E402

OUT_DIR = Path(__file__).parent / "snow_test_v1"
SLUG, NB = "snowy-snow-test-v1", "snowy_snow_test_v1.ipynb"
WINDOWS = [[7168, 2880], [7168, 4032], [13312, 5184], [10240, 5760], [12288, 6336],
           [0, 6336], [5120, 6912], [9216, 8064], [6144, 9792], [13312, 9216]]

# v3 setup, but load the canny ControlNet too for setting C
CODE = v3.CODE.replace("LIMIT = 9.0 * 3600", "LIMIT = 8.0 * 3600").replace(
    'OUT = Path("/kaggle/working/city")', 'OUT = Path("/kaggle/working/test")')

TEST = r'''
WINDOWS = __WINDOWS__
WW, WH = 1344, 768
SNOW = (" Thick white snow blankets every roof, ledge, awning and sidewalk, snow banks along the curbs, "
        "frozen puddles, snowflakes falling through the neon light.")
gl, gh = float(depth[valid].min()), float(depth[valid].max())
def depth_ctrl(y0, x0):
    d = depth[y0:y0+WH, x0:x0+WW]; v = valid[y0:y0+WH, x0:x0+WW]
    dn = np.where(v, (d - gl) / max(gh - gl, 1e-4) * 0.9 + 0.1, 0.0)
    return Image.fromarray((np.stack([dn] * 3, -1) * 255).clip(0, 255).astype(np.uint8))
def edge_ctrl(src):
    e = cv2.Canny(cv2.cvtColor(src, cv2.COLOR_RGB2GRAY), 60, 160)
    return Image.fromarray(np.stack([e] * 3, -1))
full = Image.new("L", (WW, WH), 255)
def run(tag, st, kind, x0, y0, i, src, ar):
    ctrl = depth_ctrl(y0, x0) if kind == "depth" else edge_ctrl(src)
    img = pipe(prompt=f"{LOOK[ar]}.{TAIL}{SNOW}", negative_prompt=NEG, image=Image.fromarray(src),
               mask_image=full, control_image=ctrl, ip_adapter_image=NEON, strength=st,
               controlnet_conditioning_scale=0.45, control_guidance_end=0.7,
               num_inference_steps=32, guidance_scale=6.5, width=WW, height=WH,
               generator=torch.Generator("cpu").manual_seed(92000 + i)).images[0]
    img.save(OUT / f"w{i:02d}_{tag}.jpg", quality=92)
    print(f"stage=test {i} {tag} {ar} t={round(time.time()-T0)}", flush=True)
def win(i):
    x0, y0 = WINDOWS[i]
    cx, cy = (x0 + WW // 2) // TW, (y0 + WH // 2) // TH
    return x0, y0, color[y0:y0+WH, x0:x0+WW].copy(), area.get((min(cx, C - 1), min(cy, R - 1)), "rust_brooklyn")
for i in range(len(WINDOWS)):
    x0, y0, src, ar = win(i)
    Image.fromarray(src).save(OUT / f"w{i:02d}_guide.jpg", quality=92)
    run("A", 0.65, "depth", x0, y0, i, src, ar)
    run("B", 0.8, "depth", x0, y0, i, src, ar)
# pass 2: same pipeline parts, edge ControlNet instead of depth
import gc
del pipe; gc.collect(); torch.cuda.empty_cache()
cn_edge = ControlNetModel.from_pretrained("diffusers/controlnet-canny-sdxl-1.0", torch_dtype=torch.float16)
pipe = StableDiffusionXLControlNetInpaintPipeline.from_pretrained("stabilityai/stable-diffusion-xl-base-1.0",
    controlnet=cn_edge, vae=vae, torch_dtype=torch.float16, variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.8)
pipe.enable_model_cpu_offload()
for i in range(len(WINDOWS)):
    x0, y0, src, ar = win(i)
    run("C", 0.8, "edge", x0, y0, i, src, ar)
rows = []
for i in range(len(WINDOWS)):
    row = Image.new("RGB", (WW * 4, WH))
    for k, t in enumerate(("guide", "A", "B", "C")):
        row.paste(Image.open(OUT / f"w{i:02d}_{t}.jpg"), (k * WW, 0))
    row.save(OUT / f"w{i:02d}_row.jpg", quality=88)
    rows.append(row.resize((WW * 2, WH // 2)))
sheet = Image.new("RGB", (WW * 2, (WH // 2) * len(rows)))
for k, r in enumerate(rows):
    sheet.paste(r, (0, k * (WH // 2)))
sheet.save(OUT / "contact.jpg", quality=88)
print("stage=done", round(time.time() - T0), flush=True)
'''.replace("__WINDOWS__", json.dumps(WINDOWS))


def write_notebook(user):
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless",
                       CODE, TEST)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True,
        "dataset_sources": [f"{user}/{v3.DATA}", f"{user}/{v3.STYLE_DATA}"],
        "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB)


if __name__ == "__main__":
    write_notebook(sys.argv[2])
