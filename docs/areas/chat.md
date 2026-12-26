# Chat

The CHAT and NEWS buttons, top left: what players say, and what the arcade tells them.

**Read:** [chat](../reference/chat.md), with Roblox's rules and its 2027 change. [hud](hud.md) owns the rest of the play screen.

**Check:** `bash tools/test.sh chat hud players admin stages shop bags`. Then draw it on desktop, tablet and phone: [previews](../guides/previews.md#screens).

## Rules

- Players' words travel only through `TextChatService`, never a remote.
- Any word a player had a hand in goes through `ChatLog.safe` before a label. Use `Chat.news` for the arcade's lines, not `Chat.note`.
- Plain Roblox look for players, bold bands for the arcade, see-through behind both (Nate).
- A new kind of news is a row in `ChatNews.Kinds`.
- Nothing from the arcade floats over a phone's play screen (Nate).

## Lessons

- Two see-through frames that overlap show a darker seam. `shell` builds head and page from pieces that only touch.
- Roblox's buttons at the top left take 64 to 160 pixels and more with voice chat: preview `-voice`, `-narrow` and `-small-phone`.
- The SHOP draws 299 of 300 allowed outlines (`tests/shop`), and hidden ones count. Take closed parts of the chat off the screen, not only out of sight. Run `shop` and `bags` after adding a label, and never name one `Title`: `tests/bags` takes the first it finds.

## Gaps

- No gamepad button opens it.
- Roblox's own window in our page (2027) was never tried in Studio.

## Files

| File | Job |
|---|---|
| `src/client/Chat.luau` | The buttons, the page, the text box, sending and receiving |
| `src/client/ChatLine.luau` | One line: a player's, or a band |
| `src/client/ChatFeed.luau` | Welcome, joins, rebirths, tips |
| `src/shared/ChatNews.luau` | Pure: the kinds of news and their words |
| `src/shared/ChatLog.luau` | Pure: what was said, repeats, escaping, refusals |
| `src/server/ChatGuard.luau` | At most 10 messages in 15 seconds from one player |
