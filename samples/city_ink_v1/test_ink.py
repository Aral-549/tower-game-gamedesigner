"""Test: the city paint of Rust Brooklyn repainted in the ink style of the opening shots, by the same local painter.
One window of the city painting at its real size (1344x768 px = 19 x 11 m), three strengths. Run: test_ink.py"""
import subprocess
from pathlib import Path
from PIL import Image

HERE = Path(__file__).parent
ART = Path.home() / ".cache/tower-art"
CELLS = HERE.parents[1] / "prototype/snowy_anime_godot/living/paint_rust/cells"
W, H = 1344, 768
WINDOWS = {"home": (11750, 16980), "street": (12700, 17500)}
P = ("thick white snow on roofs and streets, snowy cyberpunk street seen from high above, isometric view, rusty metal buildings, pink and cyan neon signs, "
     "warm lit windows, icicles, hand drawn 2d anime background art, dip pen ink outlines, flat opaque gouache paint, cross hatching, deep navy shadows, detailed, masterpiece")
N = "photo, 3d render, cgi, realistic, plastic, blurry, haze, text, letters, watermark, signature, frame, pixel art, people, cars, horizon, sky"


def crop(x, y):
    im = Image.new("RGB", (W, H))
    for c in range(x // 2048, (x + W) // 2048 + 1):
        for r in range(y // 2048, (y + H) // 2048 + 1):
            f = CELLS / f"cell_{c:02d}_{r:02d}.jpg"
            if f.exists():
                im.paste(Image.open(f), (c * 2048 - x, r * 2048 - y))
    return im


env = {"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(Path.home()), "GGML_VK_VISIBLE_DEVICES": "1"}
for n, (x, y) in WINDOWS.items():
    src = HERE / f"{n}_now.png"
    crop(x, y).save(src)
    for st in (0.35, 0.50, 0.62):
        out = HERE / f"{n}_{int(st * 100)}.png"
        r = subprocess.run([str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"), "-i", str(src), "--strength", str(st),
                            "-p", P, "-n", N, "-W", str(W), "-H", str(H), "--steps", "14", "--cfg-scale", "2.2", "--sampling-method", "dpm++2m", "--scheduler", "karras",
                            "-s", "7", "--vae-tiling", "--clip-on-cpu", "--diffusion-fa", "-o", str(out)], capture_output=True, text=True, env=env)
        print(n, st, "ok" if out.exists() else r.stderr[-800:], flush=True)
