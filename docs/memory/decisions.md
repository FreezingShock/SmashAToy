# Decisions in force

What was chosen, by whom. **Nate** rows are settled: change them only when Nate says so. **Claude** rows are open: improve them when there is a reason, and say so. When a choice replaces another, replace the row. Dates are UTC.

## Game

| Decision | Why | Who |
|---|---|---|
| The name is Smash a Toy | Verb-style name. Only a web search so far | Nate |
| Seven rarities as in SkyBlock, Common to Divine | Nate's request; leaving out the Special tiers is Claude's | Nate |
| Finish, merge and test what is in progress before starting new systems | Too much was open at once | Nate |
| First milestone: polished core loop with saving, map, menus and codex, tested with real players. Pets and the toy maker after | Project goal | Nate |
| Rare toys always have a purpose: the first win of each gives a permanent sell bonus, and toys are still smashed | Or the loop goes flat (Orvale) | Nate |
| Earned currency only; the Prize Drum spin comes later, with earned tokens | Skill loop first, and keeps paid random item rules out | Claude |

## Claw

| Decision | Why | Who |
|---|---|---|
| The middle of the hall: two big gates (shops one way, the tree or Big Smash the other) in place of floor arrows, stands and pad kept | Picked from pictures, 2026-12-25 | Nate |
| One claw machine per room that changes to the picked rarity | Decision card | Nate |
| Play at each toy machine, upgrade at the small stand beside it, which says the stage and grows with the machine | A thing that says UPGRADE should be what upgrades | Nate; about 4 by 9 studs, the arrow and the floating ticket are Claude's |
| One upgrade path at the stand: stage 1, 2, 3, then the next rarity. Not from PRIZES | Decision card | Nate |
| Stages 2 and 3 add 5% and 10% toy value | Decision card | Nate |
| Plays cost coins; the claw takes what it touches and drops it in the hole; the reveal stays inside the machine | Nate's request | Nate; prices and the free play for broke players are Claude's |
| A grab never loses the toy | A paid play always wins something | Claude |
| No timing games in the claw: five rolled cards move it, some big, some rare (scramble, a trait for all) | Nate's request, instead of the three timing games and the brace | Nate; magnet, twister, twin, the odds, and the grade by how centred the grab is are Claude's |
| Arrows (or an X) push the claw before it drops; they can be reduced and skipped. Cards in one row along the bottom | So winning is not just picking a toy | Nate; gold arrows and numbers are Claude's |
| Every toy, trait and size chance shows before paying | Roblox requires it once coins are sold | Nate |
| Keep the feel of the claw as it is; only fix bugs and speed | Nate played it: "absolutely amazing" | Nate |
| Trait toys stay in the pit until won; two plain ones swap after a win | Something to hunt for, and it keeps the pacing | Claude |

## Smashing, toys and economy

| Decision | Why | Who |
|---|---|---|
| Unlockable weapons in the style of Kick the Buddy, each with a real attack | Nate's request: nunchucks should act like nunchucks | Nate; the body darting to the toy is Claude's |
| Toys react, and a smash meter starts a frenzy. Weapon combos wait | "First two for now" | Nate |
| Every hit shows a burst, thrown voxels, the % it took off and the coins its voxels are worth, right where the weapon lands | Nate's request: make it obvious the toy was hit | Nate; the look, no plus on the coins (they are paid at the sale), and one counting number for drill and saw are Claude's |
| Loose voxels are drawn by each client from a list the server keeps; outlines, value and space tags, pieces fly to the player and "+N" shows by the bag | Nate's request: one optimized system for any voxel. Physics parts sent every position to everyone, and one Highlight each would be over 70 draw passes | Nate; no physics, caps, the gold Core outline, red when full, and showing worth instead of paying at pickup are Claude's |
| One highlight system: a voxel outline in moving gradients, drawn with neon parts instead of Roblox's Highlight | Nate's request: centralized, optimized, voxelized, better looking. Highlight has no gradient | Nate, who also asked for dark to light rarity colors, and for loose parts to stay lit as they fly to the player; the design, and lighting whatever has its prompt open, are Claude's |
| The outline sits on the parts' own edges and only the outer ones; every model is judged by a test | Nate's request: no air gaps, no strokes on the front, fixed for everything and from now on | Nate; how it is worked out, and leaving out whole outlines when too much is lit, are Claude's |
| Every toy has one breaking power from type, rarity, trait and size; every toy can be broken | Nate's request | Nate; numbers are Claude's |
| At most one trait and one size per toy | Nate's request | Nate; the list, odds and values are Claude's |
| Toys pay 3x | Toys sold for too little and it took too much work | Nate asked for more pay and less work; the number is Claude's |
| Every weapon has its own 20 levels; weapons, gear and workers climb six tiers that change their looks, shown on a podium in UPGRADES | Nate's request: upgrades per weapon, tiers, an immersive shop | Nate; tier names, perks and three new gear upgrades are Claude's |
| Prices are minutes of typical play at a rarity, from a fixed table; about 200 simulated minutes for everything | Nate asked for costs based on how much you make; live income could be cheated by idling | Nate asked; the table and length are Claude's |
| Toy bonus 0.5/0.5/1/1/2/2.5/4% by rarity | The first numbers stacked to +344% | Claude |
| 11 named bags you can swap; toys waiting go to a 12-slot stash | Grows the bag upgrade without moving prices | Claude |
| Toys are voxel data, machines are parts in code, not meshes | They break apart, live in Git, need no upload | Claude |
| Saves use ProfileStore; a save that cannot load kicks the player | Unsaved play loses progress without saying why | Claude |

