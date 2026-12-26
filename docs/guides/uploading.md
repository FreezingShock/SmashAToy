# Uploading to Roblox without Studio

The `upload` workflow on GitHub sends files from `art/` to Roblox's [Assets API](https://create.roblox.com/docs/cloud/guides/usage-assets), owned by the group that owns the game. It needs no computer and no Allow prompt. The key was tried on 2026-12-24 and works (`inputs[files]=check` tries it again, lists the reviews and uploads nothing). Use this for every model, picture and sound, not Studio's importer or Asset Manager: those put the asset on Nate's own account and need their computer.

## Upload

1. `python3 tools/upload/ids.py pending` lists what has no id yet or changed since its upload. Of sounds only polished takes (`_P1`...) are listed, because those are committed after Nate liked them; the other versions go up only if Nate picked them.
2. Merge the files into `integration`: `.fbx`, `.glb`, `.png`, `.jpg`, `.ogg` or `.mp3`, up to 20 MB each and 20 at a time.
3. `gh api -X POST repos/FreezingShock/SmashAToy/actions/workflows/upload.yml/dispatches -f ref=integration -f "inputs[files]=art/meshes/a.fbx,art/ui/out/b.png"`
4. The run lists the files, then sends them. Nobody has to approve it (Nate, 2026-12-24), so look at every file yourself first: what goes up belongs to Nate's group, and a file Roblox rejects can count against the account. Only our own finished art, and of sounds only versions Nate picked. A run that says `waiting` means Required reviewers is still on in the `assets` environment, which only Nate changes.
5. **Show Nate** a picture of everything in the run, with the names, when it starts. Tell them again when it is uploaded. This replaces the click (Nate, 2026-12-24: "show me what you upload when you do and say when its uploaded").
6. `python3 tools/upload/ids.py apply <run id>` puts each id where the game reads it and records it in `art/uploads.json`. Commit that; nobody copies an id by hand.

Pictures come back as `Reviewing`: Roblox still checks them, so one may stay blank for a while. `PreloadAsync` answers `Failure` for a sky's picture given as a bare id, approved or not: hand it a `Sky` holding the faces (2026-12-26). The run `inputs[files]=check` lists what Roblox says now about each one; public thumbnails tell nothing. The first batch (nine pictures, one model) went up on 2026-12-24 in about a minute; the model was approved at once.

A run sends each file once and stops at the first failure. `apply` also works on a run that stopped half way, for what it did make.

## Where the ids go

| Files | Id file in `src/shared/` |
|---|---|
| `art/icons/sheets/`, by number | `IconIds` |
| `art/traits/sheets/`, by number | `CardIds` |
| `art/ui/out/<name>.png` | `ArtIds` |
| `art/particles/png/<name>.png` | `ParticleIds`; a new name needs its line, with a `fallback`, first |
| `art/shop/sheets/`, by number | `StoreIds.sheets`, never what is sold. Publishing then asks for `robux_ok` |
| `art/sky/<sky>_<face>.png` | `SkyIds` |
| `art/sky/day/<time>_<face>.jpg` | `DaySkyIds` |
| `art/sounds/`, `art/music/` | `SoundIds`, `SongIds` |
| `art/meshes/<folder>/<name>.fbx` | `ModelIds` |

A new kind is one line in `PLACES` in `tools/upload/ids.py`. The ids are Image ids, not Decal ids.

## Models

`src/server/Uploads.luau` fetches every model in `ModelIds` before the world is built and puts it in `ReplicatedStorage.Assets` under its file's name, as if it had been saved from Studio to `assets/models/`. So name the file after the thing it replaces: a catalog id, or the name the code looks for. A model that fails to load, or takes over 10 seconds, is left out and the built-in parts stand there. Names starting with `winter_` are fetched only while winter is on.

Code that uses one sets its size itself and turns off what it does not need: an upload has no settings for scale, anchoring or collision. `RenderFidelity` and `CollisionFidelity` cannot be changed from a script. A copy saved in `assets/models/` wins over an upload.

The first one, `winter_flake`, is uploaded but not yet seen in Studio. Look there for its scale, which way it faces and its colors.

## The key (Nate, once)

A personal key named `smash-a-toy-assets` with `assets` Read and Write and nothing else ([group-owned keys are being phased out](https://devforum.roblox.com/t/deferred-api-key-consolidation-deprecating-group-owned-api-keys/4068530)). It is the secret `ROBLOX_ASSETS_KEY` in the `assets` environment, which allows only `integration`. The run starts only by hand, only for FreezingShock, and sends only files under `art/`, 20 at most; only its last job sees the key. If it leaked, someone could upload as Nate or their groups: delete it on Roblox at once.
