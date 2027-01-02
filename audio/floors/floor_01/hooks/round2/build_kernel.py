"""Writes kaggle/still_here_cover.py with the source tune embedded. Based on floors/kaggle_batch3."""
import base64, json, os
H = os.path.dirname(os.path.abspath(__file__)); B = f"{H}/../../../kaggle_batch3"
s = open(f"{B}/floors_batch3.py").read()
head = s[:s.index("TAPS = ")].replace("# Floor tracks batch 3 (floors 7-10), 3 seeds each; copied from kaggle_batch2/floors_batch2.py on a Kaggle T4: ACE-Step 1.5 turbo DiT + 1.7B LM, instrumental only.",
  "# Floor 1 round 2: ACE-Step 1.5 cover mode on our own tune src_still_here (turbo and SFT), instrumental only.")
old = "'acestep-5Hz-lm-1.7B/*',"; assert old in head; head = head.replace(old, "")
src = base64.b64encode(open(f"{H}/src_still_here.ogg", "rb").read()).decode()
body = '''
sh(f"""cd {REPO} && {PY} -c "from huggingface_hub import snapshot_download as s; print(s('ACE-Step/acestep-v15-sft', local_dir='checkpoints/acestep-v15-sft'))" 2>&1 | tail -2""", check=False)
import base64
open(f"{W}/src.ogg", "wb").write(base64.b64decode(SRC))
sh(f"ffmpeg -y -loglevel error -i {W}/src.ogg -ar 48000 {W}/src.wav")
CAPS = {
 "band": "Cinematic anime rock, real live band, roaring electric guitars, pounding live drums, soaring lead guitar melody, aching and defiant, snowy neon city at night, wide and huge, instrumental",
 "world": "Atmospheric post-rock into fast anime rock, cold reverb, distant piano, icy synths, then real distorted guitars and thundering live drums, lonely, cinematic, instrumental",
}
JOBS = []
for model in ("turbo", "sft"):
    for i, (cap, strength, seed) in enumerate([("band", .8, 11), ("band", .6, 12), ("band", .4, 13), ("world", .8, 21), ("world", .6, 22), ("world", .4, 23)]):
        JOBS.append(dict(name=f"{model}_{i+1}", model=model, caption=CAPS[cap], strength=strength, seed=seed))
json.dump(JOBS, open(f"{OUT}/jobs.json", "w"), indent=1)
GEN = r"""
import gc, json, os, shutil, sys, time, traceback
ROOT, OUT, SRC = sys.argv[1:4]; sys.path.insert(0, ROOT); os.chdir(ROOT)
import torch
from acestep.handler import AceStepHandler
from acestep.inference import GenerationParams, GenerationConfig, generate_music
jobs = json.load(open(f"{OUT}/jobs.json")); done = []
for model in ("turbo", "sft"):
    h = None; gc.collect(); torch.cuda.empty_cache()
    try:
        h = AceStepHandler(); print(model, h.initialize_service(project_root=ROOT, config_path=f"acestep-v15-{model}", device="cuda"), flush=True)
    except Exception: traceback.print_exc(); continue
    for j in [j for j in jobs if j["model"] == model]:
        t = time.time()
        try:
            p = GenerationParams(task_type="cover", src_audio=SRC, audio_cover_strength=j["strength"], caption=j["caption"],
                lyrics="[Instrumental]", instrumental=True, bpm=150, keyscale="A minor", timesignature="4", seed=j["seed"],
                inference_steps=8 if model == "turbo" else 50, guidance_scale=7.0, vocal_language="unknown", thinking=False)
            r = generate_music(h, None, p, GenerationConfig(batch_size=1, use_random_seed=False, seeds=[j["seed"]], audio_format="wav"), save_dir=f"{OUT}/raw_{j['name']}")
            print(j["name"], r.success, r.error, f"{time.time()-t:.0f}s", flush=True)
            if r.success: shutil.copy(r.audios[0]["path"], f"{OUT}/{j['name']}.wav"); done.append(dict(j, secs=round(time.time() - t)))
        except Exception: traceback.print_exc()
        json.dump(done, open(f"{OUT}/done.json", "w"), indent=1)
"""
open(f"{W}/gen.py", "w").write(GEN)
sh(f"{PY} {W}/gen.py {REPO} {OUT} {W}/src.wav 2>&1 | grep -v -i 'it/s\\\\]\\\\|%|' ", check=False)
for d in os.listdir(OUT):
    if d.startswith("raw_"): shutil.rmtree(f"{OUT}/{d}", ignore_errors=True)
sh(f"ls -la {OUT}; cat {OUT}/done.json", check=False)
shutil.rmtree(REPO, ignore_errors=True)   # keep the download small
print(f"ALL DONE in {time.time()-T0:.0f}s", flush=True)
'''
open(f"{H}/kaggle/still_here_cover.py", "w").write(head + f'SRC = "{src}"\n' + body)
m = json.load(open(f"{B}/kernel-metadata.json"))
m.update(id="aral345289/tower-f01-still-here", title="tower-f01-still-here", code_file="still_here_cover.py")
json.dump(m, open(f"{H}/kaggle/kernel-metadata.json", "w"), indent=2)
