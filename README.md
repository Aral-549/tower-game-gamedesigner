# Tower Game

A 10-floor tower game in an anime, neon-and-snow world. This is Floor 1's city, the main game so far.

Needs Godot 4.8. The first time, import the pictures (takes a few minutes):

    godot --headless --import --path prototype/snowy_anime_godot

| What | Run from this folder |
|---|---|
| **The game: the living city** (walk, enter rooms, fly) | `godot --path prototype/snowy_anime_godot` |
| Start in the flying car | `godot --path prototype/snowy_anime_godot -- --fly` |
| The Matron fight (separate for now; import it once too) | `godot --path prototype/fight_godot` |

- `contracts/`: what each part must do. `city_rides_v1`, `building_walls_v1` and `city_villains_v1` are plans, not built yet.
- `BUGLOG.md`: known bugs. Some entries mention files that are not in this repo.
- City people models: Quaternius, CC0 (licence beside the models).
- Moon shapes: NASA's Scientific Visualization Studio, CGI Moon Kit (https://svs.gsfc.nasa.gov/4720).
