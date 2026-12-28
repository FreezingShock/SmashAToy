# Chat

Our three buttons in Roblox's top bar (Chat, News, Menu), the chat page, NEWS and the bubbles over heads.

**Read:** [chat](../reference/chat.md), with Roblox's rules and its 2027 change. [hud](hud.md) owns the rest of the play screen.

**Check:** `bash tools/test.sh chat hud players admin stages shop bags`. Then draw it on desktop, tablet and phone: [previews](../guides/previews.md#screens).

## Rules

- Players' words travel only through `TextChatService`, never a remote.
- Any word a player had a hand in goes through `ChatLog.safe` before a label. Use `Chat.news` for the arcade's lines, not `Chat.note`.
- Players' lines and the buttons look like Roblox's own; each kind of news has its own card (Nate, approved pictures 2026-12-26). White bubbles over heads.
- A new kind of news is a row in `ChatNews.Kinds`, its words in `ChatNews.card`, its look in `NewsCard.luau` and a row of the sheet in `art/ui/topbar.py`.
- Never edit `src/client/Vendor/TopbarPlus` (its license, MPL-2.0, and its `Attribute` stay as they are). Only `Topbar.luau` talks to it.
- "/" and Enter opens the admin panel for the owner alone; for everyone else "/" only opens the chat (Nate). `tests/admin` and `tests/chat` check both.
- Nothing from the arcade floats over a phone's play screen (Nate).

## Lessons

- TopbarPlus icons fire `toggled` for our own `select` too: react only when the source is "User", or a press is answered twice.
- A themed property without a state also sets the hover look, which then hides the open one: give pictures the state "Deselected" and "Selected".
- A label's back hugs its words by `TextBounds` as a share of the row's width, so `UIScale` never matters.
- No picture in `BubbleChatConfiguration`: Roblox drew a sliced edge over the first and last letters (Studio, 2026-12-26). Color, corner, padding and see-through work.
- Look a player up by UserId, never by name (`Info.user`): somebody else can have the owner's display name, and would wear OWNER.
- Roblox's buttons at the top left take 64 to 160 pixels and more with voice chat: preview `-voice`, `-narrow` and `-small-phone`.
- The SHOP draws 299 of 300 allowed outlines (`tests/shop`), and hidden ones count. Take closed parts of the chat off the screen, not only out of sight. Run `shop` and `bags` after adding a label, and never name one `Title`: `tests/bags` takes the first it finds.

## Gaps

- No gamepad button opens it directly; a controller reaches the top bar as it does Roblox's own.
- Roblox's own window in our page (2027) was never tried in Studio.

## Files

| File | Job |
|---|---|
| `src/client/Topbar.luau` | Chat, News and Menu in Roblox's top bar, their numbers, keys and the menu's rows |
| `src/client/Vendor/` | TopbarPlus 3.5.0, unchanged: draws those buttons |
| `src/client/Chat.luau` | The page, the text box, sending and receiving, the look of the bubbles |
| `src/client/ChatLine.luau` | One line of a player |
| `src/client/InlineTags.luau` | A player's labels in front of words, in the chat and the news |
| `src/client/NewsCard.luau` | One entry of NEWS |
| `src/client/ChatFeed.luau` | Welcome, joins, rebirths, tips |
| `src/shared/ChatNews.luau` | Pure: the kinds of news and their words |
| `src/shared/ChatLog.luau` | Pure: what was said, repeats, escaping, refusals |
| `src/server/ChatGuard.luau` | At most 10 messages in 15 seconds from one player |
