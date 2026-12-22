# 2026-12-22: voxel teleport

- **Did:** voxel break-up and rebuild for going to your room and respawning, with a cover above every menu; `VoxelScreen` for other screens to reuse.
- **Skills followed:** build-screen, retro
- **Verified by:** `tests/teleport.luau` (mashing, slow loading, refusal, dying, other players, reduced motion), every other suite, and a film of the real map on desktop and phone.
- **Not verified:** Studio, real avatars, frame rate on a phone.
- **Surprised or went wrong:** random colors made the closed screen look like confetti; running them from head to feet made it a picture of the player.
- **Later the same day:** the cover makes pictures (`WarpArt`). Reading toys straight from their JSON gave 50 pictures for free; words with a drop shadow were unreadable at this size.
- **Docs updated:** ui, particles, ui card, decisions
