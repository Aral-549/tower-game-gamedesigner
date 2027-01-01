"""Kaggle run snowy-tower-aura-v1: the tower with its aura, for the start screen (contract start_menu_v1).
Sketches and words come from samples/tower_aura_v1/make_tower_aura.py; painted by DreamShaper XL Turbo v2 (openrail++),
then painted once more at 2016x1152 for detail.   Run: python build_tower_aura_v1.py <user>
"""
import base64
import importlib.util
import io
import json
import sys
from pathlib import Path

HERE = Path(__file__).parent
spec = importlib.util.spec_from_file_location("aura", HERE.parent / "samples/tower_aura_v1/make_tower_aura.py")
aura = importlib.util.module_from_spec(spec)
spec.loader.exec_module(aura)
SLUG = "snowy-tower-aura-v1"

CODE = r'''
import base64, io, json, time
from pathlib import Path
import torch
from PIL import Image
from diffusers import AutoencoderKL, DPMSolverSinglestepScheduler, StableDiffusionXLImg2ImgPipeline
assert torch.cuda.is_available()
T0 = time.time()
OUT = Path("/kaggle/working/tower"); OUT.mkdir(parents=True, exist_ok=True)
SETS, LOOK, NEG, SK = json.loads(__SETS__), __LOOK__, __NEG__, json.loads(__SK__)
vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=torch.float16)
pipe = StableDiffusionXLImg2ImgPipeline.from_pretrained("Lykon/dreamshaper-xl-v2-turbo", vae=vae, torch_dtype=torch.float16, variant="fp16")
pipe.scheduler = DPMSolverSinglestepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.enable_model_cpu_offload(); pipe.vae.enable_tiling()
print("stage=models", round(time.time() - T0), flush=True)
sheet = Image.new("RGB", (4 * 672, len(SETS) * 384))
for i, (n, (text, st)) in enumerate(SETS.items()):
    src = Image.open(io.BytesIO(base64.b64decode(SK[n]))).convert("RGB")
    # the look goes to the second text encoder, so neither text is cut off at 77 tokens
    words = dict(prompt=text.strip(" ,"), prompt_2=LOOK.strip(" ,"), negative_prompt=NEG, guidance_scale=2.2)
    for k in range(4):
        g = torch.Generator("cpu").manual_seed(5100 + 10 * i + k)
        a = pipe(image=src, strength=st if k < 2 else min(st + 0.08, 0.92), num_inference_steps=14, generator=g, **words).images[0]
        b = pipe(image=a.resize((2016, 1152), Image.LANCZOS), strength=0.36, num_inference_steps=18, generator=g, **words).images[0]
        b.save(OUT / f"{n}_{k}.jpg", quality=95)
        sheet.paste(b.resize((672, 384), Image.LANCZOS), (k * 672, i * 384))
        print(f"stage=paint {n} {k} t={round(time.time() - T0)}", flush=True)
    sheet.save(OUT / "contact.jpg", quality=90)
print("stage=done", round(time.time() - T0), flush=True)
'''


def main(user):
    sk = {}
    for n in aura.SETS:
        b = io.BytesIO()
        aura.sketch(n).save(b, "JPEG", quality=88)
        sk[n] = base64.b64encode(b.getvalue()).decode()
    code = (CODE.replace("__SETS__", repr(json.dumps(aura.SETS))).replace("__LOOK__", repr(aura.LOOK))
            .replace("__NEG__", repr(aura.NEG)).replace("__SK__", repr(json.dumps(sk))))
    compile(code, SLUG, "exec")
    d = HERE / "tower_aura_v1"
    d.mkdir(exist_ok=True)
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors", code)]
    (d / "notebook.ipynb").write_text(json.dumps({"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python",
        "name": "python3"}, "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}, indent=1))
    (d / "kernel-metadata.json").write_text(json.dumps({"id": f"{user}/{SLUG}", "title": SLUG, "code_file": "notebook.ipynb", "language": "python",
        "kernel_type": "notebook", "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4",
        "dataset_sources": [], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", d, round((d / "notebook.ipynb").stat().st_size / 1e6, 2), "MB")


if __name__ == "__main__":
    main(sys.argv[1])
