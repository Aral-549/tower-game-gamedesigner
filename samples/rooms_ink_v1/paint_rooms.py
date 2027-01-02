"""Rooms and window views in the ink style, painted here on the laptop (contract rooms_ink_v1). Goes on where it stopped.
  paint_rooms.py rooms [strength] [only name,name]     samples: ~/.cache/tower-art/rooms/<name>.png
  paint_rooms.py views <folder of door_views.gd>       ~/.cache/tower-art/rooms/views/NNN.png
  paint_rooms.py game                                  sharpened into living/rooms
"""
import json, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
from scipy.spatial import ConvexHull
from shapes import OUT
HERE = Path(__file__).parent
ROOT = HERE.parents[1]
GAME = ROOT / "prototype/snowy_anime_godot"
ART = Path.home() / ".cache/tower-art"
WORK = ART / "rooms"
(WORK / "views").mkdir(parents=True, exist_ok=True)
ENV = {"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(Path.home()), "GGML_VK_VISIBLE_DEVICES": "1"}
src = (ROOT / "kaggle/build_rooms_night_v1.py").read_text()
env = {}
exec(src[src.index("B, L ="):src.index("TEST =")], env)
ROOMS = env["ROOMS"]
STYLE = "hand drawn 2d anime background art, dip pen ink outlines, flat opaque gouache paint, cross hatching, deep navy shadows, detailed, masterpiece"
NEG = "photo, 3d render, cgi, realistic, plastic, blurry, haze, text, letters, watermark, signature, frame, pixel art, people, cars, daylight, white background"
AGAIN = {"051": 1000}              # the first try put a person in the street
NEG_VIEW = NEG + ", car, vehicle, wheels"
CITY = "snowy cyberpunk city at night, rusty metal houses, pink and cyan neon signs, warm lit windows, "
SEA = "dark frozen sea with teal ice floes up to the horizon, snowy shore road with big stone slabs, "      # without these words the sea becomes roofs
LAND = "thick white snow on roofs, wide street of big dark stone slabs with snow patches, empty street, "

OCTA = ["interior_RB_R1", "interior_RB_R2", "interior_RB_R3", "interior_SS_R1", "interior_AM_R3", "interior_UT_R3", "interior_DQ_R1", "interior_DQ_R2", "interior_DQ_R3"]


def paint(src, out, prompt, strength, seed, neg=NEG):
    cmd = [str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"), "-i", str(src), "--strength", str(strength), "-p", prompt, "-n", neg,
           "-W", "1344", "-H", "768", "--steps", "14", "--cfg-scale", "2.2", "--sampling-method", "dpm++2m", "--scheduler", "karras", "-s", str(seed), "--vae-tiling", "--clip-on-cpu", "--diffusion-fa", "-o", str(out)]
    for _ in range(4):
        r = subprocess.run(cmd, capture_output=True, text=True, env=ENV)
        if Path(out).exists():
            return
    raise SystemExit("FAILED " + str(out) + r.stderr[-300:])


def night(room):
    """evening light, dark blue glass, and night instead of the paper round the room"""
    a = Image.open(GAME / "art" / room).convert("RGB").resize((1344, 768), Image.LANCZOS)
    c = np.asarray(a).astype(float) / 255
    g = np.asarray(Image.open(HERE / "glass" / (Path(room).stem + ".png")).resize((1344, 768))).astype(float) / 255
    lum = c @ [0.3, 0.59, 0.11]
    sat = c.max(2) - c.min(2)
    name = Path(room).stem
    if name in OUT:
        im = Image.new("L", (1344, 768), 255)
        ImageDraw.Draw(im).polygon([(x * 1.4, y * 768 / 540) for x, y in OUT[name]], fill=0)
        paper = np.asarray(im) > 0
    elif name in OCTA:                  # eight-sided rooms: everything outside the hull of their dark wood
        dark = nd.binary_opening(lum < 0.33, iterations=2)
        lab, n = nd.label(nd.binary_closing(dark, iterations=3))
        big = lab == 1 + int(np.argmax(nd.sum(dark, lab, range(1, n + 1))))
        ys, xs = np.nonzero(big)
        pts = np.stack([xs, ys], 1)
        hull = [tuple(map(int, pts[i])) for i in ConvexHull(pts).vertices]
        im = Image.new("L", (1344, 768), 255)
        ImageDraw.Draw(im).polygon(hull, fill=0)
        paper = np.asarray(im) > 0
    else:
        paper = nd.binary_opening((lum > 0.6) & (sat < 0.25), iterations=4)      # only pale corners
        lab, _ = nd.label(paper)
        paper = nd.binary_dilation(np.isin(lab, list(set(lab[-1]) | set(lab[0]) - {0})) & paper, iterations=8)
    paper = nd.gaussian_filter(paper.astype(float), 1.5, mode="nearest")[..., None]
    soft = np.stack([nd.gaussian_filter(c[..., i], 14) for i in range(3)], 2)       # pale floors: patches of light become soft pools
    flat = (np.clip((lum - 0.45) * 5, 0, 1) * np.clip((0.42 - sat) * 6, 0, 1))[..., None]
    if np.median(lum) > 0.34 and name not in OCTA:
        c = np.clip(c + 0.75 * flat * (soft - nd.gaussian_filter(c, (2, 2, 0))), 0, 1)
    warm = np.clip((c[..., 0] - c[..., 2] - 0.12) * 3, 0, 1)[..., None] * np.clip((lum - 0.35) * 3, 0, 1)[..., None]
    mid = np.median(lum[(paper[..., 0] < 0.5) & (g < 0.5)])
    k = float(np.clip(0.24 / mid, 0.62, 1.5))
    n = np.clip(c ** (1.0 if k > 0.8 else 1.25), 0, 1) * (np.array([0.66, 0.74, 1.0]) * k * (1 - warm) + np.array([1.05, 0.92, 0.80]) * warm)
    n = n * (1 - paper) + np.array([0.025, 0.035, 0.075]) * paper
    g = nd.gaussian_filter(g, 1.0)[..., None]
    n = n * (1 - g) + np.array([0.05, 0.10, 0.22]) * g
    return Image.fromarray((np.clip(n, 0, 1) * 255).astype(np.uint8))


def up(src, out, size, quality=91):
    big = WORK / "up.png"
    big.unlink(missing_ok=True)
    for _ in range(4):
        r = subprocess.run([str(ART / "sd/sd-cli"), "-M", "upscale", "--upscale-model", str(ART / "up/anime6b.pth"), "-i", str(src), "-o", str(big)], capture_output=True, text=True, env=ENV)
        if big.exists():
            break
    else:
        raise SystemExit("FAILED upscale " + r.stderr[-300:])
    Image.open(big).convert("RGB").resize(size, Image.LANCZOS).save(out, quality=quality)


what = sys.argv[1]
if what == "rooms":
    s = float(sys.argv[2]) if len(sys.argv) > 2 else 0.45
    only = sys.argv[3].split(",") if len(sys.argv) > 3 else None
    for k, (room, words) in enumerate(ROOMS.items()):
        name = Path(room).stem
        out = WORK / (f"{name}.png" if only is None else f"{name}_{s:.2f}.png")
        if out.exists() or only and name not in only:
            continue
        night(room).save(WORK / "in.png")
        paint(WORK / "in.png", out, f"{words}, interior at night, isometric room, warm orange lamp light pools, pink and cyan neon glow from the windows, {STYLE}", s, 40 + k)
        print("room", name, flush=True)
elif what == "views":
    seas = json.loads((Path(sys.argv[2]) / "seas.json").read_text())
    for f in sorted(Path(sys.argv[2]).glob("*.png")):
        out = WORK / "views" / f.name
        if not out.exists():
            paint(f, out, (SEA if seas[str(int(f.stem))] > 0.03 else LAND) + CITY + STYLE, 0.42, 100 + int(f.stem) + AGAIN.get(f.stem, 0), NEG_VIEW)
            print("view", f.stem, flush=True)
elif what == "game":
    to = GAME / "living/rooms"
    (to / "views").mkdir(parents=True, exist_ok=True)
    for room in ROOMS:
        name = Path(room).stem
        if (WORK / f"{name}.png").exists() and not (to / f"{name}.jpg").exists():
            up(WORK / f"{name}.png", to / f"{name}.jpg", (5120, 2880))
            Image.open(HERE / "glass" / f"{name}.png").convert("L").resize((1280, 720), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.7)).save(to / f"{name}_glass.png")
            print("game room", name, flush=True)
    for f in sorted((WORK / "views").glob("*.png")):
        if not (to / "views" / f"{f.stem}.jpg").exists():
            up(f, to / "views" / f"{f.stem}.jpg", (2560, 1463), 88)
            print("game view", f.stem, flush=True)
