"""Round 2 on this PC: turbo model only, int8 + CPU offload for the 4 GB GPU. Same jobs as the Kaggle script.
Run inside a memory cap (see the command in the log). Output: local/turbo_N.wav, local/done.json"""
import json, os, shutil, sys, time, traceback
H = os.path.dirname(os.path.abspath(__file__)); OUT = f"{H}/local"; os.makedirs(OUT, exist_ok=True)
ROOT = os.path.expanduser("~/ai-music/ACE-Step-1.5"); sys.path.insert(0, ROOT); os.chdir(ROOT)
from acestep.handler import AceStepHandler
from acestep.inference import GenerationParams, GenerationConfig, generate_music
import acestep.core.generation.handler.init_service_downloads as _d; _d.check_main_model_exists = lambda *a, **k: True
src = open(f"{H}/kaggle/still_here_cover.py").read(); ns = {}
exec(src[src.index("CAPS = {"):src.index("JOBS = []")], ns); CAPS = ns["CAPS"]      # one source for the prompts
JOBS = [("band", .8, 11), ("world", .6, 22), ("band", .6, 12), ("world", .8, 21), ("band", .4, 13), ("world", .4, 23)]
NAME = {11: 1, 12: 2, 13: 3, 21: 4, 22: 5, 23: 6}
# ACE-Step only shrinks the decoder to int8, which leaves the model just too big for 4 GB. Shrink the encoder too.
import torch
def _shrink(self, quantization):
    from torchao.quantization import quantize_
    size = lambda: sum(p.numel() * (1 if "Quant" in type(p).__name__ or "Quant" in type(p.data).__name__ else p.element_size()) for p in self.model.parameters()) / 2**30
    before = size()
    quantize_(self.model, self._build_quantization_config(quantization),
              filter_fn=lambda m, n: isinstance(m, torch.nn.Linear) and not any(x in ("tokenizer", "detokenizer") for x in n.split(".")))
    print(f"model size {before:.2f} -> about {size():.2f} GiB", flush=True)
AceStepHandler._apply_dit_quantization = _shrink
h = AceStepHandler()
print(h.initialize_service(project_root=ROOT, config_path="acestep-v15-turbo", device="cuda", offload_to_cpu=True,
    offload_dit_to_cpu=True, quantization="int8_weight_only"), flush=True)
done = []
for cap, strength, seed in JOBS:
    t = time.time(); name = f"turbo_{NAME[seed]}"
    try:
        p = GenerationParams(task_type="cover", src_audio=f"{H}/src_still_here.wav", audio_cover_strength=strength, caption=CAPS[cap],
            lyrics="[Instrumental]", instrumental=True, bpm=150, keyscale="A minor", timesignature="4", seed=seed, inference_steps=8, thinking=False)
        r = generate_music(h, None, p, GenerationConfig(batch_size=1, use_random_seed=False, seeds=[seed], audio_format="wav"), save_dir=f"{OUT}/raw_{name}")
        print(name, r.success, r.error, f"{time.time()-t:.0f}s", flush=True)
        if r.success: shutil.copy(r.audios[0]["path"], f"{OUT}/{name}.wav"); done.append(dict(name=name, caption=cap, strength=strength, seed=seed, secs=round(time.time()-t)))
    except Exception: traceback.print_exc()
    print('peak GPU GiB', round(torch.cuda.max_memory_allocated() / 2**30, 2), flush=True)
    shutil.rmtree(f"{OUT}/raw_{name}", ignore_errors=True); json.dump(done, open(f"{OUT}/done.json", "w"), indent=1)
    if not done: raise SystemExit("first clip failed, stopping")
