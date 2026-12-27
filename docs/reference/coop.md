# Playing side by side

## Watching others play

Stand near somebody's machine and their play happens on your screen too: the claw, Toy Drop, Toy Cannon and Worker Chute, with the toys in them. Then they hold the prize over their head under a sign with its name and rarity.

1. `server/Spectate.luau` keeps one record for each play. A machine's game calls `begin`, `add` for each step, `win` and `finish`. Ten times a second it looks who came within `Near` studs or went past `Far`, and sends them the whole record (`show`), so whoever walks up halfway sees it from there.
2. While anybody watches, the player is told (`watched`), and `client/Peek` sends which toy or angle they are on, or how their capsule falls.
3. `client/Spectate.luau` gives the record to its show in `client/Shows/`, which moves that Arcade's real machine through the same rig as the player's own game. Everything is worked out on each screen from the record; no parts are sent.
4. Toy Drop's fall runs along with the player's own: their screen says when it starts and each push. Every show runs a little behind, so when the player is done or skips, a drop, a shot or a ride still plays to its end (`finishes`), faster if need be.
5. The won toy waits under the floor (`BeltQueue.holdRoom`) until it was held up. Skipping the claw's reveal goes straight to the prize.
6. Toys standing in the machines (`showToys`) are drawn for the nearest other Arcade only, and not on a slow device.
7. Short moments (`showMoment`): a finished toy, a sale's coins, a rebirth.

`BeltQueue`, `PlayStage` and the machines' upgrade animation (`Spectate.morphing`) tell the shows when to keep their hands off. Numbers: `Config.Spectate`.

# Smashing together

Walk into another player's Arcade and every weapon goes for their toy. The numbers are `Config.Coop`, the math `src/shared/Coop.luau` (pure), who may do what `src/server/Coop.luau`, the hit itself `src/server/Features/Smash.luau`.

## What everyone gets

- **The owner** keeps every part and the Core, at full value, whoever broke them off. Help never costs them anything.
- **A helper** drops parts of their own on top: `Share` of what they broke off, in value and bag space. Only they can pick those up. They pay at most like a toy `TiersAbove` rarities over the helper's own claw, so visiting a rich friend does not skip the climb.
- **When it breaks,** every helper with at least `Least` of the smashing gets a bonus piece, and both banners say who did how much.
- **Nothing is saved** about helping, apart from the owner's setting.

## Hitting together

- **Team boost:** each extra player who hit the toy in the last `Active` seconds makes every hit `Boost` stronger, up to `MaxBoost`. The TEAM label under the health bar shows it.
- **Team hit:** two players' hits within `Together` seconds. The second is `TeamHit` times as strong, and both screens show TEAM HIT!, at most every `Again` seconds.
- **One smash meter per pad,** the owner's. Everyone fills it, and a frenzy readies and speeds up everyone at the pad.

## How it works

1. Ten times a second the server finds which Arcade a player is in (`Near` and `Leave` studs from its pad) and sends `coop` when anything changed: whose toy, whether they may help, the toy (not one just won that its owner has not seen), the team, and that pad's meter on arriving.
2. `client/Coop.owner()` says whose toy is being smashed. `React.toy()` with no player follows it, and with it aiming, combos, the pad edge, the fight camera and the numbers. A new feature that wants "the toy being smashed" calls `React.toy()`; one that wants the player's own passes the player.
3. A press carries `host`. The server checks it is the Arcade they stand in, that its owner allows it, and that the toy has landed.
4. A loose piece knows its own pad (`piece.area`), because a helper has pieces in two places. `Loose.list`, `count` and `left` take a pad's middle to count one place only: workers and the guide card look only at home.

## Who can help

The setting "Who can help you smash" (`coop`): OFF, FRIENDS or ALL (default). Friends are Roblox friends, asked in the background and asked again at each visit.

Checks: `bash tools/test.sh spectate coop coop_play loose`.
