# Previews: see it without Studio

Every tool here runs the game's own code on the mock engine and draws the result, so mistakes show in seconds. A preview is not proof: glow, brightness, physics, real fonts and frame rate are only close. Label the pictures "preview".

## Setup, once per container, outside the repo

```
mkdir -p /tmp/npm && cd /tmp/npm
npm i three esbuild @fontsource/{monoton,bungee-inline,londrina-solid,teko,bangers,silkscreen,nunito,figtree,lora,fredoka-one,luckiest-guy,playfair-display}
export NODE_MODULES=/tmp/npm/node_modules UI_FONTS=/tmp/npm/node_modules
```

They also need Playwright and, for films, ffmpeg. Run everything from the repo root. Each script's header lists all its options.

## Screens

```
lune run tools/ui-preview/dump /tmp/ui.json                 # add "loading" for the stand-ins, "plain" for no frame art
# ONLY=shop,live in front draws only the windows whose names start so
node tools/ui-preview/render.mjs /tmp/ui.json /tmp/ui [screen,screen]
```

Name the screens you changed: drawing all of them is slow. Useful ones: `hud-busy`, `hud-tablet`, `hud-page2`, `shop-deals`. Look at desktop and phone, and a tablet for anything on the play screen.

- **Any screen size:** `SIZE=640,360,touch lune run tools/ui-preview/dump /tmp/s.json`, then `node tools/ui-preview/check.mjs /tmp/s.json /tmp/s` draws the play screen and every window at that size (`WINDOWS=items,shop` for some, `BIG=1` for the longest names and largest numbers) and lists what spills, hangs off, is under 9 pixels or too small to tap. Worth running: `640,360`, `667,375`, `734,372` (a notch) and `932,430` with `touch`; `1024,768,touch`; `1366,768`; `1920,1080`; `2560,1080`.
- **Cards over loose pieces:** `lune run tools/ui-preview/tags /tmp/tags.json`, then `render.mjs`: every rarity, piles, a Core, a full bag, far and phone sizes.
- **Health bar arriving and leaving:** `lune run tools/ui-preview/healthbar /tmp/hb.json [phone]`, then `popups.mjs`.
- **Player list, card and name plates:** `lune run tools/ui-preview/players <out>` with six players (add `bubbles` for chat bubbles over the plates, near, far and from above), then `world.mjs` on its `world.json` for the backgrounds and `render.mjs` on its `ui.json`.
- **A new player's first two rounds, step by step:** `lune run tools/ui-preview/first_round <out> [phone]`, then `world.mjs` on each `*.world.json` and `render.mjs` on `ui.json` with those behind.
- **The claw's toy card, all 15 rarities:** `lune run tools/ui-preview/cards /tmp/cards.json [phone] [calm] [still]`, then `popups.mjs`.
- **Owner cards at the doors:** `lune run tools/ui-preview/owner_boards <out> [phone] [film] [pictures=<folder of name.png, as a path from here>]`, then `world.mjs` on its `world.json` and `render.mjs` on its `ui.json` with that folder behind (`film`: `popups.mjs` on `screen.json` over the picture).
- **Admin panel:** `lune run tools/ui-preview/admin /tmp/ui.json`, then `render.mjs`: every tab, the picker, a question; desktop and phone.
- **Chat:** `lune run tools/ui-preview/chat /tmp/chat.json`, then `render.mjs`: playing, closed, CHAT, NEWS, typing; desktop, tablet, phone, and with voice chat's buttons.
- `lune run tools/ui-preview/popdeals <out folder>` draws and films the pop-up deals.
- `lune run tools/ui-preview/shop_plan <out.json>` draws the shop, item pages, USE buttons (`burger_frog plus`: Roblox Plus).
- **The glowing sell area:** `lune run tools/ui-preview/sell_area <out>`, then `world.mjs <out>/<name>.json <out>/<name>` for `on`, `off` and `stage2` to `stage5`. `Write.beams` in a world.json draws plain Beams.
- **The sell stand's sign:** `lune run tools/ui-preview/sell_sign <out> [phone]`, `world.mjs` on its `world.json`, then `render.mjs <out>/ui.json <out>/ui "" <out> 1`: far, closer, unrolling, open, the pass offer, plain.
- **Prompt motion:** `lune run tools/ui-preview/prompt_styles /tmp/p.json`, then `popups.mjs`: a computer's and a phone's, side by side.
- **Pop-ups:** `lune run tools/ui-preview/popups /tmp/pop.json [phone]`, then `node tools/ui-preview/popups.mjs /tmp/pop.json /tmp/pop` (a list such as `huge-sale+45` gives stills).
- **Leveling workers up in the Arcade:** `lune run tools/ui-preview/worker_signs /tmp/ws [phone]`, `world.mjs` on its `world.json`, then `render.mjs <out>/ui.json <out>/ui "" <out> 1`: far, closer, the card, a walking worker's tag.
- **One still of every pop-up:** `lune run tools/ui-preview/popup_sheet /tmp/sh.json [phone]`, then `popups.mjs` with the shot names (`t-found`, `b-sold`, ...).
- **Worker news flying to the HUD:** `lune run tools/ui-preview/worker_news /tmp/wn.json [phone]`, then `popups.mjs`.
- **A sale:** `lune run tools/ui-preview/sale /tmp/s [small|huge] [phone]`, `trail.mjs /tmp/s`, then `popups.mjs /tmp/s/screen.json /tmp/s/ui "" /tmp/s/trail.mp4`.
- **Badges:** `lune run tools/ui-preview/badges /tmp/b.json`, then `node tools/ui-preview/render.mjs /tmp/b.json /tmp/b`.
- **Title screen and the map behind it:** `lune run tools/ui-preview/world /tmp/world.json`, then `node tools/ui-preview/world.mjs /tmp/world.json /tmp/tour`. `W=844 H=390` in front gives a phone's shape. To judge what a player sees, put the camera 12.5 studs behind them and 3 above their head, not at their eyes.
- **Loading screen:** `lune run tools/ui-preview/loading /tmp/l.json [phone|tablet|tall|2560x1080] [slow|empty] [still]`, then `popups.mjs`; a picture of the title as its last argument shows behind the lift.
- **A title window opening and closing:** `lune run tools/ui-preview/title /tmp/t.json [phone]`, then `popups.mjs`.
- **Sun rays:** `lune run tools/ui-preview/rays /tmp/r.json [soft|golden|bold]`, then `world.mjs` the same way.
- **UPGRADES moving:** `lune run tools/ui-preview/upgrades <out.json>`, then `popups.mjs`; `tiers` draws everything at every tier.
- **Gear in the Arcade:** `lune run tools/ui-preview/gear /tmp/gear`, then `world.mjs /tmp/gear/world.json /tmp/gear/s`; add `magnet 4 6` for a film of it going from level 4 to 6, then `trail.mjs /tmp/gear`.
- **Upgrade stands:** `lune run tools/ui-preview/stands /tmp/st [old|film claw]`, `render.mjs /tmp/st/sign.json /tmp/st/signs`, then `trail.mjs /tmp/st` (0 to 2 whole machines with a player, 3 to 11 the stages). The cards at them, in place: `stands /tmp/pc prompts [phone|film]`, the same two steps, then `bash tools/ui-preview/over.sh /tmp/pc`.
- **Keepers:** `lune run tools/ui-preview/keepers /tmp/kf`, `render.mjs /tmp/kf/sign.json /tmp/kf/signs`, then `trail.mjs /tmp/kf` (0 and 1 are the shelf, 75 on the rebuild). The window: `ONLY=upgrades-keepers` with `dump`.
- **ITEMS moving:** `lune run tools/ui-preview/items <out.json> [phone]`, then `popups.mjs`. `upgrades <out.json> bags` draws every bag.
- **Tooltips:** `lune run tools/ui-preview/tooltips <out.json>`, then `render.mjs`; add `film` and use `popups.mjs` to see them open and close. The `tip-` screens of `dump` show them on the play screen.
- **A timed reward:** `lune run tools/ui-preview/rewards <out.json>` draws every model; `film [phone] [stage id]` after it films a chest being opened, for `popups.mjs`.
- **Daily chests:** `lune run tools/ui-preview/daily <out.json> [phone] [day 1-7] [done]`, then `popups.mjs`: the page, that day's chest opening, the way back; marks `page`, `charge`, `burst`, `prizes`, `back`.
- **Charms:** `lune run tools/ui-preview/charms /tmp/ch [charm id]`, then `world.mjs /tmp/ch/world.json /tmp/ch` for the cabinet and `trail.mjs /tmp/ch` for one being found.
- **A purchase:** `lune run tools/ui-preview/reveal <out.json> [phone] [item id] [from=NAME] [to=NAME] [more=item id]`, then `popups.mjs`: the full-screen reveal, a gift, two in a row.
- **"1 in N" and the reveal's cards:** `lune run tools/ui-preview/odds /tmp/o.json [phone] [toy=id chance=1e-7]`, then `popups.mjs`: every rarity in turn, marks `rare`, `rare_done`.
- **SHOP moving:** `lune run tools/ui-preview/shop <out.json>`, then `popups.mjs`: the shine, scrolling, an item's page, a gift.
- **Goal trail:** `lune run tools/ui-preview/trail /tmp/trail [still]`, then `node tools/ui-preview/trail.mjs /tmp/trail [20,60]` (no list makes `trail.mp4`).
- **Ceiling line:** `lune run tools/ui-preview/line /tmp/line`, then `node tools/ui-preview/trail.mjs /tmp/line`: the arm, the hatch, a toy sent next.
- **A rebirth:** `lune run tools/ui-preview/rebirth /tmp/r [phone] [at=0.5,3.6]`, then `trail.mjs /tmp/r` for the places and `popups.mjs /tmp/r/hud.json /tmp/r "" /tmp/r/trail.mp4` to lay the screen over them (stills: `popups.mjs <hud.json> <out> 60 <picture>`, which keeps the phone size). The room alone: `tools/ui-preview/cosmos`. The window: `ONLY=rebirth` with `dump`.
- **Signs:** `lune run tools/ui-preview/signs /tmp/s`, then `render.mjs /tmp/s/sign.json /tmp/s/signs` about 15 names at a time, then `trail.mjs /tmp/s 0,1,2` with the numbers it printed.
- **Watching another player:** `lune run tools/ui-preview/spectate /tmp/sp`, `trail.mjs /tmp/sp 0,1,2,3,4`, then `render.mjs /tmp/sp/screens.json /tmp/sp/seen f-001,f-003 /tmp/sp 1` for the sign.
- **Teleport:** `lune run tools/ui-preview/teleport /tmp/tp [phone|desktop] [seed]`, draw the play screen with `render.mjs`, then `node tools/ui-preview/teleport.mjs /tmp/tp`.

