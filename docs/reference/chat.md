# Chat

`src/client/Topbar.luau` puts the buttons in Roblox's top bar, `Chat.luau` is the page, `ChatLine.luau` draws a player's line and `NewsCard.luau` the arcade's. `src/shared/ChatLog.luau` keeps what was said, `src/shared/ChatNews.luau` holds the arcade's words and `ChatFeed.luau` sends them. `HudLayout.chat` places it, `tests/chat.luau` checks it.

## What it does

- **The buttons** are TopbarPlus icons: 44 pixels like Roblox's, right of whatever Roblox has there (a microphone, a camera). Chat and News open a page, Menu drops down Settings, What's new and Invite friends. They end before the health bar: with less room News, then Chat, become rows of the menu, which then carries their number (`Topbar.fit`). They hide with the play screen.
- **Keys:** `/` opens Chat ready to type, N News, M the menu, O the settings. The hover captions name them, only while a keyboard is in use; HOW TO PLAY lists them.
- **Open:** one dark rounded page under the bar. **CHAT** has everything, newest at the bottom, over a white text box whose arrow turns blue when there is something to send. **NEWS** has only what the arcade says. The same button shuts it, and opening the menu does too.
- **Typing on a phone:** the page is as wide as the screen and ends right above the keyboard (`pageSize`).
- **Playing:** a new line shows under the bar on a dark back as wide as its words, and fades after 7 seconds. Red numbers on the buttons count what came since. Only messages that fit whole show. Pointing at the lines brings back as many as fit, without opening; they hide while the Menu list is down. On a phone the arcade's cards never float (there is no room clear of the toy): they wait on NEWS.
- **The menu tray** stays where it is, and the open page lies over it: `Dock.cover` switches off the buttons under it (Nate). On a phone the page takes the place of the tray and guide card.
- **A player's line** is plain: the labels they wear over their head (`PlayerTag.specs`, drawn by `Tag` through `InlineTags.luau`), name in its color, words. The same words again within a minute become one line with "x3". "@name" for you is marked gold, a private message pink.
- **The arcade's lines** are cards, each kind with its own: a sign with chasing lights, a lucky win with the trait and the odds, the number of a rebirth, tickets for who came and left, SLOW DOWN counting down. Roblox reports a refused message blank, and again in a line of its own (told by its `Metadata`): `refuse` in `Chat.luau` makes one card of them. The backgrounds are rows of the sheet `news`; phones get them a fifth smaller. `ChatNews.Info` carries what a card shows; without it the plain line stands in. Kinds with `counts` put a number on the bell. Pop-ups everybody gets are kept too (`FromPopups`). A tip comes every 7 minutes, only when nobody has talked for one.
- **Settings:** chat text size, chat background.
- **Scrolling up** draws 30 more at a time; closing drops them. The last 5,000 lines since joining are kept.
- **Clicking a name** opens that player's card. `Chat.whisper(player)` starts a private message with Roblox's `/w` command; Enter on an empty box ends it.

## Rules (checked 2026-12-25)

- Everything players write to each other goes through `TextChatService`. Roblox may take a game down that lets them talk any other way ([guidelines](https://create.roblox.com/docs/chat/guidelines)). It filters, blocks, mutes and applies age limits; the chat only draws the result. Never send chat through a remote.
- Lines are rich text for the colored name. Any word a player had a hand in, names included, goes through `ChatLog.safe` first. `Chat.news` does it; `Chat.note` does not.
- `src/server/ChatGuard.luau` lets 10 messages in 15 seconds through from one player, on top of Roblox's own limit.
- Someone who may not chat (`CanUserChatAsync`) sees the box say so.
- Roblox's menu button cannot be removed. Its chat window, chat button (`CoreGuiType.Chat`, in init.client) and player list can.
- Bubbles over heads are Roblox's (`BubbleChatConfiguration`): white and a fifth see-through with solid dark Nunito, 24 pixels on a computer and 15 on a phone. Two at most, one on a phone, so they stay under the toy's health bar; while that bar is up on a phone your own name is off, so your bubble hangs lower. Roblox's height setting is one for everybody, so they hang on an attachment in each head instead (`AdorneeName`, `BubbleSpot`): `PlayerPlates.update` keeps it right over that player's own labels as the camera sees them.

## The owner's commands

`Chat.hold` is set on the owner's screen alone and gets each line before it is sent, so an [admin command](../areas/admin.md) never becomes a message. The server's `ShouldDeliverCallback` stops one that goes out anyway. After the 2027 change Roblox's own box cannot be asked first: "/" then opens the panel, and commands are typed in there.

## The 2027 change

Roblox is moving to [platform-integrated chat](https://create.roblox.com/docs/chat/platform-integrated-chat): scripts no longer get the words and only Roblox's `TextChannelWindow` can show them. From its [announcement](https://devforum.roblox.com/t/important-textchatservice-updates-how-to-test-and-what%E2%80%99s-next/4948433): games are switched over in February 2027 with a way to opt out, and it is required from May 2027.

- `TextChatService.PlatformIntegratedChat` can only be set in Studio. Keep it **Disabled** to keep this chat until May 2027.
- When words arrive empty, `handOver` puts a `TextChannelWindow` in the CHAT page. The top bar, NEWS and its cards stay; our names, labels, order and fading of players' lines do not. It draws nothing when smaller than about 200 pixels, so the page is held above that. Not tried in Studio.
- Roblox plans role badges in chat for February 2027: look at them for OWNER and rebirth before the switch.
