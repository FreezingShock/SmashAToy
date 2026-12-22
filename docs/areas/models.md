# Models

Everything that is not a toy: vending machines, claw machine, tools, props.

**Owns:** `src/shared/Models/`, `src/server/ModelLoader.luau`, `src/server/Lineup.luau`, `assets/models/`, `art/meshes/`, `art/source/machines.py`

**Read:** [models](../reference/models.md), [blender](../guides/blender.md) only if a mesh is needed

**Check:** `lune run tests/run`, `lune run tests/claw_machines`, then `lune run tools/dump_models /tmp/models.json` and `python art/source/machines.py /tmp/models.json art/previews`.

## Rules

- Every model goes through the catalog (`src/shared/Models/Catalog.luau`) or `ToolModels`, so there is one place to find it and swap it.
- Vending machines fit 12 wide, 8 deep, 18 tall. Front is +Z, origin is the floor centre.

## Lessons

- Count what must be there in a test, not by eye: all 21 claws were drawn without prongs in the first pictures, and only `tests/claw_machines.luau` noticed.
- Keep model geometry as plain data, so previews and size tests use exactly what the game builds.

## Gaps

- `art/meshes/claw_machine.fbx` is not used and has not been imported into Studio.
- The claw machine stages, sign and upgrade animation have only run on the mock engine: check frame rate during an upgrade, sign text size and the camera move in Studio.
- Custom joysticks, claws, lights and titles have slots but no way for players to pick them.
- Stack and Vault machine types are a proposal, not built.
