# Toy traits and sizes

Every toy in the claw machine rolls at most one trait and, separately, at most one size: "Huge Galaxy Sushi Sumo". The roll floats over the toy, and its odds show while the claw is over it, so players can aim for it. There are 20 year-round traits, one winter trait (below) and 5 sizes. About 9.5% of toys get a trait and 15% a size; `tests/traits` keeps the year-round traits under 10%.

## Season traits

A trait with `season` in `Traits.luau` rolls only while that season is on: today **Snowcapped** (winter, `Winter.enabled`, 1 in 30, sells x1.3, health x1.05), on top of the usual traits, so their odds do not move. It rolls on ordinary toys at the claw, Toy Drop and the Toy Cannon (luck multiplies it) and never where a trait is certain: `Traits.sure`, star cups, sure cannon rows, dice. A saved snowy toy stays one all year. Roll and show odds from `Traits.live()`; `Traits.Always` is the year-round list, `Traits.List` everything.

A snowy look does not recolor. `Traits.dress(toy, traitId)` returns a copy of the toy with snow voxels on whatever sees the sky and up to 8 icicles where they cover no face; every view draws that copy, while pay and toughness come from the plain toy.

| Where | What |
|---|---|
| `src/shared/Economy.luau` | `Traits` and `Sizes`: odds (`oneIn`), value, and `health` (multiplier on breaking power) for both. `AnnounceOneIn`: how rare a win is told to the server |
| `src/shared/Traits.luau` | Names, colors, looks, and the pure functions: `roll`, `value`, `title`, `paint`, `scale`, `key` |
| `src/shared/ToyStyle.luau` | Paints the parts, on the pad, in the machine and in the reveal; debris keeps the paint |
| `src/shared/Aura.luau`, `src/client/Auras.luau` | Glow, particles, light and shelf label; the client animates the glow |
| `src/shared/Odds.luau`, `src/client/OddsWindow.luau` | The chances as percentages, in the ODDS window |

## Card art

`art/traits/cards.py` draws a square picture for each trait and size (`python3 art/traits/cards.py`, needs numpy and Pillow). It reads looks and colors from `Traits.luau` and toys from `src/shared/Toys`, so rerun it after changing either. `art/traits/preview.png` shows them all. No text is baked in.

The claw reveal, the claw odds list, the inventory and a TRAITS page in the book draw them through `src/shared/CardPicture.luau`, with the ids in `src/shared/CardIds.luau`. What Studio has seen: [studio-status](../studio-status.md). `art/traits/sheets/cards_1.png` and `cards_2.png` hold 3 x 3 cells of 340 px, left to right and top to bottom, in the order of `CardPicture.Names`; `cards_3.png` holds the 8 traits added later. Only add names to the end, or every uploaded card after it shows the wrong picture. 512 px singles land in a `png` folder beside the script, which Git ignores.

## How a look works

Roblox has no custom shaders for parts, so a look is a recipe run on each part's color: a gradient map or a sweep of colors, a material, a reflectance, and neon on some of the smallest parts. `slices` tears a sweep into hard-edged layers (Glitched). It adds no parts, needs no artwork, and works on any toy, including new ones. The toy's light and dark areas are kept so faces still read.

The overlay is one voxel outline in the trait's colors ([highlights](highlights.md)), one particle emitter and one light, on the pad, in the claw machine and in the reveal only. Collection shelves get the paint without the overlay, to spare phones.

Icons are `trait_<id>` and `size_<id>`; they appear in the odds table and the toy tag once their sheet is uploaded.

## Adding one

1. Add its odds, value and `health` to `Economy.luau`: rarer is worth more and never easier to break. `design/economy_sim.py` reads them; run it before and after, and raise the other odds if traits pass 10% in all.
2. Add its look to `TRAITS` in `Traits.luau`, most common first. Ids never change once shipped. Its label goes in `THEMES` in `src/client/Tag.luau` (skill `make-label`).
3. Draw its card (`art/traits/cards.py`: a scene, a `CAST` row, a name at the end of `CardPicture.Names`) and icon (`art/icons/traits.py`). Both sheets need uploading before the pictures show.
4. Run `lune run tests/traits` and look at a render: `tools/traits/export.luau`, then `tools/traits/render.mjs`.

## Rules

- Value = toy value x claw grade x trait x size. Traits and sizes also change a toy's breaking power (`shared/Breaking.luau`). Only a Colossal toy takes more bag space (`Economy.ColossalBulk`).
- Big sizes stop at the space the smash pad has (`Config.MaxToyWidth` 27, `Config.MaxToyHeight` 30). Every toy fits at Colossal; a height over about 23 needs the skylight over the pad.
- Saved as `pad.trait`, `pad.size`, and `finds[toyId]["trait:size"] = wins`. Unknown ids are kept and shown as plain.
- The free starter toy is always plain.
