# Putting the Robux shop on sale

The steps on Roblox, and every pass and product with its text. How the shop works, and what must be true first: [shop](shop.md).

## Going on sale

Nate decides this step; prices and sales are on Nate's account.

Roblox's rules below were read on 2026-12-24: [passes](https://create.roblox.com/docs/production/monetization/passes), [developer products](https://create.roblox.com/docs/production/monetization/developer-products), [its Shop](https://create.roblox.com/docs/production/monetization/shop).

1. Upload any new sheet in `art/shop/sheets/` and put its Image id in `StoreIds.sheets`. All nine are up since 2026-12-24.
2. Make each pass and product marked "yes" below, with the picture `art/shop/products/<id>.png` (512 x 512, the largest Roblox takes; it is cut to a circle), and put its id in `StoreIds.luau`. Done 2026-12-24 for all but the three with Lucky Potion time; `python3 tools/shop_check.py` compares them with Roblox.
   - **Passes stay off sale until launch.** Roblox always lists a pass in its own shop, so one on sale can be bought while ours is closed.
   - **Products stay unlisted** (Monetization, Shop, Item catalog, Hide from Shop). Our shop still sells them; a listed one can be bought past our checks.
   - **Managed pricing off** for each item. New ones [join by themselves](https://create.roblox.com/docs/production/monetization/managed-pricing), and it could make a pack dearer than its parts.
3. Nothing extra for members: Roblox takes its Plus discount off by itself, and the shop shows that price.
4. Gifts are parked. When they come back: one more product for each pass and product that is not a first-time deal, a party or a charge, at the normal price, named "Gift: ...", id under `gifts`.
5. When everything under [Before it opens](shop.md#before-it-opens) is done and Nate says go: answer the questionnaire again, publish a build with `Store.Open` true, then put the seven passes on sale: [Creations](https://create.roblox.com/dashboard/creations), the game, Monetization, Passes, open one, Sales, turn on "Item for Sale", type its price from the table below, save. The shop shows a pass to everyone who joins after that. To close again: `Store.Open` false, publish, passes off sale.
6. Before letting the public in, one real purchase with a **second account**: Studio only pretends to sell, and the creator owns every pass. The account must not be the group's owner and needs about 55 Robux. With the build of step 5 live and the experience still private, let that account in, buy Confetti Smash (49) and Loose Change (5), and look for the reveal, the coins and YOURS on the pass. Leave, join again: the pass is still YOURS, the coins are there once, and a finished toy bursts into confetti.
7. After launch, free trials for passes can go on (the code is ready), and Roblox's own shop button stays off.

The tables come from `Store.luau`: run `lune run tools/shop_launch` after any change to an item. Coin amounts are left out of the texts, since they grow and are tuned; the shop shows them.

### Passes

| Id | Name | Robux | Description to paste | Make it now |
|---|---|---|---|---|
| `double_coins` | Double Coins | 199 | Every sale pays double, forever. | yes |
| `vip` | VIP Smasher | 199 | Every sale pays 25% more, every hit breaks 25% more, and your Arcade gets a golden sign and arch. Forever. | yes |
| `titan_arms` | Titan Arms | 149 | Every hit breaks 50% more, with every tool. Forever. | yes |
| `quick_fuse` | Quick Fuse | 79 | Big tools recharge 50% faster. Forever. | yes |
| `mega_magnet` | Mega Magnet | 79 | Pick up toy parts from three times as far. Forever. | yes |
| `confetti_smash` | Confetti Smash | 49 | Every toy you finish bursts into confetti that everyone nearby can see. Just for looks. | yes |
| `rainbow_claw` | Rainbow Claw | 49 | Your claw changes color as it moves. Just for looks. | yes |
| `roll_anywhere` | ROLL ANYWHERE | 49 | Play your claw machine, Toy Drop, Toy Cannon and Worker Chute from anywhere. You still need the coins, ticket, capsule or fuse for each play. Forever. | yes |
| `unlimited_bag` | Infinite Black Hole | 349 | A black hole on your back: a bag that never fills up. | yes |
| `auto_smash` | Auto Smash | 199 | A little robot keeps hitting while you rest. | no: not built yet |
| `pocket_counter` | Pocket Counter | 299 | Sell your parts from anywhere. | no: not built yet |
| `twin_claw` | Twin Claw | 449 | Two claws, two toys, one play. | no: not built yet |
| `lucky_star` | Lucky Star | 299 | Better odds for traits and sizes, always shown. | no: not built yet |
| `crew_boss` | Crew Boss | 249 | Room for one more worker. | no: not built yet |
| `penthouse` | Penthouse | 349 | An extra floor for your Arcade. | no: not built yet |
| `jukebox` | Jukebox | 49 | Pick the music in your Arcade. | no: not built yet |
| `golden_tools` | Golden Tools | 149 | All your tools, in gold. | no: not built yet |
| `pet_pal` | Pet Pal | 249 | Two more pets can follow you. | no: not built yet |
| `toy_lab` | Toy Lab Pro | 299 | More blocks and colors in the toy maker. | no: not built yet |

### Products

| Id | Name | Robux | Description to paste | Make it now |
|---|---|---|---|---|
| `confetti_pop` | Confetti Pop | 4 | 3 pops of confetti that everyone nearby can see. Use them whenever you like. | yes |
| `loose_change` | Loose Change | 5 | A few coins to finish an upgrade. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `fizz_sip` | Fizz Sip | 9 | 8 min of Double Fizz. Every sale pays double. | yes |
| `pepper_bite` | Pepper Bite | 9 | 8 min of Power Pepper. Every hit breaks twice as much. | yes |
| `smash_snack` | Smash Snack | 14 | 8 min of Double Fizz and 8 min of Power Pepper. Every sale pays double and every hit breaks twice as much. | yes |
| `frenzy_now` | Frenzy Now | 15 | 2 minutes of Frenzy: smash twice as fast, and parts pay 50% more. Start it whenever you like. | yes |
| `mini_nuke` | Mini Nuke | 19 | 3 bombs. Each breaks the whole toy on your pad. Use them whenever you like. | yes |
| `boom_combo` | Boom Combo | 29 | 3 Mini Nuke bombs and one 2 minute Frenzy. Use them whenever you like. | yes |
| `frenzy_three` | Frenzy Trio | 39 | 3 Frenzies of 2 minutes each: smash twice as fast, and parts pay 50% more. | yes |
| `nuke_three` | Nuke Trio | 49 | 9 bombs. Each breaks the whole toy on your pad. | yes |
| `coins_0` | Handful of Coins | 25 | A handful of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `coins_1` | Pocket Change | 49 | A pocket full of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `coins_2` | Coin Jar | 99 | A jar full of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `coins_3` | Coin Bucket | 199 | A bucket full of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `coins_4` | Greedy Chest | 399 | A chest full of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `coins_5` | Coin Vault | 799 | A vault full of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `coins_6` | Coin Truck | 1499 | A whole truck full of coins, the biggest pack there is. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `boost_double` | Double Fizz | 29 | 30 min of Double Fizz. Every sale pays double. | yes |
| `boost_power` | Power Pepper | 29 | 30 min of Power Pepper. Every hit breaks twice as much. | yes |
| `boost_luck` | Lucky Potion | 59 | 30 min of Lucky Potion. Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play. | yes |
| `boost_party` | Block Party | 99 | 30 min of Double Fizz for everyone on the server. Every sale pays double. | yes |
| `boost_buffet` | Boost Buffet | 99 | 1 hour of Double Fizz, 1 hour of Power Pepper and 30 min of Lucky Potion. Every sale pays double and every hit breaks twice as much. Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play. | yes |
| `gadget_crate` | Gadget Crate | 99 | The Buzz Saw, the Zap Rod, 30 min of Power Pepper and a 2 minute Frenzy. | yes |
| `arcade_starter` | Arcade Starter | 99 | The Slugger Bat, the Marble Blaster, a pile of coins and 30 min of Double Fizz. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `boom_box` | Boom Box | 199 | The Boom Bundle, the Pocket Rocket, a pile of coins and 3 Mini Nuke bombs. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `big_bang` | Big Bang | 399 | The Mini Nuke, a pile of coins, 1 hour of Power Pepper and 3 Frenzies of 2 minutes. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `arcade_mogul` | Arcade Mogul | 799 | The Zap Rod, the Pocket Rocket, the Mini Nuke, a pile of coins, 2 hours of Double Fizz and 2 hours of Power Pepper. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `first_smash` | First Smash Kit | 25 | The Pogo Driller, a pile of coins and 30 min of Double Fizz. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `first_warmup` | Warm-Up Toast | 15 | 1 hour of Double Fizz. Every sale pays double. | yes |
| `first_boom` | First Boom Kit | 79 | The Boom Bundle and a pile of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | no: not shown in the shop |
| `hot_double` | Double Feature | 79 | 2 hours of Double Fizz. Every sale pays double. | yes |
| `hot_bucket` | Bucket Splash | 99 | A big bucket of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `hot_power` | Power Hour and a Half | 59 | 1 h 30 min of Power Pepper. Every hit breaks twice as much. | yes |
| `hot_vault` | Vault Day | 399 | A whole vault of coins. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `hot_luck` | Clover Patch | 89 | 1 hour of Lucky Potion. Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play. | yes |
| `hot_boom_box` | Boom Box, Extra Hot | 149 | The Boom Bundle, the Pocket Rocket, a pile of coins and 3 Mini Nuke bombs. Coins grow with what your Arcade has earned; the shop shows the exact amount. | yes |
| `hot_combo` | Combo Meal | 79 | 1 hour of Double Fizz and 1 hour of Power Pepper. Every sale pays double and every hit breaks twice as much. | yes |
| `hot_party` | Party All Night | 149 | 1 hour of Double Fizz for everyone on the server. Every sale pays double. | yes |
