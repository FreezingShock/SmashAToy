# Roadmap

Project-wide order of work. Gaps in one area live in its card under `docs/areas/`.

## Order of work

Nate, 2026-12-24: keep the game refining upon itself, easier to understand for basic players, then old UI, then old models, then adding things, "all in that order". A direct ask from Nate goes first.

1. **Refine**: broken, stuttering, unclear or unfinished. Sources: the Gaps in the cards, failed Studio checks, `docs/reference/game-feel.md`.
2. **Simplify**: a new player knows what to press without reading.
3. **Old screens**.
4. **Old models**.
5. **Add**: the table at the end, with Nate's go.

## Passes

One pass is one screen, model or moment (skill `refine`). Take the first open row of the lowest number. "Last changed" comes from Git: old does not mean bad, only that nobody has looked since. Delete a row when its pass merges, and add what you noticed on the way.

| Kind | Look at | Why |
|---|---|---|
| 1 | Limits on how many sounds play at once | `docs/reference/game-feel.md`: there are none, and big breaks pile up |
| 2 | First visit: title to second broken toy, on a phone | Every player sees it, and the timed run is still open |
| 2 | UPGRADES window | The most numbers on one screen |
| 2 | ODDS window | Percentages, for players who may not read them |
| 3 | `ToyHud`, `StatRow`, `PriceTag` in `src/client/` | Last changed 2026-12-22, before the newer frames and titles |
| 3 | `CollectionArrows`, `SectionWindow`, `Podium`, `Changelog` in `src/client/` | Same |
| 4 | `src/shared/Models/Props/` | Last changed 2026-12-22, before the detailed machines and weapons |
| 4 | `src/shared/Models/Machines/`, the old vending machines | Out of the rooms since 2026-12-21. Check whether the BOOK should show the claw machines instead |

## Now: the first milestone

A polished core loop with saving, the arcade map, the menus and the codex, tested with real players. The game is published and the shop is open (2026-12-24); later builds go live by [publishing](../guides/publishing.md).

1. Finish and merge the work in progress (Nate, 2026-12-21), with a Studio pass on each build.
2. Clear the Studio checks that wait (`python3 tools/studio/queue.py`), most of all two players at once, phones and a controller.
3. Finish splitting the shared files if they keep colliding (steps 5 and 6 of `docs/guides/hub-files.md`).
4. Time a fresh save, correct the simulation, then tune prices and claw timing with real players.
5. Onboarding: a short skippable tutorial on top of the guide card.

## Left over from launch

Not confirmed as done:

- Name search on Roblox and in the USPTO database.
- Max players set to 6 in Game Settings.
- Nate's picked sounds uploaded, the sound picker removed.
- The open rows under "Launch checks" in `docs/reference/shop.md`.

## What the game still needs

From the project's goal. Nothing here is started without Nate.

| Piece | State |
|---|---|
| Codex | Built: toys, tools, machines, traits, set rewards. Pets when they exist |
| Levels and skills that unlock abilities | Not designed |
| Own shop to expand, decorate and visit | Rooms, bank, workers and belt built. Decorating not designed; expansion switched off |
| Rare variants and lucky moments | Traits and sizes built |
| More ways to win toys | Toy Drop and Toy Cannon built |
| Playing together | Co-op smashing built |
| Starting over | Rebirth built, with its space room and upgrade tree |
| Pets | After the milestone |
| Toy and pet maker | After the milestone |
| Prize Drum spin (earned tokens) | Designed, not built |
