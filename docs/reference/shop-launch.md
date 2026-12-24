# Putting the Robux shop on sale

The steps on Roblox, and every pass and product with its text. How the shop works, and what must be true first: [shop](shop.md).

## Going on sale

Nate decides this step; prices and sales are on Nate's account.

1. Upload the sheets in `art/shop/sheets/` whose id in `StoreIds.sheets` is still 0 (7 to 9) and put the Image ids there.
2. Make each pass and product from the tables below, with the picture `art/shop/products/<id>.png`, and put its id in `StoreIds.luau`. Opt the quick buys out of [managed pricing](https://create.roblox.com/docs/production/monetization/managed-pricing), which new items join by themselves: it could make a pack dearer than its parts.
3. Members: a second product with the member price, id under `members`.
4. Gifts: one more product for each pass and product that is not a first-time deal or a party, at the normal price, named "Gift: ...", id under `gifts`. Until then FOR A FRIEND says "Not yet".
5. When everything under [Before it opens](shop.md#before-it-opens) is done and Nate says go, set `Store.Open` to true. "odds first" marks the items that make this necessary; "wait" items need their feature.
6. In a private test server, buy one pass and one product, send one gift to a second player, rejoin, and check both are still there.

### Passes

| Id | Name | Robux | Members | Description to paste | Can go on sale |
|---|---|---|---|---|---|
| `double_coins` | Double Coins | 249 |  | Every sale pays double, forever. | yes |
| `vip` | VIP Smasher | 199 |  | +25% on every sale, +25% on every hit and a golden Arcade sign. | yes |
| `titan_arms` | Titan Arms | 149 |  | Every hit breaks 50% more. | yes |
| `quick_fuse` | Quick Fuse | 79 |  | Big tools recharge 40% faster. | yes |
| `mega_magnet` | Mega Magnet | 79 |  | Pick up parts from three times as far. | yes |
| `confetti_smash` | Confetti Smash | 49 |  | Every toy you finish bursts into confetti. | yes |
| `rainbow_claw` | Rainbow Claw | 49 |  | Your claw changes color as it moves. | yes |
| `unlimited_bag` | Unlimited Bag | 349 |  | Your bag never fills up. | wait |
| `auto_smash` | Auto Smash | 199 |  | A little robot keeps hitting while you rest. | wait |
| `pocket_counter` | Pocket Counter | 299 |  | Sell your parts from anywhere. | wait |
| `twin_claw` | Twin Claw | 449 |  | Two claws, two toys, one play. | wait |
| `lucky_star` | Lucky Star | 299 |  | Better odds for traits and sizes, always shown. | wait |
| `crew_boss` | Crew Boss | 249 |  | Room for one more worker. | wait |
| `penthouse` | Penthouse | 349 |  | An extra floor for your Arcade. | wait |
| `jukebox` | Jukebox | 49 |  | Pick the music in your Arcade. | wait |
| `golden_tools` | Golden Tools | 149 |  | All your tools, in gold. | wait |
| `pet_pal` | Pet Pal | 249 |  | Two more pets can follow you. | wait |
| `toy_lab` | Toy Lab Pro | 299 |  | More blocks and colors in the toy maker. | wait |

### Products

Coin amounts are the smallest anyone gets: they grow with the player, and the first purchase of a pack is doubled. Say "at least" before the coins in every description.

| Id | Name | Robux | Members | Description to paste | Can go on sale |
|---|---|---|---|---|---|
| `confetti_pop` | Confetti Pop | 4 |  | 3 pops of confetti that everyone nearby sees. | yes |
| `loose_change` | Loose Change | 5 |  | 120 coins. | odds first |
| `fizz_sip` | Fizz Sip | 9 |  | 8 min of Double Fizz. | yes |
| `pepper_bite` | Pepper Bite | 9 |  | 8 min of Power Pepper. | yes |
| `smash_snack` | Smash Snack | 14 |  | 8 min of Double Fizz, 8 min of Power Pepper. | yes |
| `frenzy_now` | Frenzy Now | 15 |  | A 2 minute Frenzy: smash twice as fast, parts pay 50% more. | yes |
| `mini_nuke` | Mini Nuke | 19 |  | 3 Mini Nuke bombs. | yes |
| `boom_combo` | Boom Combo | 29 |  | 3 Mini Nuke bombs, a 2 minute Frenzy. | yes |
| `frenzy_three` | Frenzy Trio | 39 |  | 3 Frenzies of 2 minutes. | yes |
| `nuke_three` | Nuke Trio | 49 |  | 9 Mini Nuke bombs. | yes |
| `coins_0` | Handful of Coins | 25 |  | 750 coins. | odds first |
| `coins_1` | Pocket Change | 49 | 39 | 1,700 coins. | odds first |
| `coins_2` | Coin Jar | 99 | 79 | 4,000 coins. | odds first |
| `coins_3` | Coin Bucket | 199 |  | 10,000 coins. | odds first |
| `coins_4` | Greedy Chest | 399 |  | 25,000 coins. | odds first |
| `coins_5` | Coin Vault | 799 |  | 60,000 coins. | odds first |
| `coins_6` | Coin Truck | 1499 |  | 130,000 coins. | odds first |
| `boost_double` | Double Fizz | 29 | 22 | 30 min of Double Fizz. | yes |
| `boost_power` | Power Pepper | 29 | 22 | 30 min of Power Pepper. | yes |
| `boost_party` | Block Party | 99 |  | 30 min of Double Fizz for everyone. | yes |
| `boost_luck` | Lucky Potion | 59 | 45 | 30 min of double luck: 19.0% of new toys have a trait, not 9.5%. Every chance is under ODDS in PRIZES. | odds first |
| `boost_buffet` | Boost Buffet | 99 |  | 1 hour of Double Fizz, 1 hour of Power Pepper, 30 min of Lucky Potion. | odds first |
| `gadget_crate` | Gadget Crate | 99 |  | Buzz Saw, Zap Rod, 30 min of Power Pepper, a 2 minute Frenzy. | yes |
| `arcade_starter` | Arcade Starter | 99 |  | Slugger Bat, Marble Blaster, 3,500 coins, 30 min of Double Fizz. | odds first |
| `boom_box` | Boom Box | 199 |  | Boom Bundle, Pocket Rocket, 7,500 coins, 3 Mini Nuke bombs. | odds first |
| `big_bang` | Big Bang | 399 |  | Mini Nuke, 20,000 coins, 1 hour of Power Pepper, 3 Frenzies of 2 minutes. | odds first |
| `arcade_mogul` | Arcade Mogul | 799 |  | Zap Rod, Pocket Rocket, Mini Nuke, 50,000 coins, 2 hours of Double Fizz, 2 hours of Power Pepper. | odds first |
| `first_smash` | First Smash Kit | 25 | 19 | Pogo Driller, 1,500 coins, 30 min of Double Fizz. | odds first |
| `first_warmup` | Warm-Up Toast | 15 | 11 | 1 hour of Double Fizz. | yes |
| `first_boom` | First Boom Kit | 79 | 59 | Boom Bundle, 3,000 coins. | hidden |
| `hot_double` | Double Feature | 79 | 59 | 2 hours of Double Fizz. | yes |
| `hot_bucket` | Bucket Splash | 99 |  | 10,000 coins. | odds first |
| `hot_power` | Power Hour and a Half | 59 | 45 | 1 h 30 min of Power Pepper. | yes |
| `hot_vault` | Vault Day | 399 |  | 60,000 coins. | odds first |
| `hot_luck` | Clover Patch | 89 | 69 | 1 hour of Lucky Potion. | odds first |
| `hot_boom_box` | Boom Box, Extra Hot | 149 |  | Boom Bundle, Pocket Rocket, 7,500 coins, 3 Mini Nuke bombs. | odds first |
| `hot_combo` | Combo Meal | 79 | 59 | 1 hour of Double Fizz, 1 hour of Power Pepper. | yes |
| `hot_party` | Party All Night | 149 |  | 1 hour of Double Fizz for everyone. | yes |
