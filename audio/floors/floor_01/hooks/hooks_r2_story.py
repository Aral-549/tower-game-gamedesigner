"""Floor 1, story set: four tunes written from the story goal in contracts/music_hook_v1.md.
Shape of each: two taps open it -> home (bars 1-4) -> home with parts missing (5-8) -> it breaks off -> two taps alone.
Run: ~/ai-music/sf/.venv/bin/python hooks_r2_story.py     Stage log: hooks_r2_story.log.jsonl
"""
from hooks_r1 import arrange, main, midi, CR, S, CLAP
F, C, G, Am, E, Em, Dm = ("F2 F3 A3 C4 E4", "C3 G3 C4 E4", "G2 G3 B3 D4", "A2 A3 C4 E4", "E2 G#3 B3 E4", "E2 G3 B3 D4", "D2 F3 A3 D4")
low = lambda c: c[0] + "1" + c[2:]       # bass an octave lower, for the hip-hop one
TUNES = {
 "s1_still_here": dict(bpm=150, swing=0, end="A4", style="rock", chords=[F, C, G, Am, F, G, E, E, Am],
  mel=["A4/.5 A4/.5 r/.5 C5/.5 E5/1.5 D5/.5", "E5/1 C5/.5 G4/1.5 r/1", "B4/.5 B4/.5 r/.5 D5/.5 G5/1.5 F5/.5",
       "E5/2.5 r/.5 C5/.5 D5/.5", "A4/.5 A4/.5 r/.5 C5/.5 A5/1.5 G5/.5", "G5/1 D5/.5 B4/1.5 r/.5 G5/.5",
       "G#5/.5 G#5/.5 r/.5 B5/.5 E5/1 D5/1", "C5/1 B4/1 r/2"]),
 "s2_home_but_emptier": dict(bpm=138, swing=0, end="A4", style="piano", chords=[C, G, Am, F, Am, Em, F, E, Am],
  mel=["G4/.5 G4/.5 r/.25 C5/.25 D5/.5 E5/.75 D5/.25 C5/1", "D5/.5 D5/.25 C5/.25 B4/.5 G4/.5 r/.5 B4/.5 D5/1",
       "E5/.5 E5/.5 r/.25 A5/.25 G5/.5 E5/.75 D5/.25 C5/1", "A4/.5 C5/.5 F5/1 E5/.5 D5/.5 C5/.5 D5/.5",
       "E5/.5 E5/.5 r/.25 A5/.25 B5/.5 C6/.75 B5/.25 A5/1", "G5/.5 G5/.25 E5/.25 D5/.5 B4/.5 r/.5 D5/.5 E5/1",
       "A5/.5 A5/.5 r/.25 G5/.25 F5/.5 E5/.75 D5/.25 C5/1", "B4/.5 D5/.5 G#4/1 r/2"]),
 "s3_they_laugh_he_climbs": dict(bpm=100, swing=.06, end="A4", style="hiphop", chords=[low(x) for x in (Am, F, Dm)] + [low(E)] + [low(x) for x in (Am, F, Dm, E, Am)],
  mel=["E5/.25 E5/.25 r/.25 C5/.25 A4/.5 C5/.5 B4/.25 A4/.25 G4/.5 A4/1", "A4/.25 A4/.25 r/.25 C5/.25 F5/.5 E5/.5 C5/.5 r/1.5",
       "F5/.25 F5/.25 r/.25 D5/.25 A4/.5 D5/.5 F5/.5 E5/.25 D5/.25 r/1", "E5/.25 E5/.25 r/.25 B4/.25 G#4/.5 B4/.5 D5/1 r/1",
       "E5/.25 E5/.25 r/.25 C5/.25 A5/.5 G5/.5 E5/.25 D5/.25 C5/.5 A4/1", "A5/.25 A5/.25 r/.25 F5/.25 C5/.5 F5/.5 A5/.5 r/1.5",
       "F5/.25 F5/.25 r/.25 D5/.25 A4/.5 D5/.5 F5/.5 E5/.25 D5/.25 r/1", "E5/.25 E5/.25 r/.25 D5/.25 B4/.5 G#4/.5 r/2"]),
 "s4_warmth_in_the_snow": dict(bpm=108, swing=0, end="A4", style="psych", chords=[F, Em, Am, G, Dm, Em, F, E, Am],
  mel=["C5/.5 C5/.5 r/.5 E5/1.5 A5/1", "G5/2 E5/1 B4/1", "C5/.5 C5/.5 r/.5 E5/1.5 B5/1", "A5/1.5 G5/1.5 D5/1",
       "F5/.5 F5/.5 r/.5 A5/1.5 D6/1", "B5/2 G5/1 E5/1", "A5/.5 A5/.5 r/.5 C6/1.5 B5/1", "G#5/1.5 E5/.5 r/2"]),
}
BREAK, LAST = 30, 32                      # beats: everything stops, then the taps answer
def story(t):
    ev = arrange(t); out = {}
    for part, notes in ev.items():
        keep = []
        for b, n, d, v in notes:
            if b >= LAST or (b >= BREAK and part != "pad"): continue
            if b < 16 and part in ("double", "chug"): continue                       # home half: lighter
            if b < 8 and part == "drums" and n in (S, CLAP, CR): continue            # backbeat enters at bar 3
            keep.append((b, n, min(d, BREAK - b) if part != "pad" else d, v))
        out[part] = keep
    a = midi(t["end"]); out["lead"] += [(LAST, a, .3, 92), (LAST + .5, a, .3, 92)]   # "Still here"
    return out
if __name__ == "__main__": main(TUNES, story, "hooks_r2_story", "story_four")
