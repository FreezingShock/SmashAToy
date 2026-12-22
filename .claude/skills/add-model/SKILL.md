---
name: add-model
description: Add or change a machine, prop, claw model or character model. Use for any non-toy 3D object, Blender work or a mesh import.
---
# Add a model

Read `docs/reference/models.md`; `docs/guides/blender.md` only if a mesh is truly needed.

1. Write a spec (`src/shared/Models/Spec.luau` format) and add a row to `src/shared/Models/Catalog.luau`.
2. Spawn it with `ModelLoader.spawn`. Front is +Z, origin is the floor centre.
3. `lune run tests/models`, then `lune run tools/dump_models /tmp/models.json` and `python art/source/machines.py /tmp/models.json art/previews`.
4. List it in "Studio checks".

## Lessons

- Agree size limits and folder with other model threads before building.
- One shared character rig: do not make a second one for workers or NPCs.

## Improve this skill

Before you finish: if a step was wrong, slow or missing, edit this file in your branch. Add or fix one line under Lessons and delete any that no longer hold. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
