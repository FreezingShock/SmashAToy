---
name: change-save
description: Add or change anything saved with the player. Use when touching Rules.Data, Save.luau or a new per-player field.
---
# Change the save

The player saves thread owns the format; tell it first.

Read `docs/guides/saves.md` first.

1. A plain new field: add it to `Data` and `newData` in `src/shared/Rules.luau`. One that needs a range or shape check: also `sanitize` and `CHECKED`.
2. A renamed or reshaped field: also bump `Rules.VERSION` and add a step to `Rules.MIGRATIONS`.
3. Refer to things by string id; keep ids this build does not know.
4. Test a save from before and a round trip in your own `tests/<feature>.luau`.

## Lessons

- `session.save.data` is the stored table itself: never replace it, and there is no save call to make. Only a purchase waits for the write (`session.save.commit`).
- In tests, saved data is JSON behind `saves.record`, `saves.edit` and `saves.put` (`tests/saves.luau`); editing a record you read changes nothing.
- Never save over data that failed to load or came from a newer version.
- A delayed or timed change to the data checks `session.closing` (docs/guides/saves.md).
- Studio saves only with API access on, so a mock pass is not proof that saving works.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
