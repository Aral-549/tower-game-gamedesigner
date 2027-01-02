"""Seam click test on each <name>_loop3x_check.ogg and a key estimate on each raw candidate.
Click score: energy above 6 kHz in a 6 ms window centred on the seam, divided by the median of that
same measure at every 6 ms step through the loop. A click shows as a spike (score >> 3); ~1 is normal.
Usage: python seam_key_check.py [names...]  -> merges results into tools/seam_key.json
(no names = the batch 1 six)
"""
import json, os, sys, numpy as np, soundfile as sf, librosa, scipy.signal as ss
V = "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/floors"
MAJ = np.array([6.35,2.23,3.48,2.33,4.38,4.09,2.52,5.19,2.39,3.66,2.29,2.88])
MIN = np.array([6.33,2.68,3.52,5.38,2.60,3.53,2.54,4.75,3.98,2.69,3.34,3.17])
NAMES = "C C# D D# E F F# G G# A A# B".split()
J = f"{V}/tools/seam_key.json"
out = json.load(open(J)) if os.path.exists(J) else {}
for n in (sys.argv[1:] or "f01_a f01_b f02_a f02_b f03_a f03_b".split()):
    d = f"{V}/floor_{n[1:3]}"
    y3, sr = sf.read(f"{d}/{n}_loop3x_check.ogg", dtype="float32", always_2d=True)
    m = sf.info(f"{d}/{n}_loop.ogg").frames
    sos = ss.butter(4, 6000, "hp", fs=sr, output="sos")
    h = ss.sosfilt(sos, y3.mean(axis=1))
    w = int(0.006 * sr)
    e = np.array([np.sum(h[i:i + w] ** 2) for i in range(0, len(h) - w, w)])
    med = np.median(e[: m // w])
    score = [float(np.sum(h[k * m - w // 2:k * m + w // 2] ** 2) / med) for k in (1, 2)]
    p99 = float(np.percentile(e[: m // w] / med, 99))
    x, _ = sf.read(f"{d}/{n}_raw.wav", dtype="float32", always_2d=True)
    c = librosa.feature.chroma_cqt(y=librosa.resample(x.mean(axis=1), orig_sr=sr, target_sr=22050), sr=22050).mean(axis=1)
    best = max(((np.corrcoef(np.roll(p, k), c)[0, 1], f"{NAMES[k]} {q}") for p, q in ((MAJ, "major"), (MIN, "minor")) for k in range(12)))
    out[n] = dict(click_score=[round(s, 2) for s in score], click_p99_in_loop=round(p99, 2), key_est=best[1], key_r=round(float(best[0]), 3))
    print(n, out[n], flush=True)
json.dump(out, open(J, "w"), indent=1)
