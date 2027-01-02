# Ending themes (3) + floors 1 and 3 redo, 3 seeds each, on a Kaggle T4: ACE-Step 1.5 turbo DiT + 1.7B LM, instrumental only.
# Copied from audio/floors/kaggle_batch3/floors_batch3.py; only the prompts, seeds and lengths are new.
# Prompts name no real artist: only genre, instruments, mood and scene.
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
END = ("a complete song with intro, verses, big chorus, bridge and final chorus, a real ending on a final chord, "
       "no fade out, the very last sound is two short soft piano notes alone in silence")
CAP = {
 # floors 1 and 3: same plan as batch 1 (PLAN.md), plain style words only
 "f01": ("Fast emotional anime rock, sad banger in A minor, restless and defiant. Punchy live drums with driving hi-hats "
   "and big snare fills, overdriven electric guitars, picked melodic bass, cold synth pad, rain-wet Rhodes piano, "
   f"{TAPS}, a boy leaving a frozen neon city at night in the rain, dead drones, catchy hurting melody, high energy, instrumental"),
 "f03": ("Dreamy psychedelic pop in C major, beautiful but uneasy. Phaser-drenched synths, chorus electric guitar, "
   "airy flute-like synth lead, fat round bass, dry funky drums with a steady groove, warm tape saturation, "
   f"{TAPS}, an endless perfect spring day that repeats, too sweet, bittersweet, danceable, instrumental"),
 # endings: full songs, not loops
 "keeper": ("Emotional anime rock ballad that builds into a sad banger, D minor, noble and lonely. Solo piano intro, "
   "then big live drums, soaring overdriven guitar lead, warm string section, deep bass, choir pad without words, "
   f"{TAPS}, a young man gives up himself to keep a tower of memories and erases himself from everyone he loved, "
   f"sacrifice, saudade, heartbreaking but powerful, {END}, instrumental"),
 "tower_takes_her": ("Bittersweet anime rock anthem in E minor, triumphant and grieving at once. Driving live drums, "
   "bright overdriven guitars, shimmering synth arpeggios, piano, strings swelling, melodic bass, "
   f"{TAPS} that grows quieter, a world saved but the one he loves is carried away into the sky, "
   f"victory that hurts, saudade, high energy, {END}, instrumental"),
 "both_go_home": ("Warm psychedelic pop rock that lifts from A minor into A major, hopeful and tender, a sad banger turning to joy. "
   "Soft Rhodes and music box intro, then full band, punchy drums, chorus electric guitars, round warm bass, "
   "phaser synth pad, gentle bells, two people sitting together in the snow going home at last, "
   "saudade turning to relief, catchy melody, a complete song with intro, verses, big chorus, bridge and final chorus, "
   "a real ending on a final major chord, no fade out, the very last sounds are two short soft piano notes "
   "answered by two more short soft notes, instrumental"),
}
# name: (bpm, key, seconds, seeds)
META = {
 "f01": (150, "A minor", 120, (141, 142, 143)),
 "f03": (112, "C major", 120, (341, 342, 343)),
 "keeper": (128, "D minor", 160, (1101, 1102, 1103)),
 "tower_takes_her": (140, "E minor", 160, (1201, 1202, 1203)),
 "both_go_home": (120, "A major", 160, (1301, 1302, 1303)),
}
SUF = {"f01": "def", "f03": "def"}  # floors: f01_d/e/f (best 2 kept as d/e); endings: <name>_s1/s2/s3
JOBS = []
for f, (bpm, key, dur, seeds) in META.items():
    for i, seed in enumerate(seeds):
        name = f"{f}_{SUF[f][i]}" if f in SUF else f"{f}_s{i+1}"
        JOBS.append(dict(name=name, caption=CAP[f], lyrics="[Instrumental]", instrumental=True,
                         bpm=bpm, key=key, duration=dur, seed=seed))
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
