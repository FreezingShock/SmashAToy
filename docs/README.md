# Docs index

Read by need, not all at once. Instructions for Claude start in `../CLAUDE.md`.

## Areas: one card per kind of work

Each card holds the files it owns, what to read, how to check, lessons and open gaps.

| Card | Covers |
|---|---|
| [gameplay](areas/gameplay.md) | Claw, smashing, tools, economy, saving |
| [toys](areas/toys.md) | Toy design and generation |
| [models](areas/models.md) | Machines, props, meshes |
| [map](areas/map.md) | Arcade hall and player rooms |
| [ui](areas/ui.md) | HUD and menus |
| [shop](areas/shop.md) | Robux shop, passes, products, deals |
| [studio](areas/studio.md) | Running and testing in Roblox Studio |
| [integration](areas/integration.md) | Merging, docs, repo tooling |

## Guides: how to do a thing

| Guide | For |
|---|---|
| [setup](guides/setup.md) | Installing Rojo, Studio MCP and Blender on a computer |
| [studio](guides/studio.md) | The sync, playtest and report loop |
| [blender](guides/blender.md) | When to use Blender and how to get a mesh into the game |
| [threads](guides/threads.md) | Splitting work across parallel threads |
| [hub-files](guides/hub-files.md) | Plan for splitting the files every feature edits |

## Reference: how the game is meant to work

| File | Holds |
|---|---|
| [attacks](reference/attacks.md) | How weapons swing, hit and show to other players; adding one |
| [architecture](reference/architecture.md) | Modules and client/server flow |
| [design](reference/design.md) | Loop, economy, monetization rules |
| [game-feel](reference/game-feel.md) | Smashing feedback targets |
| [icons](reference/icons.md) | Icon look, names, how to upload |
| [prompts](reference/prompts.md) | Proximity prompts: adding, restyling, hiding |
| [modelling](reference/modelling.md) | Making a toy that smashes well |
| [models](reference/models.md) | Model catalog and swap-in |
| [particles](reference/particles.md) | The one particle system: effect names and how to call them |
| [shop](reference/shop.md) | What the Robux shop sells, Roblox's rules, going on sale |
| [shop-art](reference/shop-art.md) | Pictures for passes and deals |
| [sounds](reference/sounds.md) | Every sound, its versions, the Studio picker, adding one |
| [store-page](reference/store-page.md) | Roblox page: icon, thumbnail, genre, description |
| [toy-format](reference/toy-format.md) | Toy JSON fields and limits |
| [toy-style](reference/toy-style.md) | The "Toybox Chunk" look |
| [traits](reference/traits.md) | Random toy traits and sizes |
| [ui](reference/ui.md) | Fonts, colors, Roblox text limits |

## Memory and history

| File | Holds | Changes when |
|---|---|---|
| [memory/lessons](memory/lessons.md) | Lessons that apply to every area | A retro finds one |
| [memory/decisions](memory/decisions.md) | Choices and who made them | A choice is made or reversed |
| [memory/roadmap](memory/roadmap.md) | Project-wide next steps | Priorities change |
| [improvement](improvement.md) | The loop that keeps this current | The loop needs fixing |
| `retros/` | One short record per task | End of each task |
| [destruction-guide](destruction-guide.md), [orvale-handoff](orvale-handoff.md) | Source material, as received | Never |

## Adding to this

- New kind of work (audio, monetization, onboarding): add `areas/<name>.md` with the same headings, then a row here and in `../CLAUDE.md`.
- New guide or reference file: add a row here. `python3 tools/check_docs.py` fails if you forget.
