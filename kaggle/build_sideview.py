"""Builds the side-view parallax layer run for Kaggle (T4).

Run: python build_sideview.py <kaggle_username>
Writes:
  kaggle/sideview_ref/   dataset: R2_refine.png (style ref) + painted guides (L0..L4)
  kaggle/sideview_v1/    sideview_v1.ipynb + kernel-metadata.json
  samples/sideview_v1/guides/  guide + mask PNGs (masks are used later for the cutout)

Each layer is 3072x1024 and tiles left/right:
  - the guide is drawn with wrap-around (every shape drawn at x-W, x, x+W),
  - the UNet convs use circular padding in x only,
  - the latent is padded circularly before VAE decode, then cropped.
Look: IP-adapter (SDXL, ViT-H) from R2_refine.png + img2img from the guide.
Same base model, VAE, scheduler and pip line as build_city_overview.py.
"""
import json
import random
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).parent
ROOT = HERE.parent
REF_DIR = HERE / "sideview_ref"
OUT_DIR = HERE / "sideview_v1"
GUIDE_OUT = ROOT / "samples" / "sideview_v1" / "guides"
SLUG = "sideview-v1"
DS_SLUG = "sideview-style-ref"
NB_NAME = "sideview_v1.ipynb"
W, H = 3072, 1024
KEY = (176, 88, 136)  # flat pink-haze key behind L1-L4 (cut out later)


class P:
    """Draws on the guide and its mask at once, wrapping around left/right."""

    def __init__(self, bg, sky=None):
        self.im = sky.copy() if sky else Image.new("RGB", (W, H), bg)
        self.mk = Image.new("L", (W, H), 0)
        self.d = ImageDraw.Draw(self.im)
        self.m = ImageDraw.Draw(self.mk)

    def _each(self, fn, pts, mask=True, **kw):
        for s in (-W, 0, W):
            sp = [(x + s, y) for x, y in pts]
            getattr(self.d, fn)(sp, **kw)
            if mask:
                mkw = {k: (255 if k in ("fill", "outline") and v is not None else v)
                       for k, v in kw.items()}
                getattr(self.m, fn)(sp, **mkw)

    def rect(self, x0, y0, x1, y1, fill, mask=True):
        self._each("rectangle", [(x0, y0), (x1, y1)], mask, fill=fill)

    def poly(self, pts, fill, mask=True):
        self._each("polygon", pts, mask, fill=fill)

    def line(self, pts, fill, width, mask=True):
        self._each("line", pts, mask, fill=fill, width=width)

    def ellipse(self, x0, y0, x1, y1, fill, mask=True):
        self._each("ellipse", [(x0, y0), (x1, y1)], mask, fill=fill)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def sky_guide():
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    stops = [(0, (16, 14, 44)), (380, (44, 30, 86)), (700, (120, 58, 112)), (1024, (176, 88, 136))]
    for y in range(H):
        for (y0, c0), (y1, c1) in zip(stops, stops[1:]):
            if y0 <= y <= y1:
                d.line([(0, y), (W, y)], fill=lerp(c0, c1, (y - y0) / (y1 - y0)))
    rnd = random.Random(11)
    for _ in range(14):  # soft cloud streaks
        x, y = rnd.randint(0, W), rnd.randint(120, 640)
        w = rnd.randint(300, 900)
        for s in (-W, 0, W):
            d.ellipse([x + s, y, x + s + w, y + rnd.randint(14, 30)], fill=(96, 56, 112))
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse([2080, 100, 2340, 360], fill=(70, 50, 80))
    im = Image.composite(Image.new("RGB", (W, H), (150, 110, 150)), im,
                         glow.convert("L").filter(ImageFilter.GaussianBlur(60)))
    d = ImageDraw.Draw(im)
    d.ellipse([2160, 180, 2260, 280], fill=(232, 228, 238))
    return im.filter(ImageFilter.GaussianBlur(5))


def far_skyline():
    rnd = random.Random(21)
    p = P(KEY)
    tone = (78, 44, 96)
    p.rect(0, 640, W, H, tone)
    x = 0
    while x < W:
        w = rnd.randint(70, 210)
        top = rnd.randint(260, 600)
        p.rect(x, top, x + w, H, lerp(tone, (60, 34, 80), rnd.random()))
        if rnd.random() < 0.35:  # spire
            cx = x + w // 2
            p.poly([(x + w * 0.25, top), (cx, top - rnd.randint(150, 280)), (x + w * 0.75, top)], tone)
        if rnd.random() < 0.4:  # antennas
            ax = x + rnd.randint(10, max(11, w - 10))
            p.line([(ax, top), (ax, top - rnd.randint(40, 110))], tone, 4)
        for _ in range(rnd.randint(2, 8)):  # few tiny lights
            lx, ly = x + rnd.randint(5, max(6, w - 5)), rnd.randint(top + 10, 900)
            p.rect(lx, ly, lx + 4, ly + 3, (230, 130, 170))
        x += w + rnd.randint(-20, 40)
    # one tall lattice spire (R2 left tower) and one needle spire
    for cx in (700, 2000):
        p.rect(cx - 30, 120, cx + 30, H, (56, 30, 74))
        p.poly([(cx - 30, 120), (cx, 0), (cx + 30, 120)], (56, 30, 74))
        for py in range(170, 620, 90):
            p.rect(cx - 70, py, cx + 70, py + 12, (56, 30, 74))
    return p


def mid_buildings():
    rnd = random.Random(31)
    p = P(KEY)
    base = (40, 26, 62)
    p.rect(0, 760, W, H, base)
    x = 0
    while x < W:
        w = rnd.randint(160, 360)
        top = rnd.randint(170, 470)
        col = lerp(base, (52, 34, 78), rnd.random())
        p.rect(x, top, x + w, H, col)
        # setback block on top
        if rnd.random() < 0.6:
            sw = int(w * rnd.uniform(0.4, 0.7))
            sx = x + rnd.randint(0, w - sw)
            st = top - rnd.randint(50, 130)
            p.rect(sx, st, sx + sw, top, col)
            top2 = st
        else:
            top2 = top
        # roof junk: tanks, antennas
        for _ in range(rnd.randint(1, 3)):
            rx = x + rnd.randint(10, w - 40)
            kind = rnd.random()
            if kind < 0.4:
                p.rect(rx, top2 - 34, rx + 30, top2, (30, 20, 46))
            else:
                p.line([(rx, top2), (rx, top2 - rnd.randint(40, 120))], (30, 20, 46), 4)
        # windows: lit rows, mostly dark
        for wy in range(top + 20, 900, 34):
            for wx in range(x + 14, x + w - 20, 26):
                r = rnd.random()
                if r < 0.10:
                    p.rect(wx, wy, wx + 12, wy + 16, (255, 180, 92))
                elif r < 0.14:
                    p.rect(wx, wy, wx + 12, wy + 16, (120, 170, 220))
        # vertical neon sign (no letters)
        if rnd.random() < 0.55:
            nx = x + rnd.choice([8, w - 30])
            ny = rnd.randint(top + 40, 600)
            c = rnd.choice([(255, 46, 154), (255, 122, 200), (46, 230, 240)])
            p.rect(nx, ny, nx + 20, ny + rnd.randint(90, 200), c)
        x += w + rnd.randint(-30, 20)
    return p


