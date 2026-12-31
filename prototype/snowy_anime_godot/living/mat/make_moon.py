"""Bakes mat/moon.png: a painted moon for the painted city. Only the big dark shapes come from the real Moon;
everything else is brushwork: four flat tones, wobbly edges, a few round craters, one soft shadow side.
Map: NASA's Scientific Visualization Studio, CGI Moon Kit (https://svs.gsfc.nasa.gov/4720). Credit NASA.
usage: make_moon.py <colour map, 2:1, longitude 0 in the middle> <out.png>"""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
N, SS = 1024, 2
rng = np.random.default_rng(7)
col = np.asarray(Image.open(sys.argv[1]).convert("L")).astype(np.float32) / 255
H, W = col.shape
n = N * SS
v, u = np.mgrid[0:n, 0:n].astype(np.float32)
x = ((u + .5) / n * 2 - 1) / .985
y = (1 - (v + .5) / n * 2) / .985
def noise(s, sx=None):
    f = gaussian_filter(rng.standard_normal((n // 4, n // 4)), (s / 4, (sx or s) / 4), mode="wrap")
    f = np.asarray(Image.fromarray((f / f.std()).astype(np.float32)).resize((n, n), Image.BICUBIC))
    return f
# a hand never draws a perfect edge: push every place around a little
wx = x + noise(70) * .012 + noise(20) * .004
wy = y + noise(70) * .012 + noise(20) * .004
r = np.sqrt(x * x + y * y)
rw = np.clip(np.sqrt(wx * wx + wy * wy), 0, .999)
z = np.sqrt(1 - rw * rw)
lat, lon = np.arcsin(np.clip(wy, -.999, .999)), np.arctan2(wx, z)
m = gaussian_filter(col, H / 75, mode="wrap")
m = map_coordinates(m, [(.5 - lat / np.pi) * H, (.5 + lon / (2 * np.pi)) * W], order=1, mode="nearest")
lo, hi = np.percentile(m[r < .9], [4, 92])
t = np.clip((m - lo) / (hi - lo), 0, 1) + noise(9, 60) * .035          # sideways brush hairs
def band(a, e=.018):
    return np.clip((t - a) / e + .5, 0, 1)[..., None]
TONE = np.array([[96, 116, 172], [138, 160, 208], [186, 206, 236], [226, 238, 250]], np.float32) / 255
img = TONE[0] + (TONE[1] - TONE[0]) * band(.24) + (TONE[2] - TONE[1]) * band(.46) + (TONE[3] - TONE[2]) * band(.70)
def dab(img, a, c):
    a = np.clip(a, 0, 1)[..., None]
    return img * (1 - a) + np.array(c, np.float32) / 255 * a
for cx, cy, cr in [(-.12, -.70, .075), (-.34, .15, .060), (.42, -.42, .070), (.20, -.62, .045), (-.62, -.38, .050), (.58, .42, .055), (.02, .48, .040), (-.60, .42, .045), (.66, -.10, .038), (.10, -.25, .035)]:
    dx, dy = (wx - cx) / cr, (wy - cy) / cr
    d = np.sqrt(dx * dx + dy * dy)
    e = 60 * cr
    img = dab(img, (1.0 - d) * e / 3 * .9, (150, 172, 216))
    img = dab(img, np.minimum((1.0 - d) * e / 3, (np.sqrt((dx - .28) ** 2 + (dy + .28) ** 2) - .92) * e / 3) * .9, (92, 110, 166))   # shade inside the lip
    img = dab(img, np.minimum((1.22 - d) * e / 3, np.minimum((d - 1.0) * e / 3, (dx - dy) * 2 - .8)), (244, 250, 255))               # lit lip
# one big soft-edged shadow, as in cel painting, violet like the clouds
sh = np.sqrt((wx + .30) ** 2 + (wy - .24) ** 2) - 1.12 + noise(9, 60) * .008
a = np.clip(sh / .02 + .5, 0, 1)[..., None] * .62
img = img * (1 - a) + np.array([92, 84, 150], np.float32) / 255 * a
img = dab(img, ((r - .972) / .010) * .55, (238, 248, 255))              # thin bright rim
img = np.clip(img + (noise(5, 40) * .010)[..., None], 0, 1)
alpha = np.clip((1 + noise(40) * .0025 - r) * n * .4 + .5, 0, 1)
out = np.concatenate([img, alpha[..., None]], -1).reshape(N, SS, N, SS, 4).mean((1, 3))
Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(sys.argv[2], optimize=True)
