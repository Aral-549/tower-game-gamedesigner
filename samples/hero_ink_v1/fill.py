"""Sharpens the painted sheets and spreads the colours over the outline and background, so no background shows at the body's edge.
run: python fill.py <folder> <body file> <arms file> <head file> <out folder>"""
import pathlib, subprocess, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
ART = pathlib.Path.home() / ".cache/tower-art"
ENV = {"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(pathlib.Path.home()), "GGML_VK_VISIBLE_DEVICES": "1"}
d, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[5])
out.mkdir(parents=True, exist_ok=True)
for part, name in zip(("body", "arms", "head", "face"), [*sys.argv[2:5], *sys.argv[6:7]]):
    big = out / f"{part}_big.png"
    r = subprocess.run([str(ART / "sd/sd-cli"), "-M", "upscale", "--upscale-model", str(ART / "up/anime6b.pth"), "-i", str(d / name), "-o", str(big)], capture_output=True, text=True, env=ENV)
    if r.returncode or not big.exists():
        sys.exit((r.stdout + r.stderr)[-1500:])
    flat = np.asarray(Image.open(d / f"{part}.png").convert("RGB")).astype(int)
    solid = np.abs(flat - flat[2, 2] if part != "arms" else flat - np.array([51, 56, 77])).max(2) > 14
    pic = np.asarray(Image.open(d / name).convert("RGB")).astype(int)      # the painter draws slimmer than the body in places
    back = np.median(pic[:8].reshape(-1, 3) if part != "arms" else pic[140:152, 200:1100].reshape(-1, 3), 0)
    near = np.abs(pic - back).max(2) <= 10                       # background = what looks like it and reaches the edge; dark trousers stay
    lab, _ = nd.label(near)
    edge = set(lab[0]) | set(lab[-1]) | set(lab[:, 0]) | set(lab[:, -1])
    drawn = ~np.isin(lab, list(edge - {0}))
    solid = nd.binary_erosion(nd.binary_fill_holes(solid) & drawn, iterations=3)
    im = Image.open(big).convert("RGB").resize((2688, 1536), Image.LANCZOS)
    a = np.asarray(im).copy()
    m = np.asarray(Image.fromarray(solid).resize((2688, 1536), Image.NEAREST))
    cols, rows = {"arms": (2, 4), "face": (1, 1)}.get(part, (4, 1))
    cw, ch = 2688 // cols, 1536 // rows
    for y in range(0, 1536, ch):                  # each view on its own
        for x in range(0, 2688, cw):
            c, k = a[y:y + ch, x:x + cw], m[y:y + ch, x:x + cw]
            i = nd.distance_transform_edt(~k, return_distances=False, return_indices=True)
            a[y:y + ch, x:x + cw] = c[i[0], i[1]]
    Image.fromarray(a).save(out / f"{part}.png")
    print("OK", part)
