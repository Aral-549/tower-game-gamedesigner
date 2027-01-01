"""The tower with its aura: rough light-and-shape sketches, painted over by DreamShaper XL Turbo (openrail++) on the local GPU.
Look: after art/03_story_landmarks_and_hero_rooms/tower_clean_exterior.jpg, at night. The left third stays dark for the menu.
Run: python make_tower_aura.py sketch | paint [names] | sheet      (model and runner: ~/.cache/tower-art)
"""
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).parent
ART = Path.home() / ".cache/tower-art"
W, H = 1344, 768
CYAN, PINK, GOLD, VIOLET = (0.10, 0.85, 1.0), (1.0, 0.20, 0.62), (1.0, 0.62, 0.25), (0.45, 0.22, 1.0)
LOOK = (", dark fantasy cyberpunk concept art, painterly, thin ink lines, visible brush strokes, deep navy night, snow falling, "
        "low angle view, dramatic rim light, volumetric glow, overwhelming epic scale, masterpiece")
NEG = "text, letters, watermark, signature, frame, border, daylight, bright white sky, photo, 3d render, blurry, lowres, cute, castle, clock"
T = ("an unimaginably gigantic black megastructure tower rising from the sea through the clouds, one single tower, ancient machine armor, "
     "spires, a tiny city at its foot, blazing cyan slit of light up its center, ")
SETS = {
    "halo": (T + "colossal broken rings of cyan and magenta energy around it", 0.64),
    "beam": (T + "a pillar of light tears the sky open, clouds spiral around it", 0.64),
    "eclipse": (T + "a huge black eclipse with burning violet and pink corona behind it", 0.62),
    "worlds": (T + "shattered planets and floating islands orbit it", 0.66),
    "floors": ("an unimaginably gigantic black megastructure tower rising through the clouds, ten glowing floors, each floor another world with its own "
               "color of light, lava, forest, ocean, ice, tiny city of lights at its foot, violet lightning", 0.60),
    "climber": (T + "a tiny lone boy in a long coat with a glowing moth lantern stands on a snowy cliff before it", 0.60),
}


