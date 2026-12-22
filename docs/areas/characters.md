# Characters and workers

The people of the arcade: buyers, shopkeepers, talkers, their conversations, and the hired workers.

**Read:** [conversations](../reference/conversations.md)

**Check:** `bash tools/test.sh characters crew talk workers`. Then film every conversation: [previews](../guides/previews.md#conversations).

## Rules

- One rig and one cast. Never make a second character builder.
- Standard Roblox R6 rig. Clothes and hair are original parts from `CastWear`, named in a `look`; no catalog items or uploads.
- Penny, Rusty, Max and Tilly each have one prompt card, F talk over E sell or browse, wearing a job label (Nate). Their Talk prompt sits on the other prompt's point, not on them.
- A new conversation is data only: a tree in `Dialogue.luau` under the character's `Cast` id, at most three answers a node.
- A hired worker visibly acts within seconds (Nate: "the workers do nothing").
- Hand play stays the best paid: worker rates are below 100%, the Basher stops at `Workers.SmashFloor`, the Stocker only reloads toys already won, the Core is the player's, nothing runs offline.
- The server sends walk legs and actions, never positions every frame. Workers walk straight lines around the pad (`Crew.route`).

## How stations pay

Spare workers break their own toys at the three stations (`Workers.Station`), paying coins per swing. A Sweeper without one tidies the others. The Stocker fetches only when the belt is empty.

## Lessons

- R6 joints have turned frames: write a pose along the parent's axes and apply it as `Actors` does, never `C0 * turn`.
- A `Humanoid` makes Torso and Head solid again in Studio whatever `CanCollide` says: walk-through characters need the `Extras` collision group. The mock does not do this.
- The camera ray misses props beside it, so `Talk` hides what stands by the lens.
- Flat face pieces sit on the round head through `onFace`; `Flush` skips mesh parts.
- Picture a conversation over the real map: the old camera cut Penny at the waist, and nobody had looked.
- `BillboardGui.DistanceLowerLimit` is deprecated and did not cap worker tags in Studio; `WorkerView` shrinks them by camera distance instead.

## Gaps

- Workers may clip the toy hatch in the back corner.
- The Crew Boss pass (one more worker) is still "coming soon".

## Files

| File | Job |
|---|---|
| `src/client/Messages/Places.luau` | Server messages: talk, turn, teleport |
| `src/server/Features/Talk.luau` | Messages: answers; joins Npcs to coins and bag |
| `src/server/Features/Workers.luau` | Messages: hire, rest; what the crew may do |
| `src/shared/Cast.luau` | Every character and the one R6 rig builder, workers included |
| `src/shared/CastWear.luau` | Faces, hair, hats, clothes and accessories |
| `src/shared/Dialogue.luau` | Every conversation, as data |
| `src/shared/TalkShot.luau` | Pure: camera angles |
| `src/server/Npcs.luau` | Places characters, runs conversations, the hall parts cart |
| `src/client/Talk.luau` | The conversation screen, keys and camera |
| `src/client/Actors.luau` | Character animation, from the `CastAct` attribute |
| `src/client/NameTags.luau` | Keeps overhead tags from growing up close |
| `src/shared/Workers.luau` | Hired workers: levels, prices, hiring rules |
| `src/server/Crew.luau` | What each worker does; publishes walk legs and actions |
| `src/server/StationWork.luau` | What a worker breaks at its station |
| `src/shared/Outfit.luau` | What workers hold and wear at each tier |
| `src/client/WorkerView.luau` | Builds workers, walks them, gives them tools |
