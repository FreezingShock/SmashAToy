# Smash a Toy handoff

For whoever builds it (person or AI), written 21 December 2026. It takes what worked and what broke while building Orvale, a voxel adventure game, and keeps only what carries over to Roblox. It is self-contained.

**The game:** smash toy models, earn coins, spend coins at claw machines, collect rarer toys.

## Read this first: claw machines and Roblox rules

- **If coins can be bought with Robux, directly or indirectly, every claw play is a “paid random item”.** You must show every outcome and its numeric odds before the play, summing to 100%. Paid luck boosts and pity systems must be disclosed too, with odds updating live ([Roblox paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items)).
- **A paid claw can never miss.** Every possible outcome must give the player some benefit; losing the payment is not allowed ([Community Standards](https://about.roblox.com/community-standards)).
- **Restricted players** must be blocked or given another path (earned plays, fixed order, direct purchase). Check `PolicyService:GetPolicyInfoForPlayerAsync` for `ArePaidRandomItemsRestricted`, and `IsPaidItemTradingAllowed` before any trading.
- **Simulated gambling is banned**, paid or not ([Community Standards](https://about.roblox.com/community-standards)).

**Recommended design:** coins are only earned by smashing and are never sold. The claw always lifts a toy; skill and animation decide the show, and published odds decide the rarity. Show the odds anyway. Sell cosmetics, extra storage or new smash tools directly. Whether a paid coin multiplier counts as “indirectly bought” is not spelled out in the policy, so treat it as risky until you have checked. Re-read the policy before launch, since it changes.

## The loop, and its weak spot

Smash → coins → claw → rarer toy → toy helps you smash better or unlocks a new area → smash tougher models.

The weak spot is that last arrow. If rare toys are only trophies, the loop goes flat once the novelty of breaking wears off. Give toys a job (coin bonus, smash power, a companion that helps), and count only the best of each toy family so duplicates don’t stack forever. Duplicates should still convert into something.

## Progression and economy

**Starting numbers** (from Orvale’s code; none has been playtested by outside players):

- Stat curve: total XP for level L = 20L + 4L², cap 50 (level 10 is 600, level 50 is 11,000). Skills use a much steeper table, below.
- Collection milestones per item: 10, 40, 150, 400, 1,000. Creature-kill tiers: 5, 15, 30, 60, 100, 175, 275, 400, 600, 1,000.
- Luck as a stat: every 100 points guarantees one extra copy, and the remainder is the chance of another. It is easy to explain and never touches rarity odds.
- Gates should be soft: they change what spawns or drops, not hard walls.

**Mistakes Orvale actually made. Check for each:**

- A needed item had no way to be obtained (a block with no recipe, ingredients nothing dropped).
- One rare source gated every higher tier.
- A top tier worked out to about 370 hours of play.
- Menus advertised unlocks that did not exist.
- A skill existed with no way to earn XP for it.
- A main button (“Enchant”) did nothing when clicked.

**Fix:** keep every toy, drop table, price and reward in data modules, and write a script that walks them: can each item be obtained, from what, and in how many hours? Run it after every economy change. Also assert that each table’s odds sum to 100%.

## Levels, shops and unlocks

**Skill XP per level** (one table for every skill): 50, 125, 200, 300, 500, 750, 1,000, 1,500, 2,000, 3,500, 5,000, 7,500, 10,000, 15,000, 20,000, 30,000, 50,000, 75,000, 100,000, 200,000 for levels 1 to 20, then climbing to 4,000,000 at level 50. Level 5 totals 1,175. The first five levels are quick and the top is a very long grind, so shorten the tail for a young audience (my advice).

**Account level** (adds up everything): the step from level L is 50 + L, cap 100. It gives title colours every 10 levels and soft perks, and locks nothing.

**Unlocks that change play beat +1% stats.** The combat, farming and fishing skills each open a new action at levels 3, 6, 9, 12 and 15 (for example, one swing harvesting a wider area). For a smash game: splash damage, chain break, auto-collect.

**Shops.** Each seller has a short list and 6 of each in stock, restocking as they work. Better offers open after 6 trades. The player sells 16 wheat for 1 coin but buys 4 back for 2 coins, an 8x spread that stops buy-and-resell loops.

**Tutorial that exists:** 10 steps, each one action (talk, break 10 logs, craft, open the menu, collect, harvest, trade, fight, reach a skill level, visit a new area), each with a one-line hint naming the key and a small gift on some steps. It passes scripted runs; no real new player has tried it.

## Game feel: smashing has to be great

- Show damage stages (cracks, lost parts) before the break. Coins and pieces fly to the player, grouped into one counting streak instead of one popup per coin.
- Every outcome gets a sound and a visual, including failure (“too tough for this hammer” plays a dull knock and shows why). Orvale’s biggest reward moment once played in total silence.
- Use one pooled particle system and one set of animation timings for the whole game.
- Rarity must read at a glance: color, glow and name, the same everywhere.
- Big reward card: 0.30 s wind-up, 0.34 s unfold, 0.5 s title, rows 0.22 s apart. It holds 4.2 s plus 0.7 s per row (8 s at most), needs no click, and a newer card replaces it.
- Popups: at most 3 on screen, one thing at a time at top center, and they wait while a menu is open.

## Smash feel: numbers from the code

Distances are in blocks (one block is about a character’s knee to hip). Convert to studs by eye.

| Part | Value |
| --- | --- |
| Break progress | 10 crack stages; a matching tool is 2x, 4x, 6x faster by tier |
| Rest before the next break while holding | 0.25 s |
| Hit freeze on a blow | 30 ms, +30 ms critical, +40 ms kill, 90 ms cap |
| Sound variation | Pitch ±4%, volume up to 8% lower, never the same clip twice running |
| Sound limits | 32 at once, 2 of the same, 0.03 s between break sounds, late ones dropped after 0.15 s |
| Pickup chime | Rises up to 3 steps while pickups come within 0.9 s of each other |
| Pickup delay | 0.6 s after a drop appears, 2 s if the player threw it |
| Stacking drops on the ground | Merge within 1.6; above 48 drops, within 3.2; checked every 0.1 s, 0.22 s slide |
| Hard caps | 1,024 drops, 900 particles |

**The pickup streak is the piece most worth copying.** While one item keeps arriving, a single big icon beside the crosshair counts up and grows. After 1 s with no more, it winds up for 0.28 s and bursts into up to 64 tiny icons (player-adjustable down to 0). Each flies about 0.5 to 0.7 s to the slot or bag that took it. Show at most 4 streak lines.

**Popup timings** (the owner saw these and liked them): 0.38 s in, 3 s hold plus 1.1 s per extra line (8 s at most), 0.34 s out. A repeat of the same popup counts up (“x2”) and doesn’t stack. Seven rarity names, in order: Common, Uncommon, Rare, Epic, Legendary, Mythic, Divine.

## Collection and first ten minutes

- **Toy book:** unseen toys show greyed out so players see what is left. Each family has milestone tiers with real rewards, plus a tracked “next milestone”.
- **First minute:** Orvale dropped new players in with no tool and no instruction. Here, put a smashable toy in front of the spawn, give a hammer, and show one line: “Click to smash”. Reach the first claw play within about two minutes (my target, not measured).
- **Tutorial:** short pinned steps, skippable. A finished step never un-finishes, something already owned counts, and the practice target can’t be destroyed by anything else. All three broke in Orvale.

## Player data (do this before content)

- Version the save and write a migration for every format change.
- Store items by stable string ID, never by list position. Keep unknown IDs instead of deleting them.
- **If loading fails, never save over the data.** Never let an older server overwrite a newer format.
- Autosave, save on leave and on server shutdown (`BindToClose`), and retry failures. Use a session lock so two servers can’t write one player ([ProfileStore](https://madstudioroblox.github.io/ProfileStore/devproducts) is a common library for this).
- Limits: each server’s standard read and write budget is 60 + 40 per player per minute, and one key holds 4,194,304 characters ([Roblox limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)). Don’t write on every coin.
- Purchases: return `PurchaseGranted` only after the item is really granted ([developer products](https://create.roblox.com/docs/production/monetization/developer-products)). Also save the `PurchaseId` with the grant so a retry can’t pay out twice (my recommendation).

## Code and performance

- The server decides coins, damage, claw results and inventory. The client only requests and animates. Rate-limit every remote.
- Keep rules in pure modules separate from visuals, so they can be tested without playing.
- One shared piece per job (tooltip, button, popup, number formatting). A second copy drifts.
- Debris is the likely lag source: create it on each client, cap and pool it, and offer a low setting.
- Test on a cheap phone early (my addition; Orvale is desktop only). Measure before and after any heavy feature.
- Budget rule that worked: a new feature must not slow loading or frames. If it does, it ships switched off until measured and approved. Compare the slowest 1% of frames before and after, with about 5% allowed as noise (a proposed limit).

## Working with an AI builder

- One short guide file that says what to read for which job, plus a pitfalls file per area. Add each lesson in the change that taught it.
- One purpose per change, and two agents never edit the same file.
- Passing tests don’t mean it looks or feels right. Take a screenshot or play it, and say what wasn’t checked. Scripted tests need explicit expected results, or they pass while doing nothing.
- Get approval on a short plan or mockup before large or visual work. Lead with the answer and be direct about weak ideas.

## Build order

1. One toy, one hammer, smash feel (sound, pieces, coins). Play it until it’s fun on its own.
2. Saving, then the data tables and the checking script.
3. One claw machine with published odds, then the toy book.
4. Toy bonuses, a second area, tutorial.
5. Monetization last, after re-reading the policy and [publishing requirements](https://create.roblox.com/docs/production/publishing/kids-and-select) (reaching under-16 players has extra account and playtest requirements).

Use original names, toys and art; Orvale’s assets and look are not part of this handoff.
