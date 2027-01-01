"""Cuts the figure of a shot out as its own layer and fills the place behind it. SAM (Apache 2.0).
Run: cut_out.py <small picture> <shot name> x,y [x,y ...] [-x,y ...]     (points on the small picture; '-' = not the figure)"""
import sys
from pathlib import Path
import numpy as np
import torch
from PIL import Image, ImageFilter
from scipy import ndimage as nd
from transformers import SamModel, SamProcessor

OUT = Path(__file__).parents[2] / "prototype/snowy_anime_godot/living/shots"
im = Image.open(sys.argv[1]).convert("RGB")
pts = [[int(v) for v in a.removeprefix("n").split(",")] for a in sys.argv[3:]]
lab = [0 if a.startswith("n") else 1 for a in sys.argv[3:]]
pr, mo = SamProcessor.from_pretrained("facebook/sam-vit-base"), SamModel.from_pretrained("facebook/sam-vit-base")
x = pr(im, input_points=[[pts]], input_labels=[[lab]], return_tensors="pt")
with torch.no_grad():
    o = mo(**x, multimask_output=False)
m = pr.image_processor.post_process_masks(o.pred_masks, x["original_sizes"], x["reshaped_input_sizes"])[0][0, 0].numpy()
n, k = nd.label(m)
m = nd.binary_fill_holes(n == 1 + np.argmax(nd.sum(m, n, range(1, k + 1))))
w, h = im.size
big = Image.open(OUT / f"{sys.argv[2]}.jpg").convert("RGB")
c = min(w / 16, h / 9)
box = (int((w - 16 * c) / 2), int((h - 9 * c) / 2), int((w + 16 * c) / 2), int((h + 9 * c) / 2))
a = Image.fromarray((m * 255).astype("uint8")).crop(box).resize(big.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(5))
a = np.clip((np.asarray(a).astype(float) / 255 - 0.42) / 0.16, 0, 1)
px = np.asarray(big)
fig = np.dstack([px, (a * 255).astype("uint8")])
Image.fromarray(fig, "RGBA").save(OUT / f"{sys.argv[2]}_cut.png")
hole = nd.binary_dilation(a[::4, ::4] > 0.01, iterations=7)
small = np.asarray(big.resize((hole.shape[1], hole.shape[0]), Image.LANCZOS)).astype(float)
ix = nd.distance_transform_edt(hole, return_distances=False, return_indices=True)
f = small[tuple(ix)]
for s in (14, 7, 3):                     # soft where nobody looks, true at the rim
    b = np.dstack([nd.gaussian_filter(f[..., i], s) for i in range(3)])
    f = np.where(hole[..., None], b, small)
H = Image.fromarray((hole * 255).astype("uint8")).resize(big.size, Image.BILINEAR)
F = Image.fromarray(f.clip(0, 255).astype("uint8")).resize(big.size, Image.BICUBIC)
big.paste(F, (0, 0), H)
big.save(OUT / f"{sys.argv[2]}_back.jpg", quality=92)
Image.fromarray(fig, "RGBA").resize((1280, 720)).save(Path.home() / f".cache/tower-art/up/{sys.argv[2]}_cut_small.png")
print("figure covers", round(float(m.mean()), 3))
