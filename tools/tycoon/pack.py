#!/usr/bin/env python3
"""python3 tools/tycoon/pack.py <folder of export.luau> <prices json of sign.luau> <out.json>
Joins the Arcade's parts, the drawn signs and billboards and the shop list into the one file the
mockup page and the films read. Needs Pillow."""
import base64, io, json, os, re, sys
from PIL import Image

src, prices, out = sys.argv[1:4]
room = json.load(open(f'{src}/room.json'))
things = json.load(open(prices))


def picture(path, wide):
    im = Image.open(path).convert('RGBA')
    if im.width > wide:
        im = im.resize((wide, max(1, round(im.height * wide / im.width))), Image.LANCZOS)
    f = io.BytesIO()
    im.save(f, 'WEBP', quality=82)
    return 'data:image/webp;base64,' + base64.b64encode(f.getvalue()).decode()


def quat(m):
    """row-major 3x3 -> x y z w"""
    a, b, c, d, e, f, g, h, i = m
    t = a + e + i
    if t > 0:
        s = (t + 1) ** 0.5 * 2
        q = [(h - f) / s, (c - g) / s, (d - b) / s, s / 4]
    elif a > e and a > i:
        s = max(1e-9, 1 + a - e - i) ** 0.5 * 2
        q = [s / 4, (b + d) / s, (c + g) / s, (h - f) / s]
    elif e > i:
        s = max(1e-9, 1 + e - a - i) ** 0.5 * 2
        q = [(b + d) / s, s / 4, (f + h) / s, (c - g) / s]
    else:
        s = max(1e-9, 1 + i - a - e) ** 0.5 * 2
        q = [(c + g) / s, (f + h) / s, s / 4, (d - b) / s]
    return [round(v, 4) for v in q]


SHAPES = {'Cylinder': 1, 'Ball': 2, 'Wedge': 3, 'Sphere': 2, 'Head': 4}
MATS = {}
names = {}


def unit(thing, p):
    """a part that arrives as one with others instead of cube by cube: how, and with whom"""
    g, path, y = p.get('g') or '', p.get('path', ''), p['cf'][1]
    if path.startswith(('ClawToys', 'DropToys')):
        return 'pour:' + path
    if path.startswith('CollectionView/Stand'):
        return 'pop:' + path
    if path.startswith('CollectionView'):
        return 'pop:page'
    if path.startswith('ZoneClaw') or path.startswith('LineClaws'):
        return 'lower:claw'
    if p.get('who'):
        return 'hop:' + p['who']
    if g in ('MachineSign', 'workbench', 'bags', 'workers'):
        return 'hang:' + g
    if thing == 'pad' and y > 15:
        return 'hang:banner'
    if thing == 'claw' and g == 'Claw':
        return 'lower:claw'
    if thing == 'drop' and g == 'Pegs':
        return 'peg:%d' % p['i']
    if thing == 'cannon' and g == 'Barrel':
        return 'hang:barrel'
    if thing == 'rebirth' and g == 'Star':
        return 'hang:star'
    if thing == 'chute' and g == 'Slats':
        return 'peg:%d' % p['i']
    if thing in ('plants',):
        return 'grow:%s:%d' % (g, round(p['cf'][0] / 7))
    return None


def part(thing, p):
    cf = p['cf']
    row = [round(v, 3) for v in cf[:3]] + quat(cf[3:]) + [round(v, 3) for v in p['size']]
    row.append(p['color'][0] << 16 | p['color'][1] << 8 | p['color'][2])
    row.append(MATS.setdefault(p.get('m') or 'SmoothPlastic', len(MATS)))
    row.append(SHAPES.get(p.get('s'), 0))
    row.append(p.get('t', 0))
    row.append(unit(thing, p) or 0)
    return row


def sign(s):
    names[s['picture']] = 1
    return [[round(v, 3) for v in s['cf'][:3]] + quat(s['cf'][3:]), [round(v, 3) for v in s['size']], s['face'], s['picture']]


groups = {k: {'parts': list(v['parts']), 'signs': v['signs'] or []} for k, v in room.items()}
decor, stage, extra = groups.pop('decor'), groups.pop('stage'), groups.pop('extra')
groups['plants'] = {'parts': [p for p in decor['parts'] if p.get('g') in ('plant_cactus', 'rug_small')], 'signs': []}
groups['art'] = {'parts': [p for p in decor['parts'] if p.get('g') not in ('plant_cactus', 'rug_small')], 'signs': []}
groups['arch'] = {'parts': [p for p in stage['parts'] if p['n'] == 'Arch'], 'signs': stage['signs']}
groups['trim'] = {'parts': [p for p in stage['parts'] if p['n'] == 'WallTrim' or (p['n'] == 'Decor' and (p.get('m') == 'Neon' or p['cf'][0] > 40))], 'signs': []}
for p in extra['parts']:
    path = p['path']
    to = {'ClawToys': 'claw', 'DropToys': 'drop', 'CollectionView': 'shelves', 'LineClaws': 'rail'}.get(path.split('/')[0])
    if path.startswith('ZoneClaw'):
        to = 'zone%d' % (1 + min(3, max(0, int((p['cf'][0] + 34) // 14))))
    if to:
        groups[to]['parts'].append(p)
own = {tuple(x['cf'][:3]) for x in groups['rebirth']['signs']}  # the gate stands on the pad's model
groups['pad']['signs'] = [x for x in groups['pad']['signs'] if tuple(x['cf'][:3]) not in own]
toy = groups.pop('toy')
roof = [p for p in groups['room']['parts'] if p.get('roof')]
data = {'things': things, 'groups': {}, 'toy': [part('toy', p) for p in toy['parts']]}
for k, g in groups.items():
    for i, p in enumerate(g['parts']):
        p['i'] = i
    data['groups'][k] = {'parts': [part(k, p) for p in g['parts']], 'signs': [sign(s) for s in g['signs']]}
data['groups']['roof'] = {'parts': [part('roof', p) for p in roof], 'signs': []}
flat = [p for p in groups['room']['parts'] if not p.get('roof')]
data['groups']['front'] = {'parts': [part('room', p) for p in flat if p['cf'][2] > 47.2], 'signs': data['groups']['room']['signs']}
data['groups']['room'] = {'parts': [part('room', p) for p in flat if p['cf'][2] <= 47.2], 'signs': []}
data['mats'] = [m for m, _ in sorted(MATS.items(), key=lambda kv: kv[1])]
data['pictures'] = {n: picture(f'{src}/signs/{n}.png', 900) for n in names if os.path.exists(f'{src}/signs/{n}.png')}
data['cards'] = {f[:-4]: picture(f'{src}/cards/{f}', 712) for f in sorted(os.listdir(f'{src}/cards')) if f.endswith('.png')}
art = open('src/shared/BuildIcons.luau').read()
data['caps'] = {k: re.findall(r'"([.#]+)"', v) for k, v in re.findall(r'\n\t(\w+) = \{(.*?)\n\t\}', art, re.S)}
coin = Image.open('art/icons/png/coin.png') if os.path.exists('art/icons/png/coin.png') else Image.open('/mnt/project-files/art/icons/png/coin.png')
coin = coin.convert('RGBA').resize((128, 128), Image.LANCZOS)
f = io.BytesIO(); coin.save(f, 'WEBP', quality=90)
data['coin'] = 'data:image/webp;base64,' + base64.b64encode(f.getvalue()).decode()
json.dump(data, open(out, 'w'), separators=(',', ':'))
print({k: len(g['parts']) for k, g in data['groups'].items()}, os.path.getsize(out) // 1024, 'KB')
