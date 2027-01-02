"""Kaggle run snowy-still-here-v1: key paintings for the opening scene "Still here" (the tap and the wrist grab).
Painter: FLUX.2 klein 4B (Apache 2.0). Our own shots go in as style references; the first wide picture becomes the
character reference of the later ones.   Run: python build_still_here_v1.py <user>"""
import base64, io, json, sys
from pathlib import Path
from PIL import Image
HERE = Path(__file__).parent
SLUG = "snowy-still-here-v1"
LOOK = ("Painted in exactly the style of the reference image: 2D graphic novel illustration, bold black dip pen ink outlines, hatching in the shadows, opaque gouache paint with visible brush marks, "
        "near black blue night, thick falling snow, one small warm amber light as the only light. Not a photo, not 3D. No text, no border.")
WOMAN = ("a grown woman with a long heavy worn dark grey-green coat, a high collar and dark hair in a loose low knot, seen only from behind, her face never visible, snow lying on her shoulders, "
         "a small square battery glowing amber through the cloth low on the back of her coat")
BOY = ("a small child in an oversized ragged dark blue hooded coat, hood up, the right sleeve empty and tied in a knot, only the left hand, in a fingerless glove")
# name: (references, words)   "style" = our shot, "wide" = the wide picture picked from this run
SETS = {
    "wide": (["style"], f"Wide shot in a blizzard at night. {WOMAN}, sits still in deep snow in the middle of an empty white plain, back to us. Far behind her, small, {BOY}, creeps towards her, crouching. Huge dark sky, lonely."),
    "creep": (["style", "wide"], f"Same two characters and same place as the second reference. Medium shot from the side and slightly behind: {BOY}, crouches one step behind {WOMAN}, reaching out the left hand, not touching yet. Amber light from the battery falls on the small glove."),
    "tap_a": (["style", "wide"], f"Same characters. Close shot from behind over her shoulder: the back and shoulder of {WOMAN}. The child's small left hand in a fingerless glove hovers just above her snowy shoulder, two fingers stretched out."),
    "tap_b": (["style", "wide"], f"Same characters. Close shot from behind over her shoulder: the back and shoulder of {WOMAN}. Two fingers of the child's small left hand in a fingerless glove touch her snowy shoulder, a little snow falls off."),
    "grab": (["style", "wide"], f"Same characters. Close shot from behind over her shoulder: the back and shoulder of {WOMAN}. Her own bare hand has reached up across her shoulder and firmly holds the child's small wrist. Snow bursts off the shoulder. Two hands only, five fingers each."),
    "face": (["style", "wide"], f"Same child. Close shot of {BOY}, startled, wide eyes lit amber from below, breath in the cold air, looking at someone close in front whose dark coat shoulder is at the edge of the picture."),
}
CODE = r'''
import base64, io, json, time, gc
from pathlib import Path
import torch
from PIL import Image
from diffusers import Flux2KleinPipeline
assert torch.cuda.is_available()
T0 = time.time()
OUT = Path("/kaggle/working/still"); OUT.mkdir(parents=True, exist_ok=True)
SETS, LOOK = json.loads(__SETS__), __LOOK__
REF = {"style": Image.open(io.BytesIO(base64.b64decode(__STYLE__))).convert("RGB")}
pipe = Flux2KleinPipeline.from_pretrained("black-forest-labs/FLUX.2-klein-4B", torch_dtype=torch.bfloat16)
pipe.enable_model_cpu_offload()
print("stage=models", round(time.time() - T0), flush=True)
N = 5
sheet = Image.new("RGB", (N * 538, len(SETS) * 307))
for i, (n, (refs, text)) in enumerate(SETS.items()):
    for k in range(N):
        im = pipe(prompt=text + " " + LOOK, image=[REF[r] for r in refs], height=768, width=1344, guidance_scale=1.0, num_inference_steps=6,
                  generator=torch.Generator("cpu").manual_seed(7000 + 10 * i + k)).images[0]
        im.save(OUT / f"{n}_{k}.png")
        sheet.paste(im.resize((538, 307), Image.LANCZOS), (k * 538, i * 307))
        if n == "wide" and k == 0:
            REF["wide"] = im
        print(f"stage=paint {n} {k} t={round(time.time() - T0)}", flush=True)
        gc.collect(); torch.cuda.empty_cache()
    sheet.save(OUT / "contact.jpg", quality=90)
print("stage=done", round(time.time() - T0), flush=True)
'''
def main(user):
    b = io.BytesIO()
    Image.open(HERE.parent / "samples/still_here_v1/style_ref.jpg").convert("RGB").resize((1344, 768), Image.LANCZOS).save(b, "JPEG", quality=92)
    code = CODE.replace("__SETS__", repr(json.dumps(SETS))).replace("__LOOK__", repr(LOOK)).replace("__STYLE__", repr(base64.b64encode(b.getvalue()).decode()))
    compile(code, SLUG, "exec")
    d = HERE / "still_here_v1"; d.mkdir(exist_ok=True)
    cells = [{"cell_type": "code", "metadata": {}, "execution_count": None, "outputs": [], "source": t.strip("\n")}
             for t in ("!pip -q install -U diffusers transformers accelerate safetensors", code)]
    (d / "notebook.ipynb").write_text(json.dumps({"cells": cells, "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
        "language_info": {"name": "python"}}, "nbformat": 4, "nbformat_minor": 4}, indent=1))
    (d / "kernel-metadata.json").write_text(json.dumps({"id": f"{user}/{SLUG}", "title": SLUG, "code_file": "notebook.ipynb", "language": "python", "kernel_type": "notebook",
        "is_private": True, "enable_gpu": True, "enable_internet": True, "machine_shape": "NvidiaTeslaT4", "dataset_sources": [], "competition_sources": [], "kernel_sources": []}, indent=2))
    print("wrote", d)
if __name__ == "__main__":
    main(sys.argv[1])
