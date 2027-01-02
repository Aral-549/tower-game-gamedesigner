"""Round 3 source for the two or three clips that keep our tune: "Warmth in the snow" (s4) as a psychedelic groove."""
import os, sys; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.dirname(H))
import hooks_r1 as h
from hooks_r2_story import TUNES, story
t = dict(TUNES["s4_warmth_in_the_snow"], bpm=114); h.BEATS = 78; h.HERE = H
def scene(t):
    a, b = story(t), h.arrange(t); ev = {k: [] for k in a}; n = h.midi("A4")
    for k, c in enumerate(("F2 F3 A3 C4 E4", "A2 A3 C4 E4")): ev["pad"] += [(k * 4, x, 3.9, 74) for x in h.chord(c)[1:]]
    ev["lead"] += [(o, n, .3, 90) for o in (0, .5, 4, 4.5)]
    for p in ev:
        ev[p] += [(x + 8, *r) for x, *r in a[p]]
        ev[p] += [(x + 44, m, min(d, 30 - x) if p != "pad" else d, v) for x, m, d, v in b[p] if x < (32 if p == "pad" else 30)]
    ev["lead"] += [(76 + o, n, .3, 92) for o in (0, .5)]
    return ev
h.main({"src_psych": t}, scene, "source_r3", "joined"); os.remove(f"{H}/joined.ogg")
