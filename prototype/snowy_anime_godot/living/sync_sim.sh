#!/bin/sh
# Copies the people / traffic simulation from npc_life_godot (its files are never edited) and points
# its res:// paths at this folder. Run again after that project changes.
set -e
cd "$(dirname "$0")"
SRC=../../npc_life_godot
rm -rf sim && mkdir -p sim/real_city sim/scripts sim/brain sim/assets/characters
cp $SRC/real_city/rc_city.gd $SRC/real_city/rc_graph.gd $SRC/real_city/rc_manager.gd $SRC/real_city/rc_npc.gd $SRC/real_city/rc_traffic.gd sim/real_city/
cp $SRC/scripts/character.gd $SRC/scripts/head_look.gd sim/scripts/
cp $SRC/brain/*.gd sim/brain/
cp $SRC/assets/characters/*.glb $SRC/assets/characters/*.txt sim/assets/characters/
for f in $SRC/assets/characters/*.import; do sed "s#res://assets/#res://living/sim/assets/#g" "$f" > sim/assets/characters/$(basename "$f"); done   # keeps the loop settings
sed -i -e 's#res://real_city/city_src/city_world.gd#res://city/city_world.gd#g' \
  -e 's#res://scripts/vehicles.gd#res://living/vehicles.gd#g' \
  -e 's#res://\(real_city\|scripts\|brain\|assets\)/#res://living/sim/\1/#g' sim/*/*.gd
# fix in our copy only: setup_data() tries 8 start points and must keep the best one, not the last one tried
sed -i -e 's/^\tvar best_n := -1$/\tvar best_n := -1\n\tvar best_c := Vector3.ZERO/' -e 's/^\t\t\tanchor = c$/\t\t\tbest_c = c/' \
  -e 's/^\tvar main_c: Array = \[\]$/\tanchor = best_c\n\tvar main_c: Array = []/' sim/real_city/rc_city.gd
grep -q 'anchor = best_c' sim/real_city/rc_city.gd && grep -q 'best_c = c' sim/real_city/rc_city.gd
# our own changes (one step cycle for the legs, true ground height, hooks for the drivers in sky_traffic.gd)
patch -p0 < sim.patch
