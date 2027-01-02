"""Diagnose a loop seam: compare the loop .wav and the decoded .ogg when tiled twice.
Usage: python seam_wav_vs_ogg.py <name>
"""
import sys, numpy as np, soundfile as sf, scipy.signal as ss
V = "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/floors"
n = sys.argv[1]
for ext in ("wav", "ogg"):
    f = f"{V}/floor_{n[1:3]}/{n}_loop.{ext}"
    y, sr = sf.read(f, dtype="float32", always_2d=True); m = len(y)
    h = ss.sosfilt(ss.butter(4, 6000, "hp", fs=sr, output="sos"), np.vstack([y, y]).mean(axis=1)); w = int(.006 * sr)
    e = np.array([np.sum(h[i:i + w] ** 2) for i in range(0, m - w, w)]); med = np.median(e)
    print(ext, m, "seam_hf", round(float(np.sum(h[m - w // 2:m + w // 2] ** 2) / med), 1),
          "step", round(float(np.abs(y[0] - y[-1]).max()), 3), "first", y[0], "last", y[-1])
