"""Contact sheet for samples/city_overview: 3x2 grid of the 6 candidates, labels under each."""
from pathlib import Path

from PIL import Image, ImageDraw

D = Path(__file__).parent.parent / "samples" / "city_overview"
NAMES = ["T1_text", "T2_text", "G1_guide", "G2_guide", "R1_refine", "R2_refine"]
TW, TH, LAB = 768, 512, 28
sheet = Image.new("RGB", (TW * 3, (TH + LAB) * 2), (12, 12, 16))
draw = ImageDraw.Draw(sheet)
for i, n in enumerate(NAMES):
    p = D / f"{n}.png"
    x, y = (i % 3) * TW, (i // 3) * (TH + LAB)
    if p.exists():
        with Image.open(p) as im:
            sheet.paste(im.convert("RGB").resize((TW, TH)), (x, y))
    draw.text((x + 8, y + TH + 6), n if p.exists() else f"{n} (missing)", fill=(220, 220, 220))
sheet.save(D / "contact_sheet.png")
print("wrote", D / "contact_sheet.png")