DOORS = {"noodle": 880, "shop": 2140}  # door centre x in layer pixels (also used by Godot)
GROUND_Y = 880  # pavement top


def street_level():
    rnd = random.Random(41)
    p = P(KEY)
    wall = (34, 22, 52)
    x = 0
    while x < W:  # facade blocks, two floors visible
        w = rnd.randint(260, 460)
        top = rnd.randint(300, 400)
        p.rect(x, top, x + w, GROUND_Y, lerp(wall, (46, 30, 66), rnd.random()))
        # upper floor windows
        for wx in range(x + 30, x + w - 60, 90):
            lit = rnd.random() < 0.4
            p.rect(wx, top + 50, wx + 50, top + 120, (255, 176, 92) if lit else (24, 16, 38))
        # pipes
        if rnd.random() < 0.6:
            px = x + rnd.randint(10, w - 20)
            p.rect(px, top, px + 10, GROUND_Y, (60, 44, 70))
        # AC unit
        if rnd.random() < 0.6:
            ax = x + rnd.randint(20, w - 80)
            p.rect(ax, top + 140, ax + 60, top + 180, (70, 60, 84))
        x += w
    # shopfronts along the ground floor
    x = 40
    while x < W:
        w = rnd.randint(180, 300)
        if not any(abs(x + w / 2 - dx) < 300 for dx in DOORS.values()):
            c = rnd.choice([(255, 176, 92), (255, 122, 200), (120, 200, 230), (24, 16, 38)])
            p.rect(x, 660, x + w, 860, c)  # lit window
            p.rect(x - 10, 620, x + w + 10, 650, rnd.choice([(150, 40, 90), (40, 90, 110), (90, 60, 40)]))
        x += w + rnd.randint(60, 160)
    # Noodle Corner: warm stall, awning, lanterns, door
    nx = DOORS["noodle"]
    p.rect(nx - 260, 600, nx + 260, 640, (180, 50, 60))         # awning
    p.rect(nx - 240, 660, nx - 70, 860, (255, 180, 92))         # warm counter window
    p.rect(nx - 50, 640, nx + 50, GROUND_Y, (255, 150, 80))     # open door, warm
    p.rect(nx + 70, 760, nx + 250, 870, (90, 50, 40))           # stall counter
    for lx in range(nx - 220, nx + 260, 80):
        p.ellipse(lx, 645, lx + 26, 680, (255, 90, 70))           # lanterns
    p.rect(nx + 200, 450, nx + 226, 600, (255, 46, 154))        # vertical neon
    # Shop: cool cyan window and door
    sx = DOORS["shop"]
    p.rect(sx - 220, 610, sx + 220, 640, (40, 90, 110))
    p.rect(sx - 200, 660, sx - 60, 860, (90, 210, 230))
    p.rect(sx - 45, 650, sx + 45, GROUND_Y, (60, 170, 200))
    p.rect(sx + 60, 660, sx + 200, 860, (90, 210, 230))
    p.rect(sx - 240, 470, sx - 214, 600, (46, 230, 240))
    # wet pavement + curb
    p.rect(0, GROUND_Y, W, H, (22, 16, 36))
    p.rect(0, GROUND_Y, W, GROUND_Y + 10, (70, 50, 90))
    for _ in range(40):  # faint wet streaks
        rx, ry = rnd.randint(0, W), rnd.randint(GROUND_Y + 30, H - 30)
        p.rect(rx, ry, rx + rnd.randint(30, 120), ry + 4, (60, 40, 80))
    for dx, c in ((DOORS["noodle"], (150, 90, 60)), (DOORS["shop"], (50, 110, 130))):
        p.rect(dx - 180, GROUND_Y + 30, dx + 180, GROUND_Y + 60, c)
    return p


def foreground():
    rnd = random.Random(51)
    p = P(KEY)
    dark = (16, 12, 30)
    posts = [380, 1480, 2560]
    for px in posts:
        p.rect(px - 18, 0, px + 18, H, dark)                 # utility pole
        p.rect(px - 90, 120, px + 90, 136, dark)             # crossbar
        p.rect(px + 18, 300, px + 60, 380, dark)             # transformer box
        p.ellipse(px - 6, 220, px + 6, 232, (255, 70, 140))  # tiny lamp
    # sagging cables between posts (wrap)
    for a, b in zip(posts, posts[1:] + [posts[0] + W]):
        for dy, sag in ((124, 90), (140, 130)):
            pts = [(a + (b - a) * t / 20, dy + sag * (1 - (2 * t / 20 - 1) ** 2)) for t in range(21)]
            p.line(pts, dark, 5)
    # railing segments and street junk at the bottom
    for x0, x1 in ((1000, 1300), (2700, 3000)):
        p.rect(x0, 960, x1, 970, dark)
        for rx in range(x0, x1 + 1, 50):
            p.rect(rx, 960, rx + 8, H, dark)
    p.ellipse(560, 950, 720, 1060, dark)   # bags
    p.rect(1740, 930, 1850, H, dark)       # crate stack
    p.rect(1760, 880, 1830, 930, dark)
    return p


# ---- 2.5D guides (owner ask 2026-12-26: three-quarter side view, not flat elevation) ----
# Camera a little above the street and turned a little: vertical perspective around a
# horizon line HZ, plus a constant sideways shift per unit of depth (so side walls show
# on one side). The shift does not depend on x, so the layer still tiles left/right.
HZ, FOC, SKEW = 600.0, 600.0, 0.35
WALL_BASE = 760.0  # where the building fronts meet the sidewalk (wall plane, z=0)


def proj(x, y, z):
    """Wall-plane point (x, y) moved z toward the camera (z<0) -> screen point."""
    s = FOC / (FOC + z)
    return (x + SKEW * z, HZ + (y - HZ) * s)


def box_front(p, x0, x1, y0, y1, z, fill, side=None):
    """Block front at depth z, plus its right side wall back to the wall plane."""
    a, b, c, d = proj(x0, y0, z), proj(x1, y0, z), proj(x1, y1, z), proj(x0, y1, z)
    if side is not None and z < 0:
        p.poly([b, proj(x1, y0, 0), proj(x1, y1, 0), c], side)
    p.poly([a, b, c, d], fill)


POOLS = []  # (cx, cy, rx, ry, colour): soft light pools, blurred into the street guide


