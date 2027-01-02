"""Round 3 (psychedelic pop) on this PC: turbo model only, int8 + CPU offload for the 4 GB GPU.
Run inside a memory cap (see the command in the log). Output: clips/*.wav, clips/done.json"""
import json, os, shutil, sys, time, traceback
H = os.path.dirname(os.path.abspath(__file__)); OUT = f"{H}/clips"; os.makedirs(OUT, exist_ok=True)
ROOT = os.path.expanduser("~/ai-music/ACE-Step-1.5"); sys.path.insert(0, ROOT); os.chdir(ROOT)
from acestep.handler import AceStepHandler
from acestep.inference import GenerationParams, GenerationConfig, generate_music
import acestep.core.generation.handler.init_service_downloads as _d; _d.check_main_model_exists = lambda *a, **k: True
GROOVE = ("Modern psychedelic pop, tight dry punchy compressed drums, fat melodic fuzz bass up front, lush swirling analog synths, "
  "phaser guitar, dreamy, hypnotic groove, warm, crisp modern production, instrumental")
NIGHT = ("Psychedelic synth pop at night, driving disco drum groove, rubbery bass line, shimmering wide synth chords, soaring synth lead hook, "
  "bittersweet and euphoric, lonely in a neon city, polished modern production, instrumental")
SLOW = ("Dreamy psychedelic rock, big crunchy drums with flanger, huge warm synth wall, melancholic melody, deep round bass, "
  "floating, heartbroken but hopeful, modern stereo mix, instrumental")
# name, prompt, bpm, key, seed, cover strength (None = made fresh, no source tune)
JOBS = [("fresh_1", GROOVE, 116, "A minor", 41, None), ("fresh_2", GROOVE, 116, "A minor", 42, None), ("fresh_3", NIGHT, 120, "A minor", 43, None),
        ("fresh_4", NIGHT, 120, "A minor", 44, None), ("fresh_5", SLOW, 96, "A minor", 45, None), ("fresh_6", SLOW, 96, "A minor", 46, None),
        ("tune_1", GROOVE, 114, "A minor", 51, .5), ("tune_2", NIGHT, 114, "A minor", 52, .35), ("tune_3", GROOVE, 114, "A minor", 53, .25)]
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
ONLY = sys.argv[1:]                          # one clip per run: GPU memory is not freed well between clips
JOBS = [j for j in JOBS if not ONLY or j[0] in ONLY]
h = AceStepHandler()
print(h.initialize_service(project_root=ROOT, config_path="acestep-v15-turbo", device="cuda", offload_to_cpu=True,
    offload_dit_to_cpu=True, quantization="int8_weight_only"), flush=True)
done = [d for d in (json.load(open(f"{OUT}/done.json")) if os.path.exists(f"{OUT}/done.json") else []) if d["name"] not in [j[0] for j in JOBS]]
for name, cap, bpm, key, seed, strength in JOBS:
    t = time.time(); extra = dict(duration=40) if strength is None else dict(task_type="cover", src_audio=f"{H}/src_psych.wav", audio_cover_strength=strength)
    try:
        p = GenerationParams(caption=cap, lyrics="[Instrumental]", instrumental=True, bpm=bpm, keyscale=key, timesignature="4", seed=seed, inference_steps=8, thinking=False, **extra)
        r = generate_music(h, None, p, GenerationConfig(batch_size=1, use_random_seed=False, seeds=[seed], audio_format="wav"), save_dir=f"{OUT}/raw_{name}")
        print(name, r.success, r.error, f"{time.time()-t:.0f}s", flush=True)
        if r.success: shutil.copy(r.audios[0]["path"], f"{OUT}/{name}.wav"); done.append(dict(name=name, caption=cap, bpm=bpm, seed=seed, strength=strength))
    except Exception: traceback.print_exc()
    shutil.rmtree(f"{OUT}/raw_{name}", ignore_errors=True); json.dump(done, open(f"{OUT}/done.json", "w"), indent=1)
