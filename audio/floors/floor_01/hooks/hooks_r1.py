"""Floor 1, round 1: four short original tunes (contract: contracts/music_hook_v1.md).
notes -> MIDI -> one track per instrument (GeneralUser GS SoundFont) -> effects -> mix -> same loudness.
Run: ~/ai-music/sf/.venv/bin/python hooks_r1.py     Stage log: hooks_r1.log.jsonl
"""
import json, os, re, subprocess
import mido, numpy as np, soundfile as sf, tinysoundfont as tsf
from pedalboard import (Pedalboard as PB, Reverb, Chorus, Delay, Phaser, Compressor, LowpassFilter,
                        HighpassFilter, Distortion)
HERE = os.path.dirname(os.path.abspath(__file__))
SF2 = os.path.expanduser("~/ai-music/sf/GeneralUser-GS-main/GeneralUser-GS.sf2")
SR, LUFS, TAIL = 44100, -16.0, 2.5
BEATS = 33                                     # clip length in beats, before the tail
LOGF = None
def log(stage, **k): LOGF.write(json.dumps(dict(stage=stage, **k)) + "\n"); LOGF.flush()

SEMI = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)
def midi(s):
    m = re.fullmatch(r"([A-G])([#b]?)(\d)", s)
    return SEMI[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]] + 12 * (int(m[3]) + 1)
def melody(bars):
    out = []
    for i, bar in enumerate(bars):
        t = 0.0
        for tok in bar.split():
            n, d = tok.split("/"); d = float(d)
            if n != "r": out.append((i * 4 + t, midi(n), d))
            t += d
        assert abs(t - 4) < 1e-6, f"bar {i+1} has {t} beats"
    return out
# chord: bass note, then the notes played above it
def chord(s): return [midi(x) for x in s.split()]

