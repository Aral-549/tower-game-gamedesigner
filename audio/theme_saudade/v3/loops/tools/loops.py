"""Make a bar-cut seamless menu loop and a -14 LUFS full mix for one Saudade v3 candidate.

Usage: venv/bin/python loops.py <name>      (name = rock_a | rock_b | pop_a | pop_b)
Reads candidates/saudade_v3_<name>.wav (never writes there).
Writes loops/<name>_menu_loop.ogg, loops/<name>_theme_full.ogg, loops/tools/<name>.json.
"""
import json, os, re, subprocess, sys
import numpy as np
import soundfile as sf
import librosa

V = "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/theme_saudade/v3"
OUT = f"{V}/loops"
EXPECTED_BPM = {"rock_a": 170, "rock_b": 170, "pop_a": 136, "pop_b": 136}
TARGET_LUFS = -14.0
TP_LIMIT = -1.0


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, check=True)


def ebur128(path):
    """Integrated LUFS and true peak (dBTP) via ffmpeg ebur128."""
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af",
                        "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True)
    s = r.stderr[r.stderr.rfind("Summary:"):]
    i = float(re.search(r"I:\s+(-?[\d.]+) LUFS", s).group(1))
    tp = float(re.search(r"True peak:\s+Peak:\s+(-?[\d.inf]+) dBFS", s).group(1))
    lra = float(re.search(r"LRA:\s+(-?[\d.]+) LU", s).group(1))
    return i, tp, lra


def master(src_wav, dst_ogg, gain_db=None):
    """Gain to -14 LUFS (or given gain), limiter only if true peak would pass -1 dBTP, encode ogg."""
    i, tp, _ = ebur128(src_wav)
    g = TARGET_LUFS - i if gain_db is None else gain_db
    af = f"volume={g:.3f}dB"
    if tp + g > TP_LIMIT - 0.2:
        # shortcut: simple ffmpeg limiter with 4x oversampling feel via aresample; fine for small overs
        af += ",aresample=192000,alimiter=limit=0.82:attack=1:release=50:level=false,aresample=48000"
    run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", src_wav, "-af", af,
         "-c:a", "libvorbis", "-q:a", "7", dst_ogg])
    return g, af


