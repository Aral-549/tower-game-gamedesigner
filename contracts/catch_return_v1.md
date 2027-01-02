# Contract: catch_return_v1 (the arm keeps what it catches; first power: Cold Cut)

## Purpose
How the boy gains powers in a fight, and the Coat-cutter's own power. Changes the street fight of `city_villains_v1`
(`duel_rules.gd` decides, `fight2d/stage.gd` draws); everything there that is not named here stays as it is.
Later villains add one row each to "Powers"; the three steps Catch, Return, Keep stay the same for all of them.

## Why it makes sense in the story
The stone in Moth comes from the tower and records what it meets (story notebook). Moth records the blow at the moment
the arm turns it away; the arm can play it back once. Keeping a power for good happens only with a boss of the tower: his
part goes into the arm, a piece he built with her comes off, and that day is gone. City villains never cost a memory.

## The three steps
| Step | How | What it gives |
|---|---|---|
| Catch | deflect a villain's special blow in time | one use of it, the plates on the arm light up |
| Return | the power key | he strikes with that power; the plates go dark |
| Keep | a tower boss is beaten | not in this contract |

## The Coat-cutter's power: Cold Cut
A third kind of blow next to the plain cuts and the red snatch. The blade goes white with frost, with its own sound; the
wind-up is longer than that of a plain cut. It goes for the heat line on his arm.
| | Plain cut | Cold Cut | Red snatch |
|---|---|---|---|
| sign | none | white frost on the blade | red edge |
| guard held | blocked | **lands: arm numb** | does not help |
| deflect in time | open for 48 frames | **caught**, open for 60 frames | not possible |
| step | dodges | dodges | only away from it |

## Inputs
- as in the street fight, and `power` (Ctrl, or L; RT on a controller; see `controls_v1`)
- villain's blow with `catch: "cold_cut"`

## Outputs
- events: `caught {power}`, `return {power}`, `return_hit`, `return_lost`, `numb {who}`, `numb_over {who}`, `no_power`
- state for drawing: `hero.power` ("" or name), `hero.numb`, `foe.numb` (frames left)

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | Cold Cut, guard pressed 12 frames or less before it lands (6 when mashing) | caught: no damage, `power` = Cold Cut, the Coat-cutter open for 60 frames |
| 2 | Cold Cut, guard held longer | 6 damage, his arm is numb for 240 frames |
| 3 | Cold Cut, no guard | 12 damage and numb for 240 frames |
| 4 | Cold Cut, step in time | nothing happens to him, nothing is caught |
| 5 | his arm is numb | no heavy blow and no Return; light blows, guard, deflect and step work as always |
| 6 | a deflect while numb | numbness ends at once: good defence is always the way out |
| 7 | power key with a power, free or during the rest of his own blow | Return: contact after 10 frames, reach 1.70, 15 damage; the foe is numb for 240 frames |
| 8 | the foe is numb | wind-ups take half as long again, no Cold Cut, at most one blow in a row |
| 9 | power key without a power | short dull click, `no_power`, he can act on at once |
| 10 | Return misses, or he is hit before its contact | the power is used up (`return_lost`) |
| 11 | a second catch while he holds one | still one; no stacking |
| 12 | Return during the red snatch's wind-up | the snatch is broken off |
| 13 | Return takes the last health | the foe gives up as always: battery, hand up, runs; never dies |
| 14 | the fight ends, won or lost | power and numbness are gone |
| 15 | order of the villain's blows | 1 plain, 2 red, 3 two plain, 4 Cold Cut, then mixed; never two Cold Cuts in a row |
| 16 | any moment of a fight | no words on the screen: no tips, no move names, no key names (user, 2027-01-02). The old tips of the street fight go too. Keys are in the pause menu |
| 17 | first plain cut, first red snatch, first Cold Cut, first held power | shown by the "First time" column below, each once in a game |
| 18 | health of the Coat-cutter | 45 instead of 30, or the fight is over before he can catch anything |
| 19 | 200 simulated fights: only mashing attack | wins fewer than 4 of 10 |
| 20 | 200 simulated fights: deflects half of the blows, uses the power | wins more than 7 of 10 |

