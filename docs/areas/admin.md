# Admin

The owner's admin panel and chat commands, and the lock on them.

**Read:** [chat](../reference/chat.md)

**Check:** `lune run tests/admin`; `lune run tools/ui-preview/admin /tmp/ui.json`, then `render.mjs`.

## How it works

- **The lock:** `Owner.is(player)` compares the UserId Roblox gives the server with one number. `Features/Admin` asks it when a message comes in and again right before a command runs. It is the only file that may run `AdminCommands`.
- **Opening it:** "/" then Enter, `/admin` or `/panel`; on a phone the chat button first. `/adminchat` keeps every typed word on the owner's screen until it is typed again. `/help` lists the commands, `/help coins` explains one.
- **Lines:** `/command [who] values`. Who is `me` (when left out), `all`, `others`, the start of a name, `@name` or `#id`. Numbers take `5k`, `1.5m`, `2b`. The panel sends the same lines.
- **Dangerous ones** (`danger`: reset, preset, ban, sayall, shutdown) run when the same line comes twice within 15 seconds.
- **Reset** empties the save in place, closes it and sends the player out; joining again is a first visit. It keeps what Robux bought, settings and invite records. `/reset everything` clears purchases and settings too, never receipts.
- **The panel's code** is in `OwnerKit`, cloned into the owner's PlayerGui only. That keeps it out of sight; it is not the lock.

## Rules

- A new command is one entry in `AdminCommands.List`: chat, panel, help and the break-in test pick it up.
- Never decide anything about the owner on the client, or by name, rank, group or attribute. The OWNER label (`GameOwner`) is only a label.
- Text the owner writes to others goes through `TextService` first (`filtered`).
- Change `session.data` in place; the save holds on to that table.

## Lessons

- A new pop-up kind in `Notices` also needs a badge in `Badges.Kinds`.
- `BanAsync` needs a published game with bans switched on; `/ban` says so when Roblox refuses.
- "nate" shows as the display name of more than one account, and a username can differ from a GitHub name by an underscore: check an id through the group's owner before writing it down.

## Gaps

- Seen in Studio as the owner (2026-12-24). A second account, bans and `/sayall` are untried.
- Speed, size, invisibility and flying end when the body is replaced. Mutes and the server lock end with the server.
- Anyone who can edit the game in Studio can change the lock, and whoever is signed in to the account is the owner: that is Roblox's side to protect.

## Files

| File | Job |
|---|---|
| `src/server/Owner.luau` | The one account, and the question whether a player is it |
| `src/server/AdminCommands.luau` | Every command |
| `src/server/Features/Admin.luau` | Reads and runs a line, keeps commands out of the chat, hands out the panel |
| `src/server/OwnerKit/` | The owner's screen: `Kit` (chat box and answers), `Window` (panel), `Flight` |
| `src/client/Messages/Admin.luau` | Starts the kit when the server has sent it |
