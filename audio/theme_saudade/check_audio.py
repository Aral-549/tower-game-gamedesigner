"""Measurements used in DONE.md: loop seam, ending taps, clipping. Run with the sf venv python."""
import numpy as np, soundfile as sf, os
H = os.path.dirname(os.path.abspath(__file__))
loop, sr = sf.read(f"{H}/menu_loop.wav"); two = np.concatenate([loop, loop])
d = np.abs(np.diff(two, axis=0)).max(1); seam = len(loop) - 1
print("loop length s", len(loop) / sr)
print("seam step", d[seam], " | p99.9 of steps", np.percentile(d, 99.9), " | max step anywhere (not seam)", np.delete(d, seam).max())
w = int(.05 * sr); a = np.sqrt((loop[:w] ** 2).mean()); b = np.sqrt((loop[-w:] ** 2).mean())
print("RMS first 50ms %.5f last 50ms %.5f" % (a, b))
# 2nd derivative click detector around seam vs elsewhere
dd = np.abs(np.diff(two, 2, axis=0)).max(1); print("seam 2nd-diff", dd[seam - 1:seam + 2].max(), " p99.9", np.percentile(dd, 99.9))
full, sr = sf.read(f"{H}/theme_full.wav"); print("full length s", len(full) / sr, "peak", np.abs(full).max())
# last two onsets in the piano stem (should be two equal taps)
p, _ = sf.read(f"{H}/stems/piano.wav"); e = np.abs(p).max(1)
env = np.convolve(e, np.ones(441) / 441, "same"); t = np.arange(len(env)) / sr
last = np.where(env > 0.02)[0]; print("last audible piano moment s", t[last[-1]] if len(last) else None)
tail = env[int(144 * sr):]; on = [i for i in range(1, len(tail)) if tail[i] > 0.05 and tail[i - 1] <= 0.05]
print("tap onsets (s):", [round(144 + i / sr, 3) for i in on], "peak of each:", [round(float(tail[i:i + int(.3 * sr)].max()), 4) for i in on])
