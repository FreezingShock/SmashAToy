# Characters

The people of the arcade: buyers, shopkeepers, talkers, and their conversations. Workers have [their own card](workers.md).

**Read:** [conversations](../reference/conversations.md)

**Check:** `bash tools/test.sh characters talk`. Then film every conversation: [previews](../guides/previews.md#conversations).

## Rules

- One rig and one cast for talkers (`Cast`). Workers are dressed from the Roblox catalog instead.
- Standard Roblox R6 rig. Talkers' clothes and hair are original parts from `CastWear`, named in a `look`; no catalog items or uploads.
- Penny, Rusty, Max and Tilly each have one prompt card, F talk over E sell or browse, wearing a job label (Nate). Their Talk prompt sits on the other prompt's point, not on them.
- A new conversation is data only: a tree in `Dialogue.luau` under the character's `Cast` id, at most three answers a node.
- The server sends walk legs and actions, never positions every frame. Workers walk straight lines around the pad (`Crew.route`).

## Lessons

- R6 joints have turned frames: write a pose along the parent's axes and apply it as `Actors` does, never `C0 * turn`.
- A `Humanoid` makes Torso and Head solid again in Studio whatever `CanCollide` says: walk-through characters need the `Extras` collision group. The mock does not do this.
- The camera ray misses props beside it, so `Talk` hides what stands by the lens.
- Flat face pieces sit on the round head through `onFace`; `Flush` skips mesh parts.
- Picture a conversation over the real map: the old camera cut Penny at the waist, and nobody had looked.
- `BillboardGui.DistanceLowerLimit` is deprecated and did not cap worker tags in Studio; `WorkerView` shrinks them by camera distance instead.

## Gaps

- Workers may clip the toy hatch in the back corner.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Places.luau` | Server messages: talk, turn, teleport |
| `src/server/Features/Talk.luau` | Messages: answers; joins Npcs to coins and bag |
| `src/shared/Cast.luau` | Every character and their R6 rig builder |
| `src/shared/CastWear.luau` | Faces, hair, hats, clothes and accessories |
| `src/shared/Dialogue.luau` | Every conversation, as data |
| `src/shared/TalkShot.luau` | Pure: camera angles |
| `src/server/Npcs.luau` | Places characters, runs conversations, the hall parts cart |
| `src/client/Talk.luau` | The conversation screen, keys and camera |
| `src/client/Actors.luau` | Character animation, from the `CastAct` attribute |
| `src/client/NameTags.luau` | Keeps overhead tags from growing up close |
| `src/shared/Outfit.luau` | What workers hold and wear at each tier |
