"""Saudade v2: opening theme, composed as MIDI in python, rendered with the GeneralUser GS SoundFont,
effects with pedalboard. Light on CPU/RAM (one instrument rendered at a time).

Run (venv with tinysoundfont, pedalboard, mido, numpy, soundfile):
    ~/ai-music/sf/.venv/bin/python compose_saudade.py
Needs: SF2 at ~/ai-music/sf/GeneralUser-GS-main/GeneralUser-GS.sf2   (see LICENSES.md)
Outputs next to this file: theme_full.wav, menu_loop.wav, theme_full.mid, menu_loop.mid, stems/, stems_loop/
"""
import os, sys, numpy as np, soundfile as sf, mido, tinysoundfont as tsf
from pedalboard import (Pedalboard, Reverb, Chorus, Delay, Phaser, Compressor, LowpassFilter,
                        HighpassFilter, Distortion, Gain, Limiter)

HERE = os.path.dirname(os.path.abspath(__file__))
SF2 = os.path.expanduser("~/ai-music/sf/GeneralUser-GS-main/GeneralUser-GS.sf2")
SR = 44100
BPM = 80
SPB = 60.0 / BPM          # seconds per beat = 0.75
SEED = 2026
KEY = "A minor"

# ---------------------------------------------------------------- harmony
# name: (bass root, chord tones)
CH = {
    "Am9":   (45, [57, 60, 64, 67, 71]),
    "Fmaj7": (41, [53, 57, 60, 64, 67]),
    "Cmaj7": (48, [55, 60, 64, 67, 71]),
    "G6":    (43, [55, 59, 62, 64, 67]),
    "G":     (43, [55, 59, 62, 67, 71]),
    "Am":    (45, [57, 60, 64, 69, 72]),
    "Em7":   (40, [52, 55, 59, 62, 67]),
    "E7":    (40, [52, 56, 59, 62, 68]),
    "Dm7":   (38, [50, 53, 57, 60, 64]),
}

# section = (name, bars, [chord per bar], [melody per bar: list of (beat, midi, len)])
def M(*bars): return list(bars)
INTRO = ("intro", 4, ["Am9", "Fmaj7", "Cmaj7", "G6"], M(
    [(2, 76, 2)], [(0, 72, 3)], [(1, 76, 1.5), (2.5, 74, 1.5)],
    [(0, 74, 2)]))                                   # taps added below at beats 2.5 and 3.25 (see taps_bar)
VERSE_A = ("verseA", 8, ["Am9", "Fmaj7", "Cmaj7", "G6"] * 2, M(
    [(0, 76, 1.5), (1.5, 74, .5), (2, 72, 2)], [(0, 72, 1), (1, 69, 1), (2, 72, 2)],
    [(0, 76, 1.5), (1.5, 72, .5), (2, 74, 1), (3, 76, 1)], [(0, 74, 3), (3, 71, 1)],
    [(0, 76, 1.5), (1.5, 77, .5), (2, 76, 2)], [(0, 77, 1.5), (1.5, 76, .5), (2, 72, 2)],
    [(0, 74, 1), (1, 72, 1), (2, 71, 2)], [(0, 69, 2)]))   # taps at end of bar 8
PRE = ("pre", 4, ["Dm7", "Em7", "Fmaj7", "G"], M(
    [(0, 69, 2), (2, 72, 2)], [(0, 71, 2), (2, 74, 2)], [(0, 72, 2), (2, 76, 2)],
    [(0, 74, 1), (1, 77, 1), (2, 79, 2)]))
CHORUS = ("chorus", 8, ["Fmaj7", "G", "Am", "Em7", "Fmaj7", "G", "Am", "E7"], M(
    [(0, 77, 2), (2, 76, 1), (3, 72, 1)], [(0, 74, 2), (2, 76, 1), (3, 79, 1)],
    [(0, 81, 2), (2, 79, 1), (3, 76, 1)], [(0, 76, 1.5), (1.5, 74, .5), (2, 71, 2)],
    [(0, 77, 2), (2, 79, 1), (3, 77, 1)], [(0, 79, 2), (2, 76, 1), (3, 74, 1)],
    [(0, 72, 1), (1, 76, 1), (2, 81, 2)], [(0, 80, 2), (2, 76, 1), (3, 71, 1)]))
