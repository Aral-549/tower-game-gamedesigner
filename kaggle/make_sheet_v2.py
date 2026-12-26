"""Labeled contact sheet + simple numbers for samples/world_v2.

Run: python make_sheet_v2.py
lum = mean luminance 0-255 (over 110 = not low-key).
pal = share of pixels within RGB distance 60 of Night Navy / Indigo / Violet / Dusk Lilac.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

DIR = Path(__file__).parent.parent / "samples" / "world_v2"
W, LABEL = 384, 26
SHADOWS = [(0x0B, 0x0E, 0x24), (0x1C, 0x1F, 0x4A), (0x3A, 0x2C, 0x6B), (0x6E, 0x5A, 0x9E)]

files = sorted(p for p in DIR.glob("[0-9][0-9]_*.png"))
assert len(files) == 15, f"expected 15 images, got {len(files)}"
try:
    font = ImageFont.truetype("arial.ttf", 15)
except OSError:
    font = ImageFont.load_default()

sheet = Image.new("RGB", (3 * W, 5 * (W + LABEL)), (11, 14, 36))
draw = ImageDraw.Draw(sheet)
stats = {}
for k, f in enumerate(files):
    img = Image.open(f).convert("RGB")
    small = img.resize((128, 128))
    px = list(small.getdata())
    lum = sum(0.299 * r + 0.587 * g + 0.114 * b for r, g, b in px) / len(px)
    near = sum(1 for p in px if min(sum((a - b) ** 2 for a, b in zip(p, s)) for s in SHADOWS) < 3600)
    stats[f.stem] = {"lum": round(lum), "pal": round(near / len(px), 2)}
    x, y = (k % 3) * W, (k // 3) * (W + LABEL)
    sheet.paste(img.resize((W, W)), (x, y + LABEL))
    draw.text((x + 6, y + 5), f"{f.stem}  lum {stats[f.stem]['lum']} pal {stats[f.stem]['pal']}",
              fill=(232, 236, 245), font=font)

sheet.save(DIR / "contact_sheet.png")
(DIR / "stats.json").write_text(json.dumps(stats, indent=2))
print(json.dumps(stats, indent=1))
print("wrote", DIR / "contact_sheet.png")
