# PLAN (re-planned after reading the snowy_cyberpunk session + project)

Read (read-only): `/home/h3r0-k1ll3r/Projects/snowy_cyberpunk/README.md`, `project.godot`, `scenes/Player.tscn`,
`scenes/ExteriorBorough.tscn`, `scripts/level.gd`, `exterior_borough.gd`, `player.gd`, `moth.gd`, the chat session
`dashboard_chat-18-1798372580`. Facts: 2D isometric, Y-sort, `Player` is a `CharacterBody2D` with
`Visual/Sprite` (front/back/side textures, bob+sway, no walk frames), `Level` bakes `NavigationRegion2D` from the
floor outline, `DoorPortal`, `Game` autoload, `AeroSkiffTraffic.gd` + `SkyDock` planned but not built.

1. `brain/` = engine-neutral GDScript (RefCounted/static, ground-plane `Vector2`, no Node types):
   schedule + district density, traffic-light phases, car speed controller, flight plan/speed/bank, pedestrian
   state machine (sit/stand, talk, wait to cross, stop, flinch, flee, crowd panic). Headless tested with no scene.
2. 3D greybox (`scripts/`, `scenes/main.tscn`) stays as the proof; it already uses the same rules and now calls
   `brain/signals.gd`, `brain/schedule.gd`, `brain/motion.gd`.
3. `addons_2d/npc_life/` = drop-in for snowy_cyberpunk: `NPC.tscn` (Y-sorted, same Visual/Sprite pattern as
   `Player.tscn`, `NavigationAgent2D`), `NpcLife2D.gd` (spawns people into a `Level`), `AeroSkiffTraffic.gd`
   (splines over a Level, SkyDock-aware), `Seat2D`/`Stop2D` markers. Demo scene + headless test prove it.
4. Verify: 3D tests (done, 0 failures), brain tests, 2D adapter test, screenshots + movie.
5. HANDOVER.md: how to copy into snowy_cyberpunk (they own that project; I do not edit it).