def add_pools(im):
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(glow)
    for cx, cy, rx, ry, c in POOLS:
        for s in (-W, 0, W):
            d.ellipse([cx - rx + s, cy - ry, cx + rx + s, cy + ry], fill=tuple(int(v * 0.5) for v in c))
            d.rectangle([cx - rx * 0.5 + s, WALL_BASE + 6, cx + rx * 0.5 + s, cy + ry * 2],
                        fill=tuple(int(v * 0.22) for v in c))  # long soft reflection
    pad = Image.new("RGB", (W + 200, H))
    pad.paste(glow.crop((W - 100, 0, W, H)), (0, 0)); pad.paste(glow, (100, 0))
    pad.paste(glow.crop((0, 0, 100, H)), (W + 100, 0))
    glow = pad.filter(ImageFilter.GaussianBlur(28)).crop((100, 0, W + 100, H))
    from PIL import ImageChops
    return ImageChops.add(im, glow)


def street_25d():
    POOLS.clear()
    rnd = random.Random(61)
    p = P(KEY)
    # sidewalk, receding: wall base (z=0) down to the curb (z=-360)
    zc = -360
    p.rect(0, WALL_BASE - 4, W, H, (24, 18, 38))
    for i in range(1, 9):  # paving rows, closer together as they recede
        z = zc * i / 9
        y = proj(0, WALL_BASE, z)[1]
        p.line([(0, y), (W, y)], (62, 48, 86), 3)
    for x in range(0, W, 120):  # paving joints, slanted by the turn of the camera
        p.line([proj(x, WALL_BASE, 0), proj(x, WALL_BASE, zc)], (58, 44, 80), 3)
    cy = proj(0, WALL_BASE, zc)[1]
    p.rect(0, cy, W, cy + 14, (70, 56, 86))  # curb top
    p.rect(0, cy + 14, W, H, (14, 12, 26))   # curb face + road
    # facades, back to front; some blocks stand forward (z<0) so side walls show
    x = 0
    blocks = []
    while x < W:
        w = rnd.randint(260, 440)
        w = W - x if W - x < 300 else w
        blocks.append((x, w, rnd.randint(260, 360), rnd.choice([0, 0, -30, -60])))
        x += w
    for x, w, top, z in sorted(blocks, key=lambda b: -b[3]):
        wall = lerp((34, 22, 52), (48, 32, 68), rnd.random())
        box_front(p, x, x + w, top, WALL_BASE, z, wall, side=(20, 14, 34))
        for wx in range(x + 30, x + w - 70, 100):  # upper windows + balconies
            lit = rnd.random() < 0.4
            fa = proj(wx, 410, z); fb = proj(wx + 56, 480, z)
            p.rect(fa[0], fa[1], fb[0], fb[1], (255, 176, 92) if lit else (22, 16, 36))
            if rnd.random() < 0.5:
                zb = z - 55
                p.poly([proj(wx - 10, 490, z), proj(wx + 66, 490, z),
                        proj(wx + 66, 490, zb), proj(wx - 10, 490, zb)], (18, 12, 30))  # slab underside
                for k in range(0, 80, 12):
                    p.line([proj(wx - 10 + k, 490, zb), proj(wx - 10 + k, 452, zb)], (18, 12, 30), 3)
                p.line([proj(wx - 10, 452, zb), proj(wx + 66, 452, zb)], (18, 12, 30), 4)
        if rnd.random() < 0.6:  # pipe
            px = x + rnd.randint(10, w - 20)
            p.poly([proj(px, top, z), proj(px + 10, top, z), proj(px + 10, WALL_BASE, z),
                    proj(px, WALL_BASE, z)], (62, 46, 72))
        # shopfront at ground floor, with an awning sticking out and its shadow
        if not any(abs(x + w / 2 - dx) < 320 for dx in DOORS.values()):
            c = rnd.choice([(230, 150, 80), (230, 110, 180), (110, 180, 210), (22, 16, 36)])
            a = proj(x + 30, 590, z); b = proj(x + w - 30, 740, z)
            p.rect(a[0], a[1], b[0], b[1], c)
            aw = rnd.choice([(130, 36, 80), (36, 80, 100), (80, 52, 36)])
            p.poly([proj(x + 20, WALL_BASE, z), proj(x + w - 20, WALL_BASE, z),
                    proj(x + w - 20, WALL_BASE, z - 90), proj(x + 20, WALL_BASE, z - 90)], (14, 10, 26))
            p.poly([proj(x + 20, 545, z), proj(x + w - 20, 545, z),
                    proj(x + w - 20, 590, z - 90), proj(x + 20, 590, z - 90)], aw)
            if c != (22, 16, 36):  # light pool on the wet pavement (soft, added later)
                g = proj(x + w / 2, WALL_BASE, z - 170)
                POOLS.append((g[0], g[1], w * 0.42, 34, c))
        if rnd.random() < 0.5:  # blade sign sticking out toward the camera (no letters)
            sx = x + rnd.choice([24, w - 24])
            col = rnd.choice([(255, 46, 154), (255, 122, 200), (46, 230, 240)])
            p.poly([proj(sx, 380, z), proj(sx, 380, z - 80), proj(sx, 530, z - 80), proj(sx, 530, z)], col)
    # Noodle Corner and Shop, on the wall plane, with awnings, lanterns, light pools
    for key, warm in (("noodle", True), ("shop", False)):
        dx = DOORS[key]
        wcol = (255, 176, 92) if warm else (90, 210, 230)
        aw = (170, 44, 56) if warm else (36, 90, 110)
        p.poly([proj(dx - 270, WALL_BASE, 0), proj(dx + 270, WALL_BASE, 0),
                proj(dx + 270, WALL_BASE, -110), proj(dx - 270, WALL_BASE, -110)], (12, 9, 22))
        a = proj(dx - 250, 590, 0); b = proj(dx - 70, 740, 0)
        p.rect(a[0], a[1], b[0], b[1], wcol)
        a = proj(dx + 70, 590, 0); b = proj(dx + 250, 740, 0)
        p.rect(a[0], a[1], b[0], b[1], wcol)
        a = proj(dx - 50, 560, 0); b = proj(dx + 50, WALL_BASE, 0)
        p.rect(a[0], a[1], b[0], b[1], lerp(wcol, (255, 255, 255), 0.1))  # open door
        p.poly([proj(dx - 270, 535, 0), proj(dx + 270, 535, 0),
                proj(dx + 270, 590, -110), proj(dx - 270, 590, -110)], aw)
        if warm:
            for lx in range(dx - 240, dx + 260, 80):
                q = proj(lx, 600, -100)
                p.ellipse(q[0], q[1], q[0] + 26, q[1] + 36, (255, 90, 70))
        g = proj(dx, WALL_BASE, -190)
        POOLS.append((g[0], g[1], 240, 40, wcol))
        sx = dx + (200 if warm else -240)
        sc = (255, 46, 154) if warm else (46, 230, 240)
        p.poly([proj(sx, 360, 0), proj(sx, 360, -90), proj(sx, 520, -90), proj(sx, 520, 0)], sc)
    return p


