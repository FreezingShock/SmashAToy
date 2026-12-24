# Game design

Numbers live in `src/shared/Economy.luau`. The [design doc](https://claude.ai/artifact/U7kVmhQKVucGBzVuuLY5Wb) is the original pitch with sources; where they differ, this repo wins.

## Loop

Pay, pick the toy you want, watch the claw go to it, see what the dice do to it, watch the reveal, smash the toy, collect the parts, sell, upgrade. About 40 to 60 seconds a round.

## Start

A new player has 50 coins, 3 claw tickets, a Steel hammer (level 4, so a plain Common takes about two hits), parts magnet level 3 and a paper sack that holds 450 parts, two Common toys (`Economy.Start`, `Economy.Upgrades.bag`). The free first toy is Sir Quackers, which takes about 7 hits, and the first Common won from the claw about 5 (`shared/Starter`). A save below that is raised to the hammer and magnet levels and gets no coins. Starting levels never count toward the store's decorations.

## Claw

- One machine per room, in its own level's colors. Every level holds one mixed pool of all seven rarities (`src/shared/Pool.luau`, numbers in `Economy.Pool`): mostly the machine's own, some below, a few above. Toy Drop and the Toy Cannon draw from the same pool at their own levels. A Divine is 1 in 10,000,000 at Common I, 1 in 100 at Divine I, 1 in 25 at Divine III (Nate). Past Divine there are eight more rarities, only from a Divine machine: Astral 1 in 200, Primal 1,000, Abyssal 5,000 (no rebirth needed), then Eternal 25,000, Paradox 150,000, Infinite 1,000,000, Cosmic 5,000,000 and Singularity 25,000,000, which open at rebirth 1 to 5 (Nate). Lucky plays double them. They sell for 150,000 to 100,000,000 and add about 6% to what a Divine play pays.
- A toy rarer than the machine stands on the hardest spots, waits 3 plays then leaves, and is only 1.5x tougher to smash per step above the machine. One spot holds a toy not won yet (the lowest rarity missing, never Divine). After 10 wins with nothing above the machine's rarity, the next play is a Lucky Play (`golden` in code): nothing below it (on a Common machine, every rarity above Common twice as often).
- A play costs coins (the pool's own price per level, about `playCost` of the machine's rarity). Someone who cannot pay plays Common I free, so nobody gets stuck. Dying or leaving mid-game gives the fee back.
- Thirteen toys stand in the machine, each with its own trait and size roll. One tap or click on a toy picks it (keys or a gamepad step between them), the claw travels there by itself, then the dice push it. It grabs the toy it ends over, or the nearest one; no card leaves it over the shaft. Over every toy is the chance, in percent, of ending on it with the lit pick (`src/shared/Landing.luau`). A play that costs coins or a ticket is charged at GRAB, after those show; the first tap on a toy only picks it, BACK leaves without paying, and the 20 second clock running out buys nothing. A free play goes to the lit toy when the clock runs out.
- Over a toy, the claw does not go straight down. Three to seven voxel dice tumble, land and fly into it one by one (`src/shared/Drift.luau`, numbers in `Economy.Drift`, names in `src/shared/DiceKinds.luau`):
  - Bad: a slip moves the claw one toy (up, left or right), a chipped die takes 10% off. Steady does nothing.
  - Good: Pocket Gold adds 15%, a Magnet pulls the claw back, three Stars put a trait on every toy or grab a second one, four scramble the toys.
  - Rare, each with its own scene: Sweet Deal (+50%), Growth Spurt (a size up), Enchantment (a trait, most likely the dice's own), Rank Up (a rarity up), Jackpot (x10), Mythic Roll, Big Bang (Colossal and a top trait), Vault Buster (x100) and DIVINE ROLL (Divine, x3, a trait, a size up). A roll for a rarity the toy already has pays x3.
  - Luck comes 65% from the best of nine kinds (Oak, Frost, Inferno, Thunder, Midas, Brilliant, Prism, Galaxy, Celestial) and 35% from the claw gear, "Dice polish". A DIVINE ROLL goes from about 1 in 1,000,000 plays to 1 in 1,000. One play multiplies a toy by 1,000 at most.
  - Saves from before keep five dice and the kind that matches their claw gear.
  - SKIP (F, or B on a gamepad), or a press once the dice have shown, jumps to the drop. Every die still counts.
- The ODDS window shows the chance of every toy, trait and size before paying. Selling coins for Robux depends on that, so keep it.
- How near the middle of the toy the claw comes down is the grade, and it sets the sale multiplier: Mint 1.25, Clean 1.1, Win 1.0 (`Economy.Qte`; claw upgrades widen both). What the claw touches is always won; it never drops a toy.
- After a win the empty spot and two plain toys get new ones, and all thirteen swap spots. A toy with a trait or size stays until it is won. Every toy of a rarity is in the machine at once if it has 13 or fewer.
- The reveal is inside the machine: down the shaft, a dark landing, lights climbing the rarity ladder, then the toy spinning under its name, a count-up through every rarity to "1 in N", the chance of that exact toy, trait and size. Its worth and grade slide in during the count, a row at a time (Nate). The rarer, the richer the plates. A press skips.

## Smashing and selling

- Every toy has a **breaking power** (`src/shared/Breaking.luau`): rarity's base health x what it is built from (`Economy.Materials`) x trait x size. A hit takes the weapon's own damage (its level, x the tool's power) off it, so weak tools are slow, never useless.
- Toys break where hit. Anything cut off from the ground falls.
- A hidden Core holds 20% of the toy's value and pays 2.5 times that (`Economy.CoreBonus`), so finishing pays. A bagged Core can drop a claw ticket: 35% Common, then 40, 46, 54, 62, 72 and 85% Divine.
- Claw tickets: one is a free play on the newest machine, used automatically. A save starts with 3 and gets one every 3 minutes in the game, every minute with Roblox Plus or the older Premium. Never sold.
- Capsules: one is a drop at Toy Drop ([card](../areas/drop.md)). A save starts with 2 and gets one for every third toy the player smashes, up to 99. Never sold.
- Fuses: one is a round at the Toy Cannon ([card](../areas/cannon.md)), built for 44,000 coins once the claw machine is Mythic. Three come with it, then one for every frenzy started, up to 99. Never sold.
- Keepers ([card](../areas/toys.md#keepers)): four toys bought for 14,500 to 320,000 coins that rebuild 60 seconds after each smash and pay 25% of a plain toy. `python design/economy_sim.py --keepers`: a minute spent on one earns 14 to 16% of a minute of winning toys, so a player who stops for every rebuild reaches Divine after 81 minutes instead of 67.
- The bag counts parts: a whole toy fills its tier's `voxels` number of bag space, however many voxels it has. A toy of your newest rarity fits the bag you have by then; only a Colossal toy takes 2.5x the space and needs more trips. The 17 bags hold 450 to 80,000 parts, each about 1.4 times the last and about 2.2 times its price (Nate, 2026-12-24: further apart). VIP's holds 25% and the members' 15% more than the best bag bought; the Infinite Black Hole pass never fills. Selling happens at the counter in your own plot.

## Progression

Seven tiers, one per rarity from Common to Divine. The claw machine is upgraded at the machine itself, along one path: stage 2, stage 3, then the next rarity. Together the three steps cost what the rarity alone used to; Divine's two stages are new. A higher stage drops the rarer toys more often and pays a little more for them (`Economy.Pool.pay`). The plot gains decorations as you upgrade.

A new Arcade is empty and is bought thing by thing with buttons on the floor ([card](../areas/tycoon.md)). In the economy sim with the mixed pool, an average player following the guide gets the first better claw machine after about 4 minutes (2 with a finished Arcade), Rare after about 8 (7) and everything after about 114 (113). The last cheap button comes at about 18 minutes.

Everything else climbs levels in six tiers, Basic, Steel, Neon, Gold, Crystal, Cosmic (`src/shared/Tiers.luau`), a fifth of the levels each. A new tier changes how the thing looks, in the menu and in the world.

- **Weapons**, 20 levels each, on their own (`Economy.Weapon`). Each tier adds 5% chance of a double hit, or takes 6% off the recharge of weapons that have one. A new weapon arrives at the start of your best one's tier, and levels your best weapon already has cost a quarter on the others, so switching is never a setback.
- **Gear**: claw, bag, buyer deal, parts magnet, Core cracker, frenzy battery (`Economy.Upgrades`).
- **Workers** are rolled in the Worker Chute with tickets found in Cores (`Economy.Workers`): 21 kinds in seven rarities, up to 5 stars, a trait, 10 levels. Four work at once, 20 fit at first.
- **Prices** are written as minutes of play at a rarity, `{ 5, 0.7 }` = 0.7 minutes at Legendary, times a yardstick for what a player earns there (`Economy.Income`, set below real earnings since the 2026-12-22 payout raise). The table is fixed: a price never follows the player's own income, so idling or hoarding cannot change it. After a payout change, run the sim; raising `Economy.Income` to match would raise every price with it.

Each toy can also roll a trait and a size, see [traits](traits.md).

Pacing (`design/economy_sim.py`, 2026-12-24 with the mixed pool, simulated, not played, with a finished Arcade: `--no-builds`): an average player buys a first upgrade in about 1 minute, reaches the Uncommon machine in about 2, Rare in about 4, Divine in about 54, first wins a Divine toy in about 70, has a weapon at the top level in about 98 and everything in about 105 (medians of 24 runs, with the 17 bags). The longest wait between purchases is about 5 minutes. A first rebirth takes about 92 minutes, the next ones about 60, the eighth about 80 (`--rebirths`). The script counts walking, tool prices and the first-win bonus, but not double hits, codex rewards, workers or the smash meter; its walking times are assumptions to correct against a timed play test.

The first win of each toy adds a permanent bonus to every sale: Common 0.5%, Uncommon 0.5%, Rare 1%, Epic 1%, Legendary 1%, Mythic 1.25%, Divine 1.5% (about +59% for all 63 toys; adding toys to a rarity lowers its share, so the whole set stays worth the same). Duplicates add nothing. Numbers are `ToyBonus` in `src/shared/Economy.luau`.

## Collection book

Sets are the toys of one rarity, the tools, and the claw machines. Each set pays coins once at half and once when complete (`Economy.CodexRewards`), claimed in the book; the toys' pay by themselves (`Codex.payToys`). Coins only, so sets never stack onto the sell bonus.

## Why it is different

The claw grade follows the toy to the sale, every toy hides a Core, and the store is the progress bar.

## Monetization and policy

The Robux shop is built but nothing is on sale: see [shop](shop.md) for what it holds and Roblox's rules. Claw plays cost coins, so coins sold for Robux count as paid random items: every outcome shows with its percentage in the ODDS window, and the coin packs stay off until that is checked. Simulated gambling is [banned or age-limited](https://create.roblox.com/docs/production/promotion/content-ratings).
