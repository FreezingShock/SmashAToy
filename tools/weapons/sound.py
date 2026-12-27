"""Lays the sounds of a weapon film over it: python3 sound.py <heard.json> <film.mp4> <out.mp4>

heard.json is what film.luau writes with SOUNDS set: [seconds, address, speed, volume] for each sound.
Only the files in art/sounds can be heard; Roblox's built-in clips are left out. A preview: Roblox
mixes and places sound its own way.
"""
import json
import pathlib
import subprocess
import sys

heard, film, out = sys.argv[1:4]
folder = pathlib.Path(__file__).resolve().parents[2] / "art" / "sounds"
inputs, chains = [], []
for at, address, speed, volume in json.load(open(heard)):
    file = folder / address.rsplit("/", 1)[-1]
    if not file.is_file():
        continue
    n = len(chains) + 1
    inputs += ["-i", str(file)]
    # a playback speed changes pitch and length together, as in Roblox
    chains.append(
        f"[{n}:a]aresample=48000,asetrate={round(48000 * speed)},aresample=48000,"
        f"volume={volume * 0.6:.3f},adelay={round(at * 1000)}:all=1[s{n}]"
    )
if not chains:
    sys.exit("nothing to hear")
mix = "".join(f"[s{n}]" for n in range(1, len(chains) + 1))
graph = ";".join(chains) + f";{mix}amix=inputs={len(chains)}:normalize=0,alimiter=limit=0.95,apad[a]"
subprocess.run(
    ["ffmpeg", "-y", "-loglevel", "error", "-i", film, *inputs, "-filter_complex", graph,
     "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-shortest", out],
    check=True,
)
