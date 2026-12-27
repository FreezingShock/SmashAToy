#!/usr/bin/env python3
"""Compare every id in src/shared/StoreIds.luau with what Roblox really has: python3 tools/shop_check.py

Only reads Roblox's public pages, no key needed. Prints each item that differs in name, price or text from
docs/reference/shop-launch.md, which passes are on sale, and which planned items have no id yet."""
import json
import re
import subprocess
import time

API = "https://apis.roblox.com/"
PASS = API + "game-passes/v1/game-passes/{}/product-info"
PRODUCT = API + "developer-products/v1/developer-products/{}/details"

plan = {}
for line in open("docs/reference/shop-launch.md", encoding="utf-8"):
    cells = [c.strip() for c in line.strip().strip("|").split("|")]
    if len(cells) == 5 and cells[0].startswith("`"):
        plan[cells[0].strip("`")] = {"name": cells[1], "price": int(cells[2]), "text": cells[3], "make": cells[4] == "yes"}

groups, group = {}, None
for line in open("src/shared/StoreIds.luau", encoding="utf-8"):
    if start := re.match(r"\t(passes|products|gifts) = \{", line):
        group = groups.setdefault(start[1], {})
    elif line.startswith("\t}"):
        group = None
    elif group is not None and (item := re.match(r"\t\t(\w+) = (\d+),", line)):
        group[item[1]] = int(item[2])


def ask(url):
    for _ in range(6):
        out = subprocess.run(["curl", "-sS", url], capture_output=True, text=True).stdout
        try:
            answer = json.loads(out)
        except ValueError:
            answer = {}
        if "Name" in answer:
            return answer
        time.sleep(4)  # Roblox limits how fast it answers
    return None


same = 0
for group, ids in groups.items():
    for item, real in ids.items():
        want = plan[item]
        if real == 0:
            if want["make"] and group != "gifts":
                print(f"no id yet   {group}.{item}")
            continue
        has = ask((PASS if group == "passes" else PRODUCT).format(real))
        if not has:
            print(f"NO ANSWER   {group}.{item} {real}")
            continue
        name = ("Gift: " if group == "gifts" else "") + want["name"]
        price = want["price"]
        wrong = []
        if has["Name"].strip() != name:
            wrong.append(f"name is {has['Name']!r}, planned {name!r}")
        if has["PriceInRobux"] not in (price, None):
            wrong.append(f"price is {has['PriceInRobux']}, planned {price}")
        if group != "gifts" and (has["Description"] or "").strip() != want["text"]:
            wrong.append(f"text is {has['Description']!r}")
        if group == "passes" and has["IsForSale"]:
            wrong.append(f"on sale for {has['PriceInRobux']}")
        elif group != "passes" and not has["IsForSale"]:
            wrong.append("not for sale")
        same += not wrong
        for what in wrong:
            print(f"look        {group}.{item}: {what}")
print(f"{same} items are as planned")
