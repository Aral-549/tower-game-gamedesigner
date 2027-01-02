"""Compare a loop's seam with the original song at the same moment (one song per call).
Prints: high-frequency energy at the loop end point in the source (x loop median),
the sample step there, and the song's 99.9th-percentile sample step inside the loop range.
Usage: python seam_source_compare.py <name>
"""
import json, sys, numpy as np, soundfile as sf, scipy.signal as ss
V = "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/floors"
n = sys.argv[1]
j = json.load(open(f"{V}/tools/{n}.json")); sa, sb = j["loop"]["start_sample"], j["loop"]["end_sample"]
x, sr = sf.read(f"{V}/floor_{n[1:3]}/{n}_raw.wav", dtype="float32", always_2d=True)
h = ss.sosfilt(ss.butter(4, 6000, "hp", fs=sr, output="sos"), x.mean(axis=1)); w = int(.006 * sr)
e = np.array([np.sum(h[i:i + w] ** 2) for i in range(sa, sb - w, w)]); med = np.median(e)
d = np.abs(np.diff(x[sa:sb], axis=0)).max(axis=1)
print(n, "src_hf_at_end", round(float(np.sum(h[sb - w // 2:sb + w // 2] ** 2) / med), 1),
      "src_step_at_end", round(float(np.abs(x[sb] - x[sb - 1]).max()), 3),
      "src_step_p99.9", round(float(np.percentile(d, 99.9)), 3), "seam_delta", j["seam"]["delta"][0])
