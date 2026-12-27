# Blender

## Do you need it?

| Thing | Make it with |
|---|---|
| Anything that breaks | Voxel data ([modelling](../reference/modelling.md)). Never a mesh |
| Machine or prop made of boxes | A Luau spec ([models](../reference/models.md)) |
| Preview renders | The scripts in `art/source/` with `pip install bpy`; no desktop needed |
| Curved or detailed prop that never breaks | Blender, then a Studio import |

## Desktop Blender through MCP

Setup is step 7 of [setup](setup.md). It runs AI-written Python with full access to your files: save the `.blend` first, keep it on localhost, and close the server when done. Safer: write the script into `art/source/` and run it from Blender's Scripting tab.

## Mesh into the game

1. Model at 1 unit = 1 stud and export FBX using the settings in [setup](setup.md), "Blender to Roblox".
2. Import in Studio, anchored, scale unit studs. Test one lopsided model first for size and facing.
3. Save it as `assets/models/<id>.rbxm`. It replaces the parts version of that catalog id.
4. Keep the source script or `.blend` in `art/`, so the mesh can be remade.
