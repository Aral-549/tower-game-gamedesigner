# Tower game: Floor 1, playable parts

Needs Godot 4.8. The first start takes a few minutes while Godot imports the pictures.

| What | Run from this folder |
|---|---|
| The living city (walk, enter rooms) | `godot --path prototype/snowy_anime_godot living/living_city.tscn` |
| Start in the flying car | `godot --path prototype/snowy_anime_godot living/living_city.tscn -- --fly` |
| The Matron fight | `godot --path prototype/fight_godot` |

First time only, import each project: `godot --headless --import --path prototype/snowy_anime_godot`
and `godot --headless --import --path prototype/fight_godot`.

- `contracts/`: what each part must do. `city_rides_v1` and `building_walls_v1` are plans, not built yet.
- `BUGLOG.md`: known bugs. Some entries mention files that are not on this branch.
- City people models: Quaternius, CC0 (licence beside the models).
