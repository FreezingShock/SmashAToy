#!/usr/bin/env python3
"""python3 tools/tycoon/site.py <data.json> <films folder> <cards folder> <out folder> <three version>
Puts the mockup page together: page, scripts, data, films with a still each, and the billboard states."""
import json, os, shutil, subprocess, sys
from PIL import Image
data, films, cards, out, three = sys.argv[1:6]
here = os.path.dirname(os.path.abspath(__file__))
for d in ('films', 'cards'):
    os.makedirs(f'{out}/{d}', exist_ok=True)
steps = [[t['name'], t['price']] for t in json.load(open(data))['things']]
page = open(f'{here}/index.html').read().replace('three@THREE', f'three@{three}').replace('list=STEPS', 'list=' + json.dumps(steps))
open(f'{out}/index.html', 'w').write(page)
shutil.copy(data, f'{out}/data.json')
for f in ('app.js', 'engine.js'):
    shutil.copy(f'{here}/{f}', out)
AT = {'press': 2.05, 'styles': .5, 'all': 22, 'arrive': 3}
for f in sorted(os.listdir(films)):
    if f.endswith('.sound.mp4'):
        n = f[:-10]
        shutil.copy(f'{films}/{f}', f'{out}/films/{n}.mp4')
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-ss', str(AT.get(n, 3.1)), '-i', f'{films}/{f}', '-frames:v', '1', '-vf', 'scale=960:-1', '-q:v', '4', f'{out}/films/{n}.jpg'], check=True)
for i in ('1_ready', '2_short', '3_locked', '4_free', '5_built'):
    Image.open(f'{cards}/state_{i}.png').save(f'{out}/cards/state_{i}.webp', quality=88)
