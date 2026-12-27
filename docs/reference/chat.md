# Chat

`src/client/Chat.luau` is the window, `ChatLine.luau` draws one line, `src/shared/ChatLog.luau` keeps what was said, `src/shared/ChatNews.luau` holds the arcade's own lines and `ChatFeed.luau` sends them. `HudLayout.chat` places it, `tests/chat.luau` checks it.

## What it does

- **Two buttons**, CHAT and NEWS, stand in what Roblox leaves free of the top strip. A frame in a ScreenGui with `TopbarSafeInsets` is measured live (`free`), so a microphone, a camera button, a notch or a wider strip all count. When one comes or goes the buttons glide along; an open page and a half-typed line stay (`view.move`). With no room before the health bar they stand in a row under Roblox's.
- **Open:** the pressed button grows into the head of its page and pushes the one right of it along. One outline runs round head and page (`shell`). See-through pieces never overlap: they would show darker there.
- **CHAT** has everything, newest at the bottom, with the text box under it. **NEWS** has only what the arcade says.
- **Keys:** `/` opens CHAT ready to type, N opens or shuts NEWS. Each shows on its button.
- **Playing:** a new line shows under the buttons and fades after 7 seconds. Numbers on the buttons count what came since. Pointing at the lines brings them back without opening. On a phone the arcade's bands never float (there is no room clear of the toy): they wait on NEWS, and only players' lines show.
- **The menu tray** stays where it is, and the open page lies over it: `Dock.cover` switches off the buttons under it (Nate). On a phone the page takes the place of the tray and guide card, and ends above the on-screen keyboard.
- **A player's line** is plain: labels from `PlayerTag` (OWNER, rebirth), name in its color, words. The same words again within a minute become one line with "x3". "@name" for you is marked gold, a private message pink.
- **The arcade's lines** are bands in the look of the SHOP's section ribbons. A new kind is a row in `ChatNews.Kinds`; one with a `title` is tall and counts on NEWS. Pop-ups everybody gets are kept too (`FromPopups`). A tip comes every 7 minutes, only when nobody has talked for one.
- **Settings:** chat text size, chat background.
- **Scrolling up** draws 30 more at a time; closing drops them. The last 5,000 lines since joining are kept.
- **Clicking a name** opens that player's card. `Chat.whisper(player)` starts a private message with Roblox's `/w` command; Enter on an empty box ends it.

## Rules (checked 2026-12-25)

- Everything players write to each other goes through `TextChatService`. Roblox may take a game down that lets them talk any other way ([guidelines](https://create.roblox.com/docs/chat/guidelines)). It filters, blocks, mutes and applies age limits; the chat only draws the result. Never send chat through a remote.
- Lines are rich text for the colored name. Any word a player had a hand in, names included, goes through `ChatLog.safe` first. `Chat.news` does it; `Chat.note` does not.
- `src/server/ChatGuard.luau` lets 10 messages in 15 seconds through from one player, on top of Roblox's own limit.
- Someone who may not chat (`CanUserChatAsync`) sees the box say so.
- Roblox's menu button cannot be removed. Its chat window, chat button (`CoreGuiType.Chat`, in init.client) and player list can.
- Bubbles over heads are Roblox's. `PlayerPlates.onTall` lifts them over the tallest name plate; Roblox has one height for everybody.

## The owner's commands

`Chat.hold` is set on the owner's screen alone and gets each line before it is sent, so an [admin command](../areas/admin.md) never becomes a message. The server's `ShouldDeliverCallback` stops one that goes out anyway. After the 2027 change Roblox's own box cannot be asked first: "/" then opens the panel, and commands are typed in there.

## The 2027 change

Roblox is moving to [platform-integrated chat](https://create.roblox.com/docs/chat/platform-integrated-chat): scripts no longer get the words and only Roblox's `TextChannelWindow` can show them. From its [announcement](https://devforum.roblox.com/t/important-textchatservice-updates-how-to-test-and-what%E2%80%99s-next/4948433): games are switched over in February 2027 with a way to opt out, and it is required from May 2027.

- `TextChatService.PlatformIntegratedChat` can only be set in Studio. Keep it **Disabled** to keep this chat until May 2027.
- When words arrive empty, `handOver` puts a `TextChannelWindow` in the CHAT page. The buttons, outline, NEWS and its bands stay; our names, labels, order and fading of players' lines do not. It draws nothing when smaller than about 200 pixels, so the page is held above that. Not tried in Studio.
- Roblox plans role badges in chat for February 2027: look at them for OWNER and rebirth before the switch.
