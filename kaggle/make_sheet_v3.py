"""Labeled contact sheets + numbers for samples/world_v3.

Run: python make_sheet_v3.py
Makes passA/contact_sheet.png, passB/contact_sheet.png and, for the final pick in
world_v3/ root (copied there by hand after review), contact_sheet.png.
lum = mean luminance 0-255. pal = share of pixels near Night Navy/Indigo/Violet/Dusk Lilac.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).parent.parent / "samples" / "world_v3"
W, LABEL = 384, 26
SHADOWS = [(0x0B, 0x0E, 0x24), (0x1C, 0x1F, 0x4A), (0x3A, 0x2C, 0x6B), (0x6E, 0x5A, 0x9E)]
try:
    FONT = ImageFont.truetype("arial.ttf", 15)
except OSError:
    FONT = ImageFont.load_default()


def sheet(d, tag=""):
    files = sorted(d.glob("[0-9][0-9]_*.png"))
    if len(files) != 15:
        print("skip", d, len(files))
        return
    out = Image.new("RGB", (3 * W, 5 * (W + LABEL)), (11, 14, 36))
    draw = ImageDraw.Draw(out)
    stats = {}
    for k, f in enumerate(files):
        img = Image.open(f).convert("RGB")
        px = list(img.resize((128, 128)).getdata())
        lum = sum(0.299 * r + 0.587 * g + 0.114 * b for r, g, b in px) / len(px)
        near = sum(1 for p in px if min(sum((a - b) ** 2 for a, b in zip(p, s)) for s in SHADOWS) < 3600)
        st = {"lum": round(lum), "pal": round(near / len(px), 2)}
        stats[f.stem] = st
        x, y = (k % 3) * W, (k // 3) * (W + LABEL)
        out.paste(img.resize((W, W)), (x, y + LABEL))
        src = ""
        j = f.with_suffix(".json")
        if tag and j.exists():
            src = " " + json.loads(j.read_text()).get("pass", "")
        draw.text((x + 6, y + 5), f"{f.stem}{src}  lum {st['lum']} pal {st['pal']}",
                  fill=(232, 236, 245), font=FONT)
    out.save(d / "contact_sheet.png")
    (d / "stats.json").write_text(json.dumps(stats, indent=2))
    print("wrote", d / "contact_sheet.png")


for sub in sys.argv[1:] or ["passA", "passB", "."]:
    sheet((ROOT / sub).resolve(), tag="pass" if sub == "." else "")
