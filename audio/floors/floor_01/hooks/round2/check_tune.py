"""Does a clip still hold our tune? For each melody note: is its pitch class among the 3 strongest of 12 in the
upper range at that moment? Control: the same notes moved to other keys (not the two next-door keys: neighbouring notes blur into each other)."""
import json, sys, numpy as np, librosa
notes = json.load(open("lead_notes.json"))
for f in sys.argv[1:]:
    y, sr = librosa.load(f, sr=22050); C = np.abs(librosa.cqt(librosa.effects.harmonic(y), sr=sr, hop_length=512, fmin=librosa.note_to_hz("A4"), n_bins=36))
    P = sum(C[i * 12:(i + 1) * 12] for i in range(3)); hit = np.zeros(12)
    for t0, t1, n in notes:
        a, b = (int(x * sr / 512) for x in (t0 + .03, t1)); top = np.argsort(P[:, a:max(b, a + 2)].mean(1))[-3:]
        for k in range(12): hit[k] += ((n + k - 9) % 12) in top
    hit = hit / len(notes) * 100; rms = librosa.feature.rms(y=y)[0]; db = 20 * np.log10(rms + 1e-6); s = lambda a, b: db[int(a * sr / 512):int(b * sr / 512)].mean()
    print(f"{f:24s} tune {hit[0]:3.0f}%  best other key {hit[2:11].max():3.0f}% chance {np.median(hit[2:11]):3.0f}%  | level dB: opening {s(0,6):.0f} home {s(7,13):.0f} power {s(21,32):.0f} last 2s {s(len(y)/sr-2.2,len(y)/sr-.2):.0f} | clip {np.mean(np.abs(y)>.999)*100:.2f}% | treble centre {librosa.feature.spectral_centroid(y=y,sr=sr).mean():.0f} Hz")