TUNES = {
 "1_fast_rock": dict(bpm=160, swing=0, end="A5", style="rock",
  chords=["F2 F3 A3 C4 E4", "G2 G3 B3 D4 G4", "A2 A3 C4 E4 A4", "C3 G3 C4 E4 G4",
          "F2 F3 A3 C4 E4", "G2 G3 B3 D4 G4", "A2 A3 C4 E4 A4", "E2 E3 G#3 B3 E4", "A2 A3 C4 E4 A4"],
  mel=["r/.5 A4/.5 C5/.5 E5/1 D5/.5 C5/1", "D5/1.5 B4/.5 G4/1 r/.5 A4/.5",
       "C5/.5 E5/1 A5/1 G5/.5 E5/1", "G5/1.5 E5/.5 D5/.5 C5/.5 r/1",
       "r/.5 A4/.5 C5/.5 E5/1 D5/.5 C5/1", "D5/.5 E5/.5 G5/1 D5/1 r/.5 E5/.5",
       "A5/1 C6/1 B5/.5 A5/.5 G5/1", "G#5/1.5 B5/.5 E5/2"]),
 "2_bouncy_piano": dict(bpm=136, swing=0, end="E5", style="piano",
  chords=["C3 G3 B3 E4", "D3 A3 D4 F#4", "B2 F#3 A3 D4", "E2 G3 B3 E4",
          "C3 G3 B3 E4", "D3 A3 D4 F#4", "B2 F#3 A3 D#4", "E2 G3 B3 E4", "E2 G3 B3 E4"],
  mel=["E5/.25 G5/.25 B5/.5 B5/.25 A5/.25 G5/.5 E5/.5 D5/.25 E5/.25 r/.5 G5/.5",
       "F#5/.5 F#5/.25 E5/.25 D5/.5 A4/.5 D5/.75 E5/.75 F#5/.5",
       "D5/.25 F#5/.25 A5/.5 A5/.25 G5/.25 F#5/.5 D5/.5 B4/.25 D5/.25 r/.5 F#5/.5",
       "G5/.75 F#5/.75 E5/.5 r/.5 B4/.5 E5/.5 F#5/.5",
       "E5/.25 G5/.25 B5/.5 B5/.25 A5/.25 G5/.5 E5/.5 D5/.25 E5/.25 r/.5 G5/.5",
       "F#5/.5 A5/.25 A5/.25 B5/.5 A5/.5 F#5/.75 D5/.75 E5/.5",
       "D#5/.5 F#5/.5 A5/.5 B5/.5 C6/.75 B5/.75 A5/.5", "G5/.75 E5/.75 B5/.5 E5/2"]),
 "3_swagger": dict(bpm=104, swing=.06, end="A4", style="hiphop",
  chords=["A1 A3 C4 E4", "A1 A3 C4 E4", "F1 A3 C4 F4", "E1 G#3 B3 E4"] * 2 + ["A1 A3 C4 E4"],
  mel=["A4/.5 A4/.25 C5/.25 r/.25 E5/.25 D5/.5 C5/.25 B4/.25 A4/.5 r/1",
       "A4/.5 A4/.25 C5/.25 r/.25 E5/.25 F5/.5 E5/.5 G#4/.5 r/1",
       "C5/.5 C5/.25 F5/.25 r/.25 A5/.25 G5/.5 F5/.25 E5/.25 C5/.5 r/1",
       "B4/.25 D5/.25 E5/.5 G#5/.5 E5/.5 B4/.5 r/.5 E4/.5 G#4/.5",
       "A4/.5 A4/.25 C5/.25 r/.25 E5/.25 D5/.5 C5/.25 B4/.25 A4/.5 r/1",
       "A4/.5 A4/.25 C5/.25 r/.25 E5/.25 F5/.5 E5/.5 G#4/.5 r/1",
       "C5/.5 C5/.25 F5/.25 r/.25 A5/.25 G5/.5 F5/.25 E5/.25 C5/.5 r/1",
       "E5/.25 F5/.25 E5/.25 D5/.25 B4/.5 G#4/.5 A4/2"]),
 "4_dreamy": dict(bpm=116, swing=0, end="D5", style="psych",
  chords=["Bb1 F3 A3 D4", "C2 E3 G3 C4", "A1 E3 G3 C4", "D2 F3 A3 E4",
          "Bb1 F3 A3 D4", "C2 E3 G3 C4", "G1 F3 Bb3 D4", "A1 E3 G3 C#4", "D2 F3 A3 E4"],
  mel=["D5/1.5 F5/1.5 A5/1", "G5/2.5 E5/.5 C5/1", "E5/1.5 G5/1.5 C6/1", "A5/3 r/.5 F5/.5",
       "D6/1.5 C6/1.5 A5/1", "G5/1.5 A5/.5 G5/.5 E5/1.5", "D5/1 F5/1 Bb5/1 A5/1", "A5/1.5 G5/.5 E5/1 C#5/1"]),
}
K, S, CLAP, H, O, CR = 36, 38, 39, 42, 46, 49
DRUMS = {  # style: (kicks, snares, hat step, snare sound)
 "rock": ([0, .5, 1.5, 2, 2.5, 3.5], [1, 3], .5, S), "piano": ([0, 1, 2, 3], [1, 3], .25, S),
 "hiphop": ([0, .75, 1.5, 2.5], [1, 3], .25, CLAP), "psych": ([0, 1.75, 2.5], [1, 3], .5, S)}
# instrument: (GM program, level dB, effects)
def parts(style, spb):
    room = lambda w, s=.4: Reverb(room_size=s, damping=.5, wet_level=w, dry_level=.85)
    echo = lambda m: Delay(delay_seconds=spb * .75, feedback=.3, mix=m)
    drums = (0, 0, PB([Distortion(5), Compressor(-18, 4), room(.07, .2)]))
    if style == "rock": return dict(drums=drums,
        bass=(34, -3, PB([LowpassFilter(1800), Distortion(9), Compressor(-20, 4)])),
        chug=(29, -8, PB([HighpassFilter(110), Distortion(14), LowpassFilter(5500), room(.1)])),
        pad=(50, -11, PB([HighpassFilter(250), Chorus(), room(.25, .7)])),
        lead=(81, -2, PB([HighpassFilter(250), LowpassFilter(7000), Chorus(.8, .2, 7, 0, .3), echo(.18), room(.15)])),
        double=(30, -7, PB([HighpassFilter(200), Distortion(8), LowpassFilter(5000), echo(.15), room(.15)])))
    if style == "piano": return dict(drums=drums,
        bass=(38, -3, PB([LowpassFilter(1600), Distortion(5), Compressor(-20, 4)])),
        comp=(2, -7, PB([HighpassFilter(180), Compressor(-20, 4), room(.1)])),
        pad=(90, -13, PB([HighpassFilter(300), Chorus(), room(.25, .7)])),
        lead=(1, 1, PB([HighpassFilter(200), Compressor(-22, 5), room(.12)])),
        double=(80, -13, PB([LowpassFilter(6000), Chorus(), echo(.2), room(.15)])))
    if style == "hiphop": return dict(drums=drums,
        bass=(38, 0, PB([LowpassFilter(700), Distortion(10), Compressor(-20, 5)])),
        comp=(17, -11, PB([HighpassFilter(250), Distortion(6), room(.1)])),
        lead=(87, -2, PB([HighpassFilter(150), Distortion(4), LowpassFilter(6500), room(.1)])),
        double=(45, -5, PB([HighpassFilter(300), echo(.2), room(.2)])))
    return dict(drums=(0, -2, PB([Distortion(8), LowpassFilter(8000), Compressor(-22, 5), room(.1, .3)])),
        bass=(33, -1, PB([LowpassFilter(1200), Distortion(7), Compressor(-20, 4)])),
        pad=(89, -5, PB([HighpassFilter(180), Phaser(.3, .8, 900, .4, .6), Chorus(), room(.3, .8)])),
        comp=(27, -6, PB([HighpassFilter(200), Phaser(.5, .7, 1200, .3, .5), echo(.3), room(.2)])),
        lead=(81, -3, PB([HighpassFilter(200), LowpassFilter(4200), Chorus(.5, .4, 8, .1, .5), echo(.25), room(.3, .8)])))

