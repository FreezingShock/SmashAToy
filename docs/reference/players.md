# Players: the list, the card, the plates


`People.luau` alone sets each Player's attributes (Rebirth, Room, At, Coins, Found, Tier, GameOwner, Premium). Read them with `PlayerTag.of`, and redraw with `PlayerTag.changed`. OWNER is `GetGroupInfoAsync(game.CreatorId).Owner`, read once a server, or the creator when no group owns the game (ranks read 0 in Studio). PREMIUM is Roblox Plus or the Premium it replaced (`Checkout.isMember`).

- **List:** above the sprint bar, most rebirths first, you always on it. Tab or its header folds it. A phone gets a button, and its list opens over the coins.
- **Card:** `PlayerCard.open(userId)`. Friend, block, avatar and invite open Roblox's windows. No game can open Roblox's report window, so REPORT explains the way; never build a form that looks like one. MESSAGE opens a whisper in the chat (`PlayerCard.onMessage`). Their avatar waves beside it (`AvatarStage.luau`): parts anchored in place, not animated. Lift an arm forward and lean it out (`raised`); swung up sideways, a blocky arm goes through the shoulder; Roblox's flat picture shows until it loads. The list shows the same avatar's head with its hat and hair (`AvatarStage.head`), framed by its own size, because Roblox's head shots are framed differently for each body. One request a player, kept until they leave; nothing in it moves.
- **Plates:** replace Roblox's names. Yours hides when the camera is close; all hide behind windows, the title and the claw and fight cameras.
