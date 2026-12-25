# Uploading to Roblox without Studio

The `upload` workflow on GitHub sends files from `art/` to Roblox's [Assets API](https://create.roblox.com/docs/cloud/guides/usage-assets), owned by the group that owns the game. It needs no computer and no Allow prompt. Not used yet. Run it once with `inputs[files]=check`, which tries the key and uploads nothing, then with one small model.

## Upload

1. Nate approves every upload. Show a picture of what it is first.
2. Merge the files into `integration`: `.fbx`, `.glb`, `.png`, `.jpg`, `.ogg` or `.mp3`, up to 20 MB each and 20 at a time.
3. `gh api -X POST repos/FreezingShock/SmashAToy/actions/workflows/upload.yml/dispatches -f ref=integration -f "inputs[files]=art/meshes/a.fbx,art/meshes/b.fbx"`
4. The run lists the files, then waits. Send Nate its link: Review deployments, `assets`, Approve and deploy.
5. The run's summary prints one line for each asset. Put them in `art/uploads.json` (a JSON list), so nothing is uploaded twice.

It sends each file once and stops at the first failure. What was made before that is in the summary.

## Then use it

A model arrives as one asset holding its MeshParts. Check three things on the first one: that the game's servers can load it, its scale, and its moderation state. Then write here how it gets into the game. Upload each mesh once and clone it. Pictures go into `src/shared/` as ids, as before.

## The key (Nate, once)

A personal key named `smash-a-toy-assets` with `assets` Read and Write and nothing else ([group-owned keys are being phased out](https://devforum.roblox.com/t/deferred-api-key-consolidation-deprecating-group-owned-api-keys/4068530)). It is the secret `ROBLOX_ASSETS_KEY` in the `assets` environment, which allows only `integration` and has Nate as required reviewer. The run also stops by itself if nobody approved it. If it leaked, someone could upload as Nate or their groups: delete it on Roblox at once.
