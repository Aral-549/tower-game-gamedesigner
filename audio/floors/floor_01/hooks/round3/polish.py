"""Tone, width and loudness for the round 3 clips. Each of 6 bands is moved toward a modern pop balance (limited to
+-7 dB), everything above 250 Hz is widened, then light tape-style warmth and -14 LUFS.
Run: ~/ai-music/sf/.venv/bin/python polish.py fresh_1 ...   -> polished/<name>.ogg"""
import os, subprocess, sys, numpy as np, soundfile as sf
sys.path.insert(0, ".."); import hooks_r1 as h
from pedalboard import Pedalboard as PB, Compressor, LowShelfFilter, HighShelfFilter, PeakFilter, HighpassFilter
SR = 48000; os.makedirs("polished", exist_ok=True)
EDGE = [30, 120, 300, 1000, 3000, 8000, 16000]; GOAL = np.array([0, -2, -6, -12, -18, -26.])   # dB per band, relative to the lowest
def bands(x):
    S = (np.abs(np.fft.rfft(x.mean(1) * np.hanning(len(x)))) ** 2); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.array([10 * np.log10(S[(f >= a) & (f < b)].sum() + 1e-12) for a, b in zip(EDGE, EDGE[1:])])
def width(x): return np.std(x[:, 0] - x[:, 1]) / np.std(x[:, 0] + x[:, 1])
for name in sys.argv[1:]:
    y, sr = sf.read(f"clips/{name}.wav", dtype="float32"); assert sr == SR
    b0 = bands(y); d = GOAL - (b0 - b0.max()); d = np.clip(d - np.median(d), -7, 7) * .75
    d[4:] = np.maximum(d[4:], 0) + [2.5, 4]     # never dull the top: the owner said round 2 sounded old
    y = PB([HighpassFilter(28), LowShelfFilter(120, d[0], .7), PeakFilter(190, d[1], .9), PeakFilter(550, d[2], .7), PeakFilter(1750, d[3], .7),
            PeakFilter(4900, d[4], .7), HighShelfFilter(8500, d[5], .7), Compressor(-20, 2, 15, 150)])(y.T, SR).T
    mid, side = y.mean(1), (y[:, 0] - y[:, 1]) / 2; w0 = width(y)
    side = PB([HighpassFilter(250)])(side[None].astype(np.float32), SR)[0]
    # narrow clips get a little extra side signal from a short delayed copy of the mids (cancels out in mono)
    extra = PB([HighpassFilter(400)])(mid[None].astype(np.float32), SR)[0]; k = int(.013 * SR); extra = np.concatenate([np.zeros(k, np.float32), extra[:-k]])
    side = side * 1.4 + extra * np.clip(.45 - w0, 0, .35); y = np.stack([mid + side, mid - side], 1)
    y = np.tanh(y / np.abs(y).max() * 1.3) / 1.3; f = int(2 * SR); y[-f:] *= np.linspace(1, 0, f)[:, None]
    wav = f"polished/{name}.wav"
    for _ in range(4): sf.write(wav, y, SR, subtype="PCM_24"); L, _p = h.loud(wav); y = h.soft_clip(y * 10 ** ((-14 - L) / 20))
    sf.write(wav, y, SR, subtype="PCM_24"); print(name, h.loud(wav), "eq dB", d.round(1).tolist(), f"width {w0:.2f}->{width(y):.2f}")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "7", wav[:-3] + "ogg"], check=True)
