# Contract: floor1_main_v1 (the main line of Floor 1, from the first heater to the tower door)

## Purpose
Joins what is already built (opening, heaters, missions, Coat-cutter, flying) into one story with a start, a boss and an end.
Decides the order of chapters, what opens when, and the goal line. Each part keeps its own contract.

## What it is built on
- Story notebook (27 Dec 2026): his mentor left with cruel words and went into the tower; he has waited six years, from 12 to 18;
  the woman who brings him food is his mother and does not say so; he does not meet the mentor on Floor 1; her face is never shown.
- User: Floor 1 is this city; how often Arise is used decides its fate; endings later; it is his mentor, not his sister.
- New here and not in the notebook (it says "Floor 1: no idea yet"): the chapters below.

## Chapters
| # | Chapter | What happens | Ends when | New for the player |
|---|---|---|---|---|
| 1 | Cold (built) | his heater battery is stolen; he lights the first street heater; her radio speaks | opening over | Moth, striker, radio, car |
| 2 | Four lights (built, needs the link) | Rust Brooklyn gets warm, people come out; the kind woman brings food and sees the radio | 4 of 4 heaters | she says half: "What they told you about her isn't true." |
| 3 | The one who cuts | the shivering child, the Coat-cutter in the alley | Stolen Heat done | the cutter says who buys the batteries: "The Eldest. Up by the seam." |
| 4 | The Eldest (new mini boss) | the oldest of the children who once used him to steal; knows him by his arm | the Eldest kneels; he strikes or walks away, remembered either way | his battery back, and a tower key cut from stolen batteries |
| 5 | The answer is in the tower | home is warm again; the kind woman coughs and says the other half: "The answer is in the tower." He leaves without goodbye | he flies to Tower Core | the door, its slit of light |
| 6 | The Matron (built as a separate game, to be joined) | she guards the door; here, and only here, Arise works and each one takes a memory | she is beaten | `arise_count` is saved |
| 7 | The door | the city behind him, lit as far as he lit it; the door opens; "FLOOR 1" is struck through | title card, then free roaming again | Floor 2 later |

## Inputs
- heaters lit, missions done, duel result, hero and car position, `story` step, key E

## Outputs
- saved `chapter` (1 to 7), `spared_eldest`, `arise_count`; goal line; one log line for each change of chapter

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | opening over | chapter 2, goal "Light Rust Brooklyn n of 4" |
| 2 | 4th heater of Rust Brooklyn | the warm scene, then the kind woman at his door; chapter 3 |
| 3 | Stolen Heat was done before chapter 3 | chapter 3 counts as done; the cutter's line is given by the child |
| 4 | he goes to the Eldest before chapter 4 | nobody there, no dead end |
| 5 | the Eldest beaten, strike or walk away | key, `spared_eldest` saved, chapter 5 |
| 6 | lose to the Eldest | wakes at home; no Arise, no memory lost; can go back |
| 7 | tower door before chapter 6 | closed; Moth: "Not yet. Cold door." |
| 8 | health 0 against the Matron | Arise offered; `arise_count` +1 when used |
| 9 | Matron beaten | chapter 7, once; afterwards the city stays open |
| 10 | quit in any chapter, Continue | same chapter, same goal, nothing twice |
| 11 | a save from before chapters existed | chapter worked out from heaters and missions; nothing taken away |
| 12 | no main goal followed for an hour | everything else still works; no timer pushes him |

## Edge cases that must be covered
- a main scene never starts during a flight, fight, room change, timed mission or street moment; it waits
- all heaters of the city lit first: chapters 2 to 6 still play in order
- the Matron scene is missing or fails to load: he is put back in front of the door, log line, no lost save

## Order of work (playable after each)
1. Chapters, save and goal line; the kind woman; chapters 2, 3 and 5 from what exists.
2. The Eldest: rules, painted figure, fight, choice.
3. Tower door and the Matron fight joined to the city.
4. Chapter 7 scene, then a full run from New game to the door.

## Explicitly out of scope
- Floor 2, endings, what sparing changes later, spoken voices, the lost-memory scenes (own contract)

## Open questions for the user
1. Is this order right for Floor 1?
2. The Matron has no story reason yet. Proposal: the tower's copy of the warm city's nurse, who decided who was let into the warmth.
3. Two memory lines clash with the notebook: "She taught Moth to say my name" (he finished Moth after she left) and
   "one pair of gloves, she always took the left" (the left hand is the one he has). Proposal: change the first; "the right" in the second.

## Status
- [x] Drafted (2027-01-02)
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
