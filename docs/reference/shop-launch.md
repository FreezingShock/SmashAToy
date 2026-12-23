# Putting the Robux shop on sale

The steps on Roblox, and every pass and product with its text. How the shop works, and what must be true first: [shop](shop.md).

## Going on sale

Nate decides this step; prices and sales are on Nate's account.

1. Upload `art/shop/sheets/shop_1.png` to `shop_6.png` and put the Image ids in `StoreIds.sheets`.
2. Make each pass and product from the tables below, with the picture `art/shop/products/<id>.png`, and put its id in `StoreIds.luau`.
3. Members: a second product with the member price, id under `members`.
4. Gifts: one more product for each pass and product that is not a first-time deal or a party, at the normal price, named "Gift: ...", id under `gifts`. Until then FOR A FRIEND says "Not yet".
5. When everything under [Before it opens](shop.md#before-it-opens) is done and Nate says go, set `Store.Open` to true. "odds first" marks the items that make this necessary; "wait" items need their feature.
6. In a private test server, buy one pass and one product, send one gift to a second player, rejoin, and check both are still there.

### Passes

| Id | Name | Robux | Members | Description to paste | Can go on sale |
|---|---|---|---|---|---|
| `double_coins` | Double Coins | 399 |  | Every sale pays double, forever. | yes |
| `vip` | VIP Smasher | 249 |  | +25% on every sale and a golden Arcade sign. | yes |
| `titan_arms` | Titan Arms | 299 |  | Every hit breaks 50% more. | yes |
| `quick_fuse` | Quick Fuse | 199 |  | Big tools recharge 40% faster. | yes |
| `mega_magnet` | Mega Magnet | 149 |  | Pick up parts from three times as far. | yes |
| `unlimited_bag` | Unlimited Bag | 499 |  | Your bag never fills up. | wait |
| `auto_smash` | Auto Smash | 349 |  | A little robot keeps hitting while you rest. | wait |
| `pocket_counter` | Pocket Counter | 299 |  | Sell your parts from anywhere. | wait |
| `twin_claw` | Twin Claw | 449 |  | Two claws, two toys, one play. | wait |
| `lucky_star` | Lucky Star | 299 |  | Better odds for traits and sizes, always shown. | wait |
| `crew_boss` | Crew Boss | 249 |  | Room for one more worker. | wait |
| `penthouse` | Penthouse | 349 |  | An extra floor for your Arcade. | wait |
| `jukebox` | Jukebox | 99 |  | Pick the music in your Arcade. | wait |
| `golden_tools` | Golden Tools | 149 |  | All your tools, in gold. | wait |
| `pet_pal` | Pet Pal | 249 |  | Two more pets can follow you. | wait |
| `toy_lab` | Toy Lab Pro | 299 |  | More blocks and colors in the toy maker. | wait |

### Products

Coin amounts are the smallest anyone gets: they grow with the player, and the first purchase of a pack is doubled. Say "at least" before the coins in every description.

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
