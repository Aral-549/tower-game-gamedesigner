"""Stand-in seamless textures, drawn with numpy (no AI). Replaced by kaggle/materials_v1 when that has run.
Run: python3 make_local.py   (writes <name>.png next to this file, only where the file is missing)"""
from pathlib import Path
import cv2
import numpy as np
N = 1024
R = np.random.default_rng(5)
Y, X = np.mgrid[0:N, 0:N] / N

def noise(f, oct=4, sx=1, sy=1, seed=0):
    r = np.random.default_rng(seed); o = np.zeros((N, N), np.float32); a = 1.0; t = 0
    for k in range(oct):
        gx, gy = max(1, int(f * sx * 2**k)), max(1, int(f * sy * 2**k))
        g = r.random((gy, gx), dtype=np.float32); g = np.pad(g, 3, mode="wrap")
        b = cv2.resize(g, None, fx=N / gx, fy=N / gy, interpolation=cv2.INTER_CUBIC)
        ox, oy = round(3 * N / gx), round(3 * N / gy); o += a * b[oy:oy + N, ox:ox + N]; t += a; a *= 0.5
    return np.clip(o / t, 0, 1)

def ink(img, m, d=0.35):
    return img * (1 - m[..., None] * (1 - d))

def lines(v, n, w):          # dark line every 1/n, w in texture widths
    q = np.abs((v * n + 0.5) % 1 - 0.5) / n
    return np.clip(1.5 - q / w, 0, 1)

def base(c, n, amt):
    return np.ones((N, N, 3), np.float32) * np.array(c, np.float32) * (1 + (n[..., None] - 0.5) * amt)

def panels(seed, cuts, c, amt):
    r = np.random.default_rng(seed); im = base(c, noise(5, seed=seed), amt); m = np.zeros((N, N), np.float32); hi = m.copy()
    def split(x0, y0, x1, y1, d):
        if d == 0 or min(x1 - x0, y1 - y0) < 150:
            im[y0:y1, x0:x1] *= r.uniform(0.90, 1.08)
            cv2.rectangle(m, (x0, y0), (x1, y1), 1, 3); cv2.rectangle(hi, (x0 + 4, y0 + 4), (x1 - 4, y1 - 4), 1, 2)
            for px in (x0 + 18, x1 - 18):
                for py in (y0 + 18, y1 - 18): cv2.circle(m, (px, py), 4, 0.8, -1, cv2.LINE_AA)
            if r.random() < 0.28 and x1 - x0 > 170:
                for k in range(5): cv2.line(m, (x0 + 45, y0 + 50 + k * 13), (min(x1 - 45, x0 + 150), y0 + 50 + k * 13), 0.9, 4, cv2.LINE_AA)
            return
        if x1 - x0 > y1 - y0: s = int(x0 + (x1 - x0) * r.uniform(.35, .65)); split(x0, y0, s, y1, d - 1); split(s, y0, x1, y1, d - 1)
        else: s = int(y0 + (y1 - y0) * r.uniform(.35, .65)); split(x0, y0, x1, s, d - 1); split(x0, s, x1, y1, d - 1)
    split(0, 0, N, N, cuts); im = im * (1 + hi[..., None] * 0.14)
    sc = (noise(40, 2, 0.25, 3, seed + 1) > 0.74) * (noise(4, seed=seed + 2) > 0.52); im *= 1 + sc[..., None] * 0.10
    streak = np.clip(noise(26, 3, 1, 0.12, seed + 3) - 0.56, 0, 1) * 1.1; im *= 1 - streak[..., None]
    return ink(im, m)

T = {}
T["hull"] = panels(3, 5, (.72, .73, .76), .16)
T["machine"] = panels(9, 7, (.42, .44, .50), .35)
s = np.abs(np.sin((Y * 5 + 0.012 * np.sin(X * 2 * np.pi * 3)) * np.pi)); pk = noise(18, 3, 1, 1.6, 4)
T["quilt"] = ink(base((.74, .74, .77), pk, .22) * (0.72 + 0.36 * np.sqrt(s))[..., None], np.clip(1.3 - s / .05, 0, 1), .45)
u = X * 12 % 1; v = (Y * 18 + np.abs(u - .5) * 1.1) % 1; k = np.clip(1 - np.hypot((np.abs(u - .5) - .24) / .25, (v - .5) / .55), 0, 1)
T["wool"] = base((.80, .79, .78), noise(30, 2, seed=8), .18) * (0.52 + 0.62 * np.sqrt(k))[..., None]
w = 0.5 + 0.25 * np.sin(X * 2 * np.pi * 128) * np.sin(Y * 2 * np.pi * 128); f = noise(5, 3, 1.6, .7, 12)
T["canvas"] = ink(base((.70, .70, .72), w, .16) * (0.80 + 0.4 * f)[..., None], np.clip(1 - np.abs(f - .5) / .010, 0, 1) * .5)
c = noise(22, 3, seed=21); T["leather"] = ink(base((.62, .44, .32), noise(6, seed=22), .4), np.clip(1 - np.abs(c - .5) / .014, 0, 1) * .55)
gr = noise(4, 4, 1, 14, 31); pl = np.floor(Y * 6); T["wood"] = ink(base((.52, .38, .27), gr, .55) * (0.86 + 0.28 * np.random.default_rng(2).random(7)[pl.astype(int)])[..., None], np.maximum(lines(Y, 6, .003), np.clip(1 - np.abs(gr - .5) / .012, 0, 1) * .35))
c = noise(5, 5, seed=41); T["concrete"] = ink(base((.66, .67, .70), noise(9, 5, seed=42), .34), np.clip(1 - np.abs(c - .5) / .004, 0, 1) * (noise(3, seed=43) > .5) * .8)
cor = 0.5 + 0.5 * np.sin(X * 2 * np.pi * 14); ru = noise(5, 5, 1.6, .6, 51); im = base((.56, .40, .34), noise(8, seed=52), .3) * (0.66 + 0.48 * cor)[..., None]
im = im * (1 - np.clip(ru - .5, 0, 1)[..., None] * np.array([.4, 1.3, 1.9])); T["rustwall"] = ink(im, np.maximum(lines(Y, 3, .0028), lines(X, 2, .002)))
c = noise(6, 5, seed=61); T["road"] = ink(base((.34, .37, .45), noise(60, 2, seed=62), .35) * (0.86 + 0.3 * noise(3, seed=64))[..., None], np.clip(1 - np.abs(c - .5) / .005, 0, 1) * .8)
T["snow"] = base((.80, .87, .97), np.sin((Y * 7 + noise(3, 3, seed=71) * 1.5) * 2 * np.pi) * .25 + noise(6, 4, seed=72) * .7 + .15, .22)
h = noise(26, 3, 1, .08, 81); T["hair"] = ink(base((.70, .70, .76), h, .9), np.clip(1 - np.abs(h - .42) / .02, 0, 1) * .7)
for k, t in T.items():
    p = Path(__file__).parent / f"{k}.png"
    if not p.exists():
        cv2.imwrite(str(p), (np.clip(t, 0, 1)[..., ::-1] * 255).astype(np.uint8))
