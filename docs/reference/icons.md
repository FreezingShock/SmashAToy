# Icons

One set, one look, 188 icons. Picture of all of them: [preview.png](../../art/icons/preview.png). In code: `Icons.new("ticket", size, parent)`.

## The look

1. **Voxel body.** A 24 x 24 x 24 voxel model, the same blocks the toys are made of. One big shape that fills the frame.
2. **One camera.** Every icon is seen from slightly above with its right side showing.
3. **Candy shading.** Shade slides to the next hue (yellow to orange, pink to violet), never to grey. Top edges get a bright lip.
4. **Ink, then neon.** A thick ink outline, then a thin glowing rim. The rim color follows the color meanings in [ui](ui.md); shards and eggs use their rarity color.
5. **One hot spot.** At most one or two glowing neon parts. The star is the house mark.
6. **Faces** only on toys, pets and the odd joke: two ink eyes with a white shine.

Rules:

- The outline alone must tell icons apart. Rarity adds shape too: shards gain crystals, eggs gain a band, zigzag, star, crown, horns, then wings and halo.
- Must read at 28 px. No words except XP, x2, ? and i.
- Original shapes only. No two-tone ball with a center button for capsules, no real currency signs.

## Names

| Group | Names |
|---|---|
| Money | `coin`, `coins`, `coin_bag`, `ticket`, `ticket_gold`, `token`, `gem`, `scrap`, `core` |
| Shards | `shard_common`, `shard_uncommon`, `shard_rare`, `shard_epic`, `shard_legendary`, `shard_mythic`, `shard_divine` |
| Eggs | `egg_common`, `egg_uncommon`, `egg_rare`, `egg_epic`, `egg_legendary`, `egg_mythic`, `egg_divine`, `egg_mystery`, `egg_cracked`, `capsule`, `incubator` |
| Tools | `hammer`, `nunchucks`, `bat`, `saw`, `dynamite`, `zapper`, `rocket`, `nuke`, `drill`, `blaster`, `anvil`, `chompers`, `disc`, `blackhole` |
| Upgrades | `claw`, `bag`, `deal`, `up`, `power`, `speed`, `luck`, `magnet`, `level`, `xp`, `skill`, `double`, `potion_luck`, `potion_power`, `potion_speed` |
| Machines | `machine`, `vending`, `drum`, `key`, `room`, `expand`, `decorate` |
| Menu | `play`, `shop`, `book`, `gear`, `quests`, `trophy`, `leaderboard`, `friends`, `gift`, `map`, `teleport`, `lock`, `unlock`, `star`, `heart`, `bell`, `timer`, `daily`, `sound`, `mute`, `music`, `search`, `photo` |
| Buttons | `check`, `close`, `plus`, `minus`, `back`, `next`, `info`, `help`, `edit`, `trash` |
| Pets & maker | `paw`, `treat`, `pet`, `maker`, `palette`, `blueprint`, `toys`, `badge`, `shiny`, `rainbow` |
| Updates | `update_1` to `update_10`: the changelog's major updates, v0.1.0 to v0.10.0, repeating after that |
| Bags | `bag_1` to `bag_11`, by number in `src/shared/Bags.luau` |
| Bags 2 (own sheet, 12) | `bag_12` to `bag_17`, and the special ones `bag_101` to `bag_103` |
| Traits | `trait_poisonous`, `trait_zombified`, `trait_frozen`, `trait_candied`, `trait_fiery`, `trait_electric`, `trait_shadow`, `trait_golden`, `trait_emerald`, `trait_diamond`, `trait_rainbow`, `trait_galaxy` |
| Traits 2 (own sheet, 11) | `trait_wooden`, `trait_rusty`, `trait_inked`, `trait_chrome`, `trait_ruby`, `trait_glitched`, `trait_aurora`, `trait_celestial` |
| Sizes | `size_tiny`, `size_small`, `size_large`, `size_huge`, `size_colossal` |
| Claw (own sheet, 7) | `claw_common` to `claw_divine` (the machine in each rarity), `grip_rings`, `grip_dots`, `grip_path`, `grade_mint`, `grade_clean`, `grade_win`, `worth`, `bonus`, `odds` |
| Drift (own sheet, 8) | `drift_up`, `drift_down`, `drift_left`, `drift_right`, `drift_none` (the X), `gold_up`, `gold_down`, `gold_left`, `gold_right`, `brace` |

An icon is only a picture. Tickets, tokens, gems, shards, eggs, potions, pets and the toy maker are not in the game yet.

## Using one

- `Icons.new(name, size, parent)` on any screen. `Icons.ready(name)` says whether it can be drawn yet; check it before leaving room for a new icon.
- `Ui.button({ icon = "coin", ... })` puts it left of the words, and skips it while it has no picture.
- Signs in the world: `icon` of `PixelSign.new`; words painted on a machine, `Build.icon(part, label, name)` after `Build.label`.
- `shop` and `room` show the old deal and machine art until the upload (`STAND_IN` in `Icons.luau`).

## Uploading

The game loads twelve sheets of up to 25 icons, not one file each.

1. In Studio, open Asset Manager, press the import button and pick the files in `art/icons/sheets/`.
2. When they pass moderation, set the filter to Image, right-click each and choose Copy Asset ID.
3. Put the numbers in `src/shared/IconIds.luau`, in order. Use the Image id, not the Decal id.

Until a sheet has an id, `Icons.luau` draws 43 icons from pixel art with no upload: the ten update icons, `star`, the nine arrow cards, the 14 tools, coin, bag, claw, deal, book, gear, machine, up and lock. Every other name draws nothing.

## Adding or changing one

Add a function to `art/icons/icons.py` (bags are in `bags.py`, traits and sizes in `traits.py`, the claw's in `claw.py` and `drift.py`, the changelog's in `updates.py`), run `python3 art/icons/build.py` (needs numpy and Pillow, about 10 seconds), look at it at 28 px, then upload the changed sheet again. New icons go in the next free cell of a sheet that is not uploaded yet, or start a new sheet, so uploaded sheets keep their ids. A new sheet needs a `0` line in `IconIds.luau`. Single 512 px pictures land in a `png` folder beside it, which Git ignores.