def main(name):
    bpm_exp = EXPECTED_BPM[name]
    x, sr = sf.read(f"{V}/candidates/saudade_v3_{name}.wav", dtype="float32", always_2d=True)
    n = len(x)
    mono = librosa.resample(x.mean(axis=1), orig_sr=sr, target_sr=22050)
    asr, hop = 22050, 512

    # --- beats and bars ---
    oenv = librosa.onset.onset_strength(y=mono, sr=asr, hop_length=hop)
    tempo, beats = librosa.beat.beat_track(onset_envelope=oenv, sr=asr, hop_length=hop,
                                           start_bpm=bpm_exp, tightness=400)
    tempo = float(np.atleast_1d(tempo)[0])
    # librosa's tempo is coarse (hop-quantised). AI songs keep one fixed tempo, so fit one exact grid:
    # Fourier sum of a fine onset envelope at each trial tempo; magnitude = fit, angle = beat phase.
    fh = 128
    ofine = librosa.onset.onset_strength(y=mono, sr=asr, hop_length=fh)
    ofine = ofine - ofine.mean()
    nn = np.arange(len(ofine))
    trial = np.arange(bpm_exp - 4, bpm_exp + 4, 0.005)
    mags = []
    for bpm in trial:
        mags.append(np.abs(np.sum(ofine * np.exp(-2j * np.pi * nn * (bpm / 60) * fh / asr))))
    bpm_grid = float(trial[int(np.argmax(mags))])
    z = np.sum(ofine * np.exp(-2j * np.pi * nn * (bpm_grid / 60) * fh / asr))
    ibi = 60.0 / bpm_grid
    t0 = (-np.angle(z) / (2 * np.pi)) % 1 * ibi
    # onset_strength frames are centred; first grid beat at t0
    bt = np.arange(t0, n / sr - 0.05, ibi)
    beats = np.clip(librosa.time_to_frames(bt, sr=asr, hop_length=hop), 0, len(oenv) - 1)
    # downbeat phase: strongest low-band onset (kick) on beat 1
    S = np.abs(librosa.stft(mono, n_fft=2048, hop_length=hop))
    freqs = librosa.fft_frequencies(sr=asr, n_fft=2048)
    low = librosa.onset.onset_strength(S=librosa.amplitude_to_db(S[freqs < 150]), sr=asr)
    phase_score = [float(np.mean(low[beats[p::4]])) for p in range(4)]
    phase = int(np.argmax(phase_score))
    bars = bt[phase::4]                      # bar start times (s)
    bar_s = 4 * ibi

    # --- features per bar for loop search ---
    chroma = librosa.feature.chroma_stft(S=S**2, sr=asr)
    rms = librosa.feature.rms(S=S)[0]
    def bar_feat(t0):
        f0 = librosa.time_to_frames(t0, sr=asr, hop_length=hop)
        f1 = librosa.time_to_frames(t0 + bar_s, sr=asr, hop_length=hop)
        c = chroma[:, f0:f1].mean(axis=1); c /= (np.linalg.norm(c) + 1e-9)
        return c, 20 * np.log10(rms[f0:f1].mean() + 1e-9)
    feats = [bar_feat(t) for t in bars if t + bar_s < n / sr]
    nb = len(feats)

    # repetitiveness: how many bars nearly match some bar >= 8 bars away
    C = np.array([f[0] for f in feats])
    sim = C @ C.T
    rep = float(np.mean([np.max(np.r_[sim[i, :max(0, i - 7)], sim[i, i + 8:]]) > 0.97 for i in range(nb)]))

    # --- choose loop: start bar a, end bar b (exclusive), 45-75 s, even multiple of 8 bars preferred ---
    best = None
    tail_guard = 10  # avoid the fade-out bars
    wf = int(round(0.4 * asr / hop))
    for L in range(8, nb):
        dur = L * bar_s
        if not (46 <= dur <= 74):
            continue
        for a in range(4, nb - L - tail_guard):
            b = a + L
            # end must sound like the start: compare bars b..b+1 with a..a+1 (what plays after the seam)
            s_ch = float(np.mean([feats[a + k][0] @ feats[b + k][0] for k in range(2)]))
            s_ld = abs(feats[a][1] - feats[b][1]) + abs(feats[b - 1][1] - feats[a - 1][1])
            # the seam itself: 400 ms before the end point vs 400 ms after the start point
            fa = librosa.time_to_frames(bars[a], sr=asr, hop_length=hop)
            fb = librosa.time_to_frames(bars[b], sr=asr, hop_length=hop)
            jump = 20 * np.log10((rms[fa:fa + wf].mean() + 1e-9) / (rms[fb - wf:fb].mean() + 1e-9))
            if abs(jump) > 0.7:
                continue
            score = s_ch - 0.05 * s_ld - 0.05 * abs(jump) + (0.02 if L % 8 == 0 else 0)
            if best is None or score > best[0]:
                best = (score, a, b, s_ch, s_ld)
    _, a, b, s_ch, s_ld = best
    sa, sb = int(round(bars[a] * sr)), int(round(bars[b] * sr))

    # --- build loop: crossfade the head with what follows the end point (equal power, half a beat) ---
    xf = int(ibi / 2 * sr)
    loop = x[sa:sb].copy()
    t = np.linspace(0, np.pi / 2, xf, dtype=np.float32)[:, None]
    loop[:xf] = x[sa:sa + xf] * np.sin(t) + x[sb:sb + xf] * np.cos(t)
    tmp_loop = f"{OUT}/.tmp_{name}_loop.wav"
    sf.write(tmp_loop, loop, sr, subtype="FLOAT")

    # --- full song: short fade-in, fade over last 4 bars ending on a bar line near the musical end ---
    env = librosa.feature.rms(y=x.mean(axis=1)[::8], frame_length=2048, hop_length=512)[0]
    env_db = 20 * np.log10(env + 1e-9)
    loud = np.where(env_db > env_db.max() - 45)[0]
    end_t = (loud[-1] * 512 * 8) / sr if len(loud) else n / sr
    end_bar = int(np.searchsorted(bars, end_t))  # first bar line at/after musical end
    end_bar = min(end_bar, len(bars) - 1)
    end_s = min(n, int(round(bars[end_bar] * sr)))
    fade_bars = 4
    fs = int(round(bars[max(0, end_bar - fade_bars)] * sr))
    full = x[:end_s].copy()
    fin = int(0.01 * sr)
    full[:fin] *= np.linspace(0, 1, fin, dtype=np.float32)[:, None]
    fl = end_s - fs
    full[fs:end_s] *= (np.cos(np.linspace(0, np.pi, fl, dtype=np.float32)) * 0.5 + 0.5)[:, None] ** 1.5
    full = np.vstack([full, np.zeros((int(0.5 * sr), 2), np.float32)])
    tmp_full = f"{OUT}/.tmp_{name}_full.wav"
    sf.write(tmp_full, full, sr, subtype="FLOAT")
    del full

    # --- master: full to -14 LUFS; loop gets the same gain so menu and theme match ---
    full_ogg, loop_ogg = f"{OUT}/{name}_theme_full.ogg", f"{OUT}/{name}_menu_loop.ogg"
    g_full, af_full = master(tmp_full, full_ogg)
    g_loop, af_loop = master(tmp_loop, loop_ogg, gain_db=g_full)
    lufs_full, tp_full, lra_full = ebur128(full_ogg)
    lufs_loop, tp_loop, _ = ebur128(loop_ogg)

    # --- seam check on the decoded ogg, rendered 3x back to back ---
    y, _ = sf.read(loop_ogg, dtype="float32", always_2d=True)
    m = len(y)
    y3 = np.vstack([y, y, y])
    d = np.abs(np.diff(y3, axis=0)).max(axis=1)
    seam_delta = [float(d[k * m - 1]) for k in (1, 2)]
    d_p99 = float(np.percentile(d, 99)); d_med = float(np.median(d))
    w = int(0.4 * sr)
    def db(seg): return 20 * np.log10(np.sqrt(np.mean(seg ** 2)) + 1e-9)
    seam_jump = [float(db(y3[k * m:k * m + w]) - db(y3[k * m - w:k * m])) for k in (1, 2)]
    inner = [abs(db(y[i:i + w]) - db(y[i - w:i])) for i in range(w, m - w, int(bar_s * sr))]
    sf.write(f"{OUT}/.tmp_{name}_loop3x.wav", y3, sr, subtype="PCM_16")
    del y3

    # --- artefact hints on the source ---
    clip = int(np.sum(np.abs(x) >= 0.999))
    spec = np.abs(librosa.stft(x.mean(axis=1)[: sr * 60], n_fft=4096, hop_length=4096)).mean(axis=1)
    f48 = librosa.fft_frequencies(sr=sr, n_fft=4096)
    tot = spec.sum()
    hf16 = float(spec[f48 > 16000].sum() / tot)
    cdb = 20 * np.log10(spec + 1e-12)
    ref = np.median(cdb[(f48 > 1000) & (f48 < 4000)])
    cutoff = float(f48[np.where(cdb > ref - 40)[0].max()])
    dc = [float(v) for v in x.mean(axis=0)]

    info = dict(
        name=name, bpm_expected=bpm_exp, bpm_librosa=round(tempo, 2), bpm_beat_grid=round(bpm_grid, 2),
        beats=len(bt), downbeat_phase=phase, bar_len_s=round(bar_s, 4), bars_total=len(bars),
        first_bar_s=round(float(bars[0]), 3),
        loop=dict(start_bar=a + 1, end_bar=b + 1, bars=b - a, start_s=round(sa / sr, 4), end_s=round(sb / sr, 4),
                  start_sample=sa, end_sample=sb, length_s=round(m / sr, 3), crossfade_ms=round(xf / sr * 1000, 1),
                  chroma_match=round(float(s_ch), 4), level_mismatch_db=round(float(s_ld), 2)),
        seam=dict(delta=[round(v, 4) for v in seam_delta], typical_delta_median=round(d_med, 4),
                  typical_delta_p99=round(d_p99, 4), loudness_jump_db=[round(v, 2) for v in seam_jump],
                  inner_bar_jump_db_median=round(float(np.median(inner)), 2),
                  inner_bar_jump_db_max=round(float(np.max(inner)), 2)),
        full=dict(end_bar=end_bar + 1, end_s=round(end_s / sr, 3), fade_from_s=round(fs / sr, 3),
                  length_s=round(sf.info(full_ogg).frames / sr, 2),
                  gain_db=round(g_full, 2), filter=af_full, lufs=lufs_full, true_peak_dbtp=tp_full, lra=lra_full),
        loop_master=dict(gain_db=round(g_loop, 2), filter=af_loop, lufs=lufs_loop, true_peak_dbtp=tp_loop),
        source=dict(clipped_samples=clip, hf_energy_above_16k=round(hf16, 5), spectrum_cutoff_hz=round(cutoff),
                    dc_offset=[round(v, 5) for v in dc], repetitive_bar_share=round(rep, 3)),
    )
    with open(f"{OUT}/tools/{name}.json", "w") as f:
        json.dump(info, f, indent=1)
    for p in (tmp_loop, tmp_full):
        os.remove(p)
    print(json.dumps(info, indent=1))


if __name__ == "__main__":
    main(sys.argv[1])
