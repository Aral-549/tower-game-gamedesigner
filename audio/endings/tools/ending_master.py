"""Master one ending candidate as a full song (not a loop) and measure how it ends.
Uses master()/ebur128() from audio/floors/tools/floor_loops.py (same -14 LUFS, -1 dBTP rule).

Usage: <python with numpy, soundfile, librosa, scipy> ending_master.py <ending> <name>
  e.g. ending_master.py keeper keeper_s1
Reads  endings/<ending>/<name>_raw.wav (never writes there).
Writes endings/<ending>/<name>.wav + <name>.ogg and endings/tools/<name>.json.

Edits to the audio: cut silence at the start (10 ms fade-in) and after the last sound (keep 0.6 s of the
natural ring-out, 40 ms anti-click at the very end). No musical fade-out is added.
"Fade check": level of each of the last 12 s (1 s windows) vs the song's median, and the level of the
last 0.5 s of sound. A song that ends by fading shows a long slide of -3 dB or more per second with no
final hit; a cut-off shows the last 0.5 s still near full level.
"""
import json, os, sys
import numpy as np, soundfile as sf, librosa
sys.path.insert(0, "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/floors/tools")
from floor_loops import master, ebur128, run

E = "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/endings"
MAJ = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
MIN = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
NAMES = "C C# D D# E F F# G G# A A# B".split()


def db(v): return 20 * np.log10(v + 1e-9)


def main(ending, name):
    d = f"{E}/{ending}"
    x, sr = sf.read(f"{d}/{name}_raw.wav", dtype="float32", always_2d=True)
    a = np.abs(x).max(axis=1)
    hop = int(0.01 * sr)
    env = np.array([a[i:i + hop].max() for i in range(0, len(a), hop)])
    edb = db(env)
    on = np.where(edb > -50)[0]
    s0 = max(0, on[0] * hop - int(0.02 * sr))
    s1 = min(len(x), (np.where(edb > -60)[0][-1] + 1) * hop + int(0.6 * sr))
    y = x[s0:s1].copy()
    del x
    fi, fo = int(0.01 * sr), int(0.04 * sr)
    y[:fi] *= np.linspace(0, 1, fi, dtype=np.float32)[:, None]
    y[-fo:] *= np.linspace(1, 0, fo, dtype=np.float32)[:, None]
    tmp = f"{d}/.tmp_{name}.wav"
    sf.write(tmp, y, sr, subtype="FLOAT")

    # --- how it ends ---
    m = y.mean(axis=1)
    rms1 = np.array([np.sqrt(np.mean(m[i:i + sr] ** 2)) for i in range(0, len(m) - sr, sr)])
    med = np.median(rms1)
    last12 = [round(float(db(v) - db(med)), 1) for v in rms1[-12:]]
    sound = np.where(db(np.abs(m)) > -60)[0][-1]
    last_half = float(db(np.sqrt(np.mean(m[max(0, sound - sr // 2):sound] ** 2))) - db(med))
    slope = np.diff(last12)
    # longest run of seconds where level keeps falling by >= 2 dB/s
    run_len = best = 0
    for s in slope:
        run_len = run_len + 1 if s <= -2 else 0
        best = max(best, run_len)
    # onsets in the last 8 s (for the two-taps ending)
    y22 = librosa.resample(m[-8 * sr:], orig_sr=sr, target_sr=22050)
    ons = librosa.onset.onset_detect(y=y22, sr=22050, units="time", backtrack=False)
    ons_from_end = [round(float(8 - t), 2) for t in ons[-6:]]

    # --- key, tempo on the whole song ---
    mono = librosa.resample(m, orig_sr=sr, target_sr=22050)
    c = librosa.feature.chroma_cqt(y=mono, sr=22050).mean(axis=1)
    best_k = max(((np.corrcoef(np.roll(p, k), c)[0, 1], f"{NAMES[k]} {q}") for p, q in ((MAJ, "major"), (MIN, "minor")) for k in range(12)))
    tempo, _ = librosa.beat.beat_track(y=mono, sr=22050)
    # key of the last 20 s (does (c) end in major?)
    c2 = librosa.feature.chroma_cqt(y=mono[-20 * 22050:], sr=22050).mean(axis=1)
    end_k = max(((np.corrcoef(np.roll(p, k), c2)[0, 1], f"{NAMES[k]} {q}") for p, q in ((MAJ, "major"), (MIN, "minor")) for k in range(12)))
    del mono

    ogg = f"{d}/{name}.ogg"
    g, af = master(tmp, ogg)
    lufs, tp, lra = ebur128(ogg)
    run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", ogg, "-c:a", "pcm_s16le", f"{d}/{name}.wav"])
    os.remove(tmp)
    info = dict(name=name, ending=ending, raw_len_s=round(sf.info(f"{d}/{name}_raw.wav").duration, 2),
                trim_start_s=round(s0 / sr, 2), length_s=round(len(y) / sr, 2),
                bpm_est=round(float(np.atleast_1d(tempo)[0]), 1), key_est=best_k[1], key_r=round(float(best_k[0]), 3),
                key_last20s=end_k[1], key_last20s_r=round(float(end_k[0]), 3),
                last12s_db_vs_median=last12, last_half_second_db=round(last_half, 1),
                longest_falling_run_s=int(best), onsets_last8s_secs_before_end=ons_from_end,
                gain_db=round(g, 2), filter=af, lufs=lufs, true_peak_dbtp=tp, lra=lra,
                clipped_samples=int(np.sum(np.abs(y) >= 0.999)))
    json.dump(info, open(f"{E}/tools/{name}.json", "w"), indent=1)
    print(json.dumps(info, indent=1))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