def arrange(t):
    ev = {k: [] for k in parts(t["style"], 1)}; st = t["style"]; kicks, snares, step, sn = DRUMS[st]
    add = lambda i, b, n, d, v: ev[i].append((b, n, d, v)) if i in ev else None
    for b, n, d in melody(t["mel"]) + [(32, midi(t["end"]), 3)]:
        short = .7 if st in ("piano", "hiphop") else .95
        add("lead", b, n, d * short, 108 if b % 1 == 0 else 98)
        # the second voice joins for bars 5-8, so the clip grows
        if b >= 16 or st == "hiphop": add("double", b, n - 12 if st in ("rock", "hiphop") else n, d * short, 88)
    for i, c in enumerate(t["chords"]):
        b0, (root, *up) = i * 4, chord(c)
        if i == 8:
            add("bass", b0, root, 3, 105)
            for x in ("chug", "comp", "pad"):
                for n in up: add(x, b0, n, 3, 88)
            add("drums", b0, K, .5, 120); add("drums", b0, CR, 3, 105); continue
        for n in up: add("pad", b0, n, 3.95, 78)
        if st == "rock":
            for j in range(8):
                add("bass", b0 + j / 2, root, .45, 100 if j % 2 == 0 else 88)
                for n in (root + 12, root + 19): add("chug", b0 + j / 2, n, .42 if j % 4 else .5, 98 if j in (0, 3, 6) else 74)
        elif st == "piano":
            for j in range(8): add("bass", b0 + j / 2, root + 12 * (j % 2), .35, 100)
            for o in (0, .75, 1.5, 2.25, 3, 3.5):
                for n in up: add("comp", b0 + o, n, .25, 86)
        elif st == "hiphop":
            for o, d in ((0, .7), (.75, .6), (1.5, .8), (2.5, 1.1)): add("bass", b0 + o, root + 12, d, 112)
            for o in (.5, 2.5):
                for n in up: add("comp", b0 + o, n, .2, 84)
        else:
            for o, n, d in ((0, 12, 1.2), (1.5, 12, .3), (1.75, 24, .5), (2.5, 19, .5), (3, 12, .4), (3.5, 24, .4)):
                add("bass", b0 + o, root + n, d, 100)
            for j in range(8): add("comp", b0 + j / 2, (up + [up[1] + 12])[j % 4], .5, 76)
        fill = i in (3, 7)
        for o in kicks:
            if not (fill and o >= 3): add("drums", b0 + o, K, .2, 118)
        for o in snares:
            if not (fill and o >= 3): add("drums", b0 + o, sn, .2, 116)
        for j in range(int((3 if fill else 4) / step)):
            o = j * step
            add("drums", b0 + o, O if st == "piano" and o % 1 == .5 else H, .1, (84 if o % 1 == 0 else 66 if o % .5 == 0 else 48))
        if fill:
            for j, n in enumerate((S, S, 47, 43)): add("drums", b0 + 3 + j / 4, n, .2, 100 + j * 6)
        if i in (0, 4): add("drums", b0, CR, 2, 100)
    return ev

def when(b, t):   # beat -> seconds; swing delays the off 16ths
    return (b + (t["swing"] if abs(b * 4 % 2 - 1) < 1e-6 else 0)) * 60 / t["bpm"]
