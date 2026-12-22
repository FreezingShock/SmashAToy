# Smash a Toy

A Roblox voxel destruction game: win toys from a claw machine with timing events, smash them, sell the parts, and upgrade your toy factory.

## Layout

| Path | What it holds |
|---|---|
| `src/` | Game code, synced into Studio by Rojo (`default.project.json`) |
| `src/shared/Economy.luau` | Economy and timing numbers |
| `src/shared/Toys/` | The toy models the game loads (the only copy) |
| `art/source/` | Scripts that generate and render the toys |
| `art/previews/` | Toy renders |
| `design/economy_sim.py` | Economy simulation (keeps its own copy of the numbers) |
| `docs/` | Setup and workflow guide, and the source destruction guide |

## Run it

Full setup is in [docs/workflow-guide.md](docs/workflow-guide.md). Once [Rokit](https://github.com/rojo-rbx/rokit) is installed:

```
rokit install
rojo plugin install
rojo serve
```

Then open a Baseplate in Studio and connect the Rojo plugin.

## Regenerate toys

Needs Python with NumPy. Run from the repository root:

```
python art/source/toys.py src/shared/Toys
```
