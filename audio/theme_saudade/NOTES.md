# Saudade: notes

## Musical facts
- Title: "Saudade" (opening theme, Floor 1 start)
- Key: A minor. Tempo: 80 BPM, 4/4. One bar = 3.0 s.
- Chords: verse Am9 | Fmaj7 | Cmaj7 | G6. Chorus Fmaj7 | G | Am | Em7 | Fmaj7 | G | Am | E7. Pre: Dm7 | Em7 | Fmaj7 | G.
- Two-taps motif: two short, equal notes, A4 then A4, same loudness, 0.75 s apart (one beat).
  It ends the intro (bar 4), ends verse A (bar 12), and is the very last sound of the full theme (at 147.0 s and 147.76 s, after one silent bar).
  In the menu loop it is the last sound of the loop (bar 24), so the loop returns into the verse right after it.
- Lane: piano-led J-pop/anime-rock ballad. Felt-style piano, slow strings, chorused warm pad, finger bass, restrained drums that grow, clean guitar arpeggio with phaser + dotted-eighth delay, a soft saw lead in the chorus.

## Form of theme_full (152.5 s)
| Bars | Part | Who plays | Drums |
|---|---|---|---|
| 1-4 | Intro | piano, soft pad | none |
| 5-12 | Verse A | piano, pad, bass | light hat + side stick |
| 13-16 | Pre | + strings | groove, snare roll |
| 17-24 | Chorus | all | full + crash + tom fill |
| 25-32 | Verse B | piano, pad, strings, bass, guitar | groove |
| 33-36 | Bridge | piano, pad, phased guitar | none |
| 37-44 | Chorus | all | full |
| 45-48 | Outro | piano, fading pad/strings | none |
| after | 1 silent bar, then two taps | piano | none |

menu_loop (72.0 s, 24 bars) = Verse A (8) + Pre (4) + Chorus (8) + Turn (4: Am9 Fmaj7 Dm7 E7) then the taps.

## How it was made
1. `compose_saudade.py` writes every note in python (chords, melody, drum pattern, small timing/velocity human jitter, fixed seed 2026), saves `theme_full.mid` / `menu_loop.mid`, then renders each instrument alone through the GeneralUser GS SoundFont with tinysoundfont (GM programs: piano 0, slow strings 49, warm pad 89, finger bass 33, clean guitar 27, saw lead 81, GM drum kit).
2. Each instrument gets its own effects (pedalboard): piano low-passed 4.2 kHz + light saturation + room (felt/tape feel); pad two chorus layers (Juno-style); guitar phaser + chorus + delay; lead chorus + delay; drums light saturation + small room.
3. The seven instrument tracks are saved as stems, summed, and peak-normalised to -1.5 dBFS with one shared gain, so stems add up exactly to the mix.
4. Loop: the 24-bar block is rendered three times in a row and the middle copy is cut out. Reverb tails and delays from the end of pass 1 already sit at the start of pass 2, so the join is seamless without a crossfade.
5. `check_audio.py` measures the seam and the taps. ogg files are made with ffmpeg libvorbis q6.

## Regenerate
```
# venv with: tinysoundfont pedalboard mido numpy soundfile   (uv venv --python 3.12; uv pip install ...)
# SoundFont: GeneralUser-GS.sf2 at ~/ai-music/sf/GeneralUser-GS-main/ (path is a variable at the top of the script)
~/ai-music/sf/.venv/bin/python compose_saudade.py     # about 30 s, CPU only
~/ai-music/sf/.venv/bin/python check_audio.py
ffmpeg -i theme_full.wav -c:a libvorbis -q:a 6 theme_full.ogg   # same for menu_loop
```
Seeds: only the jitter seed 2026 (piano taps are not jittered).

## ACE-Step 1.5 attempt (honest log)
- Installed (uv, Python 3.12, torch cu128 works, GPU seen: RTX 2050 4 GB). Used the 4 GB "Tier 1" settings from its own docs: turbo DiT, no LM, int8 weights, CPU offload.
- Model download was slow (about 3 MB/s, ~45 min). The model loaded and started the diffusion step; the host ran out of memory (RAM, 0.3 GB free) and it was stopped, twice. So it does not fit this PC with other programs open (the 4 GB GPU itself was fine, ~3.7 GB used).
- The planned prompt and seeds are in `gen_acestep.py` and `kaggle/acestep_saudade.ipynb`:
  - Caption: "Instrumental J-pop anime rock ballad with psychedelic warmth, bittersweet saudade, cold winter night. Felt upright piano playing a simple lonely melody, soft strings, chorused Juno-style analog synth pads, warm tape saturation, gentle sub bass, restrained live drum groove with soft kick and brushed snare that slowly grows, clean tremolo electric guitar arpeggios entering later, dreamy reverb, Tame Impala and YOASOBI inspired, tender, nostalgic, hopeful underneath sadness, ends softly on piano"
  - BPM 80, A minor, 4/4, 150 s, 8 steps (turbo), seeds 11, 12, 13, lyrics "[Instrumental]".
- `post_saudade.py` is meant for an ACE-Step render (adds the two-taps ending, cuts a loop). It has never been run on real ACE-Step audio (none exists yet).
- Left on the PC: `~/ai-music/ACE-Step-1.5/` (about 12 GB with the venv and 5 GB of weights). Delete it if the space is needed.

## Files
- `theme_full.wav/.ogg/.mid`, `menu_loop.wav/.ogg/.mid`
- `stems/` (full theme, 7 wav) and `stems_loop/` (loop, 7 wav): piano, strings, pad, bass, drums, guitar, lead. Start at 0:00 like the mix; the full-theme stems end about 2.5 s later (silence).
- `kaggle/acestep_saudade.ipynb`, `gen_acestep.py`, `post_saudade.py`
- `v1_sketch/` older numpy sketch, kept, not the deliverable.
