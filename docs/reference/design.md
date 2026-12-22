# Game design

Numbers live in `src/shared/Economy.luau`. The [design doc](https://claude.ai/artifact/U7kVmhQKVucGBzVuuLY5Wb) is the original pitch with sources; where they differ, this repo wins.

## Loop

Pick a machine (tier), aim the claw, time Drop, Grip and Carry, smash the toy, collect the parts, sell, upgrade. About 40 to 60 seconds a round.

## Claw

- Each beat scores Perfect (2), Good (1) or Miss (0).
- Grade sets the sale multiplier: Mint (all perfect) 1.25, Clean (67%+) 1.1, Win (34%+) 1.0, Slip 0.15 as a scrap bag and no toy.
- Fairness: the first grab always wins and the claw never drops a toy at random.

## Smashing and selling

- Toys break where hit. Anything cut off from the ground falls.
- A hidden Core holds 20% of the toy's value, so finishing pays.
- The bag counts parts: a whole toy fills its tier's `voxels` number of bag space, however many voxels it has. Selling happens at the counter in your own plot.

## Progression

Seven tiers, one per rarity from Common to Divine, and four upgrades (Hammer, Claw, Bag, Buyer). A shelf shows four toys picked at random from its rarity each play (`Rules.pickPrizes`). The plot gains decorations as you upgrade.

Each toy can also roll a trait and a size, see [traits](traits.md).

Pacing (`design/economy_sim.py`, 2026-12-22, traits and sizes on): an average player buys every upgrade in 191 minutes and reaches tier 7 in 125. The script leaves out toy bonuses and codex rewards; the design thread's model with those lands at 134 minutes. Prices of 500 or more were doubled that day to get there.

The first win of each toy adds a permanent bonus to every sale: Common 0.5%, Uncommon 0.5%, Rare 1%, Epic 1%, Legendary 2%, Mythic 2.5%, Divine 4% (about +59% for all 50 toys). Duplicates add nothing. Numbers are `ToyBonus` in `src/shared/Economy.luau`.

## Collection book

Sets are the toys of one rarity, the tools, and the machines (claw and vending). Each set pays coins once at half and once when complete (`Economy.CodexRewards`), claimed in the book. Coins only, so sets never stack onto the sell bonus.

## Why it is different

The claw grade follows the toy to the sale, every toy hides a Core, and the store is the progress bar.

## Monetization and policy

The MVP sells nothing for Robux. Buying spins, or coins that feed random features, would bring in Roblox's [paid random item rules](https://create.roblox.com/docs/production/monetization/paid-random-items); simulated gambling is [banned or age-limited](https://create.roblox.com/docs/production/promotion/content-ratings). Checked 2026-12-21; recheck before monetizing.

If coins are ever sold for Robux, directly or through something bought with Robux, then each claw play can count as a paid random item: list every outcome with odds summing to 100% before the play, give some benefit on every outcome (today a Slip pays a scrap bag), and offer another path where [PolicyService](https://create.roblox.com/docs/production/monetization/paid-random-items) restricts it. Safest: never sell coins; sell cosmetics, storage or tools directly.
