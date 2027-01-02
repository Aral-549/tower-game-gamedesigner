"""Puts a clip inside the city: 3 s of snow wind and city hum first, the song far away behind a wall, then it opens up
when the band comes in (same idea as contracts/city_sound_v1.md case 5). All sounds are made here from noise and sines.
Run: ~/ai-music/sf/.venv/bin/python add_world.py turbo_2 ...   -> shortlist/<name>_world.ogg"""
import os, subprocess, sys, numpy as np, soundfile as sf
from pedalboard import Pedalboard as PB, Reverb, LowpassFilter, HighpassFilter
SR = 48000; PRE = 3.0; OPEN = 6.4            # the band enters 6.4 s into the clip
sys.path.insert(0, ".."); import hooks_r1 as h
os.makedirs("shortlist", exist_ok=True)
def noise(n, rng, lo, hi): return PB([HighpassFilter(lo), HighpassFilter(lo), LowpassFilter(hi), LowpassFilter(hi)])(rng.normal(0, .2, (2, n)).astype(np.float32), SR).T
def slow(n, rng, sec):                        # a smooth random curve, 0..1
    k = int(n / SR / sec) + 3; return np.interp(np.arange(n) / SR / sec, np.arange(k), rng.random(k))[:, None]
def unit(x): return x / (np.sqrt((x ** 2).mean()) + 1e-9)
for name in sys.argv[1:]:
    y, sr = sf.read(f"local/{name}.wav", dtype="float32"); assert sr == SR
    rng = np.random.default_rng(7); n = int(PRE * SR) + len(y) + SR; t = np.arange(n) / SR
    song = np.zeros((n, 2), np.float32); song[int(PRE * SR):int(PRE * SR) + len(y)] = y
    far = PB([LowpassFilter(900), LowpassFilter(900), Reverb(room_size=.9, damping=.4, wet_level=.5, dry_level=.5)])(song.T, SR).T * 1.6
    o = np.clip((t - (PRE + OPEN - 3.2)) / 3.2, 0, 1)[:, None] ** 2     # 0 = behind the wall, 1 = all around you
    wind = unit(noise(n, rng, 250, 900)) * (.25 + slow(n, rng, 2.1)) + unit(noise(n, rng, 1500, 4000)) * .35 * slow(n, rng, 1.3) ** 2
    hum = sum(np.sin(2 * np.pi * f * t + p) * a for f, a, p in ((55, 1, 0), (110.3, .5, 1), (164.8, .22, 2)))[:, None] * (.8 + .2 * slow(n, rng, 3)) + unit(noise(n, rng, 40, 140)) * .5
    level = np.interp(t, [0, 1.5, PRE + OPEN - 1, PRE + OPEN + .5, PRE + 32.5, PRE + 34], [0, 1, 1, .3, .3, 1])[:, None]
    mix = song * o + far * (1 - o) + level * (wind * .035 + hum * .022); f = int(1.5 * SR); mix[-f:] *= np.linspace(1, 0, f)[:, None]
    wav = f"shortlist/{name}_world.wav"
    for _ in range(3):
        sf.write(wav, mix, SR, subtype="PCM_24"); L, _p = h.loud(wav); mix = h.soft_clip(mix * 10 ** ((-14 - L) / 20))
    sf.write(wav, mix, SR, subtype="PCM_24"); print(name, h.loud(wav), f"{n/SR:.1f}s", "first 3 s RMS dB", round(20 * np.log10(np.sqrt((mix[SR:3 * SR] ** 2).mean())), 1))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", wav[:-3] + "ogg"], check=True)
