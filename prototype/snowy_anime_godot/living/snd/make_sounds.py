"""Makes every effect sound of the living city from plain maths (no samples, nothing to license).
Run:  python3 make_sounds.py        writes the .wav files beside this script.  Contract: contracts/city_sound_v1.md"""
import os, wave
import numpy as np

R = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(7)


def t(s): return np.arange(int(R * s)) / R
def noise(s): return rng.standard_normal(int(R * s))


def band(x, lo, hi, soft=0.25):
    """Keep lo..hi Hz, with soft edges."""
    f = np.fft.rfftfreq(len(x), 1 / R)
    X = np.fft.rfft(x)
    g = 1 / (1 + (np.maximum(lo, 1e-3) / np.maximum(f, 1e-3)) ** (2 / soft)) / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(X * g, len(x))


def env(s, attack, decay, hold=0.0):
    x = t(s)
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.where(x < attack + hold, 1.0, np.exp(-(x - attack - hold) / decay))


def bell(s, parts):
    """Struck metal: [Hz, loudness, seconds to fade] each."""
    x = t(s)
    out = np.zeros_like(x)
    for f, a, d in parts:
        for k in (1.0, 1.0023):                      # two nearly equal tones: the slow beating of real metal
            out += 0.5 * a * np.sin(2 * np.pi * f * k * x + rng.uniform(0, 6.28)) * np.exp(-x / d)
    return out


def save(name, x, peak=0.8, loop=False):
    x = x - np.mean(x)
    if not loop:
        n = int(R * 0.008)
        x[-n:] *= np.linspace(1, 0, n)
        x[:16] *= np.linspace(0, 1, 16)
    x = x / max(np.max(np.abs(x)), 1e-9) * peak
    with wave.open(os.path.join(HERE, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name:12s} {len(x) / R:5.2f} s  peak {peak:.2f}  rms {20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9):6.1f} dB")


def looped(x, over=1.0):
    """Fold the tail over the head so the end runs into the start."""
    n = int(R * over)
    u = np.linspace(0, 1, n)
    y = x[:-n].copy()
    y[:n] = y[:n] * np.sqrt(u) + x[-n:] * np.sqrt(1 - u)
    return y


def sweep(s, f0, f1, curve=1.0):
    x = t(s)
    f = f0 * (f1 / f0) ** ((x / s) ** curve)
    return np.sin(2 * np.pi * np.cumsum(f) / R)


# ---- steps
for k in range(4):
    s = 0.26
    crunch = np.zeros(int(R * s))
    for _ in range(26):                              # snow: many tiny grains breaking, not one hiss
        at = int(R * abs(rng.normal(0.055, 0.035)))
        g = band(noise(0.02), 900, 5200) * env(0.02, 0.001, 0.005) * rng.uniform(0.3, 1)
        at = min(at, len(crunch) - len(g)); crunch[at:at + len(g)] += g
    save(f"snow{k}", crunch + 0.35 * band(noise(s), 90, 420) * env(s, 0.012, 0.045), 0.5)
for k in range(3):
    s = 0.2
    save(f"road{k}", band(noise(s), 70, 340) * env(s, 0.002, 0.028) + 0.25 * band(noise(s), 1200, 3800) * env(s, 0.001, 0.010), 0.5)
save("slide", band(noise(0.5), 1400, 6500) * env(0.5, 0.05, 0.14), 0.4)

# ---- fight
def arm(s, lo, hi, a, d):                            # cloth and air, no whip crack
    x = t(s); m = np.interp(x, [0, s * 0.45, s], [0.25, 1, 0.1])
    return (band(noise(s), lo, lo * 3) * (1 - m) + band(noise(s), lo * 2, hi) * m) * env(s, a, d)

for k in range(3):
    save(f"swing{k}", arm(0.26, 220 + 40 * k, 1500 + 250 * k, 0.07, 0.05), 0.35)
save("heavy", arm(0.42, 130, 1000, 0.16, 0.08), 0.45)
save("blade", arm(0.24, 700, 4200, 0.07, 0.04) + 0.05 * bell(0.24, [(3100, 1, 0.06), (4700, 0.5, 0.05)]), 0.4)
save("windup", 0.8 * band(noise(0.32), 300, 1900) * env(0.32, 0.10, 0.06) + 0.7 * band(noise(0.32), 80, 300) * env(0.32, 0.02, 0.05), 0.42)
for k in range(3):
    s = 0.3; x = t(s)
    thud = np.sin(2 * np.pi * (62 + 6 * k) * x + 5 * np.exp(-x / 0.018)) * np.exp(-x / 0.055)
    save(f"body{k}", thud + 0.5 * band(noise(s), 180, 1300) * env(s, 0.001, 0.022), 0.8)
ring = [(1180, 1.0, 0.42), (1893, 0.8, 0.36), (2741, 0.65, 0.28), (3920, 0.45, 0.20), (5230, 0.3, 0.12), (590, 0.35, 0.16)]
for k in range(2):
    s = 1.1
    hit = bell(s, [(f * (1 + 0.035 * k), a, d) for f, a, d in ring])
    save(f"deflect{k}", hit + 0.9 * band(noise(s), 1500, 9000) * env(s, 0.0005, 0.006), 0.85)
for k in range(2):
    s = 0.22
    save(f"block{k}", bell(s, [(310 + 25 * k, 1, 0.035), (522, 0.7, 0.028), (840, 0.4, 0.016)]) + 0.7 * band(noise(s), 120, 900) * env(s, 0.001, 0.02), 0.7)
