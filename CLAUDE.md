# Smash a Toy

Roblox voxel destruction game: win a toy from a claw machine, smash it, sell the parts, upgrade. Luau in `src/`, synced into Studio by Rojo.

`docs/studio-status.md` lists what has been seen working in real Studio, under "Seen". Everything else has only passed tests on a stand-in engine, so say "tested, not seen in Studio" about it.

## What to work on

Nate's order (2026-12-24). Take work from the highest line that has any; a direct ask from Nate always goes first.

1. **Refine** what exists: broken, stuttering, unclear or unfinished things.
2. **Simplify** it for a player who has never seen the game and does not read.
3. **Revamp old screens.**
4. **Revamp old models.**
5. **Add** new things.

Skill `refine` is one pass of 1 to 4. The list of passes is `docs/memory/roadmap.md`.

## Start here

1. Read `docs/memory/lessons.md`, then **only the card of your area**. The card names everything else worth reading, its rules, its test suites and the files it owns. Reading more costs time and makes the rules you need easier to miss. Search with `grep -n` and read the lines you need: every later call pays again for all you opened.
2. Branch from `integration`; pull requests go back into it. With other threads around, `docs/guides/threads.md` first.
3. Start the matching skill below before the work, not after.

| Area | Card |
|---|---|
| Playing the claw, reveal, odds, upgrading at the machine; its dice and rare rolls | `docs/areas/claw.md`, `docs/areas/dice.md` |
| Toy Drop, the peg board machine | `docs/areas/drop.md` |
| Toy Cannon, the late shooting machine | `docs/areas/cannon.md` |
| Weapons, breaking, loose parts, reactions, frenzy; co-op, watching others play | `docs/areas/smashing.md`, `docs/areas/coop.md` |
| Prices, payouts, bags, codex rewards, saves | `docs/areas/economy.md` |
| Build buttons: a new Arcade bought thing by thing; the Arcade's five looks | `docs/areas/tycoon.md`, `docs/areas/arcade_looks.md` |
| The BOOK's pages; charms: figures, powers, their cabinet | `docs/areas/book.md`, `docs/areas/charms.md` |
| Rebirth, Stars, the upgrade tree, the space room | `docs/areas/rebirth.md` |
| Toys, traits, sizes | `docs/areas/toys.md` |
| Machines, props, Blender, meshes | `docs/areas/models.md` |
| Arcade hall, player rooms, lights, teleport; walk-in coin shops; the winter season; the day and night sky | `docs/areas/map.md`, `docs/areas/coin-shops.md`, `docs/areas/winter.md`, `docs/areas/sky.md` |
| Characters, conversations | `docs/areas/characters.md` |
| Workers: the Worker Chute, WORKERS window, jobs, traits | `docs/areas/workers.md` |
| Play screen: health bar, hotbar, guide, pop-ups, prompts; chat and news | `docs/areas/hud.md`, `docs/areas/chat.md` |
| Design system, title, settings, icons | `docs/areas/ui.md` |
| Sounds, particles and highlights | `docs/areas/effects.md` |
| Rewards: timed chests, Roblox Plus perks, friends, invites | `docs/areas/rewards.md` |
| Robux shop, UPGRADES window, deals; the owner's admin panel and commands | `docs/areas/shop.md`, `docs/areas/admin.md` |
| Filming the game, short videos | `docs/areas/film.md` |
| Running and testing in Roblox Studio | `docs/areas/studio.md` |
| Merging branches, docs, repo tooling | `docs/areas/integration.md` |

Whose file is it? `grep -l "<file name>" docs/areas/*.md`. Full index: `docs/README.md`.

## Skills: start them yourself

| When you are about to | Skill |
|---|---|
| Polish, simplify or modernise something that exists | `refine` |
| Make or change a toy, tool, trait | `make-toy`, `make-tool`, `make-trait` |
| Draw or upload an icon or image | `make-icon` |
| Give something its own themed label, or several prompts one card | `make-label` |
| Make a thumbnail or ad picture, or a video; post a video | `make-thumbnail`, `make-video`, `post-video` |
| Add a machine, prop or character model | `add-model` |
| Touch a screen, button or popup | `build-screen` |
| Change the hall, rooms or world | `map-work` |
| Save a new thing with the player | `change-save` |
| Test in Roblox Studio | `studio-check` |
| Hand off your branch, or merge others | `handoff`, `merge-branches` |
| Finish a task, or prune the docs | `retro`, `doc-audit` |

A skill the Skill tool does not list is in `.claude/skills/<name>/SKILL.md`: read it and follow it, its last step included. When `freezingnexus:` skills are listed, load the matching one beside it (`ui` for screens, `models` for toys and models, `feel` for sounds and effects, `economy`, `showcase`): they hold what is true of Roblox in general. This repo wins where they differ.

## Commands

- `bash tools/test.sh claw landing`: the suites your card names, side by side. Do not run all of them here: that takes about 25 minutes, and GitHub does it on every pull request in ten shares, and [runs the merged game in Roblox's engine](docs/guides/engine-tests.md)
- `python3 tools/check_docs.py`: broken paths, files without an owner, oversized docs, economy drift
- `python3 tools/studio/queue.py [area]`: what still has to be looked at in Studio
- `python3 tools/upload/ids.py pending`: models and pictures still to upload; [how](docs/guides/uploading.md), without Studio
- `python3 tools/publish/status.py`: what is live, what goes next, what stops it
- `docs/guides/previews.md`: draw or film anything without Studio
- `rojo build -o SmashAToy.rbxlx`: the whole game as one file; `bash tools/studio/sync.sh integration` before a Studio test

## Hard rules

- Code lives in `src/`. Edit files only, never synced scripts inside Studio.
- Toy JSON in `src/shared/Toys/` is generated. Change the generator in `art/source/`, not the JSON, then run `python art/source/toys.py src/shared/Toys` (needs NumPy). Toys are original designs: no LEGO-style branding or other people's characters.
- The server decides wins, cash and breaks. Loose parts have a per-player cap.
- Publish only through `docs/guides/publishing.md`, and only a commit that passed tests and its Studio check. Never insert Toolbox assets that contain scripts. This repo is public: no secrets, nothing personal about anyone.
- Studio MCP: call `list_roblox_studios` and confirm the dev place before changing anything.
- `Store.Open` turns Robux sales on. Nate approves every price and everything sold; [uploads](docs/guides/uploading.md) from `art/` need no approval (Nate, 2026-12-24); `docs/reference/shop.md` has the rules to recheck first.

## Finishing a task

1. Run your card's suites and the docs check. Look at a picture of anything visual, on desktop and phone.
2. Add one file to `docs/studio/` for what a player can see ([how](docs/studio/README.md)). Do not edit `docs/studio-status.md`.
3. `/retro`, then `/handoff`.

Tell Nate three things about a feature: is it merged, has anyone seen it in Studio, and where to look. The docs are part of the code: a change that makes a doc wrong fixes it in the same pull request.