## The Arcade's stages

- **Rooms:** `lune run tools/arcade/export /tmp/ar`, `render.mjs /tmp/ar/sign.json /tmp/ar/signs`, then `node tools/arcade/shoot.mjs /tmp/ar <out> room:4,room:mix`.
- **Upgrades as they play:** `lune run tools/arcade/live /tmp/af film floor:4,sell:3`, then `node tools/arcade/film.mjs /tmp/af /tmp/ar` for mp4s, or with `5,13,23` for those frames.
- **Menu:** `lune run tools/arcade/live /tmp/al menu [phone]`, then `render.mjs`.

## Build buttons

The running game, server and client: the arrival, a claw machine building itself, and the button green, red and gold.

```
lune run tools/tycoon/live /tmp/live          # add: phone. It prints what each numbered picture is
node tools/ui-preview/trail.mjs /tmp/live 1,5,9,10,11
node tools/ui-preview/render.mjs /tmp/live/screens.json /tmp/live/seen f-009,f-010 /tmp/live 1     # with the screen on top
```

For `phone`, rename the pictures `f-009-phone.jpg` before the last step. The white pictures glow more here than they should.

The mockup Nate approved first, with films and a page to walk around in. `tools/tycoon/things.json` is its own list with its old prices, `engine.js` its animation, `clips.json` the films:

