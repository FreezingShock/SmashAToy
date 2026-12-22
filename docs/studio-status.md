# What has been seen in Studio

The one list of what works in real Roblox Studio. A feature that is not under "Seen" has only passed the mock tests. Add a row to "Still to check" when you merge something visible; the Studio thread moves it up once it has looked. One row per feature, and replace a row instead of adding a second one.

## Seen

| Feature | Area | Seen | Result |
|---|---|---|---|
| Win, smash, collect, sell, upgrade | economy | 2026-12-22 | Works. Uncommon in about 1.5 minutes, Rare in about 6 |
| Claw game, arrows, reveal, odds page | claw | 2026-12-22 | Works; Nate: "absolutely amazing" |
| Claw machine stages to Divine, upgrade animation | models | 2026-12-22 | Works, about 107 fps or better on the desktop |
| Sun rays, lit air, atmosphere off | map | 2026-12-22 | Works, about 120 fps, worst frame 13 ms: 153 beams at the spawn, 38 at a pad; phone preview 148 and 14. Seen at Brightness 0.25, set by hand |
| All 14 weapons | smashing | 2026-12-22 | Work, about 120 fps, nuke and black hole included |
| Mythic and Divine toys | toys | 2026-12-22 | Break in about 15 s with a level 12 hammer |
| Traits (Galaxy), trait cards in the reveal | toys | 2026-12-22 | Work on a computer |
| Six 418-part toys and 360 loose parts | smashing | 2026-12-22 | 120 fps on the desktop client, with the old physics parts |
| Sale coins | hud | 2026-12-22 | Burst, fly to the counter, total counts up |
| Hotbar pages and keys, boost rings, TEST SAVE label | hud | 2026-12-22 | Work |
| Toy health bar | hud | 2026-12-22 | Reaches 0 as the toy breaks |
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
| Sounds and the picker | effects | 2026-12-22 | All 344 files load. Nobody has judged loudness |
| Saving, API access on | economy | 2026-12-22 | Coins, claw level, bag and pad toy survive a rejoin |
| Studio test kit: both bridges, arm and disarm, skipped title screen, preset | studio | 2026-12-22 | Work |
| Voxel highlights in rarity colors | effects | 2026-12-22 | Work, about 120 fps: loose parts stay lit from the floor into the bag, Penny's counter and Rusty's cart are clean, the toy under the claw is readable |
| Gold Core highlight | effects | 2026-12-22 | Works: the beam stands out among about 240 big parts and is gone 0.15 s after pickup |

## Still to check