OSKEW = 0.9  # run 6: steeper oblique so side walls are 80-160 px wide and survive painting
ALLEY = 90   # dark alley at both tile edges, identical in every variant: variants join here


def oproj(x, y, z):
    s = FOC / (FOC + z)
    return (x + OSKEW * z, HZ + (y - HZ) * s)


def shop_glass(p, x0, y0, x1, y1, z, col, rnd):
    """Lit shop window with an interior: back wall, shelves, lamps, counter, stools, mullions,
    one reflection streak. Not one flat fill."""
    q = lambda x, y: oproj(x, y, z)
    steps = 6
    for i in range(steps):  # vertical gradient, brighter near the lamps at the top
        ya = y0 + (y1 - y0) * i / steps; yb = y0 + (y1 - y0) * (i + 1) / steps
        c = lerp(col, lerp(col, (20, 14, 30), 0.55), i / (steps - 1))
        p.poly([q(x0, ya), q(x1, ya), q(x1, yb), q(x0, yb)], c)
    dark = lerp(col, (10, 8, 18), 0.75)
    for sy in range(int(y0 + 34), int(y1 - 50), 30):  # shelves with goods
        p.line([q(x0 + 10, sy), q(x1 - 10, sy)], dark, 3)
        for gx in range(int(x0 + 14), int(x1 - 18), rnd.randint(14, 22)):
            if rnd.random() < 0.6:
                h = rnd.randint(8, 18)
                p.poly([q(gx, sy - h), q(gx + 8, sy - h), q(gx + 8, sy), q(gx, sy)],
                       lerp(col, (255, 255, 255) if rnd.random() < 0.3 else dark, 0.4))
    for lx in range(int(x0 + 30), int(x1 - 20), rnd.randint(60, 90)):  # hanging lamps
        a = q(lx, y0); b = q(lx, y0 + 18)
        p.line([a, b], dark, 2)
        p.ellipse(b[0] - 7, b[1], b[0] + 7, b[1] + 9, lerp(col, (255, 250, 230), 0.7))
    a = q(x0, y1 - 34)  # counter and stools
    p.poly([q(x0, y1 - 34), q(x1, y1 - 34), q(x1, y1), q(x0, y1)], dark)
    for sx in range(int(x0 + 20), int(x1 - 20), 46):
        p.poly([q(sx, y1 - 52), q(sx + 18, y1 - 52), q(sx + 18, y1 - 46), q(sx, y1 - 46)], (12, 9, 20))
        p.line([q(sx + 9, y1 - 46), q(sx + 9, y1 - 34)], (12, 9, 20), 3)
    for mx in range(int(x0), int(x1) + 1, max(60, int((x1 - x0) / 3))):  # mullions + frame
        p.line([q(mx, y0), q(mx, y1)], (14, 10, 24), 5)
    p.line([q(x0, y0), q(x1, y0)], (14, 10, 24), 6)
    rx = x0 + (x1 - x0) * rnd.uniform(0.2, 0.6)  # one diagonal reflection streak on the glass
    p.poly([q(rx, y0 + 4), q(rx + 22, y0 + 4), q(rx - 18, y1 - 36), q(rx - 40, y1 - 36)],
           lerp(col, (255, 255, 255), 0.35))


