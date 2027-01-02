"""Round 2 source: "Still here" (s1) stretched into a small scene, for ACE-Step cover mode.
quiet opening with the two taps (16 beats) -> home, then parts missing (32 + 4) -> full power (32) -> taps alone.
Run: ~/ai-music/sf/.venv/bin/python round2/source_r2.py   (from the hooks folder)"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import hooks_r1 as h
from hooks_r2_story import TUNES, story
t = TUNES["s1_still_here"]; h.BEATS = 86; h.HERE = os.path.dirname(os.path.abspath(__file__))
def scene(t):
    first = story(t); full = h.arrange(t); ev = {k: [] for k in first}; a = h.midi("A4")
    for k, c in enumerate(("F2 F3 A3 C4 E4", "A2 A3 C4 E4")):
        ev["pad"] += [(k * 8, n, 7.9, 70) for n in h.chord(c)[1:]]
        ev["lead"] += [(k * 8 + o, a, .3, 80 + 10 * k) for o in (0, .5)]
    ev["drums"] += [(8 + j, h.H, .1, 40 + 5 * j) for j in range(6)] + [(14 + j / 4, h.S, .2, 50 + 8 * j) for j in range(8)]
    for p in ev:
        ev[p] += [(b + 16, n, d, v) for b, n, d, v in first[p]]
        ev[p] += [(b + 52, n, min(d, 30 - b) if p != "pad" else d, v) for b, n, d, v in full[p] if b < (32 if p == "pad" else 30)]
    ev["double"] += [(b + 52, n - 12, d, 88) for b, n, d in h.melody(t["mel"]) if b < 16]
    ev["lead"] += [(84 + o, a, .3, 92) for o in (0, .5)]
    return ev
h.main({"src_still_here": t}, scene, "source_r2", "src_joined")
os.remove(f"{h.HERE}/src_joined.ogg")
