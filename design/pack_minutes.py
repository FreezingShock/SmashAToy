"""What each deal's coins are on every claw machine. Reads Store.luau and Economy.luau.

python3 design/pack_minutes.py
"""
import pathlib, re

SHARED = pathlib.Path(__file__).resolve().parent.parent / 'src/shared'
STORE = (SHARED / 'Store.luau').read_text()
INCOME = [int(x) for x in re.search(r'Economy\.Income = \{(.*?)\}', (SHARED / 'Economy.luau').read_text()).group(1).split(',')]
RARITIES = ('Common', 'Uncommon', 'Rare', 'Epic', 'Legendary', 'Mythic', 'Divine')
ITEMS = []
for entry in re.split(r'(?=\{ id = ")', STORE):
    head = re.match(r'\{ id = "(\w+)".*?price = (\d+)', entry, re.S)
    coins = re.search(r'(?:coins\(|income = )([\d.]+)', entry)
    if head and coins:
        ITEMS.append((head[1], head[2], coins[1]))


def price(income, minutes):  # Economy.price
    coins = income * minutes
    step = max(5, 10 ** (len(str(int(coins))) - 2))
    return int(coins / step + 0.5) * step


print(f"{'deal':16}{'Robux':>6}{'minutes':>8}" + ''.join(f'{r:>13}' for r in RARITIES))
for item, robux, minutes in ITEMS:
    print(f'{item:16}{robux:>6}{float(minutes):>8g}' + ''.join(f'{price(i, float(minutes)):>13,}' for i in INCOME))