def street_obl(seed, doors):
    """Run 6 street guide: strong three-quarter view. Blocks step forward and back so wide side
    walls show; awnings, blade signs and AC units stick out toward the camera; lit windows
    have interiors. Tile edges are the same dark alley in every variant."""
    POOLS.clear()
    rnd = random.Random(seed)
    p = P(KEY)
    zc = -360
    p.rect(0, WALL_BASE - 4, W, H, (24, 18, 38))
    for i in range(1, 9):
        y = oproj(0, WALL_BASE, zc * i / 9)[1]
        p.line([(0, y), (W, y)], (62, 48, 86), 3)
    for x in range(0, W, 120):
        p.line([oproj(x, WALL_BASE, 0), oproj(x, WALL_BASE, zc)], (58, 44, 80), 3)
    cy = oproj(0, WALL_BASE, zc)[1]
    p.rect(0, cy, W, cy + 14, (70, 56, 86))
    p.rect(0, cy + 14, W, H, (14, 12, 26))
    # alley at the seam: a deep, dark gap with one pipe, same in all variants
    for ax in (-ALLEY, W - ALLEY):
        p.poly([oproj(ax, 300, 60), oproj(ax + 2 * ALLEY, 300, 60),
                oproj(ax + 2 * ALLEY, WALL_BASE, 60), oproj(ax, WALL_BASE, 60)], (10, 8, 18))
        p.line([oproj(ax + ALLEY, 300, 60), oproj(ax + ALLEY, WALL_BASE, 60)], (40, 30, 52), 6)
    x = ALLEY
    blocks = []
    zs = [0, -90, -180]
    while x < W - ALLEY:
        w = rnd.randint(300, 460)
        if W - ALLEY - x < 360:
            w = W - ALLEY - x
        z = zs[len(blocks) % 3] if rnd.random() < 0.7 else rnd.choice(zs)
        blocks.append((x, w, rnd.randint(240, 340), z))
        x += w
    if doors:  # door blocks sit on the wall plane so the Godot door x stays exact
        blocks = [(bx, bw, bt, 0 if any(bx - 60 < dx < bx + bw + 60 for dx in DOORS.values()) else bz)
                  for bx, bw, bt, bz in blocks]
    blocks[0] = blocks[0][:3] + (0,)    # blocks next to the seam alley stay on the wall plane,
    blocks[-1] = blocks[-1][:3] + (0,)  # so every variant meets the next one the same way
    for bx, bw, top, z in sorted(blocks, key=lambda b: -b[3]):
        q = lambda xx, yy, zz=z: oproj(xx, yy, zz)
        wall = lerp((34, 22, 52), (52, 36, 72), rnd.random())
        side = lerp(wall, (8, 6, 16), 0.5)
        if z < 0:  # both side walls back to the wall plane, with dark window slots
            for ex in (bx, bx + bw):
                p.poly([q(ex, top), oproj(ex, top, 0), oproj(ex, WALL_BASE, 0), q(ex, WALL_BASE)], side)
                for wy in range(top + 40, 700, 70):
                    zz = z * 0.5
                    a = oproj(ex, wy, zz - 15); b = oproj(ex, wy + 36, zz + 15)
                    if rnd.random() < 0.35:
                        p.poly([a, oproj(ex, wy, zz + 15), b, oproj(ex, wy + 36, zz - 15)], (255, 176, 92))
        p.poly([q(bx, top), q(bx + bw, top), q(bx + bw, WALL_BASE), q(bx, WALL_BASE)], wall)
        p.poly([q(bx - 6, top - 14), q(bx + bw + 6, top - 14), q(bx + bw + 6, top), q(bx - 6, top)],
               lerp(wall, (8, 6, 16), 0.3))  # parapet
        for wx in range(bx + 30, bx + bw - 70, 100):  # upper windows, balconies, AC units
            lit = rnd.random() < 0.4
            a = q(wx, 400); b = q(wx + 56, 474)
            if lit:
                shop_glass(p, wx, 400, wx + 56, 474, z, (255, 176, 92), rnd)
            else:
                p.rect(a[0], a[1], b[0], b[1], (22, 16, 36))
            if rnd.random() < 0.5:
                zb = z - 70
                p.poly([q(wx - 10, 490), q(wx + 66, 490), q(wx + 66, 490, zb), q(wx - 10, 490, zb)],
                       (18, 12, 30))
                for k in range(0, 80, 12):
                    p.line([q(wx - 10 + k, 490, zb), q(wx - 10 + k, 452, zb)], (18, 12, 30), 3)
                p.line([q(wx - 10, 452, zb), q(wx + 66, 452, zb)], (18, 12, 30), 4)
            elif rnd.random() < 0.5:  # AC box sticking out
                za = z - 40
                p.poly([q(wx + 60, 480), q(wx + 92, 480), q(wx + 92, 480, za), q(wx + 60, 480, za)],
                       (40, 34, 52))
                p.poly([q(wx + 60, 480, za), q(wx + 92, 480, za), q(wx + 92, 506, za), q(wx + 60, 506, za)],
                       (30, 26, 42))
        is_door = doors and any(abs(bx + bw / 2 - dx) < 320 for dx in DOORS.values())
        if not is_door:
            c = rnd.choice([(230, 150, 80), (230, 110, 180), (110, 180, 210), (180, 220, 140), None])
            if c is None:  # closed shutter
                a = q(bx + 30, 590); b = q(bx + bw - 30, 740)
                p.rect(a[0], a[1], b[0], b[1], (30, 26, 40))
                for sy in range(596, 740, 10):
                    p.line([q(bx + 30, sy), q(bx + bw - 30, sy)], (20, 16, 30), 2)
            else:
                shop_glass(p, bx + 30, 590, bx + bw - 30, 740, z, c, rnd)
                g = q(bx + bw / 2, WALL_BASE, z - 170)
                POOLS.append((g[0], g[1], bw * 0.42, 34, c))
            aw = rnd.choice([(130, 36, 80), (36, 80, 100), (80, 52, 36), (60, 70, 40)])
            za = z - 150
            p.poly([q(bx + 20, WALL_BASE), q(bx + bw - 20, WALL_BASE), q(bx + bw - 20, WALL_BASE, za),
                    q(bx + 20, WALL_BASE, za)], (14, 10, 26))  # awning shadow
            p.poly([q(bx + 20, 545), q(bx + bw - 20, 545), q(bx + bw - 20, 595, za),
                    q(bx + 20, 595, za)], aw)
            p.poly([q(bx + 20, 595, za), q(bx + bw - 20, 595, za), q(bx + bw - 20, 612, za),
                    q(bx + 20, 612, za)], lerp(aw, (8, 6, 16), 0.5))  # awning front lip
        if rnd.random() < 0.6:  # blade sign toward the camera, thick, with an edge face
            sx = bx + rnd.choice([24, bw - 24])
            col = rnd.choice([(255, 46, 154), (255, 122, 200), (46, 230, 240), (255, 200, 60)])
            zs0, zs1 = z - 20, z - 140
            p.poly([q(sx, 380, zs0), q(sx, 380, zs1), q(sx, 530, zs1), q(sx, 530, zs0)], col)
            p.poly([q(sx, 380, zs1), q(sx + 10, 380, zs1), q(sx + 10, 530, zs1), q(sx, 530, zs1)],
                   lerp(col, (10, 8, 18), 0.6))
            p.line([q(sx, 372, z), q(sx, 372, zs1)], (30, 24, 40), 4)  # bracket
    if doors:
        for key, warm in (("noodle", True), ("shop", False)):
            dx = DOORS[key]
            wcol = (255, 176, 92) if warm else (90, 210, 230)
            aw = (170, 44, 56) if warm else (36, 90, 110)
            q = lambda xx, yy, zz=0: oproj(xx, yy, zz)
            p.poly([q(dx - 270, WALL_BASE), q(dx + 270, WALL_BASE), q(dx + 270, WALL_BASE, -160),
                    q(dx - 270, WALL_BASE, -160)], (12, 9, 22))
            shop_glass(p, dx - 250, 590, dx - 70, 740, 0, wcol, rnd)
            shop_glass(p, dx + 70, 590, dx + 250, 740, 0, wcol, rnd)
            a = q(dx - 50, 560); b = q(dx + 50, WALL_BASE)
            p.rect(a[0], a[1], b[0], b[1], lerp(wcol, (255, 255, 255), 0.1))
            p.poly([q(dx - 270, 535), q(dx + 270, 535), q(dx + 270, 595, -160), q(dx - 270, 595, -160)], aw)
            if warm:
                for lx in range(dx - 240, dx + 260, 80):
                    o = q(lx, 610, -150)
                    p.ellipse(o[0], o[1], o[0] + 26, o[1] + 36, (255, 90, 70))
            g = q(dx, WALL_BASE, -190)
            POOLS.append((g[0], g[1], 240, 40, wcol))
            sx = dx + (200 if warm else -240)
            sc = (255, 46, 154) if warm else (46, 230, 240)
            p.poly([q(sx, 360, -20), q(sx, 360, -150), q(sx, 520, -150), q(sx, 520, -20)], sc)
    return p


def near_25d():
    rnd = random.Random(71)
    p = P(KEY)
    base = (38, 26, 60)
    p.rect(0, 700, W, H, base)
    x = 0
    blocks = []
    while x < W:
        w = rnd.randint(180, 380)
        w = W - x if W - x < 220 else w
        blocks.append((x, w, rnd.randint(150, 430), rnd.choice([0, -40, -80, -120])))
        x += w
    for x, w, top, z in sorted(blocks, key=lambda b: -b[3]):
        col = lerp(base, (52, 36, 80), rnd.random())
        box_front(p, x, x + w, top, H + 200, z, col, side=(22, 15, 38))
        for wy in range(top + 24, 900, 44):  # window rows; some balconies
            for wx in range(x + 16, x + w - 24, 30):
                r = rnd.random()
                a = proj(wx, wy, z); b = proj(wx + 14, wy + 20, z)
                if r < 0.10:
                    p.rect(a[0], a[1], b[0], b[1], (255, 180, 92))
                elif r < 0.13:
                    p.rect(a[0], a[1], b[0], b[1], (120, 170, 220))
            if rnd.random() < 0.25:
                zb = z - 40
                p.poly([proj(x + 10, wy + 26, z), proj(x + w - 10, wy + 26, z),
                        proj(x + w - 10, wy + 26, zb), proj(x + 10, wy + 26, zb)], (20, 14, 34))
        for _ in range(rnd.randint(1, 3)):  # roof tanks, antennas
            rx = x + rnd.randint(10, w - 40)
            a = proj(rx, top - 40, z); b = proj(rx + 30, top, z)
            if rnd.random() < 0.4:
                p.rect(a[0], a[1], b[0], b[1], (28, 20, 44))
            else:
                p.line([proj(rx, top, z), proj(rx, top - rnd.randint(50, 130), z)], (28, 20, 44), 4)
        if rnd.random() < 0.55:  # blade sign, no letters
            sx = x + rnd.choice([10, w - 10])
            sy = rnd.randint(top + 40, 560)
            c = rnd.choice([(255, 46, 154), (255, 122, 200), (46, 230, 240)])
            p.poly([proj(sx, sy, z), proj(sx, sy, z - 60), proj(sx, sy + 170, z - 60),
                    proj(sx, sy + 170, z)], c)
    return p