s = 0.62; x = t(s)                                   # red warning: a blade dragged along a wall, rising
scrape = band(noise(s), 1500, 6000) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * np.cumsum(38 + 70 * x / s) / R)))
save("warning", (scrape * 0.7 + 0.5 * sweep(s, 620, 1480) + 0.3 * sweep(s, 930, 2230)) * np.clip(x / 0.10, 0, 1) * np.clip((s - x) / 0.07, 0, 1), 0.6)
save("broken", bell(0.8, [(196, 1, 0.20), (287, 0.7, 0.16), (431, 0.4, 0.1)]) + 0.8 * band(noise(0.8), 60, 500) * env(0.8, 0.004, 0.12), 0.7)
s = 1.9; x = t(s)
hum = (np.sin(2 * np.pi * 98 * x) + 0.5 * np.sin(2 * np.pi * 196 * x) + 0.25 * np.sin(2 * np.pi * 294 * x)) * np.exp(-x / 0.55) * np.clip((x - 0.08) / 0.1, 0, 1)
clunk = bell(s, [(240, 1, 0.05), (405, 0.6, 0.04), (770, 0.3, 0.03)]) + 0.8 * band(noise(s), 200, 2400) * env(s, 0.001, 0.02)
save("battery", clunk + 0.3 * hum, 0.65)
save("fall", band(noise(0.6), 50, 420) * env(0.6, 0.004, 0.10) + 0.25 * band(noise(0.6), 900, 4200) * env(0.6, 0.03, 0.13), 0.75)
save("cut", band(noise(0.55), 300, 2600) * env(0.55, 0.16, 0.10), 0.35)

# ---- town
s = 0.75
save("door", band(noise(s), 60, 480) * env(s, 0.003, 0.05) + 0.25 * band(noise(s), 700, 3000) * np.roll(env(s, 0.06, 0.08), int(R * 0.16)), 0.55)
n = 13.0; x = t(n)
gust = 0.55 + 0.25 * np.sin(2 * np.pi * x / 6.0) + 0.20 * np.sin(2 * np.pi * x / 4.0 + 1.0)
save("wind", looped((band(noise(n), 120, 620) + 0.25 * band(noise(n), 500, 1700)) * gust), 0.5, True)
town = sum(a * np.sin(2 * np.pi * f * x) for f, a in [(50, 1), (100, 0.7), (150, 0.25), (200, 0.18)]) * 0.16
save("town", looped(town + band(noise(n), 40, 170)), 0.45, True)
n = 5.0; x = t(n)
eng = sum(a * np.sin(2 * np.pi * f * x + 0.5 * np.sin(2 * np.pi * 3 * x)) for f, a in [(84, 1), (126, 0.5), (168, 0.5), (252, 0.28), (336, 0.14)])
save("engine", looped(eng + 0.5 * band(noise(n), 150, 900)), 0.5, True)

# ---- Heat (contract city_play_v1). The user, 2027-01-01: no notes of a scale. So: fire and air, nothing with a pitch.
def crackle(s, n, lo, hi, late=0.0):
    out = np.zeros(int(R * s))
    for _ in range(n):
        at = int(R * (late + rng.uniform(0, 1) ** 1.6 * (s - late - 0.03)))
        g = band(noise(0.02), lo, hi) * env(0.02, 0.0005, rng.uniform(0.002, 0.006)) * rng.uniform(0.3, 1.0)
        out[at:at + len(g)] += g
    return out


def whoomp(s, heavy):
    """A flame catching: a soft push of air, then the burn."""
    x = t(s)
    push = np.sin(2 * np.pi * np.cumsum(34 + (70 + 25 * heavy) * np.exp(-x / 0.05)) / R) * np.exp(-x / (0.07 + 0.05 * heavy))
    burn = band(noise(s), 90, 700 + 500 * heavy) * env(s, 0.03, 0.09 + 0.10 * heavy)
    return 0.9 * push + 0.8 * burn / np.max(np.abs(burn))


for k in range(5):                                   # ring: each link of the chain burns bigger
    h = k / 4
    s = 0.5 + 0.5 * h
    save(f"fire{k}", whoomp(s, h) + (0.25 + 0.3 * h) * crackle(s, 8 + 11 * k, 1500, 7000, 0.05), 0.45 + 0.07 * k)
s = 2.2                                              # clean run: the big one, then steam let go
steam = band(noise(s), 2500, 9000) * env(s, 0.35, 0.40)
save("run", whoomp(s, 1.6) + 0.55 * crackle(s, 90, 1200, 7000, 0.1) + 0.45 * steam / np.max(np.abs(steam)), 0.8)
save("pass", band(noise(0.5), 180, 1500) * env(0.5, 0.14, 0.09), 0.4)
s = 0.9                                              # boosters light
jet = band(noise(s), 120, 2600) * env(s, 0.05, 0.22)
save("ignite", whoomp(s, 1.2) + 0.9 * jet / np.max(np.abs(jet)), 0.8)
n = 5.0; x = t(n)                                    # boosters burn: a low roar that flutters
roar = band(noise(n), 45, 420) + 0.45 * band(noise(n), 400, 2400) * (0.7 + 0.3 * band(noise(n), 6, 30) / 0.05 * 0.1)
save("boost", looped(roar), 0.55, True)