def write_midi(path, ev, prog, t):
    m = mido.MidiFile(ticks_per_beat=480)
    for i, (name, notes) in enumerate(ev.items()):
        tr = mido.MidiTrack(); m.tracks.append(tr); ch = 9 if name == "drums" else i % 9; last = 0
        tr.append(mido.MetaMessage("track_name", name=name))
        if i == 0: tr.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(t["bpm"])))
        if ch != 9: tr.append(mido.Message("program_change", channel=ch, program=prog[name][0]))
        q = sorted([(b, 1, n, v) for b, n, d, v in notes] + [(b + d, 0, n, 0) for b, n, d, v in notes])
        for b, on, n, v in q:
            k = round(b * 480); tr.append(mido.Message("note_on" if on else "note_off", channel=ch, note=n, velocity=v, time=k - last)); last = k
    m.save(path)
def render(name, notes, prog, t, seed):
    rng = np.random.default_rng(seed); syn = tsf.Synth(gain=-6, samplerate=SR); sid = syn.sfload(SF2)
    ch = 9 if name == "drums" else 0; syn.program_select(ch, sid, 128 if ch else 0, prog); q = []
    for b, n, d, v in notes:
        t0 = max(0, when(b, t) + rng.normal(0, .003)); q += [(t0, 1, n, int(np.clip(v + rng.integers(-5, 6), 1, 127))), (t0 + d * 60 / t["bpm"], 0, n, 0)]
    total = int((when(BEATS, t) + TAIL) * SR); out = np.zeros((total, 2), np.float32); pos = 0
    for s, on, n, v in sorted(q) + [(1e9, 0, 0, 0)]:
        e = min(total, int(s * SR))
        if e > pos: out[pos:e] = np.frombuffer(syn.generate(e - pos), np.float32).reshape(-1, 2); pos = e
        syn.noteon(ch, n, v) if on else syn.noteoff(ch, n)
    return out
def loud(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", r)[-1]), float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", r)[-1])

def soft_clip(x, knee=.6, top=.84):           # untouched below the knee, rounded above it, never over top
    a = np.abs(x); return np.where(a < knee, x, np.sign(x) * (knee + (top - knee) * np.tanh((a - knee) / (top - knee))))
LEAD_UP = 3                                    # dB: round 1 is about the tune, so it sits in front

def main(tunes, arranger, tag, joined_name):
    global LOGF
    LOGF = open(f"{HERE}/{tag}.log.jsonl", "w")
    joined = []
    for name, t in tunes.items():
        P, ev = parts(t["style"], 60 / t["bpm"]), arranger(t)
        log("notes", tune=name, bpm=t["bpm"], counts={k: len(v) for k, v in ev.items()})
        write_midi(f"{HERE}/{name}.mid", ev, P, t); mix = 0
        for s, (i, notes) in enumerate(ev.items()):
            prog, db, fx = P[i]; raw = render(i, notes, prog, t, s)
            rms = np.sqrt((raw ** 2).mean()) + 1e-9
            y = fx(raw.T * (.06 / rms), SR).T      # equal level into the effects
            y = y * (.1 / (np.sqrt((y ** 2).mean()) + 1e-9)) * 10 ** ((db + LEAD_UP * (i == 'lead')) / 20); mix = mix + y
            log("instrument", tune=name, part=i, raw_rms=float(rms), peak=float(np.abs(y).max()))
        mix = mix * .5 / np.abs(mix).max(); fade = int(1.5 * SR); mix[-fade:] *= np.linspace(1, 0, fade)[:, None]
        wav = f"{HERE}/{name}.wav"
        for _ in range(4):                         # clipping changes loudness a little, so correct again
            sf.write(wav, mix, SR, subtype="PCM_24"); L, _p = loud(wav)
            mix = soft_clip(mix * 10 ** ((LUFS - L) / 20))
        sf.write(wav, mix, SR, subtype="PCM_24"); L, pk = loud(wav)
        log("output", tune=name, lufs=L, peak=pk, seconds=len(mix) / SR); print(name, f"{len(mix)/SR:.1f}s {L} LUFS peak {pk}")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "6", wav[:-3] + "ogg"], check=True)
        joined += [mix, np.zeros((int(1.5 * SR), 2))]
    sf.write(f"{HERE}/_all.wav", np.concatenate(joined), SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", f"{HERE}/_all.wav", "-c:a", "libvorbis", "-q:a", "6", f"{HERE}/{joined_name}.ogg"], check=True)
    os.remove(f"{HERE}/_all.wav")

if __name__ == "__main__": main(TUNES, arrange, "hooks_r1", "all_four")