cells = []


def md(t):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": t.strip("\n")})


def code(t):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": t.strip("\n")})


def build_guides():
    REF_DIR.mkdir(exist_ok=True)
    GUIDE_OUT.mkdir(parents=True, exist_ok=True)
    shutil.copy(ROOT / "samples" / "city_overview" / "R2_refine.png", REF_DIR / "R2_refine.png")
    shutil.copy(ROOT / "samples" / "world_v3" / "01_neon_market_noodle_corner.png", REF_DIR / "style_v3_01.png")
    sky = sky_guide()
    sky.save(REF_DIR / "L0_guide.png")
    sky.save(GUIDE_OUT / "L0_guide.png")
    for name, fn in (("L1", far_skyline), ("L2", mid_buildings), ("L3", street_level), ("L4", foreground),
                     ("L2p", near_25d), ("L3p", street_25d),
                     ("L3qa", lambda: street_obl(81, True)), ("L3qb", lambda: street_obl(82, False)),
                     ("L3qc", lambda: street_obl(83, False))):
        p = fn()
        g = p.im.filter(ImageFilter.GaussianBlur(2))
        if (name == "L3p" and CLEAN) or name.startswith("L3q"):
            g = add_pools(g)
        g.save(REF_DIR / f"{name}_guide.png")
        g.save(GUIDE_OUT / f"{name}_guide.png")
        p.mk.save(GUIDE_OUT / f"{name}_mask.png")
    (REF_DIR / "dataset-metadata.json").write_text(json.dumps({
        "title": DS_SLUG, "id": f"{USER}/{DS_SLUG}", "licenses": [{"name": "CC0-1.0"}]}, indent=2))
    (GUIDE_OUT / "layout.json").write_text(json.dumps(
        {"width": W, "height": H, "ground_y": GROUND_Y, "doors": DOORS,
         "p25": {"horizon": HZ, "focal": FOC, "skew": SKEW, "wall_base": WALL_BASE,
                 "curb_y": proj(0, WALL_BASE, -360)[1], "walk_y_z-200": proj(0, WALL_BASE, -200)[1]}},
        indent=2))


USER = sys.argv[1] if len(sys.argv) > 1 else "YOUR_KAGGLE_USERNAME"
# run 1: two variants per layer. run 2 ("l3fix"): L3 came out flat at 0.60/0.68,
# so repaint it harder (0.80/0.88); the guide only fixes the door layout.
JOBS = """[("L0_a", "L0", 0.75, 5101, 0.5), ("L0_b", "L0", 0.82, 5102, 0.6),
        ("L1_a", "L1", 0.62, 5201, 0.5), ("L1_b", "L1", 0.70, 5202, 0.6),
        ("L2_a", "L2", 0.62, 5301, 0.5), ("L2_b", "L2", 0.70, 5302, 0.6),
        ("L3_a", "L3", 0.60, 5401, 0.5), ("L3_b", "L3", 0.68, 5402, 0.6),
        ("L4_a", "L4", 0.50, 5501, 0.45), ("L4_b", "L4", 0.58, 5502, 0.55)]"""
if len(sys.argv) > 2 and sys.argv[2] == "l3fix":
    JOBS = """[("L3_c", "L3", 0.80, 5403, 0.6), ("L3_d", "L3", 0.88, 5404, 0.65)]"""
# run 3 ("v25"): owner asked for a 2.5D three-quarter side view; street + near buildings
# repainted from perspective guides (L3p, L2p)
if len(sys.argv) > 2 and sys.argv[2] == "v25":
    JOBS = """[("L3p_a", "L3p", 0.72, 5601, 0.55), ("L3p_b", "L3p", 0.80, 5602, 0.6),
        ("L2p_a", "L2p", 0.70, 5701, 0.55), ("L2p_b", "L2p", 0.78, 5702, 0.6)]"""
# run 4 ("cn"): run 3 lost the perspective (sidewalk, awnings, side walls melted into a
# flat elevation). Keep the guide's lines with a canny ControlNet, paint harder, less IP.
# job tuple adds the ControlNet scale.
CN = len(sys.argv) > 2 and sys.argv[2] in ("cn", "clean", "obl")
CLEAN = len(sys.argv) > 2 and sys.argv[2] in ("clean", "obl")
if len(sys.argv) > 2 and sys.argv[2] == "obl":
    # run 6: run 5's shop row came out front-on and its glass flat. Strong oblique guides
    # (side walls 80-160 px), detailed window interiors, three shopfront variants (A has the doors)
    # that share the same seam alley, so Godot can chain A|B|C and the row repeats every 42 m.
    JOBS = """[("L3q_a", "L3qa", 0.80, 7101, 0.3, 0.85), ("L3q_b", "L3qb", 0.80, 7102, 0.3, 0.85),
        ("L3q_c", "L3qc", 0.80, 7103, 0.3, 0.85), ("L3q_a2", "L3qa", 0.72, 7104, 0.3, 0.95)]"""
elif CLEAN:
    # run 5: every layer repainted clean (owner feedback: too smudgy, emissives must be crisp)
    JOBS = """[("L0_c", "L0", 0.50, 6101, 0.25, 0.0), ("L1_c", "L1", 0.72, 6201, 0.35, 0.6),
        ("L2_c", "L2", 0.75, 6301, 0.4, 0.6), ("L2p_d", "L2p", 0.78, 6401, 0.4, 0.65),
        ("L3p_e", "L3p", 0.78, 6501, 0.4, 0.65), ("L3p_f", "L3p", 0.72, 6502, 0.4, 0.75)]"""
elif CN:
    JOBS = """[("L3p_c", "L3p", 0.85, 5801, 0.4, 0.55), ("L3p_d", "L3p", 0.85, 5802, 0.45, 0.75),
        ("L2p_c", "L2p", 0.82, 5901, 0.45, 0.55)]"""
