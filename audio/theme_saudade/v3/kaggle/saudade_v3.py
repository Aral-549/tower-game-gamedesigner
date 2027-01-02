# Saudade v3 on a Kaggle T4: ACE-Step 1.5 (turbo DiT + 1.7B LM) makes 6 candidates, Demucs splits stems.
# Push with:  kaggle kernels push -p <this folder>   (kernel-metadata.json sits next to this file)
# Output: /kaggle/working/out/  (cand_*.wav, stems/<cand>/*.flac, jobs.json, log.txt)
import os, subprocess, json, time, textwrap, shutil, sys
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
# The project's own venv (its pinned torch cu128); the Kaggle system python stays untouched.
sh(f"cd {REPO} && uv sync -q 2>&1 | tail -5")
PY = f"{REPO}/.venv/bin/python"
sh(f"{PY} -c 'import torch;print(torch.__version__, torch.cuda.is_available())'")
sh(f"""cd {REPO} && {PY} -c "from huggingface_hub import snapshot_download as s; print(s('ACE-Step/Ace-Step1.5', local_dir='checkpoints', allow_patterns=['acestep-v15-turbo/*','vae/*','Qwen3-Embedding-0.6B/*','acestep-5Hz-lm-1.7B/*','config.json']))" 2>&1 | tail -2""")
sh(f"ls {REPO}/checkpoints; du -sh {REPO}/checkpoints/*")

LYRICS_JA = textwrap.dedent("""\
    [Intro]

    [Verse 1]
    冷たい夜に 灯りがひとつ
    塔の影で 君を待ってた
    届かない声 胸の奥で
    まだ消えない あの日の歌

    [Pre-Chorus]
    戻れないと 知っていても
    足は勝手に 上を向く

    [Chorus]
    サウダージ 会いたくて
    階段を 駆け上がる
    涙さえ 光になって
    夜を越えて 君のもとへ

    [Verse 2]
    止まった時計 窓の向こう
    蛾が舞う 灯りのまわり
    小さな手を 握りしめて
    ひとつずつ 扉を開く

    [Pre-Chorus]
    戻れないと 知っていても
    足は勝手に 上を向く

    [Chorus]
    サウダージ 会いたくて
    階段を 駆け上がる
    涙さえ 光になって
    夜を越えて 君のもとへ

    [Bridge]
    とん とん 二つの音
    それが 帰り道の合図

    [Final Chorus]
    サウダージ 会いたくて
    最後の扉 開けたら
    涙さえ 光になって
    夜を越えて 君のもとへ

    [Outro]
    """)

CAP_ROCK = ("Fast emotional anime opening rock, J-pop sad banger, minor key. Driving live drums with fast hi-hats "
  "and big snare fills, punchy overdriven electric guitars, melodic fast bass lines, sparkling bright piano riff, "
  "glittering synth arpeggios, explosive anthemic chorus with soaring lead guitar melody, bittersweet saudade, "
  "longing and hope, cold winter night, polished Japanese anime soundtrack production, high energy, instrumental")
CAP_POP = ("Fast piano-driven J-pop, bittersweet and danceable, minor key. Rapid staccato piano chords, bouncy "
  "syncopated bass, crisp punchy drums, shimmering synths, catchy synth lead hook, dreamy psychedelic phaser guitar, "
  "warm tape saturation, sad feeling but energetic, big chorus, nostalgic winter night, Japanese anime opening, instrumental")
CAP_VOX = ("Fast emotional J-pop anime opening, sad banger, minor key. Clear expressive young female Japanese vocal, "
  "rapid staccato piano chords, driving drums, overdriven electric guitars, melodic bass, shimmering synths, "
  "explosive catchy chorus, bittersweet saudade, longing and hope, polished Japanese production")
JOBS = [
  dict(name="rock_a", caption=CAP_ROCK, lyrics="[Instrumental]", instrumental=True, bpm=170, seed=101),
  dict(name="rock_b", caption=CAP_ROCK, lyrics="[Instrumental]", instrumental=True, bpm=170, seed=102),
  dict(name="pop_a",  caption=CAP_POP,  lyrics="[Instrumental]", instrumental=True, bpm=136, seed=201),
  dict(name="pop_b",  caption=CAP_POP,  lyrics="[Instrumental]", instrumental=True, bpm=136, seed=202),
  dict(name="vox_a",  caption=CAP_VOX,  lyrics=LYRICS_JA, instrumental=False, bpm=170, seed=301, lang="ja"),
  dict(name="vox_b",  caption=CAP_VOX,  lyrics=LYRICS_JA, instrumental=False, bpm=170, seed=302, lang="ja"),
]
for j in JOBS: j.update(key="A minor", duration=150)
# Run 2: run 1 (kernel v1) made rock_a/b and pop_a/b; vox_a/b gave NaN latents in float16 on the T4
# (pre-Ampere). Redo only the vocal jobs in float32, as ACE-Step's own error hint says.
ONLY = {"vox_a", "vox_b"}
JOBS = [j for j in JOBS if j["name"] in ONLY]
# (float32 switch: see the proxy at the top of GEN below.)
json.dump(JOBS, open(f"{OUT}/jobs.json", "w"), ensure_ascii=False, indent=1)