VERSE_B = ("verseB", 8, ["Am9", "Fmaj7", "Cmaj7", "G6"] * 2, VERSE_A[3])
BRIDGE = ("bridge", 4, ["Fmaj7", "Em7", "Dm7", "E7"], M(
    [(0, 72, 4)], [(0, 71, 4)], [(0, 69, 4)], [(0, 68, 2), (2, 71, 2)]))
OUTRO = ("outro", 4, ["Am9", "Fmaj7", "Cmaj7", "Am"], M(
    [(0, 76, 1.5), (1.5, 74, .5), (2, 72, 2)], [(0, 72, 4)], [(0, 76, 2), (2, 74, 2)],
    [(0, 72, 4)]))
TURN = ("turn", 4, ["Am9", "Fmaj7", "Dm7", "E7"], M(
    [(0, 76, 2), (2, 72, 2)], [(0, 77, 2), (2, 72, 2)], [(0, 74, 2), (2, 69, 2)],
    [(0, 71, 2)]))                                    # taps at end of last bar

# which instruments play in each section (drum style: 0 none,1 light,2 groove,3 full)
ARR = {
    "intro":  dict(piano=1, pad=1, strings=0, bass=0, drums=0, guitar=0, lead=0),
    "verseA": dict(piano=1, pad=1, strings=0, bass=1, drums=1, guitar=0, lead=0),
    "pre":    dict(piano=1, pad=1, strings=1, bass=1, drums=2, guitar=0, lead=0),
    "chorus": dict(piano=2, pad=1, strings=1, bass=1, drums=3, guitar=1, lead=1),
    "verseB": dict(piano=1, pad=1, strings=1, bass=1, drums=2, guitar=1, lead=0),
    "bridge": dict(piano=1, pad=1, strings=0, bass=0, drums=0, guitar=2, lead=0),
    "outro":  dict(piano=1, pad=1, strings=1, bass=0, drums=0, guitar=0, lead=0),
    "turn":   dict(piano=1, pad=1, strings=0, bass=1, drums=1, guitar=0, lead=0),
}
INSTRS = ["piano", "strings", "pad", "bass", "drums", "guitar", "lead"]
PROG = dict(piano=0, strings=49, pad=89, bass=33, drums=0, guitar=27, lead=81)   # GM programs
CHAN = dict(piano=0, strings=1, pad=2, bass=3, drums=9, guitar=4, lead=5)

