"""Kaggle run snowy-window-views-v1: make the view out of each room's windows look like
the borough the room is in (not exact, just the same kind of place).

Contract: contracts/window_views_v1.md
For each anime interior: CLIPSeg finds the window glass -> mask -> SDXL inpaint paints
that borough's skyline into the windows only (rest of the room untouched), using the
borough's anime exterior sheet as IP-Adapter style ref. 2 tries, best kept by CLIP match.
Output: windows/<same path>.jpg at 2560x1440 + masks + contact sheet.

Run:
  python build_window_views_v1.py data <art_dir> <out_dir> <user>
  python build_window_views_v1.py nb <user>
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).parent
OUT_DIR = HERE / "window_views_v1"
SLUG, NB, DATA = "snowy-window-views-v1", "snowy_window_views_v1.ipynb", "snowy-rooms-v1"

AREA_ROOMS = {
    "rust_brooklyn": ["00_references/master_style_boys_workshop.jpg", "01_boroughs/rust_brooklyn/interior_RB_R1.jpg",
                      "01_boroughs/rust_brooklyn/interior_RB_R2.jpg", "01_boroughs/rust_brooklyn/interior_RB_R3.jpg",
                      "03_story_landmarks_and_hero_rooms/prosthetic_chop_shop_interior.jpg"],
    "steam_seam": ["01_boroughs/steam_seam/interior_SS_R1.jpg", "01_boroughs/steam_seam/interior_SS_R2.jpg",
                   "01_boroughs/steam_seam/interior_SS_R3.jpg"],
    "amber_midtown": ["01_boroughs/amber_midtown/interior_AM_R1.jpg", "01_boroughs/amber_midtown/interior_AM_R2.jpg",
                      "01_boroughs/amber_midtown/interior_AM_R3.jpg",
                      "03_story_landmarks_and_hero_rooms/warm_city_robot_repair_bay_interior.jpg",
                      "02_infrastructure_and_vehicles/business_tower_lobby.jpg",
                      "02_infrastructure_and_vehicles/business_tower_upper_office.jpg"],
    "upper_terraces": ["01_boroughs/upper_terraces/interior_mothers_quarters_hero.jpg",
                       "01_boroughs/upper_terraces/interior_UT_R2.jpg", "01_boroughs/upper_terraces/interior_UT_R3.jpg"],
    "dead_queens_frozen_bay": ["01_boroughs/dead_queens_frozen_bay/interior_DQ_R1.jpg",
                               "01_boroughs/dead_queens_frozen_bay/interior_DQ_R2.jpg",
                               "01_boroughs/dead_queens_frozen_bay/interior_DQ_R3.jpg"],
}
REFS = {
    "rust_brooklyn": "01_boroughs/rust_brooklyn/exteriors_RB_R1_R2_R3.jpg",
    "steam_seam": "01_boroughs/steam_seam/exteriors_SS_R1_R2_R3.jpg",
    "amber_midtown": "01_boroughs/amber_midtown/exteriors_AM_R1_R2_R3.jpg",
    "upper_terraces": "01_boroughs/upper_terraces/exteriors_UT_R1_R2_R3.jpg",
    "dead_queens_frozen_bay": "01_boroughs/dead_queens_frozen_bay/exteriors_DQ_R1_R2_R3.jpg",
}
VIEW = {
    "rust_brooklyn": "a poor snowy district of rusted tin shacks, half-dome huts, tall rusty tenements with pink neon signs, chimneys and wires",
    "steam_seam": "an industrial snowy district of stacked steel pipe blocks, huge smokestacks with white steam, gantries and cold blue light",
    "amber_midtown": "a rich warm district of curved ivory towers and huge stepped arcologies with amber light bands, sky lanes with glowing ring gates and flying cars",
    "upper_terraces": "snowy cliff terraces with stone observatory domes, tall spires, pine trees and pillar houses joined by bridges",
    "dead_queens_frozen_bay": "a frozen harbour bay with blue lighthouses, round boat-hull houses, A-frame fishing huts on stilts and ice",
}
JOBS = [{"file": f, "area": a} for a, fs in AREA_ROOMS.items() for f in fs]

CODE = r'''
import glob, json, time
from pathlib import Path
import numpy as np, torch, cv2
from PIL import Image
from transformers import CLIPSegProcessor, CLIPSegForImageSegmentation, CLIPModel, CLIPProcessor
from diffusers import StableDiffusionXLInpaintPipeline, AutoencoderKL, DPMSolverMultistepScheduler
assert torch.cuda.is_available()
T0 = time.time()
SRC = Path(glob.glob("/kaggle/input/**/jobs.json", recursive=True)[0]).parent
OUT = Path("/kaggle/working/windows"); OUT.mkdir(parents=True, exist_ok=True)
J = json.loads((SRC / "jobs.json").read_text())
seg_p = CLIPSegProcessor.from_pretrained("CIDAS/clipseg-rd64-refined")
seg_m = CLIPSegForImageSegmentation.from_pretrained("CIDAS/clipseg-rd64-refined").cuda().eval()
@torch.no_grad()
def window_mask(img):
    """Soft mask of the outside view seen through windows."""
    prompts = ["window glass showing the outside city", "view of snowy city through a window", "sky through window"]
    x = seg_p(text=prompts, images=[img] * len(prompts), padding=True, return_tensors="pt").to("cuda")
    lg = torch.sigmoid(seg_m(**x).logits).float().cpu().numpy()
    m = lg.max(0)
    m = cv2.resize(m, img.size, interpolation=cv2.INTER_LINEAR)
    hard = (m > 0.42).astype(np.uint8)
    # keep only bright-ish, cool-coloured glass areas (snow/sky), drop furniture
    a = np.asarray(img).astype(np.float32)
    bright = (a.mean(-1) > 95)
    hard = hard & bright.astype(np.uint8)
    hard = cv2.morphologyEx(hard, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    hard = cv2.morphologyEx(hard, cv2.MORPH_CLOSE, np.ones((15, 15), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(hard)
    keep = np.zeros_like(hard)
    for i in range(1, n):
        if st[i, cv2.CC_STAT_AREA] > hard.size * 0.004:
            keep[lab == i] = 1
    soft = cv2.GaussianBlur(cv2.dilate(keep, np.ones((7, 7), np.uint8)).astype(np.float32), (0, 0), 3)
    return keep, soft.clip(0, 1)
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLInpaintPipeline.from_pretrained("diffusers/stable-diffusion-xl-1.0-inpainting-0.1",
    vae=vae, torch_dtype=torch.float16, variant="fp16")
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models", weight_name="ip-adapter_sdxl.bin")
pipe.set_ip_adapter_scale(0.45)
pipe.enable_model_cpu_offload()
cm = CLIPModel.from_pretrained("openai/clip-vit-large-patch14", torch_dtype=torch.float16).cuda().eval()
cp = CLIPProcessor.from_pretrained("openai/clip-vit-large-patch14")
@torch.no_grad()
def txt_sim(img, text):
    x = cp(text=[text], images=img, return_tensors="pt", padding=True).to("cuda")
    ie = cm.visual_projection(cm.vision_model(pixel_values=x["pixel_values"].half()).pooler_output)
    te = cm.text_projection(cm.text_model(input_ids=x["input_ids"]).pooler_output)
    return float(torch.nn.functional.cosine_similarity(ie.float(), te.float()).item())
print("stage=models", round(time.time() - T0), flush=True)
log = []
for i, j in enumerate(J["jobs"]):
    src = Image.open(SRC / "art" / j["file"]).convert("RGB")
    full = src.size
    small = src.resize((1344, 768), Image.LANCZOS)
    hard, soft = window_mask(small)
    share = float(hard.mean())
    rec = {"file": j["file"], "area": j["area"], "window_share": round(share, 4)}
    if share < 0.01:
        rec["skipped"] = "no windows found"
        log.append(rec); print("stage=skip", j["file"], flush=True); continue
    ref = Image.open(SRC / "refs" / f"{j['area']}.jpg").convert("RGB")
    view = J["view"][j["area"]]
    prompt = ("seen through the window: " + view + ", snowy evening, distant buildings, soft atmospheric haze, "
              "anime film background art, clean thin lineart, cel shading, icy blue and amber palette")
    neg = "white spire mountains, ice spikes, empty sky, photo, blurry, text, watermark, people, frame"
    best, bs = None, -9
    for t, seed in enumerate((7101 + i, 7901 + i)):
        out = pipe(prompt=prompt, negative_prompt=neg, image=small, mask_image=Image.fromarray((hard * 255).astype(np.uint8)),
                   ip_adapter_image=ref, strength=0.97, num_inference_steps=30, guidance_scale=7.0,
                   width=1344, height=768, generator=torch.Generator("cpu").manual_seed(seed)).images[0]
        sc = txt_sim(out, view)
        if sc > bs: best, bs = out, sc
    # only the window area changes; the room stays the original full-size picture
    up = best.resize(full, Image.LANCZOS)
    a = cv2.resize(soft, full, interpolation=cv2.INTER_LINEAR)[..., None]
    res = (np.asarray(src).astype(np.float32) * (1 - a) + np.asarray(up).astype(np.float32) * a).clip(0, 255).astype(np.uint8)
    dst = OUT / j["file"]; dst.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(res).save(dst, quality=93)
    m = OUT / "_masks" / (j["file"].replace("/", "__") + ".png"); m.parent.mkdir(exist_ok=True)
    Image.fromarray((hard * 255).astype(np.uint8)).save(m)
    rec["score"] = round(bs, 4); log.append(rec)
    print(f"stage=paint {i+1}/{len(J['jobs'])} {j['file']} share={share:.3f} t={round(time.time()-T0)}", flush=True)
(OUT / "summary.json").write_text(json.dumps(log, indent=1))
picks = [OUT / r["file"] for r in log if "score" in r]
cols, cw, ch = 4, 480, 270
sheet = Image.new("RGB", (cols * cw * 2, ((len(picks) + cols - 1) // cols) * ch), (10, 10, 20))
for k, p in enumerate(picks):
    rel = p.relative_to(OUT).as_posix()
    a = Image.open(SRC / "art" / rel).convert("RGB").resize((cw - 4, ch - 4))
    b = Image.open(p).convert("RGB").resize((cw - 4, ch - 4))
    x, y = (k % cols) * cw * 2, (k // cols) * ch
    sheet.paste(a, (x + 2, y + 2)); sheet.paste(b, (x + cw + 2, y + 2))
sheet.save(OUT / "before_after.jpg", quality=88)
print("stage=done", len(picks), round(time.time() - T0), flush=True)
'''


def make_data(art, out, user):
    art, out = Path(art), Path(out)
    if out.exists():
        shutil.rmtree(out)
    for j in JOBS:
        (out / "art" / j["file"]).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(art / j["file"], out / "art" / j["file"])
    (out / "refs").mkdir()
    for k, rel in REFS.items():
        shutil.copy(art / rel, out / "refs" / f"{k}.jpg")
    (out / "jobs.json").write_text(json.dumps({"jobs": JOBS, "view": VIEW}, indent=1))
    (out / "dataset-metadata.json").write_text(json.dumps(
        {"title": DATA, "id": f"{user}/{DATA}", "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    print("data ready", out, len(JOBS))


def write_notebook(user):
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors opencv-python-headless", CODE)]
    nb = {"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
          "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}
    OUT_DIR.mkdir(exist_ok=True)
    (OUT_DIR / NB).write_text(json.dumps(nb, indent=1))
    (OUT_DIR / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{user}/{SLUG}", "title": SLUG, "code_file": NB, "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True,
        "dataset_sources": [f"{user}/{DATA}"], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", OUT_DIR / NB, len(JOBS), "rooms")


if __name__ == "__main__":
    if sys.argv[1] == "data":
        make_data(*sys.argv[2:5])
    else:
        write_notebook(sys.argv[2])
