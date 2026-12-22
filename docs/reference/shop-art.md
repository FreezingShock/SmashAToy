# Shop art

One picture for every pass, product, bundle and deal. All of them: [preview.png](../../art/shop/preview.png).

## The look

The [icon](icons.md) look, larger: the same camera, candy shading, ink outline and neon rim, on models 36 voxels wide instead of 24. Behind it, a burst of rays in the item's color and a few loose voxels.

- **Passes, coins, boosts:** one object with one joke or idea (a pepper with sunglasses, a coin chest with eyes).
- **Bundles and deals:** a wide scene with the things inside it, largest in the middle.
- The outline alone must tell two items apart. Keep the top left calm: the badge sits there.
- Important parts stay inside the circle Roblox cuts product pictures to.
- No words except x2. Nothing that looks like another game's characters or the Robux sign.

## Files

| File | Holds |
|---|---|
| `art/shop/models.py` | The voxel models |
| `art/shop/deals.py` | Which models make up each picture, and its color |
| `art/shop/build.py` | Draws everything (about 11 s) |
| `art/shop/products/` | 512 px pictures to upload with each pass or product |
| `art/shop/sheets/` | Six 1024 px sheets the game loads |
| `src/shared/DealSheet.luau` | Generated: where each picture is on the sheets |

Model offsets must be whole numbers; half a voxel draws nothing.

## Seeing the screens

`lune run tools/ui_preview/dump /tmp/shot` then `node tools/ui_preview/render.mjs /tmp/shot <fonts>` draws the shop in a browser from the game's own code, and lists words that do not fit. Pass 844 390 to the first for a phone. It is close, not exact: Studio still decides.