```
lune run tools/tycoon/export /tmp/ty && node tools/ui-preview/render.mjs /tmp/ty/sign.json /tmp/ty/signs "" "" 1
lune run tools/tycoon/sign /tmp/tysign.json && node tools/ui-preview/render.mjs /tmp/tysign.json /tmp/ty/cards
python3 tools/tycoon/pack.py /tmp/ty /tmp/tysign_prices.json /tmp/ty/data.json
node tools/tycoon/film.mjs /tmp/ty/data.json /tmp/ty/films claw 0.5,2.4,6     # stills; no times films it, run 4 at once
python3 tools/tycoon/sound.py /tmp/ty/films
python3 tools/tycoon/site.py /tmp/ty/data.json /tmp/ty/films /tmp/ty/cards /tmp/ty/site 0.187.0     # the page to walk around in
```

## Characters

`lune run tools/ui-preview/cast /tmp/cast.json`, then `node tools/ui-preview/world.mjs /tmp/cast.json /tmp/cast`: everyone from the front and back.

## Conversations

`bash tools/ui-preview/talk.sh /tmp/talk [penny,gus]` draws every conversation over the real map, desktop and phone.

## Particles on a screen

`lune run tools/ui-preview/effects film.json tierup perfect`, then `node tools/ui-preview/effects.mjs out.mp4 film.json`. A second film, made in an older worktree, shows both side by side. More: `docs/reference/particles.md`.