## Map and characters

| Decision | Why | Who |
|---|---|---|
| Indoor arcade spawn with a room per player, greyboxed before building | Nate's request | Nate |
| All rooms are one size; the size upgrade is off "for now", its code kept | Replaces the earlier ask for rooms that grow | Nate |
| Smash pad in the middle of the room, workers along the back wall | Nate's request | Nate |
| No old vending machines anywhere; models stay in the catalog | Replaced by the claw machines | Nate |
| Waiting toys hang from a ceiling line: a hatch by the workers lifts them out, claws carry them, an arm level with the pad's middle drops the next; players may send one next | Nate picked it from three films | Nate; 5 shown, the spots on the floor and the times are Claude's |
| The sell spot is a grander, money-themed stand | Nate's request | Nate; the "SMASH BANK" design is Claude's |
| One set of characters and one dialogue system: answers on 1/2/3 with icons, camera moves, walking away ends it | Nate's request | Nate; cast, names and lines are Claude's |
| Hand play pays best and workers earn nothing offline | Workers help, not replace | Claude |
| New players get one free toy on the pad | Something to smash at once | Claude |
| Players start in their own room, except on their first visit, which starts in the hall | Nate's request | Nate; the guide card leading a new player home is Claude's |
| Going to your room and respawning use one voxel animation, above all menus, safe to spam | Nate's request | Nate; a 1.5 s respawn is Claude's |
| The teleport's voxels form a funny picture: toys on a trip, joke death screens | Nate's request | Nate; which jokes and the 0.45 s hold are Claude's |
| Gear upgrades also stand in the Arcade and are bought there, one level or all; one animation for every upgrade, kept apart from how toys break | To make it obvious that things can be upgraded | Nate; places, table designs and the styles are Claude's |
| The Arcade shows the level the server wrote, and a level bought in the menu plays once the menu shuts | Two copies of a level could disagree | Claude |

## Screens, sound and shop

| Decision | Why | Who |
|---|---|---|
| One UI design system: arcade cabinet, pixel frames, original art, colorful text, neon | Nate's request | Nate |
| Coins and bag count top right; ten hotbar slots on 1 to 9 and 0, with pages | Nate's request | Nate |
| Health bar looks like the pop-ups, with fewer segments, hits left and toys waiting | Nate's request | Nate |
| Small news and big moments are two different pop-ups | Nate's request | Nate; ticket and marquee looks are Claude's |
| Badges have different shapes for each character and rarity | Nate's request | Nate |
| Boost time shows as a ring out of the whole | Nate's request | Nate |
| One font for each use, listed in `src/shared/Fonts.luau` | Picked from mock-ups | Nate |
| Chat: our Chat, News and Menu buttons stand in Roblox's own top bar (TopbarPlus, unmodified), pages open under it, every kind of news has its own card, white bubbles over heads | Nate's request 2026-12-26, approved from mock-ups | Nate, white bubbles and news looks included; keys M, O and Z, SETTINGS moving from the coin counter into Menu, N for NEWS, 7 s fade, tips, the 10-in-15-s limit and no number at rebirth 0 are Claude's |
| Our own chat drawing until Roblox ends it in May 2027, instead of its new window now | Its window cannot show our names, order or fading | Claude |
| Hold Shift, L3 or tap the bar to sprint | Nate asked for sprinting and a bar | Nate; 26 speed, 6 s bar, 4 s refill and no shift lock are Claude's |
| Menus never wait on pictures | Nate's request | Nate |
| One icon set: voxel body, ink outline, neon rim | Playful, neon, saturated | Nate approved; look by Claude |
| Calm arcade jazz made by code, different songs for each part of the game, fading in and out | Nate's request | Nate, who also wants the songs distinct from each other and like the day themes of 3008; taking the style but no melodies, the songs, sections, fades, ducking and 50% start volume are Claude's |
| Sounds: a picked version of all 86, punchy and wooden | Nate chose each one | Nate |
| SHOP sells for Robux only; coins buy in UPGRADES | Two different menus | Nate |
| The Robux shop opens all at once, coin packs included, after the odds are shown and checked | Coins count as a paid random item | Nate |
| Unfinished passes show COMING SOON and cannot be bought | Selling what does not exist breaks trust and Roblox's rules | Claude |
| Shop items, names, prices and deal rotation | First proposal | Claude |

