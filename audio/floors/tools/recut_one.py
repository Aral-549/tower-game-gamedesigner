"""Re-cut one floor 1-6 loop with the fixed loop tool, keeping the old loop as a backup.
Usage (from the loops venv): python recut_one.py <name>
1. moves <name>_loop.wav/.ogg and <name>_loop3x_check.ogg (+ tools/<name>.json) into floor_NN/old_loops/
2. runs floor_loops.py with LOOP_ONLY=1 (full track and raw wav are not written)
3. measures old and new seam: sample step last->first, high-frequency click score, level jump; and the song's own
   level jump at the same point (to tell a musical jump from a made one)
4. merges the result into tools/recut_1-6.json
"""
import json, os, shutil, subprocess, sys
import numpy as np, soundfile as sf, scipy.signal as ss
V = "/home/h3r0-k1ll3r/Downloads/tower-game-gamedesigner/audio/floors"
n = sys.argv[1]
D = f"{V}/floor_{n[1:3]}"; OLD = f"{D}/old_loops"
os.makedirs(OLD, exist_ok=True)
for f in (f"{n}_loop.wav", f"{n}_loop.ogg", f"{n}_loop3x_check.ogg"):
    if os.path.exists(f"{D}/{f}") and not os.path.exists(f"{OLD}/{f}"):
        shutil.move(f"{D}/{f}", f"{OLD}/{f}")
if not os.path.exists(f"{OLD}/{n}.json"):
    shutil.copy(f"{V}/tools/{n}.json", f"{OLD}/{n}.json")
full_before = os.path.getmtime(f"{D}/{n}.ogg"), os.path.getmtime(f"{D}/{n}.wav")

r = subprocess.run([sys.executable, f"{V}/tools/floor_loops.py", n], env=dict(os.environ, LOOP_ONLY="1"),
                   capture_output=True, text=True)
open(f"{V}/tools/{n}.log", "w").write(r.stdout + r.stderr)
if r.returncode:
    raise SystemExit(f"floor_loops failed ({r.returncode}), see tools/{n}.log")
assert (os.path.getmtime(f"{D}/{n}.ogg"), os.path.getmtime(f"{D}/{n}.wav")) == full_before, "full track was touched"
assert not [f for f in os.listdir(D) if f.startswith(".tmp_")], "temp files left"


def seam(path):
    y, sr = sf.read(path, dtype="float32", always_2d=True); m = len(y)
    h = ss.sosfilt(ss.butter(4, 6000, "hp", fs=sr, output="sos"), np.vstack([y, y]).mean(axis=1)); w = int(.006 * sr)
    e = np.array([np.sum(h[i:i + w] ** 2) for i in range(0, m - w, w)])
    W = int(0.4 * sr)
    db = lambda s: 20 * np.log10(np.sqrt(np.mean(s ** 2)) + 1e-9)
    return dict(step=round(float(np.abs(y[0] - y[-1]).max()), 4),
                click=round(float(np.sum(h[m - w // 2:m + w // 2] ** 2) / np.median(e)), 1),
                jump_db=round(float(db(y[:W]) - db(y[-W:])), 2))


oj, nj = json.load(open(f"{OLD}/{n}.json")), json.load(open(f"{V}/tools/{n}.json"))
x, sr = sf.read(f"{D}/{n}_raw.wav", dtype="float32", always_2d=True)
sb, W = nj["loop"]["end_sample"], int(0.4 * sr)
db = lambda s: 20 * np.log10(np.sqrt(np.mean(s ** 2)) + 1e-9)
src_jump = round(float(db(x[sb:sb + W]) - db(x[sb - W:sb])), 2)
d = np.abs(np.diff(x[nj["loop"]["start_sample"]:sb], axis=0)).max(axis=1)
res = dict(old=seam(f"{OLD}/{n}_loop.wav"), new=seam(f"{D}/{n}_loop.wav"),
           old_bars=[oj["loop"]["start_bar"], oj["loop"]["end_bar"]], new_bars=[nj["loop"]["start_bar"], nj["loop"]["end_bar"]],
           song_jump_db_at_seam=src_jump, song_step_p999=round(float(np.percentile(d, 99.9)), 4),
           old_loop_lufs=oj["loop_master"]["lufs"], new_loop_lufs=nj["loop_master"]["lufs"],
           new_true_peak=nj["loop_master"]["true_peak_dbtp"])
J = f"{V}/tools/recut_1-6.json"
allr = json.load(open(J)) if os.path.exists(J) else {}
allr[n] = res
json.dump(allr, open(J, "w"), indent=1)
print(n, json.dumps(res))