GEN = r'''
import os, sys, json, glob, shutil, traceback, time
ROOT = sys.argv[1]; OUT = sys.argv[2]; sys.path.insert(0, ROOT); os.chdir(ROOT)
from acestep.handler import AceStepHandler
from acestep.llm_inference import LLMHandler
from acestep.inference import GenerationParams, GenerationConfig, generate_music
# Run 2 fix: ACE-Step has no float32 switch for pre-Ampere CUDA (ACESTEP_DTYPE in its error hint is not read).
# Its ROCm branch defaults to float32, so tell ONLY the init module "ROCm" via a proxy; nothing else sees it.
import types, torch
import acestep.core.generation.handler.init_service_orchestrator as _orch
_g = _orch.gpu_config
_orch.gpu_config = types.SimpleNamespace(**{k: getattr(_g, k) for k in dir(_g) if not k.startswith("__")})
_orch.gpu_config.is_rocm_available = lambda: True
os.environ["ACESTEP_ROCM_DTYPE"] = "float32"
h = AceStepHandler()
print(h.initialize_service(project_root=ROOT, config_path="acestep-v15-turbo", device="cuda"), flush=True)
print("DiT dtype", h.dtype, "| GPU GB used", round(torch.cuda.memory_allocated() / 1e9, 2), flush=True)
lm = None
for backend in ("pt",):  # run 2: pt, not vllm, so the LM does not pre-reserve GPU memory next to a float32 DiT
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
            p = GenerationParams(caption=j["caption"], lyrics=j["lyrics"], instrumental=j["instrumental"], bpm=j["bpm"],
                keyscale=j["key"], timesignature="4", duration=j["duration"], inference_steps=8, seed=j["seed"],
                vocal_language=j.get("lang", "unknown"), thinking=use_lm)
            c = GenerationConfig(batch_size=1, use_random_seed=False, seeds=[j["seed"]], audio_format="wav")
            sd = f"{OUT}/raw_{j['name']}"
            r = generate_music(h, lm if use_lm else None, p, c, save_dir=sd)
            print(j["name"], "lm" if use_lm else "nolm", r.success, r.error, f"{time.time()-t:.0f}s", flush=True)
            if r.success:
                src = r.audios[0]["path"]; dst = f"{OUT}/cand_{j['name']}.wav"; shutil.copy(src, dst)
                meta = {k: v for k, v in r.audios[0].items() if k != "tensor"}
                done.append(dict(name=j["name"], lm=use_lm, path=dst, secs=round(time.time()-t), meta=str(meta)[:2000]))
                break
        except Exception: traceback.print_exc()
json.dump(done, open(f"{OUT}/done.json", "w"), indent=1)
'''
open(f"{W}/gen.py", "w").write(GEN)
sh(f"{PY} {W}/gen.py {REPO} {OUT} 2>&1 | grep -v -i 'it/s\\]\\|%|' ", check=False)
sh(f"ls -la {OUT}; cat {OUT}/done.json", check=False)

# Stems: Demucs 6-source model, in the same venv (it already has torch). FLAC to keep the download small.
sh(f"cd {REPO} && uv pip install -q --python {PY} demucs 2>&1 | tail -2", check=False)
for f in sorted(os.listdir(OUT)):
    if f.startswith("cand_") and f.endswith(".wav"):
        sh(f"{PY} -m demucs -n htdemucs_6s --flac -o {OUT}/stems_raw {OUT}/{f} 2>&1 | tail -3", check=False)
if os.path.isdir(f"{OUT}/stems_raw/htdemucs_6s"):
    shutil.move(f"{OUT}/stems_raw/htdemucs_6s", f"{OUT}/stems"); shutil.rmtree(f"{OUT}/stems_raw", ignore_errors=True)
for d in os.listdir(OUT):
    if d.startswith("raw_"): shutil.rmtree(f"{OUT}/{d}", ignore_errors=True)
sh(f"du -sh {OUT}; find {OUT} -type f | sort", check=False)
print(f"ALL DONE in {time.time()-T0:.0f}s", flush=True)
