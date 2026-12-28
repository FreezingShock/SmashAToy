# Putting the Robux shop on sale

The steps on Roblox, and every pass and product with its text. How the shop works, and what must be true first: [shop](shop.md).

## Going on sale

Nate decides this; sales are on Nate's account. The shop first opened on 2026-12-24, so these steps are now for new items; steps 5 and 6 are how it was opened.

Roblox's rules below were read on 2026-12-24: [passes](https://create.roblox.com/docs/production/monetization/passes), [developer products](https://create.roblox.com/docs/production/monetization/developer-products), [its Shop](https://create.roblox.com/docs/production/monetization/shop).

1. [Upload](../guides/uploading.md) any new sheet in `art/shop/sheets/`; `ids.py apply` fills `StoreIds.sheets`. Eleven have ids (2026-12-24).
2. Make each pass and product marked "yes" below, with the picture `art/shop/products/<id>.png` (512 x 512; Roblox cuts it to a circle), and put its id in `StoreIds.luau`. Done 2026-12-24 for all but the three with Lucky Potion time; `python3 tools/shop_check.py` compares them with Roblox.
   - **Passes stay off sale until launch.** Roblox always lists a pass in its own shop, even while ours is closed.
   - **Products stay unlisted** (Monetization, Shop, Item catalog, Hide from Shop). Our shop still sells them; listed, it skips our checks.
   - **Managed pricing off** for each item. New ones [join by themselves](https://create.roblox.com/docs/production/monetization/managed-pricing) and could make a pack dearer than its parts.
3. Nothing extra for members: Roblox takes its Plus discount off by itself, and the shop shows that price.
4. Gifts are parked. When they come back: one more product per pass and product (not first-time deals, parties or charges), at the normal price, named "Gift: ...", id under `gifts`.
5. When everything under [Launch checks](shop.md#launch-checks) is done and Nate says go: answer the questionnaire again, publish a build with `Store.Open` true, then put the seven passes on sale: [Creations](https://create.roblox.com/dashboard/creations), the game, Monetization, Passes, open one, Sales, turn on "Item for Sale", type its price from the table below, save. Players who join after that see it. To close again: `Store.Open` false, publish, passes off sale.
6. Before letting the public in, one real purchase with a **second account**: Studio only pretends, and the creator owns every pass. The account must not be the group's owner and needs about 55 Robux. With the build of step 5 live and the experience still private, let that account in, buy Confetti Smash (49) and Loose Change (5), and look for the reveal, the coins and YOURS on the pass. Leave, join again: the pass is still YOURS, the coins are there once, and a finished toy bursts into confetti.
7. After launch, free trials for passes can go on (the code is ready), and Roblox's own shop button stays off.

The tables come from `Store.luau`: run `lune run tools/shop_launch` after any change to an item. Texts leave out coin amounts, which grow; the shop shows them.

### Passes

| Id | Name | Robux | Description to paste | Make it now |
|---|---|---|---|---|
| `double_coins` | Double Coins | 199 | x2 coins on every sale. Yours forever. | yes |
| `vip` | VIP Smasher | 199 | +50% coins on every sale. +50% power on every hit. The Velvet Vault: a bag 25% bigger than your best one. A golden sign and arch for your Arcade. Yours forever. | yes |
| `titan_arms` | Titan Arms | 149 | x2 power on every hit, with every tool. Yours forever. | yes |
| `quick_fuse` | Quick Fuse | 79 | Big tools recharge 70% faster. Yours forever. | yes |
| `mega_magnet` | Mega Magnet | 79 | x5 pick-up range for toy parts. Yours forever. | yes |
| `confetti_smash` | Confetti Smash | 49 | Confetti on every toy you finish. Just for looks. Yours forever. | yes |
| `rainbow_claw` | Rainbow Claw | 49 | A claw that changes color as it moves. Just for looks. Yours forever. | yes |
| `roll_anywhere` | ROLL ANYWHERE | 49 | Play your claw machine, Toy Drop, Toy Cannon and Worker Chute from anywhere. Each play still costs coins, a ticket, a capsule or a fuse. Yours forever. | yes |
| `sell_instantly` | Sell Instantly | 99 | Walk up to your sell counter or Rusty's cart and your whole bag sells by itself. No button to press. Yours forever. | yes |
| `unlimited_bag` | Infinite Black Hole | 249 | A bag that never fills up. Yours forever. | yes |
| `auto_smash` | Auto Smash | 199 | A robot hits while you rest. | no: not built yet |
| `pocket_counter` | Pocket Counter | 299 | Sell your parts from anywhere. | no: not built yet |
| `twin_claw` | Twin Claw | 449 | Two claws, two toys, one play. | no: not built yet |
| `lucky_star` | Lucky Star | 299 | Better odds for traits and sizes, always shown. | no: not built yet |
| `crew_boss` | Crew Boss | 249 | Room for one more worker. | no: not built yet |
| `penthouse` | Penthouse | 349 | An extra floor for your Arcade. | no: not built yet |
| `jukebox` | Jukebox | 49 | Pick your Arcade's music. | no: not built yet |
| `golden_tools` | Golden Tools | 149 | All your tools, in gold. | no: not built yet |
| `pet_pal` | Pet Pal | 249 | Two more pets can follow you. | no: not built yet |
| `toy_lab` | Toy Lab Pro | 299 | More blocks and colors in the toy maker. | no: not built yet |

### Products

| Id | Name | Robux | Description to paste | Make it now |
|---|---|---|---|---|
| `confetti_pop` | Confetti Pop | 4 | 10 confetti pops that everyone nearby sees. Use them any time. | yes |
| `loose_change` | Loose Change | 5 | A few coins to finish an upgrade. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `fizz_sip` | Fizz Sip | 9 | 15 min of Double Fizz. X2 coins on every sale. | yes |
| `pepper_bite` | Pepper Bite | 9 | 15 min of Power Pepper. X2 power on every hit. | yes |
| `smash_snack` | Smash Snack | 14 | 15 min of Double Fizz and 15 min of Power Pepper. X2 coins on every sale and x2 power on every hit. | yes |
| `frenzy_now` | Frenzy Now | 15 | 3 minutes of x2 smash speed and +50% coins from parts. Start it any time. | yes |
| `mini_nuke` | Mini Nuke | 19 | 5 bombs. Each breaks a whole toy. Use them any time. | yes |
| `boom_combo` | Boom Combo | 29 | 5 bombs that each break a whole toy, and one 3 minute Frenzy. Use them any time. | yes |
| `frenzy_three` | Frenzy Trio | 39 | 3 Frenzies, 3 minutes each: x2 smash speed and +50% coins from parts. Use them any time. | yes |
| `nuke_three` | Nuke Trio | 49 | 15 bombs. Each breaks a whole toy. Use them any time. | yes |
| `coins_0` | Handful of Coins | 25 | A handful of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `coins_1` | Pocket Change | 49 | A pocket full of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `coins_2` | Coin Jar | 99 | A jar full of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `coins_3` | Coin Bucket | 199 | A bucket full of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `coins_4` | Greedy Chest | 399 | A chest full of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `coins_5` | Coin Vault | 799 | A vault full of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `coins_6` | Coin Truck | 1499 | A whole truck full of coins, the biggest pack there is. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `boost_double` | Double Fizz | 29 | 1 hour of Double Fizz. X2 coins on every sale. | yes |
| `boost_power` | Power Pepper | 29 | 1 hour of Power Pepper. X2 power on every hit. | yes |
| `boost_luck` | Lucky Potion | 59 | 45 min of Lucky Potion. Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play. | yes |
| `boost_party` | Block Party | 99 | 1 hour of Double Fizz for everyone on the server. X2 coins on every sale. | yes |
| `boost_buffet` | Boost Buffet | 99 | 2 hours of Double Fizz, 2 hours of Power Pepper and 1 h 30 min of Lucky Potion. X2 coins on every sale and x2 power on every hit. Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play. | yes |
| `gadget_crate` | Gadget Crate | 99 | The Buzz Saw, the Zap Rod, 1 hour of Power Pepper and 2 Frenzies of 3 minutes. | yes |
| `arcade_starter` | Arcade Starter | 99 | The Slugger Bat, the Marble Blaster, a pile of coins and 1 hour of Double Fizz. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `boom_box` | Boom Box | 199 | The Boom Bundle, the Pocket Rocket, a pile of coins and 5 Mini Nuke bombs. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `big_bang` | Big Bang | 399 | The Mini Nuke, a pile of coins, 2 hours of Power Pepper and 3 Frenzies of 3 minutes. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `arcade_mogul` | Arcade Mogul | 799 | The Zap Rod, the Pocket Rocket, the Mini Nuke, a pile of coins, 4 hours of Double Fizz and 4 hours of Power Pepper. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `first_smash` | First Smash Kit | 25 | The Pogo Driller, a pile of coins and 1 hour of Double Fizz. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `first_warmup` | Warm-Up Toast | 15 | 2 hours of Double Fizz. X2 coins on every sale. | yes |
| `first_boom` | First Boom Kit | 79 | The Boom Bundle and a pile of coins. Coins grow with your claw machine; the shop shows the exact amount. | no: not shown in the shop |
| `hot_double` | Double Feature | 79 | 4 hours of Double Fizz. X2 coins on every sale. | yes |
| `hot_bucket` | Bucket Splash | 99 | A big bucket of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `hot_power` | Power Marathon | 59 | 3 hours of Power Pepper. X2 power on every hit. | yes |
| `hot_vault` | Vault Day | 399 | A whole vault of coins. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `hot_luck` | Clover Patch | 89 | 1 h 30 min of Lucky Potion. Every trait chance on new toys is doubled, such as 5% to 10%, and every rarity above your machine's own comes twice as often. All odds are shown in the game before you play. | yes |
| `hot_boom_box` | Boom Box, Extra Hot | 149 | The Boom Bundle, the Pocket Rocket, a pile of coins and 5 Mini Nuke bombs. Coins grow with your claw machine; the shop shows the exact amount. | yes |
| `hot_combo` | Combo Meal | 79 | 2 hours of Double Fizz and 2 hours of Power Pepper. X2 coins on every sale and x2 power on every hit. | yes |
| `hot_party` | Party All Night | 149 | 2 hours of Double Fizz for everyone on the server. X2 coins on every sale. | yes |
