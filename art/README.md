# Art

Everything here is drawn by scripts, so it can be made again. The output that Roblox needs is uploaded by hand, and its ids live in `src/shared/`.

| Folder | Holds | Made by | Guide |
|---|---|---|---|
| `source/` | Toy generators and Blender render scripts | | [toy-style](../docs/reference/toy-style.md) |
| `icons/` | The icon set and its upload sheets | `icons/build.py` | [icons](../docs/reference/icons.md) |
| `ui/` | Frames, figures, badges | `ui/build.py` | [ui](../docs/reference/ui.md) |
| `traits/` | Trait and size cards | `traits/cards.py` | [traits](../docs/reference/traits.md) |
| `particles/` | Particle pictures | `particles/build.py` | [particles](../docs/reference/particles.md) |
| `sky/` | Skies over the glass roof, six faces each | `source/sky.py` | [map-style](../docs/reference/map-style.md) |
| `shop/` | Passes, products and deals | `shop/build.py` | [shop-art](../docs/reference/shop-art.md) |
| `sounds/` | Four versions of every sound | `../tools/sounds/make.py` | [sounds](../docs/reference/sounds.md) |
| `store/` | Roblox page icon, thumbnail, description | `source/store.py` | [store-page](../docs/reference/store-page.md) |
| `meshes/` | The first claw machine mesh. Not used by the game | `source/scenes.py export` | [blender](../docs/guides/blender.md) |
| `previews/` | Renders for looking at. Nothing in the game reads them | `source/sheet.py`, `source/machines.py`, `source/scenes.py` | [previews](../docs/guides/previews.md) |

- Drawing needs `pip install numpy pillow`; the render scripts also need `bpy` (Blender as a Python module).
- Toys go to `../src/shared/Toys/`: `python source/toys.py ../src/shared/Toys` from this folder.
- Commit a preview only when a doc shows it or it replaces an older one. Film clips and one-off renders go in the project's shared files, not in Git.
