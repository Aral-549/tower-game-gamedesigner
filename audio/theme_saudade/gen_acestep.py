"""Generate Saudade candidates with ACE-Step 1.5 (turbo DiT, no LM, int8 + CPU offload, 4GB GPU).
Run:  cd ~/ai-music/ACE-Step-1.5 && .venv/bin/python <this file> SEED [SEED ...]
"""
import sys, os, shutil
ROOT = os.path.expanduser("~/ai-music/ACE-Step-1.5"); sys.path.insert(0, ROOT); os.chdir(ROOT)
from acestep.handler import AceStepHandler
from acestep.inference import GenerationParams, GenerationConfig, generate_music
from acestep.model_downloader import ensure_main_model, ensure_dit_model
# shortcut: the LM (not used) is not downloaded, so skip the "main model complete?" check
import acestep.core.generation.handler.init_service_downloads as _d; _d.check_main_model_exists = lambda *a, **k: True
OUT = os.path.dirname(os.path.abspath(__file__)) + "/gen"
CAPTION = ("Instrumental J-pop anime rock ballad with psychedelic warmth, bittersweet saudade, cold winter night. "
 "Felt upright piano playing a simple lonely melody, soft strings, chorused Juno-style analog synth pads, "
 "warm tape saturation, gentle sub bass, restrained live drum groove with soft kick and brushed snare that slowly grows, "
 "clean tremolo electric guitar arpeggios entering later, dreamy reverb, Tame Impala and YOASOBI inspired, "
 "tender, nostalgic, hopeful underneath sadness, ends softly on piano")
LYRICS = "[Instrumental]"
BPM, KEY, DUR = 80, "A minor", 150
if __name__ == "__main__":
    seeds = [int(s) for s in sys.argv[1:]] or [1]
    # models fetched beforehand with: hf download ACE-Step/Ace-Step1.5 --include "acestep-v15-turbo/*" "vae/*" "Qwen3-Embedding-0.6B/*" --local-dir checkpoints
    h = AceStepHandler()
    print(h.initialize_service(project_root=ROOT, config_path="acestep-v15-turbo", device="cuda",
        offload_to_cpu=True, offload_dit_to_cpu=True, quantization="int8_weight_only"))
    for sd in seeds:
        p = GenerationParams(caption=CAPTION, lyrics=LYRICS, instrumental=True, bpm=BPM, keyscale=KEY,
            timesignature="4", duration=DUR, inference_steps=8, seed=sd, thinking=False)
        c = GenerationConfig(batch_size=1, use_random_seed=False, seeds=[sd], audio_format="wav")
        r = generate_music(h, None, p, c, save_dir=f"{OUT}/seed{sd}")
        print("seed", sd, r.success, r.error, [a["path"] for a in r.audios] if r.success else "")
