import sys, numpy as np, librosa
for f in sys.argv[1:]:
    y, sr = librosa.load(f, sr=44100, mono=False); m = y.mean(0); S = np.abs(librosa.stft(m, n_fft=4096)) ** 2; fr = librosa.fft_frequencies(sr=sr, n_fft=4096); T = S.sum()
    b = lambda a, c: 100 * S[(fr >= a) & (fr < c)].sum() / T
    r = 20 * np.log10(librosa.feature.rms(y=m)[0] + 1e-6); q = np.array_split(r, 6); bpm = float(np.atleast_1d(librosa.beat.beat_track(y=m, sr=sr)[0])[0])
    print(f"{f:20s} {len(m)/sr:4.0f}s bpm {bpm:5.1f} bass {b(20,200):3.0f}% mid {b(200,2000):3.0f}% high {b(2000,8000):4.1f}% air {b(8000,20000):4.2f}% width {np.std(y[0]-y[1])/np.std(y[0]+y[1]):.2f} level by sixth {[int(x.mean()) for x in q]} clip {np.mean(np.abs(y)>.999)*100:.2f}%")
