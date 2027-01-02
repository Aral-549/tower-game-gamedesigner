# Floor tracks batch 3 (floors 7-10), 3 seeds each; copied from kaggle_batch2/floors_batch2.py on a Kaggle T4: ACE-Step 1.5 turbo DiT + 1.7B LM, instrumental only.
# Same setup as Saudade v3 run 1 (float16 is fine for instrumentals on the T4). No Demucs.
# Push with:  kaggle kernels push -p <this folder>   (kernel-metadata.json sits next to this file)
# Output: /kaggle/working/out/  (cand_*.wav, jobs.json, done.json, log.txt)
import os, subprocess, json, time, shutil
T0 = time.time()
W = "/kaggle/working"; REPO = f"{W}/ACE-Step-1.5"; OUT = f"{W}/out"
os.makedirs(OUT, exist_ok=True)
LOG = open(f"{OUT}/log.txt", "a")
def sh(cmd, check=True):
    print(f"\n$ {cmd}  [t={time.time()-T0:.0f}s]", flush=True); LOG.write(f"$ {cmd}\n"); LOG.flush()
    r = subprocess.run(cmd, shell=True, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    tail = "\n".join(r.stdout.splitlines()[-40:]); print(tail, flush=True); LOG.write(tail + "\n"); LOG.flush()
    if check and r.returncode: raise SystemExit(f"failed ({r.returncode}): {cmd}")
    return r

sh("nvidia-smi --query-gpu=name,memory.total --format=csv")
sh(f"git clone --depth 1 https://github.com/ACE-Step/ACE-Step-1.5 {REPO} && git -C {REPO} log -1 --format='%H %cd'")
sh("pip -q install uv")
sh(f"cd {REPO} && uv sync -q 2>&1 | tail -5")
PY = f"{REPO}/.venv/bin/python"
sh(f"{PY} -c 'import torch;print(torch.__version__, torch.cuda.is_available())'")
sh(f"""cd {REPO} && {PY} -c "from huggingface_hub import snapshot_download as s; print(s('ACE-Step/Ace-Step1.5', local_dir='checkpoints', allow_patterns=['acestep-v15-turbo/*','vae/*','Qwen3-Embedding-0.6B/*','acestep-5Hz-lm-1.7B/*','config.json']))" 2>&1 | tail -2""")

TAPS = "a recurring two-note motif of two short muted guitar stabs"
ONE_TAP = "a recurring motif of one single short muted guitar stab where two are expected"
CAP = {
 "f07": ("Fast tense electronic anime rock in B minor, mechanical and driving. Arpeggiated synthesizers, chopped "
   "distorted guitar riffs, fast hi-hats, heavy 808 bass, glitchy digital hits, live rock drums, "
   f"{TAPS}, a sky city of machines that ran itself to death, guilt and speed, high energy, instrumental"),
 "f08": ("Hollow numb psychedelic rock that builds into a fierce anime rock climax, G minor. Warbly detuned keys, "
   "lo-fi tape drums that turn into big live drums, fuzz bass, phaser guitars, "
   f"{ONE_TAP}, losing a memory, empty then furious, instrumental"),
 "f09": ("Huge epic anime rock in D minor, slow half-time groove, lonely and ancient. Stacked heavy guitars, "
   "brass and string pad, pounding toms, deep bass, a clear bell lead melody, "
   f"{TAPS}, an old dragon alone at the end of the world, vast and sorrowful, powerful, instrumental"),
 "f10": ("Still warm psychedelic pop ballad in A minor that swells into a full band and lifts toward A major. "
   "Music box melody, soft Rhodes piano, brushed drum kit, warm round bass, gentle guitars, "
   f"{TAPS} heard clearly and alone, a quiet table at the top of a tower, tender and heartbreaking, instrumental"),
}
META = {"f07": (160, "B minor"), "f08": (132, "G minor"), "f09": (96, "D minor"), "f10": (84, "A minor")}
JOBS = []
for f, (bpm, key) in META.items():
    for i, seed in enumerate((31, 32, 33)):  # 3 seeds: the spare replaces a key-drifted song
        JOBS.append(dict(name=f"{f}_{'abc'[i]}", caption=CAP[f], lyrics="[Instrumental]", instrumental=True,
                         bpm=bpm, key=key, duration=120, seed=int(f[1:]) * 100 + seed))
json.dump(JOBS, open(f"{OUT}/jobs.json", "w"), indent=1)

GEN = r'''
import os, sys, json, shutil, traceback, time
ROOT = sys.argv[1]; OUT = sys.argv[2]; sys.path.insert(0, ROOT); os.chdir(ROOT)
from acestep.handler import AceStepHandler
from acestep.llm_inference import LLMHandler
from acestep.inference import GenerationParams, GenerationConfig, generate_music
h = AceStepHandler()
print(h.initialize_service(project_root=ROOT, config_path="acestep-v15-turbo", device="cuda"), flush=True)
lm = None
for backend in ("vllm", "pt"):
    try:
        l = LLMHandler(); msg, ok = l.initialize(checkpoint_dir=f"{ROOT}/checkpoints",
                                                lm_model_path="acestep-5Hz-lm-1.7B", backend=backend, device="cuda")
        print("LM", backend, ok, str(msg)[:300], flush=True)
        if ok: lm = l; break
    except Exception: traceback.print_exc()
done = []
for j in json.load(open(f"{OUT}/jobs.json")):
    for use_lm in ([True, False] if lm else [False]):
        t = time.time()
        try:
            p = GenerationParams(caption=j["caption"], lyrics=j["lyrics"], instrumental=True, bpm=j["bpm"],
                keyscale=j["key"], timesignature="4", duration=j["duration"], inference_steps=8, seed=j["seed"],
                vocal_language="unknown", thinking=use_lm)
            c = GenerationConfig(batch_size=1, use_random_seed=False, seeds=[j["seed"]], audio_format="wav")
            r = generate_music(h, lm if use_lm else None, p, c, save_dir=f"{OUT}/raw_{j['name']}")
            print(j["name"], "lm" if use_lm else "nolm", r.success, r.error, f"{time.time()-t:.0f}s", flush=True)
            if r.success:
                dst = f"{OUT}/cand_{j['name']}.wav"; shutil.copy(r.audios[0]["path"], dst)
                meta = {k: v for k, v in r.audios[0].items() if k != "tensor"}
                done.append(dict(name=j["name"], lm=use_lm, path=dst, secs=round(time.time()-t), meta=str(meta)[:2000]))
                json.dump(done, open(f"{OUT}/done.json", "w"), indent=1)
                break
        except Exception: traceback.print_exc()
json.dump(done, open(f"{OUT}/done.json", "w"), indent=1)
'''
open(f"{W}/gen.py", "w").write(GEN)
sh(f"{PY} {W}/gen.py {REPO} {OUT} 2>&1 | grep -v -i 'it/s\\]\\|%|' ", check=False)
for d in os.listdir(OUT):
    if d.startswith("raw_"): shutil.rmtree(f"{OUT}/{d}", ignore_errors=True)
sh(f"ls -la {OUT}; cat {OUT}/done.json", check=False)
print(f"ALL DONE in {time.time()-T0:.0f}s", flush=True)
