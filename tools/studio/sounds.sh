#!/usr/bin/env bash
# Copies art/sounds/ and art/music/ into every Roblox Studio on this Windows computer, as
# content/sounds/smashatoy/, so Studio can play files that were never uploaded. Studio updates start a fresh folder: run it
# again. sync.sh runs it. To undo, delete the smashatoy folders.
#   bash tools/studio/sounds.sh [Studio's folder]
set -euo pipefail
cd "$(dirname "$0")/../.."

if [ $# -gt 0 ]; then
	studios=("$1")
else
	shopt -s nullglob
	base="${LOCALAPPDATA:-/nonexistent}"
	studios=("${base//\\//}"/Roblox/Versions/*/)
fi
copied=0
for studio in "${studios[@]}"; do
	studio="${studio%/}"
	# the player has folders like these too, and does not need them
	[ -d "$studio/content" ] && [ -e "$studio/RobloxStudioBeta.exe" ] || continue
	mkdir -p "$studio/content/sounds/smashatoy/music"
	cp art/sounds/*.ogg "$studio/content/sounds/smashatoy/"
	cp art/music/*.ogg "$studio/content/sounds/smashatoy/music/"
	echo "Sounds and music copied to $studio/content/sounds/smashatoy"
	copied=1
done
[ "$copied" = 1 ] || echo "No Roblox Studio folder found, so the new sounds will not play. Pass Studio's folder: bash tools/studio/sounds.sh <folder with RobloxStudioBeta.exe>"