def sketch(name, seed=0):
    rng = np.random.default_rng(len(name) * 7 + seed)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    u, v = x / H, y / H                       # v 0 top .. 1 bottom
    cx = 0.68 * W / H
    img = np.zeros((H, W, 3), np.float32) + np.array([0.020, 0.030, 0.085]) * (1.4 - 0.5 * v)[..., None]
    add = lambda m, c, k: img.__iadd__(np.clip(m, 0, None)[..., None] * np.array(c, np.float32) * k)
    r = np.hypot(u - cx, v - 0.30)
    ang = np.arctan2(v - 0.30, u - cx)
    noise = np.zeros((H, W), np.float32)
    for n, k in ((5, 0.5), (11, 0.3), (29, 0.2)):
        g = Image.fromarray((rng.random((n, int(n * 1.75))) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
        noise += np.asarray(g, np.float32) / 255 * k
    swirl = 0.5 + 0.5 * np.sin(ang * 3 + r * 14 + noise * 7)
    add(np.exp(-r * 2.3) * (0.35 + 0.65 * swirl), VIOLET, 0.55)
    add(np.exp(-r * 3.4) * swirl * noise * 2, CYAN, 0.45)
    add(np.exp(-np.abs(v - 0.80) * 9) * np.exp(-np.abs(u - cx) * 1.3), PINK, 0.35)
    if name in ("halo", "floors"):
        e = np.hypot((u - cx) / 0.52, (v - 0.22) / 0.15)
        add(np.exp(-((e - 1) / 0.07) ** 2), CYAN, 1.0)
        add(np.exp(-((e - 1.16) / 0.05) ** 2), PINK, 0.8)
    if name in ("beam", "climber"):
        add(np.exp(-((u - cx) / (0.05 + 0.10 * (1 - v))) ** 2) * (v < 0.5), (0.7, 0.95, 1.0), 1.1)
        for q in (0.24, 0.40, 0.58):
            e = np.hypot((u - cx) / q, (v - 0.14) / (q * 0.26))
            add(np.exp(-((e - 1) / 0.06) ** 2), CYAN, 0.7)
    if name == "eclipse":
        q = np.hypot(u - cx, v - 0.33)
        rays = 0.6 + 0.4 * np.sin(ang * 23 + noise * 5)
        add((q > 0.27) * np.exp(-(q - 0.27) * 6.5) * rays, PINK, 1.3)
        add((q > 0.27) * np.exp(-(q - 0.27) * 22), (1, 0.85, 0.9), 1.2)
        img[q < 0.27] = (0.008, 0.008, 0.02)
    if name == "worlds":
        for px, py, s, c in ((0.74, 0.22, 0.095, GOLD), (1.60, 0.30, 0.13, CYAN), (0.92, 0.52, 0.05, PINK), (1.50, 0.62, 0.06, VIOLET), (1.02, 0.09, 0.045, (0.3, 0.9, 0.5))):
            q = np.hypot(u - px, v - py)
            lit = np.clip(0.55 - ((u - px) * (1 if px < cx else -1) * -1 + (v - py)) / s * 0.5, 0.06, 1)
            img[q < s] = (np.array(c, np.float32) * 0.65 * lit[..., None])[q < s]
        e = np.hypot((u - cx) / 0.62, (v - 0.36) / 0.20)
        add(np.exp(-((e - 1) / 0.02) ** 2), CYAN, 0.8)
    # far small mountains, the sea, and a tower seen from below: very wide at the foot, running together far above
    ridge = 0.825 + 0.035 * np.interp(u[0] * 9, np.arange(18), rng.random(18))[None, :] - 0.02
    img[v > ridge] = np.array([0.030, 0.045, 0.105])
    sea = v > 0.865
    img[sea] = (np.array([0.030, 0.060, 0.120]) * (1 + 0.5 * np.sin(v * 420 + noise * 9))[..., None])[sea]
    def spire(x0, w0, w1, top, foot, k, glow=1.0):
        """one tower body: centre, half width at the foot and at its top, how high it reaches"""
        t = np.clip((foot - v) / (foot - top), 0, 1)
        st = np.array([0, 0.05, 0.13, 0.24, 0.38, 0.55, 0.74, 1.01])              # a few tall armour steps, each narrower than the one below
        q = st[np.clip(np.searchsorted(st, t, "right") - 1, 0, 6)]
        half = w1 + (w0 - w1) * (1 - (0.35 * t + 0.65 * q)) ** 2.0
        dd = np.abs(u - x0) - half
        b = (dd < 0) & (v < foot) & (v > top)
        ribs = 0.5 + 0.5 * np.sign(np.sin((u - x0) / half * 17))
        slabs = 0.5 + 0.5 * np.sign(np.sin(t * 92) + 0.3 * np.sin(u * 60))
        c = np.array([0.026, 0.032, 0.066]) * (0.6 + 0.35 * ribs + 0.35 * slabs)[..., None] * k
        edge = np.exp(np.clip(dd, None, 0) * 60)[..., None] * (np.array(CYAN) * (u < x0)[..., None] + np.array(PINK) * (u >= x0)[..., None]) * 0.5 * glow
        img[b] = (c + edge)[b]
        lamps = b & (rng.random((H, W)) > 0.9965)
        img[lamps] = np.array(GOLD) * 0.9
        return b
    for x0, w0, w1, top in ((cx - 0.47, 0.075, 0.006, 0.47), (cx + 0.46, 0.08, 0.006, 0.43), (cx - 0.33, 0.10, 0.010, 0.26), (cx + 0.32, 0.10, 0.010, 0.20)):
        spire(x0, w0, w1, top, 0.875, 0.8, 0.7)
    body = spire(cx, 0.36, 0.085, -0.25, 0.885, 1.0)
    if name == "floors":
        cols = [CYAN, (1.0, 0.30, 0.06), (0.25, 1.0, 0.45), (0.05, 0.45, 1.0), (1.0, 0.75, 0.30), (0.75, 0.92, 1.0), (0.45, 1.0, 0.35), (1.0, 0.08, 0.15), (0.75, 0.35, 1.0), (1.0, 0.95, 0.75)]
        y0 = 0.80
        for k, c in enumerate(cols):
            th = 0.030 - 0.0016 * k
            m = body & (np.abs(v - y0) < th)
            img[m] = (np.array(c) * (0.35 + 0.65 * (np.sin(u * 130) > -0.2) * (0.6 + 0.4 * noise * 2))[..., None])[m]
            add(np.exp(-np.abs(v - y0) * 40) * np.exp(-np.clip(np.abs(u - cx) - 0.12, 0, 1) * 9) * ~body, c, 0.35)
            y0 -= 0.092 - 0.003 * k
    else:
        s = np.abs(u - cx)
        wide = 0.010 + 0.016 * np.clip(v, 0, 1)
        add(np.exp(-(s / wide) ** 2) * (v < 0.86) + 0.35 * np.exp(-(s / (wide * 4)) ** 2) * body, (0.45, 0.97, 1.0), 1.25)
        for q in (0.16, 0.34, 0.54):                                         # seams of light branch off to the sides
            arm = np.abs(v - q - s * 0.55) < 0.0035
            add(arm * body * np.exp(-s * 9), CYAN, 0.9)
        door = (s < 0.030) & (v > 0.70 + s * 1.4) & (v < 0.885)
        img[door] = (0.80, 1.0, 1.0)
    if name in ("halo", "floors"):                                             # the front half of the ring passes before the tower
        e = np.hypot((u - cx) / 0.52, (v - 0.22) / 0.15)
        front = v > 0.22
        add(np.exp(-((e - 1) / 0.05) ** 2) * front * body, CYAN, 1.0)
        add(np.exp(-((e - 1.16) / 0.04) ** 2) * front * body, PINK, 0.8)
    # layers of cloud cross the tower: that tells how high it is
    for y0, th, k in ((0.40, 0.035, 0.50), (0.60, 0.045, 0.62), (0.78, 0.040, 0.70)):
        puff = np.clip(1 - np.abs(v - y0 - 0.05 * (noise - 0.5)) / (th * (0.35 + 1.5 * noise)), 0, 1) * k
        puff = puff * np.clip(1.25 - np.abs(u - cx) * 1.0, 0, 1)
        img[:] = img * (1 - puff[..., None]) + (np.array([0.10, 0.13, 0.27]) + 0.35 * np.exp(-np.abs(u - cx) * 5)[..., None] * np.array([0.25, 0.75, 1.0])) * puff[..., None]
    # a city at its foot, no taller than a fingernail
    bx = np.round(u * 170)
    tallb = 0.008 + 0.026 * np.interp(bx[0], np.arange(320), rng.random(320))[None, :] * np.exp(-np.abs(u - cx) * 0.9)
    town = (v > 0.872 - tallb) & (v < 0.874) & (np.abs(u - cx) > 0.04)
    img[town] = (0.012, 0.014, 0.035)
    lamps = town & (rng.random((H, W)) > 0.80)
    pick = rng.random((H, W))
    img[lamps & (pick < 0.6)] = np.array(GOLD)
    img[lamps & (pick >= 0.6)] = np.array(CYAN) * 0.9
    add(sea * np.exp(-((u - cx) / (0.03 + 0.6 * np.clip(v - 0.86, 0, 1))) ** 2) * (0.6 + 0.4 * np.sin(v * 300 + noise * 12)), CYAN, 0.9)
    if name == "climber":                                                      # a snowy cliff in front
        cliff = v > 0.90 + 0.05 * np.clip(u - (cx - 0.42), 0, 9) ** 0.7 + 0.01 * noise
        img[cliff] = (np.array([0.10, 0.14, 0.26]) * (0.6 + 0.6 * noise)[..., None])[cliff]
    if name == "climber":
        px = cx - 0.44
        man = (np.abs(u - px) < 0.011 + 0.014 * np.clip((v - 0.835) / 0.09, 0, 1)) & (v > 0.825) & (v < 0.925) | (np.hypot(u - px, v - 0.815) < 0.0125)
        img[man] = (0.006, 0.007, 0.015)
        add(np.exp(-(np.hypot(u - px - 0.045, v - 0.80) / 0.010) ** 2) + 0.3 * np.exp(-(np.hypot(u - px - 0.045, v - 0.80) / 0.04) ** 2), GOLD, 1.5)
    img *= (1 - 0.55 * np.clip(0.62 - u, 0, 1) / 0.62)[..., None]
    img += rng.normal(0, 0.018, img.shape)
    out = Image.fromarray((np.clip(img, 0, 1) ** (1 / 1.5) * 255).astype(np.uint8))
    return out.filter(ImageFilter.GaussianBlur(1.2))


def paint(names, seeds=(11, 12)):
    for n in names:
        text, st = SETS[n]
        for s in seeds:
            out = HERE / f"{n}_{s}.png"
            if out.exists():
                continue
            cmd = [str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"),
                   "-i", str(ART / f"sketch/{n}.png"), "--strength", str(st), "-p", text + LOOK, "-n", NEG, "-W", str(W), "-H", str(H),
                   "--steps", "12", "--cfg-scale", "2.2", "--sampling-method", "dpm++2m", "--scheduler", "karras", "-s", str(s),
                   "--vae-tiling", "--clip-on-cpu", "--diffusion-fa", "-o", str(out)]
            r = subprocess.run(cmd, capture_output=True, text=True, env={"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(Path.home()), **({"GGML_VK_VISIBLE_DEVICES": DEV} if DEV else {})})
            print(n, s, "ok" if out.exists() else (r.stdout + r.stderr)[-1500:], flush=True)


DEV = "1"          # the NVIDIA card
if __name__ == "__main__":
    what = sys.argv[1]
    if what == "sketch":
        for n in SETS:
            sketch(n).save(ART / f"sketch/{n}.png")
    elif what == "paint":
        paint(sys.argv[2:] or list(SETS))
    else:
        fs = sorted(HERE.glob("*_*.png"))
        sh = Image.new("RGB", (2 * 800, -(-len(fs) // 2) * 457))
        for i, f in enumerate(fs):
            sh.paste(Image.open(f).convert("RGB").resize((800, 457), Image.LANCZOS), (i % 2 * 800, i // 2 * 457))
        sh.save(HERE / "contact.jpg", quality=90)
        print([f.stem for f in fs])
