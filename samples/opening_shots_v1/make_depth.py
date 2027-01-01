"""Near and far for each painted shot (Depth Anything V2 Small, Apache 2.0): white = near. Run: make_depth.py <picture> <shot name>"""
import sys
from pathlib import Path
import numpy as np
import torch
from PIL import Image, ImageFilter
from transformers import AutoImageProcessor, AutoModelForDepthEstimation

ID = "depth-anything/Depth-Anything-V2-Small-hf"
OUT = Path(__file__).parents[2] / "prototype/snowy_anime_godot/living/shots"
im = Image.open(sys.argv[1]).convert("RGB")
# the same middle part that to_game.sh cuts out for 16:9
w, h = im.size
k = min(w / 16, h / 9)
im = im.crop((int((w - 16 * k) / 2), int((h - 9 * k) / 2), int((w + 16 * k) / 2), int((h + 9 * k) / 2)))
pr = AutoImageProcessor.from_pretrained(ID)
mo = AutoModelForDepthEstimation.from_pretrained(ID)
with torch.no_grad():
    d = mo(**pr(images=im, return_tensors="pt")).predicted_depth[0].numpy()
lo, hi = np.percentile(d, (1, 99))
d = np.clip((d - lo) / (hi - lo), 0, 1)
p = Image.fromarray((d * 255).astype("uint8")).resize((960, 540), Image.BICUBIC)
p = p.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(3))      # near things keep their own edge; the stretch falls behind them
p.save(OUT / f"{sys.argv[2]}_near.png")
print(sys.argv[2], "depth ok")
