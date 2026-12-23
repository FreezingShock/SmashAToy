# Players: the list, the card, the plates


`People.luau` alone sets each Player's attributes (Rebirth, Room, At, Coins, Found, Tier, GameOwner, Premium). Read them with `PlayerTag.of`, and redraw with `PlayerTag.changed`. OWNER is rank 255 of the game's group, or its creator when no group owns it. PREMIUM is Roblox Plus or the Premium it replaced (`Checkout.isMember`).

- **List:** above the sprint bar, most rebirths first, you always on it. Tab or its header folds it. A phone gets a button, and its list opens over the coins.
- **Card:** `PlayerCard.open(userId)`. Friend, block, avatar and invite open Roblox's windows. No game can open Roblox's report window, so REPORT explains the way; never build a form that looks like one. MESSAGE opens a whisper in the chat (`PlayerCard.onMessage`). Their avatar waves beside it (`AvatarStage.luau`): parts anchored in place, not animated; Roblox's flat picture shows until it loads.
- **Plates:** replace Roblox's names. Yours hides when the camera is close; all hide behind windows, the title and the claw and fight cameras.
