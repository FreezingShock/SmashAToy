# Toy traits and sizes

Every toy in the claw machine rolls at most one trait and, separately, at most one size: "Huge Galaxy Sushi Sumo". The roll floats over the toy, and its odds show while the claw is over it, so players can aim for it. About 8% of toys get a trait and 15% a size.

| Where | What |
|---|---|
| `src/shared/Economy.luau` | `Traits` and `Sizes`: odds (`oneIn`), value, and `health` (multiplier on breaking power) for both. `AnnounceOneIn`: how rare a win is told to the server |
| `src/shared/Traits.luau` | Names, colors, looks, and the pure functions: `roll`, `value`, `title`, `paint`, `scale`, `key` |
| `src/shared/ToyStyle.luau` | Paints the parts, on the pad, in the machine and in the reveal; debris keeps the paint |
| `src/shared/Aura.luau`, `src/client/Auras.luau` | Glow, particles, light and shelf label; the client animates the glow |
| `src/shared/Odds.luau`, `src/client/ClawMenu.luau` | The chances as percentages, behind the ODDS button in PRIZES |

## Card art

`art/traits/cards.py` draws a square picture for each trait and size (`python3 art/traits/cards.py`, needs numpy and Pillow). It reads looks and colors from `Traits.luau` and toys from `src/shared/Toys`, so rerun it after changing either. `art/traits/preview.png` shows them all. No text is baked in.

The claw reveal, the claw odds list, the inventory and a TRAITS page in the book draw them through `src/shared/CardPicture.luau`, with the ids in `src/shared/CardIds.luau`. Not yet seen in Studio. `art/traits/sheets/cards_1.png` and `cards_2.png` hold 3 x 3 cells of 340 px, in this order, left to right and top to bottom: the 12 traits in `Traits.luau` order (first sheet has 9), then tiny, small, large, huge, colossal. 512 px singles land in a `png` folder beside the script, which Git ignores.

## How a look works

Roblox has no custom shaders for parts, so a look is a recipe run on each part's color: a gradient map or a sweep of colors, a material, a reflectance, and neon on some of the smallest parts. It adds no parts, needs no artwork, and works on any toy, including new ones. The toy's light and dark areas are kept so faces still read.

The overlay is one [Highlight](https://create.roblox.com/docs/reference/engine/classes/Highlight) (255 at most on screen), one particle emitter and one light, on the pad, in the claw machine and in the reveal only. Trophy shelves get the paint without the overlay, to spare phones.

Icons are `trait_<id>` and `size_<id>`; they appear in the odds table and the toy tag once their sheet is uploaded.

## Adding one

1. Add its odds and value to `Economy.luau`, and the same to `design/economy_sim.py`.
2. Add its look to `TRAITS` in `Traits.luau`, most common first. Ids never change once shipped.
3. Run `lune run tests/traits` and look at a render: `tools/traits/export.luau`, then `tools/traits/render.mjs`.

## Rules

- Value = toy value x claw grade x trait x size. Traits and sizes also change a toy's breaking power (`shared/Breaking.luau`). Only a Colossal toy takes more bag space (`Economy.ColossalBulk`).
- Big sizes stop at the space the smash pad has (`Config.MaxToyWidth` 27, `Config.MaxToyHeight` 30). Every toy fits at Colossal; a height over about 23 needs the skylight over the pad.
- Saved as `pad.trait`, `pad.size`, and `finds[toyId]["trait:size"] = wins`. Unknown ids are kept and shown as plain.
- The free starter toy is always plain.