# ---------------------------------------------------------------- note building
def build(sections, taps_at, rng):
    """returns {inst: [(beat, note, dur_beats, vel)]}, pedal list, total bars. taps_at: list of absolute bar
    indexes whose last half gets the two-taps (A4 A4, equal)."""
    ev = {i: [] for i in INSTRS}; pedal = []
    bar = 0
    for name, nb, chords, mel in sections:
        a = ARR[name]
        for k in range(nb):
            b0 = (bar + k) * 4.0; ch = chords[k]; root, tones = CH[ch]
            melody = mel[k % len(mel)]
            last_in_sec = (k == nb - 1)
            # ---- piano
            pedal.append(b0)
            if a["piano"] == 1:
                for j, n in enumerate([root + 12, tones[0], tones[2], tones[1], tones[3], tones[2], tones[1], tones[2]]):
                    ev["piano"].append((b0 + j * 0.5, n, .6, 44 + (8 if j % 4 == 0 else 0)))   # LH 8th arpeggio
                for (bt, n, ln) in melody: ev["piano"].append((b0 + bt, n, ln * .95, 72))
            elif a["piano"] == 2:
                for j in range(8):
                    for n in tones[1:4]: ev["piano"].append((b0 + j * .5, n, .45, 50 + (10 if j % 2 == 0 else 0)))
            # ---- pad (held chord)
            if a["pad"]:
                for n in tones[:4]: ev["pad"].append((b0, n, 3.95, 46 if name != "intro" or k > 1 else 34))
            # ---- strings
            if a["strings"]:
                for n in tones[1:5]: ev["strings"].append((b0, n, 3.95, 52))
                if name in ("chorus", "pre"):
                    for (bt, n, ln) in melody: ev["strings"].append((b0 + bt, n + 12 if n < 70 else n, ln * .98, 58))
            # ---- bass
            if a["bass"]:
                pat = [(0, 1.5), (1.5, .5), (2.5, .75), (3.5, .5)] if name in ("chorus", "verseB") else [(0, 2.5), (2.5, 1.4)]
                for bt, ln in pat: ev["bass"].append((b0 + bt, root + (0 if bt != 3.5 else 12), ln * .9, 78 if bt == 0 else 66))
            # ---- guitar
            if a["guitar"] == 1:
                pat = [tones[1], tones[3], tones[2] + 12, tones[3], tones[1], tones[3], tones[2] + 12, tones[3]]
                for j, n in enumerate(pat): ev["guitar"].append((b0 + j * .5, n, .55, 54 + (8 if j % 2 == 0 else 0)))
            elif a["guitar"] == 2 and k % 2 == 0:
                for j, n in enumerate([tones[1], tones[3], tones[2] + 12, tones[4] if len(tones) > 4 else tones[3]]):
                    ev["guitar"].append((b0 + j * 1.0, n, 2.0, 50))
            # ---- lead (chorus melody, octave up)
            if a["lead"]:
                for (bt, n, ln) in melody: ev["lead"].append((b0 + bt, n, ln * .97, 68))
            # ---- drums (GM kit: 36 kick, 37 side stick, 38 snare, 42 hat, 46 open hat, 49 crash, 45 tom)
            d = a["drums"]
            if d:
                if d == 1:
                    for j in range(8): ev["drums"].append((b0 + j * .5, 42, .2, 34 if j % 2 else 46))
                    ev["drums"].append((b0, 36, .2, 60)); ev["drums"].append((b0 + 2, 37, .2, 56))
                    ev["drums"].append((b0 + 2.5, 36, .2, 48))
                else:
                    ev["drums"].append((b0, 36, .2, 92 if d == 3 else 76)); ev["drums"].append((b0 + 1.5, 36, .2, 70))
                    ev["drums"].append((b0 + 2.5, 36, .2, 84 if d == 3 else 64))
                    ev["drums"].append((b0 + 1, 38 if d == 3 else 37, .2, 86 if d == 3 else 60))
                    ev["drums"].append((b0 + 3, 38 if d == 3 else 37, .2, 90 if d == 3 else 62))
                    for j in range(8): ev["drums"].append((b0 + j * .5, 42 if d == 3 and j != 7 else (46 if d == 3 else 42), .2, 62 if j % 2 == 0 else 44))
                if k == 0 and name in ("chorus",) : ev["drums"].append((b0, 49, 1, 80))
                if last_in_sec and name in ("pre",):          # snare roll into chorus
                    for j in range(8): ev["drums"].append((b0 + 2 + j * .25, 38, .2, 50 + j * 6))
                if last_in_sec and name == "chorus":           # tom fill
                    for j, n in enumerate([45, 45, 43, 41]): ev["drums"].append((b0 + 3 + j * .25, n, .2, 80))
        # ---- the two taps (very last thing of the section): A4 A4, equal notes, equal velocity
        end_bar = bar + nb - 1
        if end_bar in taps_at:
            b0 = end_bar * 4.0 + 2.75
            for z in range(2): ev["piano"].append((b0 + z * 0.75, 69, .35, 64))   # unhumanised: exactly equal
        bar += nb
    return ev, pedal, bar

# ---------------------------------------------------------------- render (one instrument at a time)
def render_inst(inst, evs, pedal, total_beats, tail_s, rng_seed):
    rng = np.random.default_rng(rng_seed)
    syn = tsf.Synth(gain=-3, samplerate=SR); sfid = syn.sfload(SF2)
    ch = CHAN[inst]
    if inst == "drums": syn.program_select(ch, sfid, 128, 0)
    else: syn.program_select(ch, sfid, 0, PROG[inst])
    q = []   # (t, kind, a, b)
    for beat, n, dur, vel in evs:
        jit = 0.0 if (inst == "piano" and n == 69 and vel == 64 and dur == .35) else rng.normal(0, .006)
        v = int(np.clip(vel + (0 if jit == 0.0 else rng.integers(-5, 6)), 1, 127))
        t0 = max(0.0, beat * SPB + jit)
        q.append((t0, 1, n, v)); q.append((t0 + dur * SPB, 0, n, 0))
    if inst == "piano":
        for b0 in pedal: q.append((max(0, b0 * SPB - .02), 2, 64, 0)); q.append((b0 * SPB + .02, 2, 64, 127))
    q.sort(key=lambda e: (e[0], e[1]))
    total = int((total_beats * SPB + tail_s) * SR)
    out = np.zeros((total, 2), np.float32); pos = 0
    for t, kind, a, b in q:
        tgt = min(total, int(t * SR))
        if tgt > pos:
            out[pos:tgt] = np.frombuffer(syn.generate(tgt - pos), np.float32).reshape(-1, 2); pos = tgt
        if kind == 1: syn.noteon(ch, a, b)
        elif kind == 0: syn.noteoff(ch, a)
        else: syn.control_change(ch, a, b)
    if pos < total: out[pos:] = np.frombuffer(syn.generate(total - pos), np.float32).reshape(-1, 2)
    return out

