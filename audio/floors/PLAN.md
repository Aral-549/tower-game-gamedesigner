# Floor tracks: plan (10 floors)

Home key of the game: **A minor** (opening theme "Saudade").
Shared motif: **two taps** = two short hits, a rest, on beats 1 and 1-and
("I'm here"). Every floor track carries two taps somewhere: a rim click, a
muted guitar double-stab, or a synth blip. It thins out as the tower takes the
memory (late floors), and comes back whole only in the "both go home" ending.

Lane: J-pop, anime rock, psychedelic pop (Creepy Nuts, YOASOBI, Eve, Myuk,
Kou, Tame Impala). Rule from the owner: "sad banger, not sad monotone" -
real band energy, drums up front, melody that hurts.

Each floor plays the story beat of the notebook: arrive in the happy memory
of a world, then face what ended it. So each track is built as a loop with a
bright first half and a darker second half that still drives.

`(guess)` marks a floor the story notebook has not decided yet. Those rows are
my best reading and can change when the story team fills them in.

| Floor | World / story beat | Mood | Style from the lane | BPM | Key | Instruments |
|---|---|---|---|---|---|---|
| 1 | Neon city (Earth). He enters the tower; the city he leaves behind, rain, drones dead. First memory taken. | restless, cold, defiant | anime rock, Eve-style | 150 | A minor | overdriven guitars, synth pad, rain-wet Rhodes, punchy live drums, picked bass |
| 2 | Dwarves: they left their weak behind in the mines. Forge pride, then shame. | heavy, stubborn, guilty | anime rock with stomp (Creepy Nuts drive) | 138 | D minor (iv of home) | low drop-tuned guitars, anvil-like metal hits, taiko + kit, distorted bass |
| 3 | Elves: the same perfect spring day, over and over. Beauty that is a trap. | dreamy, too sweet, uneasy | psychedelic pop (Tame Impala) | 112 | C major (relative of home) | phased synths, chorus guitar, flute-like lead, fat round bass, dry funky drums |
| 4 | (guess) A drowned harbour world; the end came by water. Mirrors the Low Docks. | longing, swaying | city pop / J-pop (YOASOBI) | 128 | F major | bright piano, slap bass, brass stabs, clean guitar, shaker |
| 5 | (guess) His mother's death, midpoint. He climbs back to a city months older; she is weaker. A world of lanterns that is forgetting its names. | grief that keeps moving | emotional J-rock ballad-banger (Myuk) | 140 | A minor (home) | piano lead, string pad, big drums from bar 9, octave bass, guitar swells |
| 6 | Lich: he knows it is a dream and keeps it going because his people are happy. | eerie, kind, frozen | dark psych rock (Kou / Eve) | 124 | E minor (v of home) | organ, reversed guitar, choir pad (no words), half-time drums, sub bass |
| 7 | (guess) A sky-machine world that ran itself to death, like her drone network. Guilt mirror. | mechanical, tense, fast | electro anime rock (YOASOBI x Creepy Nuts) | 160 | B minor | arpeggiated synths, cut-up guitar riffs, fast hats, 808-style bass, glitch hits |
| 8 | (guess) Late floor: the tower takes the two-taps memory. Moth takes over healing. | hollow, numb, then fierce | psych rock build (Tame Impala to anime rock) | 132 | G minor | only one tap left in the motif, warbly keys, tape drums turning live, fuzz bass |
| 9 | Dragon: the only one who woke up, completely alone. Truth about the stone. | huge, lonely, ancient | epic anime rock | 96 (half-time feel 192) | D minor | stacked guitars, brass/strings pad, toms, deep bass, bell lead |
| 10 | The top: her table, the child, the keeper. Calm before the endings. | still, warm, unbearable | slow psych-pop into band swell (Eve ballad) | 84 | A minor -> A major | music box, soft Rhodes, brushed kit, warm bass, two taps clear and alone |

Endings (separate goal, not in batch 1): keeper, tower takes her, both go home.

## Batch 1

Floors 1, 2, 3. Instrumental only (ACE-Step 1.5 on a Kaggle T4, same setup as
Saudade v3). Two candidates each, about 120 s. Each candidate gets one loop cut
on bar lines and a 3x-repeat seam check.

## Notes

- ACE-Step does not know the two-taps motif. In AI output it is only asked for
  in words ("two short muted guitar stabs"); a hand-made overlay in a DAW will
  likely be needed to make it exact. Same weak spot as Saudade v3.
- Keys and BPMs are targets in the prompt. ACE-Step may drift; DONE files will
  report the measured values.