## Highlights

`lune run tools/highlights/film /tmp/h.jsonl <new|old> [seconds] [claw model] [all|toy|npc|machine|pile|fly|rarity|stands|traits|crowd|few]`, then the weapons `render.mjs`.

## Claw

The upgrade card and the result card are `upgradecard` and `upgraded` of `tools/ui-preview/dump`, with `-phone` for a phone. The result card moving, for all three machines: `lune run tools/ui-preview/upgraded /tmp/up.json [phone]`, then `popups.mjs` (marks `claw`, `drop`, `cannon`, `divine`).

```
lune run tools/claw/film /tmp/claw.json [phone] [tier=N] [kind=1..9] [dice=3..7] [skip] [cards=push_left,hold,gold,pull,star]
node tools/claw/render.mjs /tmp/claw.json /tmp/claw [aim+20,carry+60]
```

`burst` is the moment the prize goes off, and `burst..burst+90` films only that stretch to a video.

Other cards: `change`, `gold`, `star`, `twin`, `trait_golden` (any trait), `sweet`, `grow`, `enchant_fiery`, `rankup`, `jackpot`, `mythic`, `bigbang_galaxy`, `vault`, `divine_celestial`. Add `leave` to also film the claw taking the toy to the pad, `leave line` to the ceiling line, and `again` with a `toy=` for the quick version of a repeat win. `pad` shows the gamepad's hints; `shown+20` is the finished reveal. `insert` starts before PLAY is pressed, to see the ticket go in (`coin`: without tickets; it works for `drop` and `cannon` too), and `only` stops right after it.

## Toy Drop

```
lune run tools/claw/film /tmp/drop.json drop [phone] [tier=N] [stage=N] [kind=1..9] [cards=gust_left,shift,pegs,nudge] [nudge=2:A,5:D] [skip] [leave]
node tools/claw/render.mjs /tmp/drop.json /tmp/drop [chute+30,fall+20,land+12,shown+0]
lune run tools/machines/drops /tmp/drops.json && node tools/machines/drops.mjs /tmp/drops.json /tmp/drops    # the machines
```

Its windows are `drop`, `drop-odds` and `droppath` of `dump`, with `-phone` for a phone.

## Toy Cannon

```
lune run tools/claw/film /tmp/can.json cannon tier=6 [phone] [stage=N] [kind=1..9] [cards=gust_right,fuse,bigball,slow,extra] [show=8] [leave]    # a few minutes; a miss, then a hit
node tools/claw/render.mjs /tmp/can.json /tmp/can [aim+40,fly+8,fly2+14,result+30]
lune run tools/machines/cannons /tmp/c.json && node tools/machines/cannons.mjs /tmp/c.json /tmp/c    # the machines
```

