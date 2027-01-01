"""Window glass of each room = where art/_windows/<room> differs from art/<room>. Writes glass/<name>.png (white = glass) and a contact sheet."""
import ast, re
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from shapes import OUT, PANES
HERE = Path(__file__).parent
ROOT = HERE.parents[1]
ART = ROOT / "prototype/snowy_anime_godot/art"
src = (ROOT / "kaggle/build_rooms_night_v1.py").read_text()
env = {}
exec(src[src.index("B, L ="):src.index("TEST =")], env)
# corrections in parts of the picture: cut = not glass, add = glass the old pass had not found ("blue" = only its blue parts)
CUT = {"interior_RB_R2": [(.20, .38, .28, .60)], "business_tower_lobby": [(.19, .10, .325, .62), (.60, .10, .90, .70)],
       }
ADD = {"interior_SS_R2": ("all", [(.0, .11), (.155, .125), (.185, .17), (.185, .30), (.16, .36), (.175, .42), (.20, .47), (.205, .70), (.165, .855), (.0, .875)]),
       "interior_AM_R2": ("blue", [(.0, .0), (.40, .0), (.48, .07), (.48, .35), (.30, .62), (.0, .62)])}
def draw(polys, w, h):
    im = Image.new("L", (w, h))
    for p in polys:
        ImageDraw.Draw(im).polygon([(x * w / 960, y * h / 540) for x, y in p], fill=255)
    return nd.gaussian_filter(np.asarray(im).astype(float), 8, mode="nearest") > 127


sheet = Image.new("RGB", (4 * 480, 5 * 270))
for k, room in enumerate(env["ROOMS"]):
    a = Image.open(ART / room).convert("RGB")
    f = ART / "_windows" / room
    m = np.zeros((a.height, a.width), bool)
    if f.exists():
        b = Image.open(f).convert("RGB").resize(a.size, Image.LANCZOS)
        d = np.abs(np.asarray(a).astype(int) - np.asarray(b)).max(2)
        d = nd.uniform_filter(d.astype(float), 9) > 14
        d = nd.binary_closing(d, iterations=3)
        lab, n = nd.label(d)
        size = nd.sum(d, lab, range(1, n + 1))
        m = np.isin(lab, [i + 1 for i, s in enumerate(size) if s > d.size * 0.002])
    name = Path(room).stem
    h, w = m.shape
    if name in ADD:
        kind, poly = ADD[name]
        im = Image.new("L", (w, h))
        ImageDraw.Draw(im).polygon([(x * w, y * h) for x, y in poly], fill=255)
        add = np.asarray(im) > 0
        if kind == "blue":
            c = np.asarray(Image.open(f).convert("RGB").resize((w, h))).astype(int)
            add &= (c[..., 2] > c[..., 0] + 12) & (c[..., 2] > c[..., 1] - 4)
            add = nd.binary_opening(nd.binary_closing(add, iterations=3), iterations=3)
        m = m | add
    for x0, y0, x1, y1 in CUT.get(name, []):
        m[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)] = False
    if name == "interior_AM_R2":
        m &= draw([OUT[name]], w, h)
    else:
        m = nd.binary_fill_holes(nd.gaussian_filter(np.pad(m, 40, mode="edge").astype(float), 9)[40:-40, 40:-40] > 0.5)
    if name == "master_style_boys_workshop":     # the see-through screen stands before the glass
        m &= ~draw([[(240, 199), (398, 164), (398, 290), (240, 300)]], w, h)
    if name in PANES:
        m = draw(PANES[name], w, h)
    Image.fromarray((m * 255).astype(np.uint8)).save(HERE / "glass" / f"{name}.png")
    show = np.asarray(Image.open(f if f.exists() else ART / room).convert("RGB").resize((480, 270))).copy()
    s = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).resize((480, 270))) > 128
    show[s] = (show[s] * 0.4 + np.array([255, 0, 200]) * 0.6).astype(np.uint8)
    sheet.paste(Image.fromarray(show), (k % 4 * 480, k // 4 * 270))
    print(k, name, a.size, f.exists(), f"{m.mean():.1%}")
sheet.save(HERE / "glass_sheet.jpg")
