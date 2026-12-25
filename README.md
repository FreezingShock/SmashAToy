# Smash a Toy

Win a toy from a machine, smash it to pieces, sell the parts and grow your arcade room. A Roblox game in Luau, built from files with Rojo.

## Play it

**Quickest:** build `SmashAToy.rbxlx` with steps 1 and 2, open it in Roblox Studio and press **Play**.

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in the repository root.
2. `rojo build -o SmashAToy.rbxlx`, and open that file in Studio.
3. For live sync, run `rojo serve` and connect with the Rojo plugin. Full setup: [docs/guides/setup.md](docs/guides/setup.md).

Saving needs **Game Settings > Security > Enable Studio Access to API Services** on a published place. Without it the game runs and says that progress will reset.

## Loop

1. Pick a rarity at the claw machine and pay. Steer the claw over a toy and drop it.
2. Pick the toy you want. Then the dice roll, and can move the claw or change the toy. What the claw touches is always won.
3. The toy lands on your smash pad. Break it until only the hidden Core is left.
4. Walk over the parts to bag them, and sell them at the bank in your room.
5. Buy upgrades, weapons and bags, and take the claw machine from Common to Divine.

Also in the game:

- **[Build buttons](docs/areas/tycoon.md):** a new Arcade is bought thing by thing.
- **[Dice](docs/areas/dice.md):** better kinds and more of them, up to a DIVINE ROLL.
- **[The BOOK](docs/areas/book.md) and [charms](docs/areas/charms.md):** collect every toy, tool, machine, charm and trait.
- **[Shop](docs/areas/shop.md):** UPGRADES for coins, and a separate SHOP for Robux.
- **[Workers](docs/areas/workers.md):** ride the Worker Chute to roll for helpers, who smash, collect, sell and play the machines, and earn for up to 2 hours while you are away.
- **[Toy Drop](docs/areas/drop.md):** smashing toys earns capsules, and each one drops through a peg board to win a toy.
- **[Toy Cannon](docs/areas/cannon.md):** late in the game, fuses buy rounds of shooting toys off five shelves.
- **[Co-op](docs/reference/coop.md):** walk into another player's Arcade and help smash their toy.
- **[Rebirth](docs/areas/rebirth.md):** at the Divine machine, start over for Stars and spend them on upgrades in a space room under the pad.

## Controls

| Action | Mouse and keyboard | Phone | Gamepad |
|---|---|---|---|
| Use what you stand at | the key on its card | tap the card | the button on its card |
| Drop the claw, skip a card | Space or the red button | red button | A |
| Swing (hold to repeat) | click | tap | R2 |
| Sprint | hold Shift | tap the sprint bar | L3 |
| Pick a weapon | 1 to 9 and 0; Q and E turn the page | tap, swipe | L1, R1 |
| Open the backpack | B | tap the bag | Y |

## Where things are

| Path | What is there |
|---|---|
| `src/shared/` | Numbers, data and rules both sides use. Tune in `src/shared/Economy.luau` and `src/shared/Config.luau` |
| `src/server/` | Every decision: wins, cash, breaks, saves |
| `src/client/` | Drawing, input, camera, sound |
| `tests/` | One suite per file, on a stand-in for the engine. `bash tools/test.sh claw` runs one, GitHub runs all; needs [Lune](https://github.com/lune-org/lune) 0.11.2 |
| `art/` | Scripts that draw every toy, icon, picture and sound ([art/README.md](art/README.md)) |
| `design/` | The economy simulation |
| `tools/` | Previews without Studio, the Studio sync, the docs check |
| `docs/` | Area cards, guides and references. Start at [docs/README.md](docs/README.md) |

[docs/reference/architecture.md](docs/reference/architecture.md) shows how it fits together, and each file is described in its area card.

## Status

`integration` is the working branch; `main` is behind it. [docs/studio-status.md](docs/studio-status.md) lists what has been seen working in Studio. The tests do not simulate physics, rendering or real input.
