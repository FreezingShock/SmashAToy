# Toy Drop

The second machine that gives toys: a capsule falls through a board of pegs into one of seven cups, and the toy standing there is won. It stands next to the claw machine and is upgraded at the machine itself ([claw](claw.md) card).

**Read:** the [claw](claw.md) card, whose reveal, delivery, menu and path window this uses.

**Check:** `bash tools/test.sh drop drop_play drop_dice drop_upgrade claw models flicker map`. Then film it and look: [previews](../guides/previews.md#toy-drop).

## Rules

- Nate: faster than the mock-up, every part skippable with a click, the capsule starts well above the first pegs, it can be dropped anywhere from wall to wall, the fall is never cut short, a click only makes the capsule fall faster and faster, and the toy drops out of the bottom with the camera behind it into the claw's reveal. Keep all of these.
- Paid with capsules only. They come from smashing toys (`Economy.Drop.every`) or, for coins, from the Supply Counter (Nate, 2026-12-25). Never sold for Robux, and every drop wins a toy. Roblox bans or age-limits [simulated gambling](https://create.roblox.com/docs/production/promotion/content-ratings), so keep it that way, never call it Plinko in the game, and ask Roblox before launch.
- Every chance is shown before a capsule is spent (ODDS, from `Odds.luau`), and the live chance of each cup stands under it.
- The board can never be a better rarity than the claw machine. Its cups draw from the claw's pool at the board's level ([claw](claw.md)), so a cup can hold any rarity.
- One game at a time: `session.game` is shared with the claw, and so is `ClawGame.award`.

## How a drop works

0. The capsule goes from where it floats into the glass tube (`Insert`, see the claw card).
1. The chute sweeps from wall to wall. A click, or 14 seconds, lets go right there; the first bounce is on the nearest peg or wall.
2. The player's [dice](dice.md) roll. Bad: a gust left or right, or all toys one cup over. Good: two more gold pegs, one more push. The rare rolls change every toy in the cups, and a twin opens the cup beside the winning one too.
3. Eight bounces, three seconds. A push left or right as the ring closes decides that bounce; three pushes a drop, more from the dice.
4. A gold peg touched adds 10% to the toy's worth. The two end cups are star cups: their toy always has a trait.
5. The capsule bursts, the trapdoor opens, toy and camera go down the shaft, then `Reveal` and `Delivery` as for the claw.

The server rolls everything as the chute stops and sends it. The client works out the fall with the same `Shared/Drop` rules at once and sends only its pushes; the server works it out again, and that answer counts.

## Lessons

- A click ends the phase it is in, except the fall: there it hurries (`hurry`, `Config.Drop.Rush`), and pushes are over. The fall runs on its own clock, `g.fell`. A test or a film that clicks early must wait `Config.Drop.Skip` first.
- To look straight down the shaft the camera goes in over the front of the cup. A straight line from the view of the board goes through the desk.
- Star cups are on the walls, so the toys and the boards behind them move together when a die moves the cups.
- Leaving, dying or a shutdown after the dice are known lands the capsule without pushes (`DropGame.leave`). A refund there was a free new draw.
- Toys a worker breaks in its own zone make no capsules, or they would pile up while nobody plays.
- Played at the machine (`src/server/PlayPrompts.luau`, claw card), upgraded at the stand beside it: PLAY (E) starts at once, ODDS (F, D-pad down) opens the window. A later "how many" picker goes in the menu's Plays card (`src/client/OddsWindow.luau`).

## Gaps

- A cheat script can time every push perfectly.
- The cups are not saved: rejoining deals new toys.
- Prices, dice chances and the 10% have not been tuned with real players. Simulated, a win is worth about 2.5 times a plain toy, against 1.6 for the claw before its grade, at one drop for every three toys.

## Files

| File | Job |
|---|---|
| `src/shared/Drop.luau` | Pure: the cups, what the dice do, bounces, pushes, odds, capsules and upgrade path |
| `src/server/DropGame.luau` | Server side: deals the cups, takes the capsule, rolls, decides the win |
| `src/server/DropUpgrade.luau` | Its steps, bought on the card at the machine |
| `src/server/Features/Drop.luau` | Its messages |
| `src/client/DropGame.luau` | The drop as played: chute, dice, fall, the way down, camera |
| `src/client/DropHud.luau` | Its screen: chances, ring, push buttons |
| `src/client/DropMenu.luau` | Its window: toys, how to play, odds, PLAY |
| `src/client/Capsules.luau` | The capsule counter beside the tickets |
| `src/client/PlayStage.luau` | What the three machines' games share: hiding things, the camera |