build_guides()

md("# Side-view parallax layers v1 (Kaggle T4): SDXL + IP-adapter style from R2, tiling in x")
code("!pip -q install -U diffusers transformers accelerate safetensors")
code("""
import json, time, gc, glob
from pathlib import Path
import torch, torch.nn.functional as F
from PIL import Image
assert torch.cuda.is_available(), "No GPU"
print(torch.cuda.get_device_name(0))
OUT = Path("/kaggle/working/side"); OUT.mkdir(parents=True, exist_ok=True)
REF = Path(sorted(glob.glob("/kaggle/input/**/R2_refine.png", recursive=True))[0]).parent
print("ref dir", REF, sorted(p.name for p in REF.iterdir()))
BASE_MODEL = "stabilityai/stable-diffusion-xl-base-1.0"
VAE = "madebyollin/sdxl-vae-fp16-fix"
W, H, STEPS, CFG = 3072, 1024, 30, 6.0
STYLE_IMG = Image.open(REF / "R2_refine.png").convert("RGB")
w0, h0 = STYLE_IMG.size; c = int(min(w0, h0) * 0.03)
STYLE_IMG = STYLE_IMG.crop((c, c, w0 - c, h0 - c))  # drop R2's paper border
""")
code('''
CLEAN = CLEAN_HERE
STYLE = ("Hand-painted 2D illustration, visible brush strokes, ink-and-wash, thin dark ink lines, "
         "pink-violet rain haze, deep navy, indigo and violet shadows, film grain, very dark low-key "
         "night, grounded believable cyberpunk city in 2090, real-world scale and proportions, "
         "weathered concrete, rusted metal, grimy glass, cable bundles, small neon accent lights. ")
if CLEAN:  # run 5: owner wants finished, clean paintings; brush texture subtle, edges crisp
    STYLE = ("Finished polished 2D game background illustration, detailed hand-drawn, clean thin dark "
             "ink outlines, crisp edges and clean shapes, soft cel shading, subtle fine brush texture, "
             "very dark low-key night, deep navy, indigo and violet shadows, grounded believable "
             "cyberpunk city in 2090, real-world scale and proportions, weathered concrete, rusted "
             "metal, grimy glass, cable bundles. Crisp clean neon signs and lit windows with distinct "
             "colors and a tight soft glow. ")
SIDE = "Flat side view, straight-on side elevation, orthographic, eye level, wide horizontal panorama. "
PROMPTS = {
 "L0": SIDE + "Night sky only: smooth gradient from deep navy at the top to pink-violet haze at the "
       "bottom, thin soft clouds, a pale full moon with a soft halo. No buildings, no ground. " + STYLE,
 "L1": SIDE + "Distant city skyline: tall dark spires and towers as soft hazy silhouettes, a lattice "
       "radio tower, a needle spire, antennas, a few tiny lights, fading into pink haze. " + STYLE,
 "L2": SIDE + "Row of tall stacked apartment and office blocks, setbacks, water tanks and antennas on "
       "the roofs, rows of small lit windows, a few blank vertical neon sign boxes with no letters. " + STYLE,
 "L3": SIDE + "Street level shopfronts: ground floors of old buildings, glowing shop windows, awnings, "
       "a warm noodle stall with red lanterns, a cyan-lit shop, pipes, AC units, wet dark pavement "
       "with soft reflections along the bottom, window frames, shutters, stains, grime, rough "
       "painted texture on every wall. No people. " + STYLE,
 "L4": SIDE + "Dark foreground silhouettes: utility poles with crossbars and transformer boxes, sagging "
       "power cables, a short metal railing, trash bags, a crate stack, very dark shapes with faint "
       "pink rim light. " + STYLE,
}
P25 = ("Three-quarter side view, 2.5D, depth, perspective, volumetric, camera a little above the "
       "street and turned slightly, building fronts with slivers of side walls, ")
PROMPTS["L3p"] = (P25 + "a night street of old shophouses: glowing shopfronts, awnings and blade signs "
    "sticking out toward the camera, balconies with railings, a warm noodle stall with red lanterns, "
    "a cyan-lit shop, pipes, the sidewalk receding with paving stones, cast shadows under the awnings, "
    "warm and cyan light pools on wet pavement, long wet reflections, a curb at the bottom. "
    "No people. " + STYLE)
PROMPTS["L2p"] = (P25 + "tall stacked apartment blocks seen from the street, side walls visible, rows of "
    "balconies, blank glowing blade signs with no letters, water tanks and antennas, a few lit "
    "windows, mostly dark. " + STYLE)
NEG25 = ", flat elevation, orthographic elevation, flat facade, straight-on front view, paper cutout"
Q = ("Three-quarter side view, 2.5D, strong depth, perspective, volumetric, camera a little above the "
     "street and turned to the side, buildings stepping forward and back with wide visible side walls, "
     "a night street of old shophouses: awnings, blade signs, balconies and AC units sticking out toward "
     "the camera, shop windows showing detailed lit interiors with shelves of goods, hanging lamps, "
     "counters and stools, glass with soft reflections and window frames, crisp neon, a closed metal "
     "shutter, pipes, the sidewalk receding with paving stones, cast shadows under awnings, warm and "
     "cyan light pools on wet pavement, a curb at the bottom. No people. " + STYLE)
for k in ("L3qa", "L3qb", "L3qc"):
    PROMPTS[k] = Q
NEGATIVE = ("anime, manga, cartoon, chibi, cute, toy, miniature, tilt-shift, diorama, low poly, flat "
            "vector, pastel, bright, daylight, sunset, aerial view, top-down view, birds eye view, "
            "perspective, vanishing point, fisheye, glossy 3D render, octane, unreal engine, plastic, "
            "people, person, character, car, text, letters, words, kanji, watermark, logo, signature, "
            "border, frame, paper edge, deckled edge, white edge, white margin, green grass, "
            "oversaturated, neon color fill")
# name, guide, strength, seed, ip_scale
JOBS = JOBS_HERE
CN = CN_HERE  # canny ControlNet from the guide keeps its perspective lines
if CLEAN:
    NEGATIVE += (", smudged, smeared, blurry, muddy, impasto, heavy brush strokes, rough paint, "
                 "color bleeding, watercolor wash, dripping paint, messy")
    STYLE_IMG = Image.open(REF / "style_v3_01.png").convert("RGB")  # approved noodle corner
'''.replace("JOBS_HERE", JOBS).replace("CN_HERE", str(CN)).replace("CLEAN_HERE", str(CLEAN)))
code('''
from diffusers import (AutoencoderKL, StableDiffusionXLImg2ImgPipeline, DPMSolverMultistepScheduler,
                       ControlNetModel, StableDiffusionXLControlNetImg2ImgPipeline)
dtype = torch.float16
vae = AutoencoderKL.from_pretrained(VAE, torch_dtype=dtype)
if CN:
    try:
        cn = ControlNetModel.from_pretrained("diffusers/controlnet-canny-sdxl-1.0", torch_dtype=dtype,
                                             variant="fp16", use_safetensors=True)
    except Exception as ex:
        print("fp16 variant missing, loading full", ex)
        cn = ControlNetModel.from_pretrained("diffusers/controlnet-canny-sdxl-1.0", torch_dtype=dtype)
    pipe = StableDiffusionXLControlNetImg2ImgPipeline.from_pretrained(
        BASE_MODEL, controlnet=cn, vae=vae, torch_dtype=dtype, variant="fp16", use_safetensors=True)
else:
    pipe = StableDiffusionXLImg2ImgPipeline.from_pretrained(BASE_MODEL, vae=vae, torch_dtype=dtype,
                                                            variant="fp16", use_safetensors=True)
pipe.scheduler = DPMSolverMultistepScheduler.from_config(pipe.scheduler.config, use_karras_sigmas=True)
pipe.load_ip_adapter("h94/IP-Adapter", subfolder="sdxl_models",
                     weight_name="ip-adapter_sdxl_vit-h.safetensors",
                     image_encoder_folder="models/image_encoder")
pipe.enable_model_cpu_offload()
pipe.vae.enable_slicing(); pipe.vae.enable_tiling()

# circular padding in x only, for every UNet conv: the painting wraps left/right
def xwrap(conv):
    py, px = conv.padding if isinstance(conv.padding, tuple) else (conv.padding, conv.padding)
    if px == 0 and py == 0:
        return
    def fwd(x, weight, bias):
        x = F.pad(x, (px, px, 0, 0), mode="circular")
        x = F.pad(x, (0, 0, py, py), mode="constant")
        return F.conv2d(x, weight, bias, conv.stride, 0, conv.dilation, conv.groups)
    conv._conv_forward = fwd
n = 0
for net in ([pipe.unet, pipe.controlnet] if CN else [pipe.unet]):
    for m in net.modules():
        if isinstance(m, torch.nn.Conv2d):
            xwrap(m); n += 1
print("wrapped convs", n)

def n_chunks(text):
    return max(1, -(-len(pipe.tokenizer(text, add_special_tokens=False).input_ids) // 75))

@torch.no_grad()
def encode_long(text, chunks):
    hidden, pooled = [], None
    for tok, enc, second in ((pipe.tokenizer, pipe.text_encoder, False),
                             (pipe.tokenizer_2, pipe.text_encoder_2, True)):
        ids = tok(text, add_special_tokens=False).input_ids
        parts = [ids[i:i + 75] for i in range(0, len(ids), 75)] or [[]]
        parts += [[]] * (chunks - len(parts))
        hs = []
        for p in parts:
            row = [tok.bos_token_id] + p + [tok.eos_token_id]
            row += [tok.pad_token_id] * (77 - len(row))
            out = enc(torch.tensor([row], device="cuda"), output_hidden_states=True)
            hs.append(out.hidden_states[-2])
            if second and pooled is None:
                pooled = out.text_embeds
        hidden.append(torch.cat(hs, dim=1))
    return torch.cat(hidden, dim=-1).to(dtype), pooled.to(dtype)

def embeds(prompt):
    c = max(n_chunks(prompt), n_chunks(NEGATIVE))
    pe, pp = encode_long(prompt, c); ne, npool = encode_long(NEGATIVE, c)
    return dict(prompt_embeds=pe, pooled_prompt_embeds=pp,
                negative_prompt_embeds=ne, negative_pooled_prompt_embeds=npool)

@torch.no_grad()
def decode_wrap(lat, pad=32):
    lat = torch.cat([lat[..., -pad:], lat, lat[..., :pad]], dim=-1)
    img = pipe.vae.decode(lat.to(pipe.vae.dtype) / pipe.vae.config.scaling_factor).sample
    img = img[..., pad * 8:-pad * 8]
    img = (img / 2 + 0.5).clamp(0, 1)[0].permute(1, 2, 0).float().cpu().numpy()
    return Image.fromarray((img * 255).round().astype("uint8"))
print("ready")
''')
code('''
log = []
import cv2, numpy as np
for job in JOBS:
    name, layer, strength, seed, ips = job[:5]
    guide = Image.open(REF / f"{layer}_guide.png").convert("RGB").resize((W, H))
    extra = {}
    if CN:
        edges = cv2.Canny(np.asarray(guide), 40, 120)
        edge_img = Image.fromarray(np.stack([edges] * 3, -1))
        edge_img.save(OUT / f"{name}_canny.png")
        extra = dict(control_image=edge_img, controlnet_conditioning_scale=job[5])
    pipe.set_ip_adapter_scale(ips)
    g = torch.Generator("cpu").manual_seed(seed); t0 = time.time()
    if (layer.endswith("p") or layer.startswith("L3q")) and not NEGATIVE.endswith(NEG25):  # 2.5D: allow perspective
        NEGATIVE = NEGATIVE.replace("perspective, vanishing point, ", "") + NEG25
    lat = pipe(**embeds(PROMPTS[layer]), image=guide, ip_adapter_image=STYLE_IMG, strength=strength,
               num_inference_steps=STEPS, guidance_scale=CFG, generator=g,
               output_type="latent", **extra).images
    img = decode_wrap(lat)
    img.save(OUT / f"{name}.png")
    log.append(dict(file=f"{name}.png", layer=layer, strength=strength, seed=seed, ip_scale=ips,
                    controlnet_scale=(job[5] if CN else None),
                    steps=STEPS, cfg=CFG, model=BASE_MODEL, vae=VAE, prompt=PROMPTS[layer],
                    negative=NEGATIVE, seconds=round(time.time() - t0, 1)))
    (OUT / "summary.json").write_text(json.dumps(log, indent=2))
    print(name, log[-1]["seconds"], flush=True)
    gc.collect(); torch.cuda.empty_cache()
print("done", len(log))
''')

OUT_DIR.mkdir(exist_ok=True)
nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"},
                   "kaggle": {"accelerator": "nvidiaTeslaT4", "isInternetEnabled": True}},
      "nbformat": 4, "nbformat_minor": 4}
(OUT_DIR / NB_NAME).write_text(json.dumps(nb, indent=1), encoding="utf-8")
meta = {"id": f"{USER}/{SLUG}", "title": SLUG, "code_file": NB_NAME, "language": "python",
        "kernel_type": "notebook", "is_private": True, "enable_gpu": True, "enable_internet": True,
        "machine_shape": "NvidiaTeslaT4", "dataset_sources": [f"{USER}/{DS_SLUG}"],
        "competition_sources": [], "kernel_sources": []}
(OUT_DIR / "kernel-metadata.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
print("wrote", OUT_DIR / NB_NAME, "id", meta["id"])
