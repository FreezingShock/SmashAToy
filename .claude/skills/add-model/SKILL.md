---
name: add-model
description: Add or change a machine, prop, claw model or character model. Use for any non-toy 3D object, Blender work or a mesh import.
---
# Add a model

First load `freezingnexus:models` with the Skill tool, when it is listed.

A new machine or a whole set starts with [looks](../../../docs/guides/looks.md): agree on a picture before the code. Then read `docs/reference/models.md`; `docs/guides/blender.md` only if a mesh is truly needed.

1. Write a spec (`src/shared/Models/Spec.luau` format) and add a row to `src/shared/Models/Catalog.luau`.
2. Spawn it with `ModelLoader.spawn`. Front is +Z, origin is the floor centre.
3. `lune run tests/models`, then `lune run tools/dump_models /tmp/models.json` and `python art/source/machines.py /tmp/models.json art/previews`.
4. A mesh: put `<name>.fbx` in a folder of `art/meshes/` and follow `docs/guides/uploading.md`. No Studio import; the game fetches it by that name, and the parts version stays as the fallback.
5. List it in "Studio checks".

## Lessons

- Agree size limits and folder with other model threads before building.
- One shared character rig: do not make a second one for workers or NPCs.

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)).
