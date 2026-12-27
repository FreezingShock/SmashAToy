# Watching somebody else play
- Area: coop
- Needs: two players
- Do: two clients (Studio's Server & Clients test), both in one Arcade. One plays the claw, Toy Drop, Toy Cannon and the Worker Chute in turn; the other stands beside the machine and watches. Then: walk up halfway through a play, step back out of a play, skip a reveal, leave the server in the middle, and both play at once in two Arcades.
- Look for: claw, chute, barrel, ball and worker move smoothly and end on the toy the player really won. The prize sits over their raised hands, the sign above it, and it is on the pad or line only afterwards. Every part of the machine is back in place, and its owner's next game looks normal. Most likely wrong: the raised arms (they fight Roblox's own animation), and the sign over the name plate or a chat bubble.
- Failed 2026-12-26 (031bad2c): a watcher sees neither the Toy Drop capsule fall nor the cannonball fly. It hangs (or shows for about 0.1 s), then the prize is in the player's hands. The fall is only sent once the owner's capsule has landed, and their "seen" ends the show at once (`client/Spectate`, `record.over`).
- Also seen: a flood-checked message leaves an empty "Name:" line above the SLOW DOWN card.
- Still not tried: two Arcades playing at once; the other player's bubble and chat line (Studio test players may not chat together, so this needs live).
