"""Rooms and window views in the ink style, painted here on the laptop (contract rooms_ink_v1). Goes on where it stopped.
  paint_rooms.py rooms [strength] [only name,name]     samples: ~/.cache/tower-art/rooms/<name>.png
  paint_rooms.py views <folder of door_views.gd>       ~/.cache/tower-art/rooms/views/NNN.png
  paint_rooms.py game                                  sharpened into living/rooms
"""
import subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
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
VIEW = "thick white snow on roofs and street, snowy cyberpunk city street at night seen from a window, rusty metal houses, pink and cyan neon signs, warm lit windows, "


def paint(src, out, prompt, strength, seed):
    cmd = [str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"), "-i", str(src), "--strength", str(strength), "-p", prompt, "-n", NEG,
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
    else:
        pale = np.pad((lum > 0.50) & (sat < 0.30), 20, mode="edge")
        lab, _ = nd.label(nd.binary_opening(pale, iterations=2))
        edge = set(np.unique(np.concatenate([lab[2], lab[-3], lab[:, 2], lab[:, -3]]))) - {0}
        paper = nd.binary_closing(np.isin(lab, [e for e in edge if (lab == e).sum() > 9000]), iterations=6)
        paper = nd.binary_dilation(paper, iterations=3)[20:-20, 20:-20] & (np.asarray(Image.open(HERE / "glass" / (name + ".png")).resize((1344, 768))) < 128)
    paper = nd.gaussian_filter(paper.astype(float), 1.5, mode="nearest")[..., None]
    warm = np.clip((c[..., 0] - c[..., 2] - 0.12) * 3, 0, 1)[..., None] * np.clip((lum - 0.35) * 3, 0, 1)[..., None]
    k = 0.62 if lum.mean() > 0.34 else 0.95
    n = np.clip(c ** (1.0 if k > 0.9 else 1.25), 0, 1) * (np.array([0.66, 0.74, 1.0]) * k * (1 - warm) + np.array([1.05, 0.92, 0.80]) * warm)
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
    for f in sorted(Path(sys.argv[2]).glob("*.png")):
        out = WORK / "views" / f.name
        if not out.exists():
            paint(f, out, VIEW + STYLE, 0.50, 100 + int(f.stem))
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
