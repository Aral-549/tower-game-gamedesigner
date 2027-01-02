#!/usr/bin/env bash
# Windowed screenshots of the 2D adapter in a COPY of snowy_cyberpunk -> $2 (default ../../shots)
set -e
SRC=${1:-$HOME/Projects/snowy_cyberpunk}
HERE="$(cd "$(dirname "$0")/.." && pwd)"
OUT=${2:-$HERE/../shots}
DST=$(mktemp -d)/snowy_copy
rsync -a --exclude .git --exclude .venv --exclude .godot "$SRC/" "$DST/"
mkdir -p "$DST/addons" && cp -r "$HERE/npc_life" "$DST/addons/npc_life"
cp "$HERE/tests/shot_2d.gd" "$DST/tests/"
printf '[gd_scene load_steps=2 format=3]\n\n[ext_resource type="Script" path="res://tests/shot_2d.gd" id="1"]\n\n[node name="Shot2D" type="Node"]\nscript = ExtResource("1")\n' > "$DST/tests/shot_2d.tscn"
cd "$DST"
godot --headless --import >/dev/null 2>&1 || true
SHOTS_DIR="$OUT" godot --path . --resolution 1280x720 res://tests/shot_2d.tscn