| Feature | Area | Look for |
|---|---|---|
| Core price tag on top | effects | Break a toy fully with big parts lying about and walk round the Core: no other price tag covers its tag, and tags that would are gone until you move. Always-on-top drawing on, as in real play |
| Solid floor arrows (hall, Arcade doors, belt) and the live wall clock | map | Arrows are one shape with no seams or flicker, belt and door arrows point the way of travel and inward; the two hall clocks show UTC and the second hand steps |
| Claw tickets and Cores | claw | Counter under the bag count with its countdown; a new or old save has 3; PRIZES shows TICKET on the newest machine and uses it; smash a toy, walk over the Core: a chip with its rarity appears, sometimes a ticket flies into the counter; selling clears the chips. Desktop and phone |
| Hall decoration and "The Big Smash" centrepiece: walk it, sit-height benches, plants, art, hangings; phone frame rate (about 6,300 new parts); gallery machines gone; book still finds your claw's rarity | map | Walk from spawn to the statue along both sides of the belt and into your room |
| Loose voxels, rebuilt | smashing | Hammer, rocket and nuke on a big toy: pieces crack off, bounce, lie apart, a glowing slab and outline (gold on the Core, red with a full bag), value and space tags. Walk over them: they fly in and "+N" counts up by the bag. Frame rate during a nuke, desktop and phone. A second player sees the same pile |
| More pieces and piles | smashing | Break a Colossal toy with a level 1 Mini Nuke: up to 240 pieces cover the pad, same total value and bag space. Leave them 10 s: they join into piles tagged "x8". Client fps and the server's worst frame against 87 fps and 56 ms (build 03418d5), desktop and phone |
| Toy health bar: heading row, hits estimate | hud | Name centered over the bar, clear of rarity and power; a long one (Kraken Treasure Galleon) slides back and forth, also while hitting; HITS LEFT before the first hit, changes with the weapon, never goes up after a hit; bigger tags, phone too |
| Claw sign: skip stages and upgrade all | claw | Press the sign: the window shows the path; SKIP and ALL charge the shown price and play one animation to the far machine, on a computer and a phone. Also with a gamepad |
| Combos: hammer, bat, nunchucks, drill, saw | smashing | Hold left click with no toy, then on the pad: strikes change each time, the body jumps round the toy, flips and leaves a ghost, the finisher comes over the top. Let go: it lands standing where you were, every time, also while walking, switching weapon, and when the toy breaks. The camera and the character stay put. Reduce Motion: no jumps. A second player sees the same combo |
| Smash meter, redrawn | hud | Hangs under the health bar, over the labels, all on one middle; fills with each hit; ALMOST FRENZY! from 75%; at full: sparks, FRENZY!, the seconds count down; "Reduce flashing" stops the blinking; phone too |
| Pixel labels | ui | Every trait and size has its own colors and trim, no squares on rarity tags; rows centred under the health bar and claw prize card; tags over toys in the claw machine, shelves and belt; book traits page has no empty box; PRIZES button clear of the book's rows |
| Server main script split into modules | economy | Nothing should look new. One full loop, one upgrade, one talk, a rejoin: no red errors in the server output |
| Backpack, TOOLS page with weapons still locked | ui | Open the backpack (B), then TOOLS, on a save that does not own every weapon: locked ones show a lock, and IN SHOP opens that weapon in UPGRADES. It used to crash there |
| Goal trail | hud | The last arrow stays put in front of the claw, Penny and Rusty, and stopping at it lets you sell to Rusty and Penny and play the claw. Solid voxel arrows lead to the claw, pad, counter, Rusty (parts in the bag, in the hall) and (new save, in the hall) your Arcade door; each has its colors; brightness of the neon; no hitch when the goal changes; frame rate on a phone |
| Goal lit in the trail's colors | hud | Claw machine, toy (also while smashing it, and one with a trait), loose parts, counter with Penny, Rusty, Arcade doorway on a new save; goes out in a conversation and a claw game. The big arrow's outline stops at walls (look from the tool shop) and keeps up as the arrow grows with distance |
| Goal trail hidden while talking | characters | Old Gus |
| Penny, Max, Tilly and Nova | characters | Desktop, one at phone size, one with a controller, two stacked prompts |
| Teleport: phone notch, tools in hand, real avatars | map | No bare strip beside the notch; face, hair and tool on a real avatar |
| Badge shapes and both pop-ups | hud | Their uploaded pictures, fit, the ticket rolling |
| Guide card, the rest | hud | WIN and SELL steps, the stamp, the drawer, a phone |
| UPGRADES: podium, tiers, weapon levels | shop | The podium's light, the shift's frame rate on a phone, quick buying, tier looks in the hand and on moving weapons, worker outfits |
| Sprinting and its bar | hud | The speed, the bar by the jump button on a phone, L3, Shift no longer toggling shift lock |
| Teko numbers | ui | Size and height in counters, badges, price buttons and odds |
| Touch controls | hud | Thumbstick and jump button leave while a window is open and come back |
| Smash pad, queue belt and hatch | map | Six toys and "+N WAITING", a Colossal toy, rejoining mid-drop, the belt in the way |
| Workers and stations | characters | They act within seconds; walking, lamps, toy size |
| Reactions, smash meter, frenzy | smashing | Eyes, bubbles, squeaks, the meter filling |
| Preloaded pictures | ui | Seconds per window on a fresh join, memory on a phone |
| SHOP, small fixes | shop | With the shop open, Reduce flashing on: the starred SAVE badges stop rocking at once, off: they rock again. The same for the labels on a prize's card and the rays behind the title's logo and pop-ups. Scrolling on a real phone |
| Gifts | shop | Set `TestSave`. Two players (Test tab, 2 clients): BUY NOW, FOR A FRIEND, pick the other, headshots load, they get it and are told who sent it |
| Buy buttons while a worker earns | shop | Presses never lost |
| The collection book, rebuilt | ui | Computer and phone: every page fits; the showcase turns, drags and hops (mouse and touch); tool and machine models face forward and are lit; NEW tags clear once seen; nothing from one tab stays on the next; item panels and benefit rows read well; long coin counts clear the tabs; CLAIM ALL pays both and coins fly; a full set wears the see-through COMPLETE stamp; gamepad reaches the arrows and shelves; frame rate with the book open |
| Settings window | ui | Layout on a computer and a phone |
| The collection book, settings | ui | Layout on a computer and a phone |
| Spawning | map | With a new `TestSave` name you start by the hall's spawn, the card says "Go to your ... Arcade!" and MY ARCADE takes you; die, and rejoin: both in your own room |
| Two players at once | integration | Another player's attacks, prompts in others' rooms, streaming, save lock |
| Walls, floors and neon, second pass | map | Walk-in shops inside and behind, corner columns, ceiling coffers and girders; frame rate on a real phone |
| Shops back to back | map | Walk in from the conveyor on both sides (6 studs), buy from a stand, talk to each keeper, follow the guide card to a shop |
| Small screens and a real phone | hud | Every window, tapping, frame rate |
| Gamepad | ui | Every window |
| Arcade entrances, marquees and colours; faster hall belt | map | All six doors from the hall: name fits, logo clear of lamps and trusses, neon not blown out, bulbs run; belt at 18 is fun to ride and cross |
| Auto-aim and hold to attack | smashing | Hold the button by the toy with each weapon, pointer off the toy: swings, shots and throws all go for one good spot on your side and repeat (cooldown weapons when ready). Also a phone and gamepad, and no stutter while a big toy is smashed |
| New toy rising through the pad | map | Win toys and let the queue feed the pad, many in a row, big and Colossal ones too, holding the mouse button: every toy ends sitting on the pad, none hanging above it. Also on a second player's screen |
| Flicker pass: faces in one plane are pushed apart at build (`Flush`); claw sign back, Arcade door frame and marquee underside redone, cactus moved off the gold arch | map | Look behind a claw sign, at both sides of every Arcade door and up under each marquee; walk the hall and a full-grown room looking for shimmer. Time the server's start: the pass looks at about 21,000 parts and its cost in Studio is unmeasured |
| New toy rising through the pad | map | Win toys and let the queue feed the pad, many in a row, big and Colossal ones too, holding the mouse button and swinging as each one arrives: every toy ends sitting on the pad, none hanging above it. Also on a second player's screen |
| Leaf shadows, stronger lit air, lighting numbers | map | The lit air in the hall was faint in the 2026-12-22 photos and is now about half again as strong: shafts look solid from the side, and the view down the hall is not white. The redrawn leaf shadow (needs its upload). After a fresh Play with nothing set by hand, `Lighting` reads Brightness 2 and ClockTime 14, from `Lights`. |
| Q and E turn the hotbar pages | hud | With more than ten weapons: Q and E page, the keycaps show on the arrows; beside a prompt, E works the prompt and does not page; typing in chat does nothing; Q to leave a talk does not page |
| Studio test kit, the rest | studio | toy, pad, autosmash, advance; open, windows, shot and cut, render, phone; do `where` coordinates hit with mouse input; the cutscene skips. The real-save refusal has only been read in the code |
| Shots with no toy, auto-target, facing | smashing | Away from the toy (hall too), click floor, wall and sky with all eight shooting weapons: each fires there and the character turns. Walk backward from the toy while firing: it keeps facing the toy without jitter. Point at the toy from across the room: it is hit. Shift lock, first person, phone, gamepad; a second player sees shots and turning |
| Seamless corners: wall layers, neon, ceiling beams, floor lines, shop walls, hall joints | map | Each Arcade's four corners (floor line, rails, cornice, ceiling cove), where two Arcades meet on the hall wall, the four hall ends, the smash pad's frame, the belt hatch, the neon word signs; brick and rail lines through a shop's back corners |
| Nothing on a wall cut by a pillar | map | Hall end pictures (one centred per bay), the upgrade stations and trophy sign in your room, the claw machine against the left wall, walkway plants, shop stands |
| Toy health bar only by the pad | hud | It and the smash meter go away in the hall and across the room (claw, counter) and come back near the pad, without replaying the damage |
| Solid teller's booth, upgrades board on the door wall | map | Walk and jump at Penny's counter from the front and sides: you cannot get behind it, and E still sells and F still talks. The UPGRADES board hangs framed on the door wall, no pillar through it, and the camera never gets behind it |
| Sound picks button moved, clearer words, guide PLAY, BACK | ui | No SOUNDS button on the play screen; L or OPEN under the settings opens the picker. With a free play or ticket the guide's PLAY starts the claw at once, otherwise PRIZES. Odds read like 1.6667%. Settings from the title say BACK. A test save's first warning shows an "i", not a blank badge |
