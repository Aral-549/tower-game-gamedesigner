"""Paints the hero's flat sheets (sheets.gd) in the rooms' ink and gouache style.
run: python paint_hero.py <folder with body.png arms.png head.png> <strength> <seed>   -> <part>_<strength>_<seed>.png"""
import pathlib, subprocess, sys
ART = pathlib.Path.home() / ".cache/tower-art"
ENV = {"LD_LIBRARY_PATH": str(ART / "sd"), "PATH": "/usr/bin", "HOME": str(pathlib.Path.home()), "GGML_VK_VISIBLE_DEVICES": "1"}

def paint(src, out, prompt, strength, seed):      # the rooms' recipe (samples/rooms_ink_v1/paint_rooms.py)
    cmd = [str(ART / "sd/sd-cli"), "-m", str(ART / "models/ds.gguf"), "--vae", str(ART / "models/vae.safetensors"), "-i", str(src), "--strength", str(strength), "-p", prompt, "-n", NEG,
           "-W", "1344", "-H", "768", "--steps", "14", "--cfg-scale", "2.2", "--sampling-method", "dpm++2m", "--scheduler", "karras", "-s", str(seed), "--vae-tiling", "--clip-on-cpu", "--diffusion-fa", "-o", str(out)]
    r = subprocess.run(cmd, capture_output=True, text=True, env=ENV)
    if r.returncode or not out.exists():
        sys.exit((r.stdout + r.stderr)[-1500:])

STYLE = "graphic novel art, thick dip pen ink outlines, heavy black ink shadows, cross hatching, opaque gouache paint with brush marks, strong side light, highly detailed, masterpiece, plain flat dark blue background"
PROMPT = {
    "body": "character turnaround sheet, the same young man four times, front view, side view, back view, side view, standing straight, long heavy worn navy blue work coat with many deep folds and wrinkles, faded edges, "
            "with stitched seams, patches, folds and buttoned front, thin cyan light strips on the chest, leather belt with brass buckle, dark canvas trousers with creases, heavy dark brown "
            "leather boots with laces, thin glowing cyan sole, purple knitted scarf, messy black hair with teal tips, headphones, ",
    "face": "close-up portrait of a young man of eighteen, front view, calm tired gentle face, relaxed eyebrows, big clear sharp teal eyes with dark pupils and white highlights, bold black eyelashes, strong black eyebrows, "
            "clean skin, small nose, closed mouth, short black hair away from the forehead, grey headphones, purple knitted scarf, ",
    "arms": "prop sheet, left column: orange and cream painted mechanical robot arm built from scrap, metal plates, rivets, screws, scratches, chipped paint, rust, dark joint, glowing orange band, "
            "right column: human arm in a worn navy blue canvas coat sleeve with folds, seams and elbow patch, bare hand, ",
    "head": "character head turnaround sheet, the same young man four times, front view, side view, back view, side view, calm tired face with clear dark eyes, messy layered black hair strands "
            "with teal tips, long fringe, grey headphones with pink light, chunky purple knitted scarf, navy coat collar, ",
}
NEG = ("photo, 3d render, cgi, realistic, plastic, blurry, haze, text, letters, watermark, signature, frame, pixel art, white background, scenery, room, extra people, "
       "smile, makeup, deformed face, cross-eyed")
d, strength, seed = pathlib.Path(sys.argv[1]), float(sys.argv[2]), int(sys.argv[3])
for part in (sys.argv[4].split(",") if len(sys.argv) > 4 else PROMPT):
    paint(d / f"{part}.png", d / f"{part}_{int(strength * 100)}_{seed}.png", PROMPT[part] + STYLE, strength, seed)
    print("OK", part, strength, seed, flush=True)
