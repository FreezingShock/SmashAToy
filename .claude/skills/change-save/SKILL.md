---
name: change-save
description: Add or change anything saved with the player. Use when touching Rules.Data, Save.luau or a new per-player field.
---
# Change the save

The player saves thread owns the format; tell it first.

1. A new field with an empty default: add it to `Data`, `newData` and `sanitize` in `src/shared/Rules.luau`.
2. A renamed or reshaped field: also bump `Rules.VERSION` and add a step to `MIGRATIONS`.
3. Refer to things by string id; keep ids this build does not know.
4. Test an old save and a round trip in your own `tests/<feature>.luau`.

## Lessons

- Never save over data that failed to load or came from a newer version.
- Studio saves only with API access on, so a mock pass is not proof that saving works.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
