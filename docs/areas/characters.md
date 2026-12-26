# Characters

The people of the arcade: buyers, shopkeepers, talkers, and their conversations. Workers have [their own card](workers.md).

**Read:** [conversations](../reference/conversations.md)

**Check:** `bash tools/test.sh characters talk`. Then film every conversation: [previews](../guides/previews.md#conversations).

## Rules

- One rig builder (`AvatarRig`) for everyone; one cast of talkers (`Cast`). Never make a second.
- Every character is the workers' avatar (`AvatarRig`) in Roblox-made catalog clothes, hair and hats (Nate), named in a `look` in `Cast`; creator 1 only, no uploads; the one exception is winter coats, sweaters and boot trousers, player-made catalog clothing with no logos, words or borrowed characters (Nate asked for more; Roblox makes hardly any).
- Everyone dresses for winter while `Winter.dressed()`: the cast's `snow` outfit, and for workers a scarf (and a cap for bare heads) from `SNOW` in `WorkerLooks`. `Winter.outfits = false` puts the usual clothes back (Nate asked for the switch). A new character or kind needs both.
- Penny, Rusty, Max and Tilly each have one prompt card, F talk over E sell or browse, wearing a job label (Nate). Their Talk prompt sits on the other prompt's point, not on them.
- A new conversation is data only: a tree in `Dialogue.luau` under the character's `Cast` id, at most three answers a node.

## Lessons

- Roblox's winter scarves ride up over chins and beards, and its wide winter wizard hat hid Nova's eyes (seen in Studio). `drop` in a `look` wears a neck item lower.
- Player-made clothing hides watermarks, badges and prints on sleeves and sides: open its whole template before using it. The template is the picture uploaded just before the shirt (its thumbnail is 420x401); check that it is that shirt's.
- Give the limbs Roblox's attachments (`AvatarRig` copies them): on the server Roblox welds accessories again by them, and without them a backpack covered the face in Studio.
- R6 joints have turned frames: write a pose along the parent's axes and apply it as `Actors` does, never `C0 * turn`.
- A `Humanoid` makes Torso and Head solid again in Studio whatever `CanCollide` says: walk-through characters need the `Extras` collision group. The mock does not do this.
- The camera ray misses props beside it, so `Talk` hides what stands by the lens.
- Picture a conversation over the real map: the old camera cut Penny at the waist, and nobody had looked.
- `BillboardGui.DistanceLowerLimit` is deprecated and did not cap worker tags in Studio; `WorkerView` shrinks them by camera distance instead.
- Hair made for R15 (ids in the billions) is not drawn on an R6 head, and a big hat or mask hides the face: look at every new item in Studio. Tools see only the catalog thumbnail; previews show the bare body.

## Files

| File | Job |
|---|---|
| `src/client/Messages/Places.luau` | Server messages: talk, turn, teleport |
| `src/server/Features/Talk.luau` | Messages: answers; joins Npcs to coins and bag |
| `src/shared/Cast.luau` | Every character: name, outfit, and standing one in the world |
| `src/shared/AvatarRig.luau` | The R6 body and its catalog dressing, for characters and workers |
| `src/shared/Dialogue.luau` | Every conversation, as data |
| `src/shared/TalkShot.luau` | Pure: camera angles |
| `src/server/Npcs.luau` | Places characters, runs conversations, the hall parts cart |
| `src/client/Talk.luau` | The conversation screen, keys and camera |
| `src/client/Actors.luau` | Roblox's idle and wave, head turns and talking gestures |
| `src/client/NameTags.luau` | Keeps overhead tags from growing up close |