## The body tells it: every move is read without words
Each has its own outline, its own rhythm and its own sound, so it is known from the black shape alone.
| Moment | Body | Weapon and light | Sound | First time |
|---|---|---|---|---|
| plain cut: "guard or deflect" | shoulder turns back, weight on the rear foot | blade up high, a dull glint when it starts down | cloth, then a short whistle | the swing starts down slower; his own arm rises a little by itself |
| red snatch: "get away" | sinks low, free hand open and reaching for the coat | blade held back, its edge red | a low rising scrape | his rear foot slides back a little by itself |
| Cold Cut: "catch it" | draws the blade slowly across the body like a saw, elbow high | frost grows from grip to tip; **when it reaches the tip, the blow falls** | ice creaking, silence just before the blow | Moth flies to his forearm, the plates there open a finger wide and wait |
| caught | the blow stops dead on the forearm, they are pulled off balance | three plates close on it one by one, cold line up the arm | three clicks, each higher | |
| "I hold a power" | the arm hangs heavier, the fingers keep moving | plates stand open and breathe slowly; Moth stays close to it | a very low hum | when they are open to a hit, the arm lifts towards them by itself |
| return | whole body turns with the arm | forearm unfolds into the cutter's own shape | the three clicks backwards, one clean cut | |
| numb | arm hangs, hand will not close, he guards with the other | frost on the sleeve melts from shoulder to fingers: **when it is gone, the arm is back** | dull, far away | |
| foe open | staggers, guard down, head turned away | blade points at the ground | breath out | |
| no power there | the plates open and shut, empty | none | one dull click | |
The frost is the clock in both directions: how much is there tells how much time is left.

## What it looks like (code and the cut-out parts we have, no new paintings)
- **Wind-up:** frost creeps along the blade from the grip to the tip, small cold flakes fall off it.
- **Catch:** the picture holds for 8 frames; the blow stops on the forearm; three plates click open one after another,
  6 frames apart, a cold line of light runs up the arm. Moth blinks once beside him.
- **While he holds it:** the three plates stay lit. That is the only sign; no bar, no icon.
- **Return:** weight goes back, the forearm unfolds into a curved blade of flat cold light shaped like the villain's cutter,
  one long cut, a hold of 7 frames, the blade folds away in slices.
- **Numb:** frost over the arm, it hangs, the hand does not close. On the foe the same on the weapon arm.
- Never: aura, shouting face, full-screen flash, flicker, speed lines, explosions.

## Edge cases that must be covered
- Power and guard, or power and attack, on the same frame: the power first.
- Caught on the same frame as his own blow lands (trade): both count, the catch is kept.
- He goes numb on the frame he starts a heavy blow: the heavy blow becomes a light one.
- Power key held down: one Return, no repeat.
- Numbness does not run while the picture holds after a hit.
- With the sound off every moment is still clear, and with the picture in black and white too (red and frost differ in shape).
- Colour-blind players: red edge is a jagged line, frost is a smooth growing one.

## Explicitly out of scope
- Keep and the lost memory; the Repo Unit, Meter, Eldest and Matron powers; heat bar and arm abilities of `combat_v2`;
  painted effects.

## Status
- [x] Drafted (2027-01-02)
- [x] Reviewed by a human (user, 2027-01-02: "yes build both"; Cold Cut goes through a held guard)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above

## Added while building (2027-01-02, not yet reviewed by a human)
Spamming one button won every simulated fight, so the Coat-cutter now defends himself.
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| A1 | The first string of blows, or the first heavy blow, has landed | he is wary for the rest of the fight | |
| A2 | Plain blow on a wary Coat-cutter who is not open | `parried`, no harm, the string ends, he answers with a back cut | open = stunned, hurt, or his own blow missed |
| A3 | Heavy blow started near him while he stands or threatens | he slips back and comes in behind it | |
| A4 | Heavy blow that still reaches him while he is not open | 4 harm instead of 25 | |
| A5 | Return | always goes through his guard | |
| A6 | 200 fights each: only mashing, only heavy blows, only holding guard | 0 wins each | `living/duel_sim.gd` |