FX = {
    "piano":   Pedalboard([HighpassFilter(70), LowpassFilter(4200), Distortion(1.5), Compressor(-22, 2.5), Reverb(room_size=.45, damping=.6, wet_level=.22, dry_level=.8)]),
    "strings": Pedalboard([HighpassFilter(120), LowpassFilter(6000), Chorus(.35, .25, 0, .2, .35), Reverb(room_size=.75, damping=.5, wet_level=.35, dry_level=.7)]),
    "pad":     Pedalboard([HighpassFilter(150), LowpassFilter(5200), Chorus(.8, .55, 0, .3, .55), Chorus(.55, .4, 0, .25, .3), Reverb(room_size=.7, damping=.5, wet_level=.3, dry_level=.7)]),
    "bass":    Pedalboard([LowpassFilter(900), Distortion(3), Compressor(-20, 3)]),
    "drums":   Pedalboard([HighpassFilter(40), LowpassFilter(12500), Distortion(2), Compressor(-18, 3), Reverb(room_size=.25, damping=.7, wet_level=.1, dry_level=.9)]),
    "guitar":  Pedalboard([HighpassFilter(150), Phaser(rate_hz=.35, depth=.7, feedback=.3, mix=.45), Chorus(.5, .3, 0, .2, .3), Delay(delay_seconds=SPB * .75, feedback=.38, mix=.28), Reverb(room_size=.55, wet_level=.25, dry_level=.8)]),
    "lead":    Pedalboard([HighpassFilter(200), LowpassFilter(4800), Chorus(.6, .4, 0, .25, .4), Delay(delay_seconds=SPB * .75, feedback=.35, mix=.3), Reverb(room_size=.65, wet_level=.3, dry_level=.75)]),
}
LEVEL_DB = dict(piano=0, strings=-1, pad=-3, bass=0, drums=-6, guitar=2, lead=4)

def fx(inst, x):
    y = FX[inst](x.T.astype(np.float32), SR).T
    return y * 10 ** (LEVEL_DB[inst] / 20)

def write_midi(path, ev, pedal):
    mid = mido.MidiFile(ticks_per_beat=480)
    t0 = mido.MidiTrack(); t0.append(mido.MetaMessage("set_tempo", tempo=int(60e6 / BPM)))
    t0.append(mido.MetaMessage("key_signature", key="Am")); t0.append(mido.MetaMessage("time_signature", numerator=4, denominator=4))
    mid.tracks.append(t0)
    for inst in INSTRS:
        tr = mido.MidiTrack(); tr.append(mido.MetaMessage("track_name", name=inst)); ch = CHAN[inst]
        if inst != "drums": tr.append(mido.Message("program_change", channel=ch, program=PROG[inst]))
        msgs = []
        for beat, n, dur, vel in ev[inst]:
            msgs.append((beat, 1, n, vel)); msgs.append((beat + dur, 0, n, 0))
        if inst == "piano":
            for b0 in pedal: msgs += [(b0 - .02, 2, 64, 0), (b0 + .02, 2, 64, 127)]
        msgs.sort(key=lambda m: (m[0], m[1])); last = 0
        for beat, kind, a, b in msgs:
            tick = max(last, int(round(beat * 480))); dt = tick - last; last = tick
            if kind == 2: tr.append(mido.Message("control_change", channel=ch, control=a, value=b, time=dt))
            else: tr.append(mido.Message("note_on" if kind == 1 else "note_off", channel=ch, note=a, velocity=b, time=dt))
        mid.tracks.append(tr)
    mid.save(path)

