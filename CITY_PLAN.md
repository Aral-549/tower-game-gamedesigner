# City Plan (basic, v1)

Style: grounded painted cyberpunk city, real scale, very dark night, iso camera.
See `STYLE_BIBLE.md` and `samples/world_v3/` (best tiles: 01, 04, 05, 10, 11, 12).

## 1. Shape of the city

The city sits in a valley that slopes down to a bay. Rich up high, poor down low.
The moon always hangs over the bay, so "toward the moon" means "downhill, south".

```
                 N (uphill)
        +------------------------------+
        |          TOWER ROW           |   cyan, glass + steel mega-towers
        |   [Signal Spire]  sky bridge  |
        +-------+--------------+-------+
        |  OLD  |    NEON      | HOME  |
 W      | RAIL  |   MARKET     | STACKS|      E
        | YARD  |  (center)    |       |
        |violet |    pink      | amber |
        +-------+------+-------+-------+
        |          LOW DOCKS           |   teal, piers, cranes, rain
        +------------------------------+
                 THE BAY  (moon)
                 S (downhill)
```

## 2. Districts

| District | Where | Height | Light | Feel |
|---|---|---|---|---|
| Tower Row | north, top of hill | tallest, 60+ floors | cold cyan | rich, empty, clean |
| Neon Market | center | 3 to 8 floors, packed | pink, magenta | loud, crowded |
| Home Stacks | east slope | 10 to 20 floor stacks | warm amber windows | quiet, lonely |
| Old Rail Yard | west, flat | low, wide | violet | dark, broken |
| Low Docks | south, on the bay | low, on stilts | teal | wet, rainy |

## 3. How you get around

| Link | Joins | What it is |
|---|---|---|
| Maglev loop | all 5 districts | elevated train on a ring, stations in each district |
| Market Stairs | Neon Market <-> Tower Row | long public stairs and lifts up the hill |
| Sky Bridge | Tower Row towers | glass walkways between towers, rich only |
| Stack Lanes | Home Stacks <-> Neon Market | narrow alleys, laundry, cables |
| Old Line | Rail Yard <-> Low Docks | dead freight tracks, now a walking path |
| Canal | Low Docks <-> Neon Market | flooded side street, small boats |

Rule: each district can be reached two ways, so the player has a choice.

## 4. Landmarks (seen from far away)

| Landmark | District | Why it matters |
|---|---|---|
| The moon over the bay | everywhere | always south, helps the player find their way |
| Signal Spire | Tower Row | tallest tower, cyan beacon on top |
| Big Holo Fish | Neon Market | huge hologram ad swimming over the market |
| Harbor Cranes | Low Docks | red lights on top, seen across the bay |
| Signal Tower | Old Rail Yard | old rail tower, violet lamp |

## 5. Hero spots (about 10, from `PIPELINE.md`)

| District | Spots |
|---|---|
| Neon Market | Noodle Corner, Stall Alley, Rooftop Signs |
| Tower Row | Empty Plaza, Sky Bridge |
| Low Docks | Wet Pier, Harbor Shack |
| Home Stacks | Stacked Apartments, Lonely Bedroom |
| Old Rail Yard | Signal Tower |

Everything between hero spots is filler street built from the kit.

## 6. Size (keep it small and dense)

- Each district: about 4 to 6 screen-widths across with the pan camera.
- Whole city: about 20 to 25 screens to walk end to end.
- Rue Valley rule: few places, each packed with detail.

## 7. Music (note for the tower)

Each floor of the tower gets its own music, like its own art style.

- Floor 1 (this city): slow synth, rain, distant traffic hum.
- Each district gets its own layer on top of the floor theme:
  Neon Market busy beats, Tower Row cold pads, Low Docks deep bass and water,
  Home Stacks soft lo-fi, Old Rail Yard broken metal and wind.
- Music follows floor mood: broken = thin, sparse, more noise; saved = full, warmer, more voices.
- Music follows time of day: night is fullest, dusk is softer.
- Moving between floors crossfades through a shared tower theme (lift/stairs).

## 8. Two views (decided 2026-12-26)

| Where | View | Art |
|---|---|---|
| Travel between places (open world) | side-scroll, horizontal, like Rue Valley's car scene | AI-painted parallax layers: sky, far towers, mid buildings, street, foreground |
| Enterable main places | fixed iso room, everything visible, like Rue Valley | gray-box + AI paint-over projected on boxes (PIPELINE.md) |

Look target: `samples/city_overview/R2_refine.png` (owner pick): pink-violet haze, ink lines, brush paint, tall spires.

## 9. Next

1. Approve this layout.
2. Paint one iso overview of the whole city (in progress: `samples/city_overview/`).
3. Gray-box Neon Market first, since it is the center and holds Noodle Corner.

## Floor 1: build vs story (user, 2026-12-26)
- We design and build the whole neon city now, all 5 districts.
- The "empty void with one streetlight" is only the story start inside the tower.
- In play, districts switch on as floors are cleared (Home Stacks after F2, Neon Market F3, Low Docks F4, Old Rail Yard F5, Tower Row F6), per the Tower game plan PDF.
- Art stays painted (not pixel art).
