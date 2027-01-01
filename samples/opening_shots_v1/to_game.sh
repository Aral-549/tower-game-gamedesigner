#!/bin/bash
# to_game.sh <picture.png> <shot name>: clean line upscale (RealESRGAN anime) to 5120x2880 (a 4K screen stays sharp up to 1.33 zoom) into the game
A=~/.cache/tower-art; HERE=$(cd "$(dirname "$0")" && pwd); OUT=$HERE/../../prototype/snowy_anime_godot/living/shots
GGML_VK_VISIBLE_DEVICES=${DEV:-0} LD_LIBRARY_PATH=$A/sd $A/sd/sd-cli -M upscale --upscale-model $A/up/anime6b.pth -i "$1" -o $A/up/$2.png > $A/up/$2.log 2>&1 || { tail -5 $A/up/$2.log; exit 1; }
magick $A/up/$2.png -resize 5120x2880^ -gravity center -extent 5120x2880 -quality 93 $OUT/$2.jpg && identify $OUT/$2.jpg
