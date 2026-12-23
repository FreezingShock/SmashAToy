# What has been seen in Studio

The one list of what works in real Roblox Studio. A feature that is not under "Seen" has only passed the mock tests. Add a row to "Still to check" when you merge something visible; the Studio thread moves it up once it has looked. One row per feature, and replace a row instead of adding a second one.

## Seen

| Feature | Area | Seen | Result |
|---|---|---|---|
| Win, smash, collect, sell, upgrade | economy | 2026-12-22 | Works. Uncommon in about 1.5 minutes, Rare in about 6 |
| Claw game, arrows, reveal, odds page | claw | 2026-12-22 | Works; Nate: "absolutely amazing" |
| Claw machine stages to Divine, upgrade animation | models | 2026-12-22 | Works, about 107 fps or better on the desktop |
| Sun rays, lit air, atmosphere off, lighting numbers | map | 2026-12-22 | Works: 118 fps on desktop at the spawn (worst 14 ms), 120 in the phone preview; the hall does not wash out. `Lighting` reads `Lights`' own numbers. Nate chose `bright` |
| All 14 weapons | smashing | 2026-12-22 | Work, about 120 fps, nuke and black hole included |
| Mythic and Divine toys | toys | 2026-12-22 | Break in about 15 s with a level 12 hammer |
| Traits (Galaxy), trait cards in the reveal | toys | 2026-12-22 | Work on a computer |
| Six 418-part toys and 360 loose parts | smashing | 2026-12-22 | 120 fps on the desktop client, with the old physics parts |
| Sale coins | hud | 2026-12-22 | Burst, fly to the counter, total counts up |
| Hotbar pages and keys, boost rings, TEST SAVE label | hud | 2026-12-22 | Work |
| Toy health bar | hud | 2026-12-22 | Reaches 0 as the toy breaks |
| Toy labels behind the goal arrow | hud | 2026-12-22 | Trait and size labels show through the claw machine's pane, which still looks clear, and the arrow covers them. Desktop only |
| Guide card | hud | 2026-12-22 | SMASH and GRAB steps, SHOW ME turns the camera |
| Proximity prompts | hud | 2026-12-22 | Work; Nate likes them |
| Talking to Penny at the bank, Rusty, Pip and Gus | characters | 2026-12-22 | Work |
| Hall, gallery, landmarks, walk-in shops, lights | map | 2026-12-22 | Work; brightness needed no more tuning |
| Bank (sell stand) | map | 2026-12-22 | Sign, sale and talk work |
| The chosen fonts, before Teko | ui | 2026-12-22 | UPGRADES, SHOP and PRIZES, desktop and phone |
| Voxel teleport and a death screen | map | 2026-12-22 | Work, 113 fps or better on the phone emulator |
| Title screen | ui | 2026-12-22 | First stops seen |
| SHOP and UPGRADES open from tray, title and counters | shop | 2026-12-22 | Work; one free test purchase |
| SHOP, one long page, item page, cart of three, gift screen | shop | 2026-12-22 | Work; drawers land on their section; 120 fps on desktop and the phone preview; the purchase pop-up stays in the header; Reduce flashing stops glints and motes |
| SHOP, buying from a card | shop | 2026-12-22 | Work on desktop and the phone preview: the green price goes straight to the buy step, the little cart and the card open the item's page, ADD TO CART shows the check |
| Sounds and the picker | effects | 2026-12-22 | All 344 files load. Nobody has judged loudness |
| Saving, API access on | economy | 2026-12-22 | Coins, claw level, bag and pad toy survive a rejoin |
| Studio test kit: both bridges, arm and disarm, skipped title screen, preset | studio | 2026-12-22 | Work |
| Voxel highlights in rarity colors | effects | 2026-12-22 | Work, about 120 fps: loose parts stay lit from the floor into the bag, Penny's counter and Rusty's cart are clean, the toy under the claw is readable |
| Gold Core highlight | effects | 2026-12-22 | Works: the beam stands out among about 240 big parts and is gone 0.15 s after pickup |
| Outlines that hug the model | effects | 2026-12-22 | No gaps and no lines on the front: Penny's counter, claw machines, Rusty, a Galaxy dragon in the reveal, toys with traits in the claw, a Colossal Galaxy toy on the pad, whole and half smashed. Complete right after walking round a machine. Five dragons with traits in view: 92 to 115 fps on the desktop, no clear cost from the blocks |
| Calmer outlines on big piles | effects | 2026-12-22 | Work: 97 parts are calm and easy to tell apart, the last 8 have clear outlines. The Common claw machine's gray line shows as the goal |
| Solid teller's booth, upgrades board on the door wall | map | 2026-12-22 | Work: walking and jumping from five sides never got behind the counter, F talks and E sells; the board is flat on the wall |
| Sound picks by L only, guide PLAY, odds, BACK | ui | 2026-12-22 | Work: no SOUNDS button, L opens the picker, PLAY with a free play starts the claw, odds read 1.6667%, settings from the title say BACK. The test save's first warning was not seen |
| Core price tag on top | effects | 2026-12-22 | Works by the numbers in six views, one slight overlap at the screen edge. Studio captures cannot draw always-on-top tags, so no photo with it on |
| SAVE badges with Reduce flashing | shop | 2026-12-22 | Work: all three rock with it off and hold still with it on |
| Final build from a new save | economy | 2026-12-22 | Win, smash, grab, sell and first upgrade work; no game errors in the output; 120 fps at the spawn and the pad on this PC |
| Floor arrows and wall clock | map | 2026-12-22 | Work: one shape, belt arrows match travel, the clock shows UTC and steps |
| Claw tickets, Cores and claw sign | claw | 2026-12-22 | Work on a computer: PRIZES uses a ticket, a Core shows its chip, SKIP and ALL charge the shown price |
| Goal trail's still end arrow | hud | 2026-12-22 | Works: the prompt opens at the arrow for Penny, Rusty and the claw |
| Spawning, respawn and rejoin | map | 2026-12-22 | A new save starts in the hall and MY ARCADE takes you in; death and rejoin put you in your room |
| Combos, shooting weapons, smash meter | smashing | 2026-12-22 | Work with a mouse: the five combo weapons land where you stood, shooting works away from the toy, the meter reaches ALMOST FRENZY |
| Toy queue, workers, quick buying | characters | 2026-12-22 | Six toys wait on the belt and sit on the pad as they rise, workers act within seconds, seven fast presses all counted |
| Sprint and hotbar pages | hud | 2026-12-22 | Work on a computer: faster with a draining bar, Shift does not lock the camera, Q and E page |
| Collection book and settings | ui | 2026-12-22 | Lay out well on a computer, 120 fps with the book open |
| Toy health bar only by the pad | hud | 2026-12-22 | Works: hidden at the claw, Penny's counter and in the hall, shows within 30 studs and hides past 34, and a blaster hit from 48 studs shows it for about 4 seconds |
| Swinging from the pad's edge | smashing | 2026-12-22 | Works with the hammer: slides out facing the toy from the middle (small and Colossal), from a corner and as a new toy rises, hits land, no snag |
| Mini Nuke on a Colossal toy, loose parts and piles | smashing | 2026-12-22 | Works on this PC: 241 loose parts, piles tagged "xN", 120 fps client, 34 ms worst server frame; walking over piles counts up |
| R6 characters with clothes, hair and hats | characters | 2026-12-22 | All 11 look right, no default name or health bar, the seven hall ones talk, joints move, 99 fps with one crew. Fails: a worker's torso is solid (Humanoid turns CanCollide back on) so walking into one blocks or lifts the player; the rocket display fills the right third of Max's conversation view |
| Sun rays without floor light | map | 2026-12-22 | Works: the floor is clean at the spawn, beside The Big Smash and around a smash pad; the rays, lit air and drifting dust still show |
| Auto-aim and hold to attack on a computer | smashing | 2026-12-22 | Works: rocket, blaster, disc, boom bundle, anvil, buzz saw and black hole hit and repeat with the pointer off a Colossal toy |
| Full bag: red pieces | smashing | 2026-12-22 | Works: loose pieces get a red outline |
| Arcade entrances from the hall | map | 2026-12-22 | All six doors look right: name fits, neon not blown out, bulbs. Riding the belt not tried |
| Buying, selling and rejoining | economy | 2026-12-22 | Smash, collect, sell at Penny, buy a bag, rejoin: the save kept coins, bag and level; no red errors from the game's server scripts |
| Goal lit in the trail's colors | hud | 2026-12-22 | Works on the Arcade doorway and Penny's counter, and is gone in her conversation |
| Fight camera (first version) | smashing | 2026-12-22 | Returns to exactly your own view. Fails: it goes inside a Colossal toy (screen solid blue after firing the anvil) and passes through the player's head entering a shot. Being reworked |
| Tooltips | ui | 2026-12-22 | Desktop and phone preview: cards open steady, stay on screen, close on pointing away and on a click, one at a time. Holding SHOP on the phone opens its card and not the shop |
| Fight camera, second version | smashing | 2026-12-22 | Works on a computer: anvil on a Colossal and a tiny toy and the nuke on a tiny one never go inside anything, 95 to 115 fps; OFF holds it still. A hammer combo on a Colossal toy was inside a room post for one frame |
| Easier start | economy | 2026-12-22 | Fails: a brand new player gets 0 coins and no free first toy (an empty save is read as an old one). Works: Steel hammer, 450 sack, Sir Quackers breaks in 2 hits, first upgrade 140. Biscuit Bot breaks in 1 |
| Six full crews at once; workers resting | characters | 2026-12-22 | 63 fps against 72 with one crew (five copies made on one screen); resting workers sit with limbs in place |
| Phone preview in the test kit | studio | 2026-12-22 | Fails: `phone` errors, the device simulator service is nil from the game's client |
| Walk through workers; Max's shot (branch of #213, not merged) | characters | 2026-12-22 | Sweeper, cashier and basher walked through (stocker stands against the claw machine). No rocket stand across Max |
| Menu button names (#218, not merged) | ui | 2026-12-22 | Desktop: bigger, centred, all six fit |
| Gear stands (#206, not merged) | shop | 2026-12-22 | Desktop: all six stands there; E bought one level, F bought all; LV and tier words spelled. Prompt cards not in captures |
| Toy collection wall (#208, not merged) | map | 2026-12-22 | Desktop, empty collection: 50 question marks, E opens the BOOK on that toy |
| Loose pieces on the toy (#211, not merged) | smashing | 2026-12-22 | Nuke: server worst 22 ms, client 94 fps, worst 23 ms. Pieces rest low; 2 or 3 sit with centres inside the toy |
| Outlines (#202, not merged) | effects | 2026-12-22 | Colossal toy outlined on its edges, no floating lines; 80 fps circling it |
| Phone preview fix (#222, not merged) | studio | 2026-12-22 | Works: phone, every window timed (worst frame 100 ms, UPGRADES), back to desktop |
| ITEMS rebuild (#212, not merged) | ui | 2026-12-22 | Desktop: toys, bags, tools show; PUT ON PAD swaps pad and queue. Phone: toys, bags and tools fit, stats scroll |
| Goal arrow and labels (#223, not merged) | hud | 2026-12-22 | Trait and size labels show through the claw pane; the arrow covers them; the pane still looks clear |
| Penny's one card (#210, not merged) | characters | 2026-12-22 | E sells, F talks; card is built (PARTS BUYER, TALK, SELL BAG). Its look is unchecked: captures leave prompt cards out |
| Calmer fight camera (#220, not merged) | smashing | 2026-12-22 | Small toy: 2 to 4 jumps. Colossal: still 23 to 52 studs about once a second, player hidden or off screen at times. No shake, tilt or zoom; never inside a part |
| Menu audit and number icons (#203, not merged) | ui | 2026-12-22 | UPGRADES, BOOK, PRIZES, hotbar tag, shop price tags right. Claw sign price had two coins (#225 removes the old one) |
| Toned-down hit effects and numbers (#219, second look) | smashing | 2026-12-22 | Toy and %/coin numbers readable close up; nuke on a Colossal gives one short flash, 62 fps, worst 30 ms. Thrown blocks' yellow outlines still busy. Captures leave the numbers out |
| Changelog on the title screen (#221, not merged) | ui | 2026-12-22 | Opens, OPEN ALL / CLOSE ALL, X back to the title; computer and phone sim. Release icons draw. Gamepad unchecked |
| New-player start and fresh saves (#224, not merged) | economy | 2026-12-22 | 50 coins, free Sir Quackers, not broken by one hit, sold for 156; coins kept after rejoin |
| Claw upgrade board (#225, not merged) | claw | 2026-12-22 | New board shows; buying Common II updates it. No coin by the price until #203 |
| Tooltips (#226, not merged) | hud | 2026-12-22 | Open without jumping, stay on screen, close on pointing away and click, one at a time: title, menu buttons, coins, bag, tickets, weapons, guide, UPGRADES, ITEMS, PRIZES, BOOK, SHOP, claw steps. Phone sim: holding SHOP opens its card only. Unchecked: controller, a Core, a boost |
| The combined build together | integration | 2026-12-22 | New save: free claw play, smash, grab, sell 250, gear stand buy and the toy wall's Book prompt work. Colossal Galaxy Kraken breaks and piles; four trait toys on the belt 87 fps desktop, 89 phone sim. Fails: the fight camera goes up behind the ceiling beams on the Colossal |
| Podium models stay in detailed cubes | effects | 2026-12-22 | UPGRADES, ITEMS and the gear stands keep one model before, during and after a change; no visible jump past 45 studs and back. Desktop 76 fps in UPGRADES, 87 in ITEMS, 73 at the stands; phone emulator 90 and 91. Levels were set on the server: buying at a stand's own prompt is not tested |
| 13 toys of `toys_high2.py` | toys | 2026-12-22 | Work: big pieces fall when cut, the book shows 8 toys in each top rarity. Nebula Serpent (458 parts) 75 to 86 fps on the pad, 58 at the machine's glass |
| Traits Wooden, Rusty, Inked, Chrome, Ruby, Glitched, Aurora, Celestial | toys | 2026-12-22 | All eight show on a toy; the TRAITS tab lists all 20, and a new card shows in the claw reveal |

## Still to check

| Feature | Area | Look for |
|---|---|---|
| Double click on HIRE, and leaving or shutdown mid-action | economy | With `TestSave` set: double click HIRE in UPGRADES, the worker is level 1 and charged once. Swing, then stop Play while the hammer is in the air, and press Play again: coins, bag and toy are as they were. Same while the claw is being played: the fee or ticket is back |
| Toy Drop, leaving mid-round and gamepad hints | drop | Stop the chute, then leave while the cards show: after rejoining the capsule is spent and the toy is on the pad. With a gamepad the hints say A, LB and RB, B; press a key and they change back |
| Fists and gloves | smashing | Press the held slot again (or slot 1) for Fists, then hold click on the toy: jabs, hooks, uppercut and a two-fist punch from several sides, standing upright, facing the toy and hitting it at your own height (small toys and Colossal), the toy breaks, the two punch sounds play (uploaded; may stay silent while Roblox reviews them). Upgrade Fists to levels 4, 8, 12, 16, 20 in UPGRADES: each pair of gloves shows on both hands (R6 and R15) without poking through, and are put away while a weapon is held. The pips under a tier not yet reached light in the tier held now. Phone: tap punches, dragging the camera does not. Gamepad R2 |
| The claw takes a won toy to its place | claw | Win with an empty pad, then with a toy on it, then the same common toy again. Full version for a first win or Epic and up, about a second for repeats. Look for: the wall covers the whole screen (phone too), the claw holds the toy as it leaves the hatch, the view is on the toy or back at the machine at the end, a click skips, nothing stays hidden |
| After the reveal: a big toy coming down | claw | On a phone, win a Colossal toy with an empty pad: toy, claw and its open arms stay on screen from the first moment, and the striped wall reaches both edges of the screen, notch side too. The same from Toy Drop |
| Full-screen covers on a phone | claw | In the iPhone preview, win a toy: the striped wall and the flash after the drop reach both edges, notch side too. The same for the dimming behind a timing game, the title screen's dark shade and its fade between views, and Reduce motion's fade. Nothing on the play screen shows up beside the notch that should not |
| Fists and gloves | smashing | Press the held slot again (or slot 1) for Fists, then hold click on the toy: jabs, hooks, uppercut and a two-fist punch from several sides, standing upright, facing the toy and hitting it at your own height (small toys and Colossal), the toy breaks, sounds play. Upgrade Fists to levels 4, 8, 12, 16, 20 in UPGRADES: each pair of gloves shows on both hands (R6 and R15) without poking through, and are put away while a weapon is held. The pips under a tier not yet reached light in the tier held now. Phone: tap punches, dragging the camera does not. Gamepad R2 |
| Health bar arriving and leaving | hud | Walk up to the pad with a toy and away again: each piece lands and leaves on its own, the meter comes from under the card, nothing stays missing or shrunk after stepping back and forth at the edge, and the labels row does not jump. Also a smashed toy and a phone |
| Hit numbers and bigger impacts | smashing | Passed on desktop, glow toned down. Look again at: a big break, whose flying pieces now have few and thin outlines; the last hit on a toy, whose number now drops below the SMASHED banner. Also Reduce Motion |
| Toy Drop, a whole round | drop | Left of your claw machine. Dev or a new save has 2 capsules. Hold E, look at ODDS, PLAY: the chute stops on a click, three cards, A and D as the ring closes, then the toy falls out of the bottom with the camera behind it into the claw's reveal and on to the pad. Then again, clicking as fast as you can, and once with F. Phone: numbers under the cups readable, buttons clear of the board. Frame rate during the fall |
| Toy Drop, its board and capsules | drop | Smash three toys: a capsule flies to the counter beside the tickets. Buy a step at its board: only this machine turns to cubes and back. Rarities past your claw say LOCKED |
| Easier start, the rest | economy | Once a new player gets the 50 coins and free toy again: the hammer looks Steel, parts jump in from about 9 studs, does two hits feel good, time to reach Rare |
| Hit numbers and bigger impacts | smashing | Passed on desktop, glow toned down. Look again at: the number, which now hangs in front of the toy instead of being drawn over everything (does a flying piece or your character cover it?); a big break, whose flying pieces now have few and thin outlines; the last hit on a toy, whose number now drops below the SMASHED banner. Also Reduce Motion |
| Hit numbers and bigger impacts | smashing | Passed on desktop with a small toy, number clear of toy, pieces and player. Look again at: a Colossal toy, where the number must stay in front as the camera swings round; the last hit, whose number drops below the SMASHED banner; a big break's thinner outlines in flight. Also Reduce Motion |
| Sun rays without floor light | map | No leaf shadows or round spots on any floor or smash pad; the rays, lit air and drifting dust look as before |
| R6 characters: walking through workers, Max's shot, the rest | characters | Walk into the cashier and other workers: you pass through; NPCs still stop you. Max's talk (all three lines): no rocket in front, and it is back on its stand after. Also six full crews, phone, sitting |
| Easier start: 50 coins, Steel hammer, magnet 3, 450-part sack | economy | On an empty TestSave: the hammer in hand looks Steel, a plain Common breaks in two hits, the toy fits the sack, parts jump in from about 9 studs. Does two hits still feel good? |
| Coin, bag and damage pictures beside numbers, shop price tags, claw sign | ui | UPGRADES, BOOK, guide card, hotbar tag, CLAW window, shop stands and the claw sign; phone too |
| Guide panel's step tabs as plates; rarity tags over the CLAW window's columns | ui | Tap the guide card; open the upgrade sign; phone too |
| Toy Cannon, a whole round | cannon | Dev: a save with a Mythic claw and the cannon built. Back left corner, hold E, PLAY. Hold the mouse on a toy, let go: the barrel follows, the ball goes where the dots pointed, the toy flies into the trapdoor with the camera behind it into the claw's reveal. Afterwards a hammer breaks it at once. Also: touch, a gamepad's stick and A, the frame rate while 23 toys slide |
| Toy Cannon, its cover, board and fuses | cannon | Below Mythic it is covered and its board says LOCKED. Build it: the cover turns to cubes and the first cannon stands. A frenzy sends a fuse to the counter left of the capsules |
| Arrival by MY ARCADE | map | At the door, turned to the machines: the claw's board is whole, no lamp post stands in it on an advanced save |
| Room layout by wall | map | In your room: claw and Toy Drop with their boards on the left, workers alone on the back wall, collection right, gear left of the door, UPGRADES and the buyer deal right of it. Walk up to each gear stand: the prompt is for the one in front of you, never its neighbour. Again since the first look: at the claw's upgrade sign only one card shows, never the Paper Sack's too; MY ARCADE stands you at the door facing the machines; walking in, a sign on the ceiling points to them |
| Gear upgrades standing in the Arcade | map | All on the door wall: bag, claw and the workbench with three left of the door, buyer deal by the bank. Each turns to you; E buys one level, F all you can pay for; voxels spell "LV 5" or the tier; prompts come back after. Then buy gear in UPGRADES and close it: the stand changes too. Card clear of the gear, desktop and phone; frame rate during a tier change |
| Upgrade animation, rebuilt and shared | effects | The claw machine at its sign, and a level and a tier in UPGRADES: small voxels, big blocks in the model's colors, the word readable, big blocks stack, burst into the new look. Frame rate at a Divine step, phone too |
| R6 characters with clothes, hair and hats | characters | All 11 look right and no default Humanoid name or health bar shows; they wave, talk, walk, work and sit with limbs in place; workers do not bump the player; frame rate with six full crews, phone too |
| BOOK footer small on a phone | ui | Open BOOK on the phone emulator |
| ITEMS rebuilt like UPGRADES, 11 bag models | hud | Press B. TOYS: tap a waiting toy, its voxels turn into it; PUT ON PAD spells ON PAD and the two swap on the pad and the belt. BAGS and TOOLS the same. Desktop and phone, frame rate while the voxels fly, a locked tool opens UPGRADES. The list of stats on the right scrolls (finger, wheel, gamepad), and each icon sits beside its number. The bag on the bench in your Arcade has its own shape |
| New claw upgrade board | claw | Stand by the claw in your Arcade: bulbs chase, the arrow bobs, header and price text are readable, the coin icon and price sit centred in the button, which is red when short and green once you can pay (sell a bag to watch it change), the back looks finished; buy a step and watch it rebuild |
| New UPGRADES sign | map | On your Arcade door wall: striped awning, three section tiles with readable names, arrows lighting upward, the crest bobbing; E still opens UPGRADES; nobody can get behind it |
| Easier start: 50 coins, Steel hammer, magnet 3, 450-part sack | economy | On an empty TestSave: the hammer in hand looks Steel, a plain Common breaks in two hits, the toy fits the sack, parts jump in from about 9 studs. Does two hits still feel good? |
| New claw upgrade board | claw | Stand by the claw in your Arcade: bulbs chase, the arrow bobs, header and price text are readable, the coin icon sits in the price button, the back looks finished; buy a step and watch it rebuild |
| New save format and starting kit | economy | On your own save: you start fresh with 50 coins and a free Sir Quackers that takes at least 2 hits; a rejoin keeps progress; join fps and no errors |
| R6 characters, the rest | characters | A worker does not block or lift a player who walks into them; Max's conversation view is clear of the rocket display; frame rate with six full crews; phone |
| ITEMS window in orange; BOOK footer small on a phone | ui | Open ITEMS, then BOOK on the phone emulator |
| Claw tickets, Cores and claw sign, the rest | claw | On a phone and with a gamepad |
| Climb rebalance: higher payouts from Rare up, Core pays half a toy, more ticket drops, cheaper late weapons and tools | economy | Play from a Rare machine up: do sales, tickets and upgrades feel rewarding, and how long to the next rarity |
| Hall decoration and "The Big Smash" centrepiece: walk it, sit-height benches, plants, art, hangings; phone frame rate (about 6,300 new parts); gallery machines gone; book still finds your claw's rarity | map | Walk from spawn to the statue along both sides of the belt and into your room |
| Loose voxels, rebuilt | smashing | Hammer, rocket and nuke on a big toy: pieces crack off, bounce, lie apart, a glowing slab and outline (gold on the Core, red with a full bag), value and space tags. Walk over them: they fly in and "+N" counts up by the bag. Frame rate during a nuke, desktop and phone. A second player sees the same pile |
| More pieces and piles | smashing | Break a Colossal toy with a level 1 Mini Nuke: up to 240 pieces cover the pad, same total value and bag space. Leave them 10 s: they join into piles tagged "x8". Client fps and the server's worst frame against 87 fps and 56 ms (build 03418d5), desktop and phone |
| Pieces bounce off the toy | smashing | Hammer and bat a big toy low and high: pieces that hit it bounce off, tumble down, some rest on low ledges, none float or hide inside it. Break their ledge: they drop. Walk round: all can be collected. Server worst frame on a level 20 Mini Nuke against 26 ms, client fps against 101, desktop and phone |
| Loose voxels, the rest | smashing | Red outline and pieces with a full bag; frame rate on a phone; a second player sees the same pile |
| More pieces and piles, the rest | smashing | Total value and bag space against the toy; phone frame rate |
| Toy health bar: heading row, hits estimate | hud | Name centered over the bar, clear of rarity and power; a long one (Kraken Treasure Galleon) slides back and forth, also while hitting; HITS LEFT before the first hit, changes with the weapon, never goes up after a hit; bigger tags, phone too |
| Swinging from the pad's edge, the rest | smashing | With Reduce Motion on the player stops about 2 studs from a small toy and still hits it |
| Combos, the rest | smashing | With Reduce Motion no jumps; a second player sees the same combo |
| Smash meter, the rest | hud | Sparks and FRENZY! at full, on a phone |
| Pixel labels | ui | Every trait and size has its own colors and trim, no squares on rarity tags; rows centred under the health bar and claw prize card; tags over toys in the claw machine, shelves and belt; book traits page has no empty box; PRIZES button clear of the book's rows |
| Goal trail, the rest | hud | Frame rate on a phone, no hitch when the goal changes |
| Dark orange edge on Cores | effects | The gold Core has a dark orange outline that shows against its own yellow and the beam, from close by and across the pad |
| Goal lit in the trail's colors | hud | Claw machine, toy (also while smashing it, and one with a trait), loose parts, counter with Penny, Rusty, Arcade doorway on a new save; goes out in a conversation and a claw game. The big arrow's outline stops at walls (look from the tool shop) and keeps up as the arrow grows with distance |
| Goal lit in the trail's colors, the rest | hud | Claw machine, toy (also while smashing it, and one with a trait), loose parts, Rusty; goes out in a claw game. The big arrow's outline stops at walls (look from the tool shop) and keeps up as the arrow grows with distance |
| Calmer outlines on big piles | effects | Break a big Common toy: with hundreds of parts only those by the player have an outline, a thin one, and the rest a narrow gray slab. Pick up until about ten are left: each has a clear outline again. A gold Core stands out in the pile. Then the Common claw machine as the goal: the gray end of its line shows against the hall. Hold the camera still for a second before a photo |
| Goal lit in the trail's colors, the rest | hud | Claw machine, toy (also while smashing it, and one with a trait), loose parts, Rusty; goes out in a claw game. |
| Cards over loose voxels and piles | smashing | Break a big toy: nearest pieces show a rarity-rimmed card with coins and bag space, further ones coins only; leave them 10 s for a pile's "x" count; a Core says CORE; fill the bag for red. Readable and not cluttered on desktop and phone |
| Arrow off the SMASH ZONE sign; goal after a sale | hud | From the door, the claw and close to the pad, with a small and a tall toy, the big arrow never covers the sign's letters. Sell with 5 or fewer parts left on the floor: the card goes on to WIN or SMASH |
| Calmer goal trail, smash pad outlined | hud | Win a toy and walk to the pad: no circle anywhere, the pad's deck has the voxel outline, and at the pad the toy has it instead. The trail is slimmer and slower but still easy to follow through the hall; the smaller arrow hangs over the toy |
| Labels behind the arrow | hud | Price tags over parts stay readable in a pile, and hide behind the toy, walls and arrow; prompt icons vanish behind the arrow and behind room walls; all of it on a phone |
| Goal trail hidden while talking | characters | Old Gus |
| Tooltips, the rest | ui | Controller: select a weapon or a tile. Phone: tap a Core. A boost's card counting down |
| Penny, Max, Tilly and Nova | characters | Desktop, one at phone size, one with a controller, two stacked prompts |
| Teleport: phone notch, tools in hand, real avatars | map | No bare strip beside the notch; face, hair and tool on a real avatar |
| Badge shapes and both pop-ups | hud | Their uploaded pictures, fit, the ticket rolling |
| Guide card, the rest | hud | WIN and SELL steps, the stamp, the drawer, a phone |
| UPGRADES: podium, tiers, weapon levels | shop | The podium's light, the shift's frame rate on a phone, quick buying, tier looks in the hand and on moving weapons, worker outfits |
| Fight camera, second version | smashing | The first one handed over cleanly at 87 to 112 fps but went inside a Colossal toy and the player's head. Seen: the anvil on a Colossal Kraken Treasure Galleon, never inside anything, 115 fps. Combos on a small toy are calm: 2 to 5 jumps in 8 s, the player hidden in 1% of frames. On Colossal ones it jumped every 2.9 s, but turned 82 to 93 degrees each time, swapped high for low views, and the ceiling frame covered the player in one frame of five; at 948613b the jumps were calm on both sizes; at 55da514 the body was out of frame in 12 to 15% of frames on a Colossal toy, and some hammer jumps turned 98 to 146 degrees; that was with repeated clicks, each pause sending the camera home; with the button held at 5e99aa2 the body was in view in 98 to 99% of combo frames; reworked since. Now: held hammer, bat, nunchucks, saw and drill on small and Colossal toys: the first stops from the player's side with the view about where it was, then one jump with each change of side, over 2 s apart, the player always in view, never near the floor. Test both holding and clicking (0.4 s apart with fists, 0.7 s with the hammer). Measure the trunk (LowerTorso or UpperTorso), not HumanoidRootPart, which waits at the pad's edge during a combo. Then anvil and nuke on a small toy: no frame inside the toy, the player, the ground or another model. Turn, zoom and walk during it; Action camera OFF, LOW, FULL; phone, gamepad, frame rate |
| Fight camera, second version, the rest | smashing | Each side of a combo snaps with a small bounce and holds still; turn, zoom and walk during it; LOW; phone and gamepad |
| Sprinting, the rest | hud | The bar by the jump button on a phone, L3 |
| Teko numbers | ui | Size and height in counters, badges, price buttons and odds |
| Touch controls | hud | Thumbstick and jump button leave while a window is open and come back |
| Ceiling line: the arm dropping the next toy, the hatch, SEND NEXT spots, SMASH ZONE sign, TOY LINE sign with stepped border | map | Smash a toy with 3 waiting; win one with the pad full; stand on a yellow ring; a Colossal toy; a second player's screen; frame rate |
| Signs with stepped borders everywhere | map | SMASH ZONE from both sides, SELL PARTS and SMASH BANK, TOY COLLECTION, WORKER and LOCKED, gear plates, both shops with name and price tags, PARTS BOUGHT, FIZZ BAR, TOY SHOWCASE, NEXT, the hall entrance, RICHEST SMASHERS: titles centered beside their icons, sharp, no flicker, edges and backs in color |
| Workers and stations, the rest | characters | Walking, lamps, toy size |
| Reactions, smash meter, frenzy | smashing | Eyes, bubbles, squeaks, the meter filling |
| Preloaded pictures | ui | Seconds per window on a fresh join, memory on a phone |
| Roblox's own purchase window | shop | Studio gives the test item at once instead of showing it. With real items: the green price on a card opens it with no page before it; closing it buys nothing. Also the card's buttons with a controller |
| SHOP, small fixes | shop | With Reduce flashing on, the labels on a prize's card and the rays behind the title's logo and pop-ups hold still. Scrolling on a real phone |
| Gifts | shop | Set `TestSave`. Two players (Test tab, 2 clients): BUY NOW, FOR A FRIEND, pick the other, headshots load, they get it and are told who sent it |
| The collection book, the rest | ui | Phone, gamepad, CLAIM ALL, NEW tags clearing |
| The collection book and settings on a phone | ui | Layout |
| Co-op smashing in others' Arcades | smashing | Test tab, 2 clients. Walk into the other's Arcade: a pop-up says you can help, the health bar shows their toy. Hit it with the hammer, a shot and the drill; both hit at once for TEAM HIT!; TEAM label and frenzy on both screens; each picks up only their own parts; the Core is the owner's; both banners name shares. SETTINGS, Who can help: FRIENDS and OFF stop strangers. Fight camera and frame rate with two smashing |
| Two players at once | integration | Another player's attacks, prompts in others' rooms, streaming, save lock |
| Walls, floors and neon, second pass | map | Walk-in shops inside and behind, corner columns, ceiling coffers and girders; frame rate on a real phone |
| Shops back to back | map | Walk in from the conveyor on both sides (6 studs), buy from a stand, talk to each keeper, follow the guide card to a shop |
| Small screens and a real phone | hud | Every window, tapping, frame rate |
| Gamepad | ui | Every window |
| Arcade entrances, the rest | map | Belt at 18 is fun to ride and cross |
| Auto-aim and hold to attack, the rest | smashing | A phone and gamepad; the other weapons; no stutter while a big toy is smashed |
| Flicker pass: faces in one plane are pushed apart at build (`Flush`); claw sign back, Arcade door frame and marquee underside redone, cactus moved off the gold arch | map | Look behind a claw sign, at both sides of every Arcade door and up under each marquee; walk the hall and a full-grown room looking for shimmer. Time the server's start: the pass looks at about 21,000 parts and its cost in Studio is unmeasured |
| Q and E, the rest | hud | Beside a prompt E works the prompt; typing in chat and leaving a talk do not page |
| Studio test kit, the rest | studio | toy, pad, autosmash, advance; open, windows, shot and cut, render, phone; do `where` coordinates hit with mouse input; the cutscene skips. The real-save refusal has only been read in the code |
| Shots, the rest | smashing | Shift lock, first person, phone, gamepad; a second player sees shots and turning |
| Seamless corners: wall layers, neon, ceiling beams, floor lines, shop walls, hall joints | map | Each Arcade's four corners (floor line, rails, cornice, ceiling cove), where two Arcades meet on the hall wall, the four hall ends, the smash pad's frame, the toy hatch, the neon word signs; brick and rail lines through a shop's back corners |
| Nothing on a wall cut by a pillar | map | Hall end pictures (one centred per bay), the upgrade stations and trophy sign in your room, the claw machine against the left wall, walkway plants, shop stands |
| One prompt card for Penny, Rusty, Max, Tilly and the gear stands | characters | One card at each: F talks and E sells or browses, E buys one and F buys all with a coin by each price; job labels fit; held buys fill under the right row; long prices stay inside the button; phone taps and controller Y and X |
| Toy collection cabinet, new: stepped shelves, a place for every toy, prices, a Book prompt on each | map | Stand at the right wall of your room: which toy the prompt picks on each shelf (top one included), that E opens its BOOK page, no prompt at the claw or bank, frame rate walking in with most toys won, desktop and phone |
| Toy collection pages: Legendary and up on page 2, glowing arrow buttons with a press and a page wipe | map | Click and tap both arrows with a tool held (page turns, no swing; a big toy covering a button takes the click and swings), from near and far, on desktop and phone; R and T in your own room, gamepad Y and d-pad up; the buttons sink, spark and sound; neon chevrons not blown out; spam them; no card overlap with a toy prompt on the bottom shelf; BOOK still opens from a toy on page 2 |
| Toy collection pages: Legendary and up on page 2, arrows on the plinth, R in your own room | map | Click and tap both arrows, press R, gamepad Y; no card overlap with a toy prompt on the bottom shelf; BOOK still opens from a toy on page 2 |
| Toy collection pages: Legendary and up on page 2, glowing arrow buttons with a press and a page wipe | map | Click and tap both arrows, R and T in your own room, gamepad Y and d-pad up; the buttons sink, spark and sound; neon chevrons not blown out; spam them; no card overlap with a toy prompt on the bottom shelf; BOOK still opens from a toy on page 2 |
| Toy collection pages: Legendary and up on page 2, glowing arrow buttons with a press and a page wipe | map | Click and tap both arrows with a tool held (page turns, no swing), from near and far, on desktop and phone; R and T in your own room, gamepad Y and d-pad up; the buttons sink, spark and sound; neon chevrons not blown out; spam them; no card overlap with a toy prompt on the bottom shelf; BOOK still opens from a toy on page 2 |
