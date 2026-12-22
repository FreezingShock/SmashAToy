# Robux shop

What it sells, the rules it follows, and how to put something on sale. Catalog: `src/shared/Store.luau`. Roblox ids: `src/shared/StoreIds.luau`. Looks: [shop-art](shop-art.md).

Nothing is on sale yet (`Store.Open` is false). The window says OPENING SOON, and an item with id 0 shows COMING SOON and cannot be bought. In a Studio play test, finished items with id 0 can be "bought" for free to try them.

## Sections

| Section | What | Rule |
|---|---|---|
| Deals | Two hot deals a week, first-time deals, the member banner | Hot deals change Monday 15:00 UTC; each returns after three weeks away. First-time deals are one per player and have no timer |
| Passes | Bought once | `soon = true` until the feature exists |
| Bundles | Tools, coins and boosts together | "Bought separately" only when every part really is sold alone |
| Boosts | Timed perks | Time runs only while playing |
| Coins | Coin packs | The first purchase of each pack is doubled |

What coins buy is a separate menu, UPGRADES (Nate, 2026-12-22): weapons, gear and workers in `src/client/Upgrades.luau`. Tiles on the left, the chosen thing on a podium (`UpgradeStage.luau`), its next level and price on the right. A level sends a ripple of cubes up it; a tier takes it apart and rebuilds it with the claw machine's own shift (`ClawMorph`). The screen compares each state from the server with the last one to know what to play. Add a section to `Upgrades.Sections`; a new weapon needs nothing here, new gear needs a model in `src/shared/Models/GearModels.luau` and a line in `GEAR`. Neither menu links to the other. The counters, the upgrades sign, the characters and the book all open UPGRADES.

## How a purchase works

1. The client sends `buyRobux` with an item id. `src/server/Checkout.luau` checks `Store.status` and opens Roblox's own window.
2. Products are given in `ProcessReceipt`, never in a "prompt finished" event. The receipt id is saved with the goods, and Roblox hears PurchaseGranted only after the save worked.
3. Passes are given only when `UserOwnsGamePassAsync` says so, on joining and after a purchase.
4. An owned tool in a bundle turns into Double Fizz time. The card says so before paying.

Perks are added up in `Store.perk`: `sell`, `power`, `recharge`, `reach`, `sign`. New payments must use `saleBonus(session)` in `src/server/init.server.luau`, not `toyBonus`.

## Roblox rules (checked 2026-12-22, check again before selling)

