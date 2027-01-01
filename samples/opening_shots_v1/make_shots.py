"""The five painted moments of the opening (contracts/opening_v1.md), DreamShaper XL Turbo (openrail++) on the local GPU.
Run: python make_shots.py paint [names] | sheet      (model and runner: ~/.cache/tower-art)"""
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).parent
ART = Path.home() / ".cache/tower-art"
ROOM = HERE.parents[1] / "prototype/snowy_anime_godot/art/_windows/00_references/master_style_boys_workshop.jpg"
W, H = 1344, 768
LOOK = (", hand drawn 2d anime background art, dip pen ink outlines, flat opaque gouache paint, cross hatching, cyberpunk winter, "
        "deep navy shadows, warm amber light, detailed, masterpiece")
NEG = "photo, 3d render, cgi, realistic, plastic, blurry, text, letters, watermark, signature, frame, border, pixel art, deformed, extra limbs"
# name: (words, start picture or crop of the workshop, how far it may leave it)
SHOTS = {
    "radiator": ("close-up of an old cast iron radiator glowing bright orange in a dark wooden workshop at night, pipes, plank floor, warm light on the boards", (1480, 430, 1480 + 420, 670), 0.72),
    "slot": ("close-up of an empty black hole in an open rusty metal box, nothing inside, two cut electric wires with frayed copper ends hanging loose, bolts, old iron radiator ribs, cold blue light", "slot", 0.76),
    "lit": ("a boy seen from behind kneeling in the snow in front of a glowing orange old iron radiator heater in a dark narrow street, long navy coat, purple scarf, messy black hair, steam, warm light on snow, cyberpunk city at night", None, 1.0),
    "city": ("view over the snowy rooftops of a huge dark frozen city without electricity, black windows, one single gigantic black tower with a cyan slit of light rising into purple storm clouds, black eclipse behind it, overwhelming scale", "city", 0.50),
    "radio": ("close-up of a small old handheld radio lying in the snow at night, round speaker grille, glowing amber dial with a needle, antenna, snowflakes, dark blue background", None, 1.0),
}


def slot_sketch():
    """an open battery box: a black empty hole, copper rim, two cut wires hanging into it"""
    im = Image.new("RGB", (W, H), (26, 34, 52))
    d = ImageDraw.Draw(im)
    for x in range(0, W, 96):                       # ribs of the radiator behind it
        d.rectangle((x, 0, x + 62, H), fill=(40, 50, 72))
        d.line((x + 62, 0, x + 62, H), fill=(8, 10, 18), width=9)
    d.rectangle((300, 90, 1044, 690), fill=(104, 62, 38), outline=(8, 8, 14), width=12)
    d.rectangle((400, 170, 944, 610), fill=(6, 8, 16), outline=(10, 8, 12), width=16)
    d.polygon([(416, 594), (470, 540), (874, 540), (928, 594)], fill=(28, 34, 52))
    d.polygon([(416, 186), (470, 240), (470, 540), (416, 594)], fill=(18, 23, 38))
    for x, y in ((346, 136), (998, 136), (346, 644), (998, 644)):
        d.ellipse((x - 20, y - 20, x + 20, y + 20), fill=(150, 104, 66), outline=(8, 8, 14), width=6)
    for pts, c in (([(560, 180), (548, 260), (590, 330), (575, 420)], (170, 40, 34)), ([(770, 180), (790, 270), (745, 340), (765, 395)], (52, 92, 130))):
        d.line(pts, fill=(6, 6, 10), width=36, joint="curve")
        d.line(pts, fill=c, width=24, joint="curve")
        x, y = pts[-1]
        for k in range(-3, 4):
            d.line((x + k * 3, y, x + k * 9, y + 46), fill=(226, 140, 70), width=4)
    return im.filter(ImageFilter.GaussianBlur(2))


def city_sketch():
    """the tower of the start screen over the roofs of the city, all lamps out"""
    t = Image.open(HERE.parent / "tower_aura_v1/eclipse_12.png").convert("RGB")
    c = np.asarray(Image.open(HERE / "city_22.png").convert("RGB")).astype(float)
    g = c.mean(axis=2, keepdims=True)
    lamp = np.clip((c[..., :1] - c[..., 2:] - 20) / 60, 0, 1)
    c = (g * np.array([0.42, 0.56, 0.82]) * (1 - 0.8 * lamp) + 0.18 * c * (1 - lamp)) * 0.95
    city = Image.fromarray(c.clip(0, 255).astype("uint8")).crop((0, 400, W, H)).resize((W, 368))
    im = Image.new("RGB", (W, H))
    im.paste(t, (-140, -190))
    im.paste(t.crop((W - 140, 0, W, H)).transpose(Image.FLIP_LEFT_RIGHT), (W - 140, -190))
    m = Image.linear_gradient("L").resize((W, 90)).convert("L")
    mask = Image.new("L", (W, 368), 255)
    mask.paste(m, (0, 0))
    im.paste(city, (0, 400), mask)
    return im


def paint(names, seeds=(41, 42, 43)):
    for n in names:
        text, start, st = SHOTS[n]
        extra = []
        if start:
            p = ART / f"sketch/shot_{n}.png"
            (slot_sketch() if start == "slot" else city_sketch() if start == "city" else Image.open(ROOM).convert("RGB").crop(start).resize((W, H), Image.LANCZOS)).save(p)
            extra = ["-i", str(p), "--strength", str(st)]
        for s in seeds:
            out = HERE / f"{n}_{s}.png"
            if out.exists():
                continue
            cmd = [str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"), *extra,
                   "-p", text + LOOK, "-n", NEG, "-W", str(W), "-H", str(H), "--steps", "10", "--cfg-scale", "2.2",
                   "--sampling-method", "dpm++2m", "--scheduler", "karras", "-s", str(s), "--vae-tiling", "--clip-on-cpu", "--diffusion-fa", "-o", str(out)]
            r = subprocess.run(cmd, capture_output=True, text=True, env={"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(Path.home()), "GGML_VK_VISIBLE_DEVICES": "1"})
            print(n, s, "ok" if out.exists() else (r.stdout + r.stderr)[-1500:], flush=True)


if __name__ == "__main__":
    if sys.argv[1] == "paint":
        paint(sys.argv[2:] or list(SHOTS))
    else:
        fs = [f for n in SHOTS for f in sorted(HERE.glob(n + "_*.png"))]
        sh = Image.new("RGB", (3 * 660, -(-len(fs) // 3) * 378))
        for i, f in enumerate(fs):
            sh.paste(Image.open(f).convert("RGB").resize((660, 377), Image.LANCZOS), (i % 3 * 660, i // 3 * 378))
        sh.save(HERE / "contact.jpg", quality=90)
