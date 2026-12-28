#!/usr/bin/env python3
"""python3 tools/tycoon/sound.py <films folder> [clip ...]
Lays the game's own sounds under the films of film.mjs, from the moments each film wrote down.
Writes <clip>.sound.mp4. Needs numpy and ffmpeg."""
import glob, json, os, subprocess, sys
import numpy as np

RATE = 44100
# moment -> sound file, loudness, pitch
USE = {
    'offer': ('prompt_B', .5, 1), 'press': ('button_B', .95, .8), 'open': ('up_crumble_B', .55, 1.1), 'coin': ('coin_tick_B', .4, 1),
    'tick': ('up_cubes_B', .2, 1), 'pour': ('squeak_B', .16, 1.3), 'hang': ('reveal_land_C', .4, 1), 'lower': ('claw_touch_B', .5, 1),
    'hop': ('pickup_B', .5, 1), 'peg': ('coin_tick_B', .13, 1.5), 'pop': ('pickup_B', .12, 1.2), 'lights': ('up_built_C', .8, 1),
    'done': ('up_cheer_C', .4, 1), 'script-toy': ('reveal_land_C', .8, .8), 'grow': ('pickup_B', .4, 1),
}
loaded = {}


def sound(name, pitch):
    if (name, pitch) not in loaded:
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'art/sounds/{name}.ogg', '-af', f'asetrate={int(RATE * pitch)},aresample={RATE}' if pitch != 1 else 'anull',
                              '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        loaded[name, pitch] = np.frombuffer(raw, np.float32)
    return loaded[name, pitch]


folder = sys.argv[1]
for path in [f'{folder}/{n}.json' for n in sys.argv[2:]] or sorted(glob.glob(f'{folder}/*.json')):
    film = json.load(open(path))
    track = np.zeros(int((film['seconds'] + 1) * RATE), np.float32)
    last = {}
    for e in film['log']:
        if e['name'] not in USE:
            continue
        name, loud, pitch = USE[e['name']]
        gap = {'tick': .075, 'coin': .035, 'peg': .05, 'pour': .06, 'pop': .06}.get(e['name'], 0)
        if e['t'] - last.get(e['name'], -9) < gap:
            continue
        last[e['name']] = e['t']
        if e['name'] == 'tick':  # the clicks climb as the thing fills up
            pitch = round(.85 + .75 * e['share'], 1)
            loud *= min(1.5, .7 + e['n'] / 20)
        s, at = sound(name, pitch) * loud, int(e['t'] * RATE)
        s = s[:len(track) - at]
        track[at:at + len(s)] += s
    track = np.tanh(track * .9)
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', path[:-5] + '.mp4', '-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-i', '-', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '128k',
                    '-t', str(film['seconds']), '-movflags', '+faststart', path[:-5] + '.sound.mp4'], input=track.tobytes(), check=True)
    print(os.path.basename(path)[:-5], round(float(np.abs(track).max()), 2))
