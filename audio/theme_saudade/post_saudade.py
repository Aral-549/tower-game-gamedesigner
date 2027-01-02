"""Post-process an ACE-Step render into: theme_full, menu loop, with a synthesized 'two taps' ending.
Usage: python post_saudade.py <ace_render.wav>   (run with ACE-Step venv python: needs numpy, soundfile, scipy)
"""
import sys, subprocess, numpy as np, soundfile as sf
from scipy.signal import fftconvolve, butter, sosfilt
HERE = __import__("os").path.dirname(__import__("os").path.abspath(__file__))
SR = 48000; BPM = 80; BAR = 4 * 60 / BPM          # 3.0 s per bar
A4 = 440.0
rng = np.random.default_rng(5)

def load(p):
    x, sr = sf.read(p, always_2d=True)
    assert sr == SR, sr
    return x[:, :2].astype(np.float64)

def tap(freq, dur=2.6, vel=0.5):
    """Felt-piano-ish soft note: sine partials, fast hammer decay, lowpassed."""
    t = np.arange(int(dur * SR)) / SR
    s = sum(a * np.sin(2 * np.pi * freq * k * t) * np.exp(-t * d)
            for k, a, d in [(1, 1, 2.2), (2, .35, 3.5), (3, .12, 5), (4, .05, 7)])
    s *= np.minimum(t / 0.004, 1)                    # 4 ms attack
    return sosfilt(butter(2, 1800, fs=SR, output="sos"), s) * vel

def room(n=2.4):
    k = int(n * SR); ir = rng.standard_normal((k, 2)) * np.exp(-np.arange(k)[:, None] / SR * 2.4)
    ir[:int(.01*SR)] *= 0; return ir / np.abs(ir).sum(0) * 5

def two_taps(spacing=0.42):
    """Two short, EQUAL notes (same pitch A4, same velocity). Dry+room, 3.5 s long."""
    out = np.zeros((int(4.0 * SR), 2))
    for i in range(2):
        n = tap(A4); s = int(i * spacing * SR); out[s:s+len(n)] += n[:, None]
    wet = np.stack([fftconvolve(out[:, c], room()[:, c])[:len(out)] for c in range(2)], 1)
    return out * .8 + wet * .5

def fade(x, a=0.0, b=0.0):
    x = x.copy(); n = len(x)
    if a: k = int(a*SR); x[:k] *= np.linspace(0, 1, k)[:, None]
    if b: k = int(b*SR); x[-k:] *= np.linspace(1, 0, k)[:, None]
    return x

def build_full(src):
    # end the song on a bar line (>= ~140 s), fade over the last 2 bars, then silence, then two taps
    nbar = int(len(src) / SR // BAR); end = int(nbar * BAR * SR)
    body = fade(src[:end], 0.05, 2 * BAR)
    gap = np.zeros((int(1.2 * SR), 2)); taps = two_taps()
    return np.concatenate([body, gap, taps]), end / SR

def best_loop(src, L_bars=24, xf_bars=1):
    """Pick start s (bar-aligned grid, +-40 ms refine) so the end frame looks like the start frame."""
    L = int(L_bars * BAR * SR); xf = int(xf_bars * BAR * SR)
    mono = src.mean(1); best = (-1, 0)
    def feat(a):  # log-spectrum of a 1 s window
        w = np.abs(np.fft.rfft(a[:SR] * np.hanning(SR)))[:4000]; w = np.log1p(w); return w / np.linalg.norm(w)
    for bar0 in range(2, int(len(src) / SR / BAR) - L_bars - xf_bars - 1):
        for off in np.arange(-0.04, 0.041, 0.01):
            s = int((bar0 * BAR + off) * SR)
            if s + L + xf > len(mono): continue
            c = float(feat(mono[s:s+SR]) @ feat(mono[s+L:s+L+SR]))
            if c > best[0]: best = (c, s)
    c, s = best; seg = src[s:s+L+xf].copy()
    # wrap the post-roll (seg[L:]) into the head with an equal-power crossfade => loop point is musically continuous
    t = np.linspace(0, np.pi/2, xf)[:, None]
    head = seg[:xf] * np.sin(t) + seg[L:L+xf] * np.cos(t)
    loop = np.concatenate([head, seg[xf:L]])
    return loop, s / SR, c

def seam_report(loop):
    w = np.concatenate([loop, loop])[len(loop)-2400: len(loop)+2400]
    jump = np.abs(np.diff(w, axis=0)).max()
    typical = np.median(np.abs(np.diff(loop, axis=0))) + 1e-9
    return float(jump), float(typical), float(jump / np.percentile(np.abs(np.diff(loop, axis=0)), 99.9))

def write(name, x):
    x = np.clip(x, -1, 1); sf.write(f"{HERE}/{name}.wav", x, SR, subtype="PCM_16")

if __name__ == "__main__":
    src = load(sys.argv[1])
    full, cut = build_full(src)
    loop, ls, sim = best_loop(src)
    write("_full_raw", full); write("_loop_raw", loop)
    j, typ, ratio = seam_report(loop)
    print(f"full {len(full)/SR:.1f}s (song cut at {cut:.1f}s) | loop {len(loop)/SR:.1f}s from {ls:.2f}s sim={sim:.3f} | seam jump {j:.4f} (typical {typ:.5f}, jump/p99.9 {ratio:.2f})")
