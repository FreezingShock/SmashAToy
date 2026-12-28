#!/bin/bash
# bash tools/ui-preview/talk.sh <out folder> [character,character]     (from the game folder)
# Pictures of real conversations: the camera's view of the arcade with the screen over it.
set -e
mkdir -p "$1"
lune run tools/ui-preview/talk "$1" "$2"
node tools/ui-preview/world.mjs "$1/world.json" "$1/back"
node tools/ui-preview/render.mjs "$1/ui.json" "$1" "" "$1/back"