def render_all(ev, pedal, total_bars, tail_s, tag):
    stems = {}
    for inst in INSTRS:
        stems[inst] = fx(inst, render_inst(inst, ev[inst], pedal, total_bars * 4, tail_s, SEED + CHAN[inst]))
        print(tag, inst, "rendered", stems[inst].shape, flush=True)
    return stems

def master_gain(stems, peak_db=-1.5):
    mix = sum(stems.values()); pk = np.abs(mix).max()
    return 10 ** (peak_db / 20) / pk

def save_stems(stems, g, folder):
    os.makedirs(folder, exist_ok=True)
    for k, v in stems.items(): sf.write(f"{folder}/{k}.wav", np.clip(v * g, -1, 1), SR, subtype="PCM_16")

def main():
    rng = np.random.default_rng(SEED)
    # ---- full theme: 48 bars = 144 s, then fade-out bar + two taps (the very last thing)
    secs = [INTRO, VERSE_A, PRE, CHORUS, VERSE_B, BRIDGE, CHORUS, OUTRO]
    taps_bars = {3, 11}                                         # end of intro (bar 3) and end of verse A (bar 11)
    ev, pedal, nb = build(secs, taps_bars, rng)
    # closing taps: one silent bar after the outro, then A4 A4
    close_b = nb * 4.0 + 4.0
    for z in range(2): ev["piano"].append((close_b + z * 1.0, 69, .35, 64))
    total_bars = nb + 2
    stems = render_all(ev, pedal, total_bars, 5.0, "full")
    # fade everything except the final taps: fade strings/pad/guitar out through the outro
    n_out0 = int((nb - 4) * 4 * SPB * SR); n_out1 = int(nb * 4 * SPB * SR)
    fade = np.ones(len(stems["pad"]), np.float32)
    fade[n_out0:n_out1] = np.linspace(1, 0.0, n_out1 - n_out0)
    fade[n_out1:] = 0.0
    for k in ("pad", "strings"): stems[k] = stems[k] * fade[:, None]
    # piano: keep everything except add nothing, the closing taps live after n_out1 so un-faded
    g = master_gain(stems)
    save_stems(stems, g, f"{HERE}/stems")
    mix = np.clip(sum(stems.values()) * g, -1, 1)
    end = int((close_b + 2 * 1.0 + 0) * SPB * SR) + int(4.0 * SR)
    sf.write(f"{HERE}/theme_full.wav", mix[:end], SR, subtype="PCM_16")
    write_midi(f"{HERE}/theme_full.mid", ev, pedal)
    print("full seconds", end / SR)

    # ---- menu loop: verseA + pre + chorus + turn = 24 bars = 72 s; render 3 passes, keep the middle one
    lsecs = [VERSE_A, PRE, CHORUS, TURN]
    ev1, pedal1, nb1 = build(lsecs, {23}, rng)   # one pair of taps at the end of bar 24
    # after verseA the taps inside the loop only at the end of the turn (bar index 23); verse A's own taps are
    # placed by build() only for indices in taps_at, so the loop has exactly one pair per cycle.
    ev3 = {i: [] for i in INSTRS}; ped3 = []
    for p in range(3):
        for i in INSTRS: ev3[i] += [(b + p * nb1 * 4.0, n, d, v) for b, n, d, v in ev1[i]]
        ped3 += [b + p * nb1 * 4.0 for b in pedal1]
    lst = render_all(ev3, ped3, nb1 * 3, 0.0, "loop")
    L = int(nb1 * 4 * SPB * SR); lo = {k: v[L:2 * L] for k, v in lst.items()}
    g2 = master_gain(lo)
    save_stems(lo, g2, f"{HERE}/stems_loop")
    loop = np.clip(sum(lo.values()) * g2, -1, 1)
    sf.write(f"{HERE}/menu_loop.wav", loop, SR, subtype="PCM_16")
    write_midi(f"{HERE}/menu_loop.mid", ev1, pedal1)
    print("loop seconds", len(loop) / SR)

if __name__ == "__main__":
    main()
