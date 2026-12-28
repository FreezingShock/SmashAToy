#!/usr/bin/env bash
# Lays what `stands <out> prompts` wrote (under.json, over.json) over its pictures f-000.jpg and on: <out>/cards/<name>.jpg.
#   bash tools/ui-preview/over.sh <out>
cd "$(dirname "$0")/../.." || exit 1
out=$1
mkdir -p "$out/a" "$out/b" "$out/cards"
i=0
while read -r name; do
	cp "$out/f-$(printf %03d $i).jpg" "$out/a/$name.jpg"
	i=$((i + 1))
done <"$out/order.txt"
if [ -e "$out/a/f000.jpg" ]; then # a film
	node tools/ui-preview/render.mjs "$out/under.json" "$out/b" "" "$out/a" 1 || exit 1
	exec ffmpeg -y -loglevel error -framerate 24 -i "$out/b/f%03d.png" -pix_fmt yuv420p -crf 18 "$out/cards.mp4"
fi
node tools/ui-preview/render.mjs "$out/under.json" "$out/b" "" "$out/a" || exit 1
for f in "$out"/b/*.png; do convert "$f" -quality 95 "${f%.png}.jpg"; done
node tools/ui-preview/render.mjs "$out/over.json" "$out/cards" "" "$out/b" || exit 1
for f in "$out"/cards/*.png; do convert "$f" -quality 92 "${f%.png}.jpg" && rm "$f"; done
