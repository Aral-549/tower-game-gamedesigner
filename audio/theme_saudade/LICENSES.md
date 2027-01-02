# Licences for "Saudade" (opening theme)

Everything that is in the audio files, and every tool that made them.

## What is inside the audio (ships with the game)

| Part | Source | Licence | Note |
|---|---|---|---|
| Composition (notes, chords, melody, arrangement) | written for this project in `compose_saudade.py` | owner's own work | no melody copied from any song |
| All instrument sounds | GeneralUser GS v2.0.3 SoundFont by S. Christian Collins | GeneralUser GS License v2.0: free for private and commercial music and software use | see risk below |
| Effects (reverb, chorus, delay, tape-style saturation) | `pedalboard` run on the sounds | none needed for output audio | sound output is not covered by the tool's licence |

GeneralUser GS text (quoted idea): you may use it without restriction for your own music, private or commercial,
and in software projects. Full text is in `GeneralUser-GS-main/documentation/LICENSE.txt` of the download from
https://github.com/mrbumpy409/GeneralUser-GS (the file is kept on the build PC at `~/ai-music/sf/`).

**Risk (honest):** the SoundFont author says some samples came from other free banks, and that he cannot be 100% sure
of every sample's origin. He reports no complaint in 20+ years, and says none came from commercial packs. If the
owner wants zero doubt for a store release, re-render with a SoundFont of CC0 samples or live-recorded instruments.
The MIDI files are the owner's own, so a re-render is easy.

The SoundFont file itself is NOT copied into the game folder (only the rendered audio is).

## Tools used to build (not shipped in the game)

| Tool | Licence |
|---|---|
| tinysoundfont 0.3.7 (SoundFont synth, uses TinySoundFont/TSF) | MIT |
| pedalboard 0.9.26 (Spotify, audio effects) | GPL-3.0 (only the tool; the audio it outputs is not GPL) |
| mido (MIDI files) | MIT |
| numpy | BSD-3-Clause |
| soundfile | BSD-3-Clause |
| ffmpeg (loudness check, ogg encode) | LGPL/GPL build as installed on the PC; used only as a tool |
| libvorbis (ogg encode) | BSD-3-Clause |

## Tried but NOT used in the final audio

| Tool | Licence | What happened |
|---|---|---|
| ACE-Step 1.5 (code and weights) | MIT | Installed and loaded on the 4 GB GPU. The PC ran out of RAM twice, so no ACE-Step audio exists. A Kaggle notebook is ready in `kaggle/` for later. Nothing from it is in the audio. |
| Demucs | MIT | installed, never run (stems come from the MIDI instruments). |

## Not used on purpose
No sample packs, no loops, no vocal samples, no AI-voice, no copyrighted tune.
`v1_sketch/` is an older plain-synth sketch made with numpy only (no outside sounds). It is not part of this theme.
