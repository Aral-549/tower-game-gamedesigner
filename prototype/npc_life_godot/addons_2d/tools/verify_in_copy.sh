#!/usr/bin/env bash
# Verifies the 2D adapter against a COPY of snowy_cyberpunk (never touches the original).
set -e
SRC=${1:-$HOME/Projects/snowy_cyberpunk}
HERE="$(cd "$(dirname "$0")/.." && pwd)"
DST=$(mktemp -d)/snowy_copy
rsync -a --exclude .git --exclude .venv --exclude .godot "$SRC/" "$DST/"
mkdir -p "$DST/addons" && cp -r "$HERE/npc_life" "$DST/addons/npc_life"
cp "$HERE/tests/verify_2d.gd" "$HERE/tests/verify_2d.tscn" "$DST/tests/"
cd "$DST"
godot --headless --import >/dev/null 2>&1 || true
godot --headless --fixed-fps 60 --path . res://tests/verify_2d.tscn
