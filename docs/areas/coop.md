# Co-op

What players see and do of each other: watching plays at the machines, prizes and big moments, and smashing together.

**Read:** [coop](../reference/coop.md), both halves: watching and smashing.

**Check:** `bash tools/test.sh spectate coop coop_play messages`, and the suite of a machine whose play you touched. Then draw it: `tools/ui-preview/spectate.luau` ([previews](../guides/previews.md)).

## Rules

- A machine's moving parts are moved by its rig (`ClawRig`, `DropRig`, `CannonRig`, `ChuteDoors`), for the player's own game and for a show alike. Never move them in one of the two only.
- A new step in a machine's game needs `Spectate.add` on the server and its half in `client/Shows/`, or others see it stop there.
- What a screen says about its aim (`peek`) moves pictures only. It is checked, limited and never decides a win.
- Others learn a prize no sooner than the player may know it, and it stays off the pad and the health bar until it was shown.
- Test a play with the player skipping everything: `seen` can arrive while the ball is still in the air here. Tests that waited politely missed exactly that.
- A show stops when its player leaves, dies, steps back or walks off, and puts every part back.
- Nothing is sent when nobody is near. Shows and idle toys are capped, and a slow device gets fewer (`Config.Spectate`).

## Gaps

- Never seen with two real players on real phones.
- Watching gives nothing: no cheering, no reward.
- The dice are not shown to others; only what they did is.

## Files

| File | Job |
|---|---|
| `src/server/Spectate.luau` | Who watches which play, and telling them each step; the big moments |
| `src/server/Features/Spectate.luau` | Message: where a watched player is aiming |
| `src/client/Spectate.luau` | Draws others' plays, their prizes, moments and the toys in their machines |
| `src/client/Shows/` | One play each: claw, drop, cannon, chute; the toys in them; the sign |
| `src/client/Messages/Spectate.luau` | Its server messages |
| `src/client/Peek.luau` | Tells the server where this player aims, only while watched |
| `src/client/ClawRig.luau` | Moves the claw, its cable and fingers |
| `src/client/DropRig.luau` | Moves Toy Drop's chute and capsule |
| `src/client/CannonRig.luau` | Turns the cannon's barrel and flies its ball |
| `src/client/ChuteDoors.luau` | The Worker Chute's doors |
| `src/shared/Coop.luau` | Pure: team boost, team hits, a helper's share |
| `src/server/Coop.luau` | Who visits whom, who may help, the team on each toy |
| `src/client/Coop.luau` | Whose toy this player is smashing |