## Working

| Decision | Why | Who |
|---|---|---|
| `integration` is the shared build and playtest branch; `main` waits for Nate | Nate's request | Nate |
| This repo is the only copy of the game | Two copies were drifting | Project |
| Rojo for code, not Studio Script Sync | One project file builds the same on Windows and Mac | Claude |
| One area card per kind of work, each file in exactly one card; Studio results in one list; retros in the pull request | One card for all screens was edited 38 times and blocked merges | Nate asked for the audit; the layout is Claude's |
| The fight camera is laid over Roblox's camera and never switches it off; it only looks, so attacks never wait for it | The player keeps turning, zooming and walking, and nothing can be left frozen | Nate asked for the camera; how it works, the angles and the OFF, LOW, FULL setting are Claude's |
| What stands on a podium stands in the cubes of the upgrade animation, not in plain parts | It looked better during the change than after it | Nate; the cube counts, and plain parts from afar, are Claude's |
| A claw of the ceiling line carries a won toy from the reveal to the rail or the pad; the whole show only for first wins and Epic or rarer | Picked from three films; it matches the ceiling claws and stays quick when farming | Nate; the camera spots, the shaft wall, the times and first win meaning the first of that toy are Claude's |
| A sale's show grows with how full the bag was; coins rain, all end in the counter, and thin out on slow frames | Selling should feel meaningful, and stay smooth on phones | Nate asked for the rain, the particles and more coins; the sizing, limits and timings are Claude's |
| A rebirth takes coins, bag, claw machine, weapons, gear and worker levels; the book, stored toys, workers, tickets and anything paid with Robux stay | A run has to feel like a start without losing what was collected or paid for | Nate asked for rebirths and the upgrade tree; what goes and stays, Stars, the 25 upgrades and the goals are Claude's |
| Ten quick buys from 4 to 49 Robux, first in SHOP and sold only there: no price buttons on the play screen | Nate wanted cheap deals that are easy to buy, and picked this from mockups on 2026-12-23 | Nate |
| A bought Frenzy runs two minutes, its parts pay 50% more and the smash meter goes on filling | Faster swings alone pay only 1 to 5% more, since most of a round is not smashing; without the meter it would cost the buyer fuses | Nate asked for two minutes; the pay and the meter are Claude's |
| Coins sold follow lifetime earnings up to x1,000 instead of x100 | A 25 Robux pack was worth 4 seconds of play at Divine, now 1 to 3 minutes on every machine | Nate asked for the link to lifetime earnings; the curve is Claude's |
| Lucky Potion replaces Zoom Shoes and doubles traits on new toys in all three machines, with the odds lists showing it | Roblox wants the true chance on show | Nate asked for it at 59 Robux for 30 minutes; traits only is Claude's |
| The player list sits bottom right above the sprint bar, and is one button on a phone; REPORT explains Roblox's menu instead of opening it | The only free corner on every screen; Roblox gives games no call for its report window | Nate asked for the list, card, tags and Roblox actions; the place, order by rebirths, visit button and what the card shows are Claude's. Nate asked for the posed avatar and the Premium tag; the wave, and Roblox Plus counting as Premium, are Claude's |
| The rebirth area lies under the smash zone, is built only on that player's screen and only for the trip, and has its own black, foggy light | It should feel like another dimension and cost nobody else a frame | Nate asked for the area, the opening pad, the galaxy, the dark light and the way back; the console, asking twice, visits without a reset and the order of the shots are Claude's |
| The rebirth trip is one camera move, and its title is Playfair Display Black with a gradient from white gold to blue | Nate wanted seamless transitions, organic camera movement and a grander REBIRTH | Nate asked; Claude chose the font, the colors and that the words become the tree's title |
| Toy machines are generous: the claw takes the nearest toy over a gap, X cards are half as common, and a cannonball counts a little further from a toy | Coming up empty is no fun | Nate asked for fewer empty results; the numbers are Claude's |
| Helpers in another Arcade get extra parts of their own; the owner keeps everything, Core included; anyone may help unless the owner says otherwise | Nobody loses by being visited, so visitors are welcome | Nate asked for co-op smashing and co-op hits; the shares, team boost, team hits, shared frenzy and the setting are Claude's |
| Short videos are filmed by the game itself on a test save, recorded by OBS and cut by a script; cameras stand far back so the toy, the player and the Arcade are all in the picture | It can run while nobody is at the computer | Nate asked for autonomous filming, the overlays and the wider view; how it is built is Claude's |
| Voice-overs come from Qwen3-TTS on Nate's computer, with voices made from written descriptions | Free, Apache 2.0, and no real person's voice is copied | Nate asked for a free local model, one mp3 a line and funny voices, a Jamaican one among them, and picked the British granny for the videos; the model and the characters are Claude's |
| Timed rewards pay coins that are not earnings, grow with the claw machine, and start again each day; friends on the server add 10% to sales, up to three; an invite pays both sides for new players only | They reward staying without skipping the game, and invites cannot be farmed with old accounts | Nate asked for the window, the times, the art from coins to rare chests and the coin rain; amounts, the daily reset and all friend rewards are Claude's |
| 28 charms, four a rarity, 1 in 8 Cores of won toys, no repeats until a row is full, coins for each and for a full row, a small power each that a full row doubles, never for Robux | Something to hope for in every Core, and worth having | Nate asked for more collectibles, approved the mock-ups, then asked for charms made like toys with better rewards; the figures, powers, odds and coins are Claude's. Also Claude's: a full row's Cores hold none, and the BOOK never names a charm row as the next goal |
| A purchase or gift opens on the whole screen, in the same scene as the timed chests, instead of a ticket at the top | What was paid for should feel like opening loot | Nate asked for the pop-up, the icon, the rewards in order and one shared system; opening by itself, when it waits, wrapped gifts and the press-through are Claude's |
| Each rarity's reveal has its own particle effect, told apart by motion and shape, written once for the world and the screen | A rarity should be felt before its label is read | Nate asked for individual effects per rarity; the seven ideas are Claude's |
| What pays for a play goes into a real opening on the machine first, in 0.8 seconds, as the first phase of each game | It makes the machine feel real, and one camera move costs no extra waiting | Nate asked for the animation, a real spot and quick; the openings, the coin, the skip and the time are Claude's |
| A new Arcade is empty and is bought thing by thing with buttons on the floor; 440,000 for the Toy Cannon (44,000 before every coin number grew ten times, 2026-12-25); red, green and gold buttons; the Golden Arch only for VIP | Something to buy every minute from the start, and room for looks and themes later | Nate asked for it, picked the button and the colors and approved the build animation; the order, the other prices, three buttons at a time and old saves keeping everything are Claude's |
| Eleven parts of the Arcade have five looks each, bought in UPGRADES or at a Blueprint Table; each step adds a small bonus and survives a rebirth | A long goal for coins that shows in the room | Nate asked for the stages, the list of parts, one central menu, a spot in the room and rugs, and approved the looks; prices, bonuses, the table and the light that spreads are Claude's |
| The BOOK's toys are one scroll with a panel beside it; the toys' set rewards pay by themselves | Easier to browse, and removing the claim buttons loses nobody their coins | Nate asked for the scroll, colors, the panel and no rewards strip; paying by itself is Claude's |
| Admin commands and their panel obey one Roblox account, by its UserId, asked on the server for every command; not the group's owner, a rank or a list | The code is public, so the lock may not depend on anything being secret | Nate asked for one account only, commands that never show in chat, /adminchat and a panel opened with /; the commands, asking twice for dangerous ones, and a reset keeping what Robux bought are Claude's |
| The claw starts at 3 dice and goes to 7; nine kinds, one matching set; bad, good and rare rolls up to a DIVINE ROLL that always makes the toy Divine | Every play can become the best one ever, and there is always a next die to want | Nate asked for the tiers, 3 to 7, the rare rolls, x10 and x100, and picked the set and the Divine; names, odds, prices and what old saves keep are Claude's |
| On-screen particles are Roblox's ParticleEmitter2D with twenty animated sheets drawn for this game, and the handmade ones are gone | Richer, and nothing runs per frame | Nate asked for Roblox's new effects, better looks, many animated effects used together, and a before and after; the sheets, the layers, the limits and not using the VFX Studio plugin (its effects need its own runtime) are Claude's |
| Stepping into the glowing area at a sell stand sells: ten free for everyone, then the Sell Instantly pass at 99 Robux; its sign rolls out into the sell card | Selling is the step new players miss, and the pass sells itself by being tried | Nate asked for the system, ten sells, 99 and a label that grows into the prompt; counting only walk-up sales, Rusty's cart and one offer ever are Claude's; the old gold card afterwards is Nate's |
| Whoever stands near sees another player's plays at all four machines, the toys in them and the prize, which is held overhead under a sign | An Arcade full of people should look like one, and a rare win is worth showing off | Nate asked for plays visible on others' screens and everything co-op connected; the held prize, the sign, 80 studs, three shows at once (one on a slow device), quieter sounds and no reward for watching are Claude's |
