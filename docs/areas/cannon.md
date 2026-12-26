# Toy Cannon

The third machine that gives toys, late in the game: toys slide past on five shelves, and the first one a cannonball touches is won. It stands in the back left corner once its [button](tycoon.md) has built it.

**Read:** the [drop](drop.md) and [claw](claw.md) cards. The menu, counter, path window, reveal and delivery are shared.

**Check:** `bash tools/test.sh cannon cannon_play cannon_dice cannon_upgrade drop_play drop_upgrade models flicker corners map`. Then film it: [previews](../guides/previews.md#toy-cannon).

## Rules

- Nate: hold where you want to shoot, the power swings up and down, letting go fires. Five rows, and most shots should hit something. Very late game, because it gives toys fast. Keep all of these.
- Paid with fuses only. A frenzy started once the cannon is built makes one. The Supply Counter sells one for coins (Nate, 2026-12-25); never sold for Robux, and every round wins a toy.
- Built from a Mythic claw machine on (`Economy.Cannon.needs`), Legendary to Divine only, never a better rarity than the claw. Its toys draw from the pool at its level ([claw](claw.md)); the rarer ones stand on the back rows.
- All toys, traits and the wind show before a shot. Chances are behind ODDS (`Odds.luau`).

## How a round goes

0. The fuse goes from where it floats into the socket on the breech and stays there for the round (`Insert`, see the claw card).
1. The player's [dice](dice.md) roll. Bad: a stronger wind, a faster power bar. Good: a bigger ball, slower toys, one more ball. The rare rolls change every toy on the shelves.
1. Three balls, 20 seconds each, then it fires by itself. Each ball has its own wind.
2. Power goes from none to full in 1.2 seconds and back. The marks on the bar are where each row starts to be in reach.
3. The further back, the more traits: rows 3 and 4 have 2 and 3 times the chance, the gold row always one. The gold ring adds 25% worth, the bumper knocks balls back.
4. The first toy touched is won. Three misses win a plain toy from the front row.
5. It flies into the trapdoor with the camera behind it, then `Reveal` and `Delivery` as for the claw.

Everything moves by the server's clock and the rules in `Shared/Cannon`, in fixed steps. The client flies the ball at once and sends `{ time, yaw, held }`; the server flies it again, and that counts.

## Lessons

- There is one look for an unbuilt cannon: the real Legendary one, hidden on the owner's screen (`Unbuilt`). Free rooms and Studio's map preview show it (`World.firstMachines`).
- Change a number in `Economy.Cannon`, then run `tests/cannon`: it prints how often someone who does not aim hits, and what a round is worth.
- The field is squeezed to fit the room (`Config.Cannon.Scale`), so the barrel's angle on screen is not the rules' angle (`facing`).
- Keep the screen's top middle empty: the gold row is there.
- Film it on an advanced save. Things that only appear at later stages (`World.setStage`) can stand where the machine is.
- 23 toys are drawn, up to 3,300 parts: they only slide during a round, everything that moves goes in one `BulkMoveTo` (`moveAll`), and a slow device moves half of them each frame. Shelf toys are built lighter (`VoxelGrid.display`).
- Sliding toys wear no trait outline (`ToyModel.restless`): it was traced again all the time and trailed behind.
- The camera stands far back with a narrow view: big toys and no row over another. Lower than about 12 studs, the front rows hide the back ones. The row plates match the power bar.
- Played at the machine (`src/server/PlayPrompts.luau`, claw card), upgraded at the stand beside it: PLAY (E) starts at once, ODDS (F, D-pad down) opens the window. A later "how many" picker goes in the menu's Plays card (`src/client/OddsWindow.luau`).

- What the dice change is a copy of the rules, `Cannon.rules`: pass its result on, never `Economy`, or client and server fly different balls.
- Once the dice are out the fuse is spent: leaving gives the plain front-row toy (`CannonGame.give`). A refund there was a free new roll.

## Gaps

- A cheat script can aim perfectly.
- Prices, fuses and chances have not been tuned with real players. Simulated without aiming, a win is worth about 1.5 times a plain toy.
- The shelves are not saved: rejoining deals new toys.

## Files

| File | Job |
|---|---|
| `src/shared/Cannon.luau` | Pure: rows, flight, wind, fuses, upgrade path |
| `src/server/CannonGame.luau` | Server side: deals the toys, takes the fuse, decides the win |
| `src/server/CannonUpgrade.luau` | Its steps, bought on the card at the machine; its button builds it (`BuildPads`) |
| `src/server/MachineUpgrade.luau` | Buying and rebuilding, shared by all three machines |
| `src/server/Features/Cannon.luau` | Its messages |
| `src/client/CannonGame.luau` | The round as played: aim, shot, the way down, camera |
| `src/client/CannonHud.luau` | Its screen: balls, wind, clock, power bar |
| `src/client/CannonMenu.luau` | Its window's words and odds |
| `src/client/Fuses.luau` | The fuse counter |
| `src/client/PlayCounter.luau` | A counter of plays, shared with the capsules |