Its windows are `cannon`, `cannon-odds` and `cannonpath` of `dump`, with `-phone` for a phone.

## Weapons

```
lune run tools/weapons/film hammer /tmp/hammer.jsonl r15 3
node tools/weapons/render.mjs /tmp/hammer.jsonl /tmp/hammer.mp4
```

Add `burger_frog player` to see it through the fight camera (`playerbig` for a Colossal toy); it prints the jumps and how often the toy hides the player. Every run of a combo differs, so judge the camera on several: `FROM=1` to `FROM=6`. `TIER=5` in front of the film command picks the stage; `burger_frog idle` only holds the weapon. To see every stage in a player's hands, and what cuts into the body: `lune run tools/weapons/stages /tmp/s.jsonl r6 hit hammer`, then render frame 0. To hear it, put `SOUNDS=/tmp/hammer.json` before the film command, then `python3 tools/weapons/sound.py /tmp/hammer.json /tmp/hammer.mp4 /tmp/heard.mp4`. Film both bodies (`r6`, `r15`). Add `burger_frog free` for a click with no toy near, `burger_frog final` (`finalbig` for a Colossal) for the finishing blow (the black bars are not drawn). `SQUEEZE=1` pulls Roblox's own camera in to the player's head from 2 to 5 seconds, as the real game does with something close behind them.

Smashing, then picking the pieces up from second 3.5, with the play screen laid over it (add `phone` at the end for a phone):

```
lune run tools/weapons/film rocket /tmp/r.jsonl r15 7 burger_frog loose 3.5 /tmp/r.hud.json
node tools/weapons/render.mjs /tmp/r.jsonl /tmp/r.mp4
node tools/ui-preview/popups.mjs /tmp/r.hud.json /tmp/r "" /tmp/r.mp4          # /tmp/r/popups.mp4
```

## Models

```
lune run tools/dump_models /tmp/models.json
python art/source/machines.py /tmp/models.json art/previews       # Blender: pip install bpy pillow numpy
node tools/machines/claws.mjs /tmp/models.json /tmp/claws          # the 21 claw machines
lune run tools/machines/morph /tmp/frames.jsonl rare2 rare3 && node tools/machines/video.mjs /tmp/frames.jsonl /tmp/upgrade.mp4
```

Bags on a body, a sheet or a film of the bars filling:

```
lune run tools/bags/export /tmp/b.json all r15 0.62 && node tools/bags/render.mjs /tmp/b.json /tmp/b.jpg
lune run tools/bags/export /tmp/f.json duffel r15 film && node tools/bags/render.mjs /tmp/f.json /tmp/f.mp4
```

## Toys and traits

Toys: `art/source/sheet.py`, or `python art/source/sheet_high.py toys_high2 <renders> <out.png>` for Legendary and up. Traits: `lune run tools/traits/export /tmp/traits.json`, then `node tools/traits/render.mjs /tmp/traits.json /tmp/traits`.

## Lessons

- `KeyCap` is never under 34 px, whatever size you ask: place what follows it from `cap.root.Size`.
- The line of help (`Controls.hint`) fills the bottom 50 px on a phone, 78 on a computer: draw no words there, and look for it in films.
- `render.mjs` opens every screen at once and can run out of memory: pass names.
- A tablet preview needs `TouchEnabled` set on the mock and a resize through the phone size.
- Judge brightness only from a Studio photo.
- `claw/render.mjs` lacks the newer fonts and stops with "Cannot read properties of undefined"; until it is fixed, check the claw's screens by drawing each film frame's `gui` with `ui-preview/render.mjs`.
- `render.mjs` ignores `UIAspectRatioConstraint`: give a picture `ScaleType = Fit`, or it shows stretched.
- A `ViewportFrame` inside a scaled billboard or card is drawn at its unscaled size: give the preview a picture there instead (`owner_boards pictures=`).
