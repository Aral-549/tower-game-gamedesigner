#!/usr/bin/env bash
# Copy the city's world builder (read-only source) next to the living-city code. Never edits the source.
set -e
here="$(cd "$(dirname "$0")/.." && pwd)"
src="$here/../../snowy_anime_godot/city/city_world.gd"
cp "$src" "$here/city_src/city_world.gd"
sha256sum "$src" | cut -d' ' -f1 > "$here/city_src/SOURCE_SHA256.txt"
echo "synced $(git -C "$here" log -1 --format=%h -- "$src") $(cat "$here/city_src/SOURCE_SHA256.txt")"
