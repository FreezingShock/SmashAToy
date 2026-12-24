"""How many minutes of play a coin pack is worth on every machine. Reads Store.luau and plays the economy sim.

python3 design/pack_minutes.py
"""
import re, statistics as st
import economy_sim as sim

STORE = (sim.pathlib.Path(__file__).resolve().parent.parent / 'src/shared/Store.luau').read_text()
FROM, GROWTH = (float(re.search(rf'local {k} = ([\d.]+)', STORE).group(1)) for k in ('GROWS_FROM', 'GROWTH'))
SCALES = [float(x) for x in re.search(r'Store\.Scales = \{(.*?)\}', STORE).group(1).split(',')]
ITEMS = [(i, int(p), int(c)) for i, p, c in re.findall(r'id = "(\w+)", name = "[^"]*", about = "[^"]*", price = (\d+).*?contents = coins\((\d+)\)', STORE)]


def scale(earned):
    return max(s for s in SCALES if s <= 1 or earned >= FROM * s ** (1 / GROWTH))


runs = [sim.play(.08, seed) for seed in range(4)]
minutes = [st.mean(r[3][t][0] for r in runs) for t in range(7)]
coins = [st.mean(r[3][t][1] for r in runs) for t in range(7)]
print('machine  earned by its middle  grows  coins/min  minutes of play in ' + ', '.join(f'{i} ({p})' for i, p, _ in ITEMS))
before = 0
for t, name in enumerate(('Common', 'Uncommon', 'Rare', 'Epic', 'Legendary', 'Mythic', 'Divine')):
    middle, pace = before + coins[t] / 2, coins[t] / minutes[t]
    before += coins[t]
    s = scale(middle)
    print(f'{name:10}{middle:14,.0f}  x{s:<6g}{pace:10,.0f}  ' + '  '.join(f'{c * s / pace:6.1f}' for _, _, c in ITEMS))
# a bought Frenzy: swings come twice as fast, so smashing takes half the time. Weapons as a player has them there
for t in range(7):
    gear = dict(claw=t, bag=t, buyer=t, magnet=max(t, 3), core=t, frenzy=0, dps=sim.dps([max(3, t * 2 + 1)] * (t + 1)))
    faster = sim.ev(t, dict(gear, dps=gear['dps'] * 2), .08) / sim.ev(t, gear, .08)
    print(f'machine {t + 1}: a bought Frenzy pays x{faster:.2f} a minute')
