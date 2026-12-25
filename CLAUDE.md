# Smash a Toy

Roblox voxel destruction game: win a toy from a claw machine, smash it, sell the parts, upgrade. Luau in `src/`, synced into Studio by Rojo.

What works in real Studio, and what has only passed the mock tests, is listed in `docs/studio-status.md`. Call something working in Studio only if it is under "Seen" there.

## Start here

1. Read `docs/memory/lessons.md`.
2. Pick your area and read **its card only**. The card says what else to read, the rules, the checks and which files it owns.
3. Branch from `integration` and point pull requests at it. Working alongside other threads? Read `docs/guides/threads.md` first.

| Area | Card |
|---|---|
| Playing the claw, reveal, odds, upgrading at the machine; its dice and rare rolls | `docs/areas/claw.md`, `docs/areas/dice.md` |
| Toy Drop, the peg board machine | `docs/areas/drop.md` |
| Toy Cannon, the late shooting machine | `docs/areas/cannon.md` |
| Weapons, breaking, loose parts, reactions, frenzy | `docs/areas/smashing.md` |
| Prices, payouts, bags, codex rewards, saves | `docs/areas/economy.md` |
| Build buttons: a new Arcade bought thing by thing; the Arcade's five looks | `docs/areas/tycoon.md`, `docs/areas/arcade_looks.md` |
| The BOOK's pages; charms: figures, powers, their cabinet | `docs/areas/book.md`, `docs/areas/charms.md` |
| Rebirth, Stars, the upgrade tree, the space room | `docs/areas/rebirth.md` |
| Toys, traits, sizes | `docs/areas/toys.md` |
| Machines, props, Blender, meshes | `docs/areas/models.md` |
| Arcade hall, player rooms, lights, teleport; the winter season | `docs/areas/map.md`, `docs/areas/winter.md` |
| Characters, conversations | `docs/areas/characters.md` |
| Workers: the Worker Chute, WORKERS window, jobs, traits | `docs/areas/workers.md` |
| Play screen: health bar, hotbar, guide, pop-ups, prompts | `docs/areas/hud.md` |
| Design system, title, settings, icons | `docs/areas/ui.md` |
| Sounds, particles and highlights | `docs/areas/effects.md` |
| Rewards: timed chests, Roblox Plus perks, friends, invites | `docs/areas/rewards.md` |
| Robux shop, UPGRADES window, deals; the owner's admin panel and commands | `docs/areas/shop.md`, `docs/areas/admin.md` |
| Filming the game, short videos | `docs/areas/film.md` |
| Running and testing in Roblox Studio | `docs/areas/studio.md` |
| Merging branches, docs, repo tooling | `docs/areas/integration.md` |

Whose file is it? `grep -l "<file name>" docs/areas/*.md`. Full index: `docs/README.md`.

## Skills: use them without being asked

| When you are about to | Skill |
|---|---|
| Make or change a toy, tool, trait | `make-toy`, `make-tool`, `make-trait` |
| Draw or upload an icon or image | `make-icon` |
| Give something its own themed label, or several prompts one card | `make-label` |
| Make a thumbnail or ad picture, or a video | `make-thumbnail`, `make-video` |
| Add a machine, prop or character model | `add-model` |
| Touch a screen, button or popup | `build-screen` |
| Change the hall, rooms or world | `map-work` |
| Save a new thing with the player | `change-save` |
| Test in Roblox Studio | `studio-check` |
| Hand off your branch, or merge others | `handoff`, `merge-branches` |
| Finish a task, or prune the docs | `retro`, `doc-audit` |

If the Skill tool does not list one (common when a session starts outside the repo), read `.claude/skills/<name>/SKILL.md` and follow it. Each skill ends by improving itself. Keep that step.

## Commands

- `bash tools/test.sh`: every suite at once, about two minutes; prints only what failed
- `lune run tests/<name>`: one suite; your card names yours. CI runs every `tests/*.luau`, each under a minute
- `python3 tools/check_docs.py`: broken paths, files without an owner, oversized docs, economy drift
- `docs/guides/previews.md`: draw or film anything without Studio
- `rojo build -o SmashAToy.rbxlx` / `rojo serve`; `bash tools/studio/sync.sh integration` before a Studio test

## Hard rules

- Code lives in `src/`. Edit files only, never synced scripts inside Studio.
- Toy JSON in `src/shared/Toys/` is generated. Change the generator in `art/source/`, not the JSON, then run `python art/source/toys.py src/shared/Toys` (needs NumPy). Toys are original designs: no LEGO-style branding or other people's characters.
- The server decides wins, cash and breaks. Loose parts have a per-player cap.
- Publish only through `docs/guides/publishing.md`, and only a commit that passed tests and its Studio check. Never insert Toolbox assets that contain scripts. This repo is public: no secrets, nothing personal about anyone.
- Studio MCP: call `list_roblox_studios` and confirm the dev place before changing anything.
- `Store.Open` turns Robux sales on. Nate approves every id, price and upload; `docs/reference/shop.md` has the rules to recheck first.

## Finishing a task

1. Run the tests and the docs check. Look at anything visual in a preview.
2. Run `/retro`: what you learned goes in your card, what to look at goes in `docs/studio-status.md`.
3. In a multi-thread job, run `/handoff` to pass your branch to the integrator.

When you report a feature, say whether it is merged into `integration`, whether anyone has seen it in Studio, and what to do there to see it. The docs are part of the code: a change that makes a doc wrong fixes it in the same pull request.