- **Coins count as a paid random item**, because claw plays cost coins and give a random toy ([rules](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items)). Before a play costs coins, every outcome must be shown with its percentage, adding up to 100%. Players with `ArePaidRandomItemsRestricted` must not get them; the shop hides everything with coins for them. Nothing sells while `Store.Open` is false: Nate chose to open the whole shop at once.
- Double Coins and Double Fizz raise coins earned by playing. The rules do not name that case. Showing the full odds first settles it either way.
- **Deals must be real** ([rules](https://en.help.roblox.com/hc/en-us/articles/47965051378324-Presenting-Experience-Items-and-Subscriptions)): no timer that restarts for the same offer, no made-up "before" price, and say how long it lasts. Every hot deal's items sell at their normal price all year.
- **Member price.** [Roblox Plus](https://create.roblox.com/docs/en-us/production/monetization/roblox-plus) replaced new Premium sign-ups in 2026. Roblox itself takes 10 to 20% off passes and products for Plus members. Our member price on cheap items comes on top: a product has one price, so each needs a second, cheaper product, listed under `members`. Passes cannot have one.
- Prices on screen come from Roblox (`GetProductInfoAsync`), since they differ per player. The prices in `Store.luau` are only the plan.
- Keep first-time deals, hot deals and member products **unlisted**: a [listed product](https://create.roblox.com/docs/en-us/production/monetization/developer-products) can be bought outside the game, past these checks.

## Adding an item

1. Add it to `Store.luau`, and its id with 0 to `StoreIds.luau` (also under `members` if it has a member price).
2. Draw it: a scene in `art/shop/deals.py`, then `python3 art/shop/build.py`.
3. Run `lune run tests/shop`. It fails on a missing picture, id, icon or a fake saving.

To finish a coming soon pass: build the feature, give it a `perk` (or read `session.passes`), remove `soon`.

## Before it opens

Checked against [Roblox's odds rules](https://create.roblox.com/docs/en-us/production/monetization/paid-random-items) on 2026-12-22.

| Must be true | State |
|---|---|
| Every toy, trait and size has its percentage on show before a play is paid for | Built: PRIZES, ODDS button (`src/shared/Odds.luau`). Not seen in Studio |
| Every way to pay for a play goes through that screen | Yes |
| Rounded chances keep four more decimals than their first digit that is not zero (1.66667%, not 1.667%), and a line says they are rounded | Built: use `Odds.text()` and `Odds.Note` for any other chance shown |
| Anything else random that changes a toy's worth, such as gold cards, has its own chances listed | Waits for that feature |
| Lucky Fizz and Lucky Star: the odds list shows the raised chances while they are active | Both stay `soon` until `Odds.traits()` and `Odds.sizes()` do |
| A test purchase works in Studio | Not done |

## Going on sale

Nate decides this step; prices and sales are on Nate's account.

1. Upload `art/shop/sheets/shop_1.png` to `shop_6.png` and put the Image ids in `StoreIds.sheets`.
2. Make each pass and product from the tables below, with the picture `art/shop/products/<id>.png`, and put its id in `StoreIds.luau`.
3. Members: a second product with the member price, id under `members`.
4. When everything under "Before it opens" is done and Nate says go, set `Store.Open` to true. "odds first" marks the items that make this necessary; "wait" items need their feature.
5. In a private test server, buy one pass and one product, rejoin, and check both are still there.

### Passes

| Id | Name | Robux | Members | Description to paste | Can go on sale |
|---|---|---|---|---|---|
| `double_coins` | Double Coins | 399 |  | Every sale pays double, forever. | yes |
| `vip` | VIP Smasher | 249 |  | +25% on every sale and a golden room sign. | yes |
| `titan_arms` | Titan Arms | 299 |  | Every hit breaks 50% more. | yes |
| `quick_fuse` | Quick Fuse | 199 |  | Big tools recharge 40% faster. | yes |
| `mega_magnet` | Mega Magnet | 149 |  | Pick up parts from three times as far. | yes |
| `unlimited_bag` | Unlimited Bag | 499 |  | Your bag never fills up. | wait |
| `auto_smash` | Auto Smash | 349 |  | A little robot keeps hitting while you rest. | wait |
| `pocket_counter` | Pocket Counter | 299 |  | Sell your parts from anywhere. | wait |
| `twin_claw` | Twin Claw | 449 |  | Two claws, two toys, one play. | wait |
| `lucky_star` | Lucky Star | 299 |  | Better odds for traits and sizes, always shown. | wait |
| `crew_boss` | Crew Boss | 249 |  | Room for one more worker. | wait |
| `penthouse` | Penthouse | 349 |  | An extra floor for your room. | wait |
| `jukebox` | Jukebox | 99 |  | Pick the music in your room. | wait |
| `golden_tools` | Golden Tools | 149 |  | All your tools, in gold. | wait |
| `pet_pal` | Pet Pal | 249 |  | Two more pets can follow you. | wait |
| `toy_lab` | Toy Lab Pro | 299 |  | More blocks and colors in the toy maker. | wait |

### Products

Coin amounts are the normal ones; the first purchase of a pack is doubled.

| Id | Name | Robux | Members | Description to paste | Can go on sale |
|---|---|---|---|---|---|
| `coins_1` | Pocket Change | 49 | 39 | 1,500 coins. | odds first |
| `coins_2` | Coin Jar | 99 | 79 | 3,500 coins. | odds first |
| `coins_3` | Coin Bucket | 199 |  | 8,500 coins. | odds first |
| `coins_4` | Greedy Chest | 399 |  | 20,000 coins. | odds first |
| `coins_5` | Coin Vault | 799 |  | 45,000 coins. | odds first |
| `coins_6` | Coin Truck | 1499 |  | 100,000 coins. | odds first |
| `boost_double` | Double Fizz | 39 | 29 | 30 min of Double Fizz. | yes |
| `boost_power` | Power Pepper | 39 | 29 | 30 min of Power Pepper. | yes |
| `boost_quick` | Zoom Shoes | 29 | 22 | 30 min of Zoom Shoes. | yes |
| `boost_party` | Block Party | 149 |  | 20 min of Double Fizz for everyone. | yes |
| `boost_luck` | Lucky Fizz | 49 | 39 | 30 min of Lucky Fizz. | wait |
| `boost_buffet` | Boost Buffet | 149 |  | 1 hour of Double Fizz, 1 hour of Power Pepper, 1 hour of Zoom Shoes. | yes |
| `gadget_crate` | Gadget Crate | 199 |  | Buzz Saw, Zap Rod, 1 hour of Zoom Shoes. | yes |
| `arcade_starter` | Arcade Starter | 149 |  | Slugger Bat, 4,000 coins, 30 min of Double Fizz. | odds first |
| `boom_box` | Boom Box | 249 |  | Boom Bundle, Pocket Rocket, 5,000 coins. | odds first |
| `big_bang` | Big Bang | 449 |  | Mini Nuke, 15,000 coins, 1 hour of Power Pepper. | odds first |
| `arcade_mogul` | Arcade Mogul | 999 |  | Zap Rod, Pocket Rocket, Mini Nuke, 50,000 coins, 2 hours of Double Fizz. | odds first |
| `first_smash` | First Smash Kit | 25 | 19 | Noodle Nunchucks, 1,000 coins, 30 min of Double Fizz. | odds first |
| `first_warmup` | Warm-Up Toast | 15 | 11 | 1 hour of Double Fizz. | yes |
| `first_boom` | First Boom Kit | 79 | 59 | Boom Bundle, 3,000 coins. | odds first |
| `hot_double` | Double Feature | 99 | 79 | 2 hours of Double Fizz. | yes |
| `hot_bucket` | Bucket Splash | 149 |  | 8,500 coins. | odds first |
| `hot_power` | Power Hour and a Half | 79 | 59 | 1 h 30 min of Power Pepper. | yes |
| `hot_vault` | Vault Day | 599 |  | 45,000 coins. | odds first |
| `hot_quick` | Sneaker Drop | 79 | 59 | 2 hours of Zoom Shoes. | yes |
| `hot_boom_box` | Boom Box, Extra Hot | 179 |  | Boom Bundle, Pocket Rocket, 5,000 coins. | odds first |
| `hot_combo` | Combo Meal | 99 | 79 | 1 hour of Double Fizz, 1 hour of Power Pepper. | yes |
| `hot_party` | Party All Night | 199 |  | 40 min of Double Fizz for everyone. | yes |
