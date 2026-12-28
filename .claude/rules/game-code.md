---
paths:
  - "src/**"
  - "tests/**"
---
# Game code

- Numbers go in `src/shared/Economy.luau` (money, health, timing windows) or `src/shared/Config.luau` (sizes, caps, feel). No magic numbers in server or client files.
- `Rules.luau` and `VoxelGrid.luau` stay pure (no services, no Instances) so the tests can call them.
- Treat every client message as untrusted: check type, range, distance and cooldown on the server.
- A new engine API also needs a stand-in in `tests/mock.luau`, or the test cannot boot.
- A new or changed rule needs a check, in `tests/<feature>.luau`, which starts from `tests/arcade.luau`. `tests/run.luau` is only the full loop.
- Saved data: version it and migrate on every format change; refer to items by string id, never list position; keep unknown ids; never save over data that failed to load.
- Purchases: return `PurchaseGranted` only after the grant is saved, with its `PurchaseId`.
- If you add, move or remove a module, update the Files table of its card in `docs/areas/`. The docs check fails on a file with no owner.
