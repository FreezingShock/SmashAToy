--!strict
-- What the arcade itself says in the chat: the welcome, who came and went, lucky wins, rebirths, tips.
-- Pure data; a new kind of line is one row here. Drawn by client/NewsCard, sent by client/ChatFeed.
-- These lines are ours and stay after Roblox takes over drawing players' messages (docs/reference/chat.md).
local ChatLog = require(script.Parent.ChatLog)

local ChatNews = {}

-- The background is the row of the same name in the picture sheet `news` (art/ui/topbar.py). `art` is the size of
-- the icon and `turn` how it leans, `rim` a color of Theme.Faces, `tall` the card's height on a computer before a
-- long line makes it taller. `counts` puts a number on the bell.
export type Kind = { icon: string, art: number, turn: number?, rim: string, tall: number, counts: boolean? }

ChatNews.Kinds = {
	welcome = { icon = "star", art = 50, rim = "yellow", tall = 88 },
	lucky = { icon = "luck", art = 72, rim = "pink", tall = 98, counts = true },
	rebirth = { icon = "level", art = 50, rim = "violet", tall = 72, counts = true },
	owner = { icon = "bell", art = 46, turn = -12, rim = "red", tall = 76, counts = true },
	tip = { icon = "info", art = 46, rim = "cyan", tall = 84 },
	problem = { icon = "timer", art = 48, turn = -8, rim = "orange", tall = 76 }, -- why a message was not sent
	join = { icon = "friends", art = 30, rim = "mint", tall = 40 },
	leave = { icon = "friends", art = 30, rim = "grey", tall = 40 },
} :: { [string]: Kind }

-- What one entry says, besides its plain line. All of it may be left out: a kind without it shows the line.
--   user    their UserId, for their labels. Never look somebody up by name: two players can have the same one
--   name    who it is about        won    what they won, or the roll
--   odds    "1 in 400"             toy, trait   which picture to show
--   count   their rebirths         back   they have played before
--   wait    seconds until they can write again
export type Info = { user: number?, name: string?, won: string?, rolled: boolean?, odds: string?, trait: string?, count: number?, back: boolean?, wait: number? }

-- the words of a card, ready for RichText labels: `lead` stands over the title, `words` under it
export type Card = { title: string, lead: string?, words: string?, chip: string? }

local function colored(name: string, color: string): string
	return `<font color="#{color}">{ChatLog.safe(name)}</font>`
end

-- `text` is the plain line, already safe to draw as rich text
function ChatNews.card(kind: string, text: string, info: Info?): Card
	local about: Info = info or {}
	if kind == "welcome" then
		return { title = if about.back then "WELCOME BACK!" else "WELCOME!", words = if about.name then `Good to see you, {ChatLog.safe(about.name)}` else text }
	elseif kind == "lucky" then
		if about.name and about.won then
			return { title = ChatLog.safe(string.upper(about.won)), lead = `{colored(about.name, "FF9BE9")} {if about.rolled then "rolled a" else "won a"}`,
				chip = if about.odds then string.upper(about.odds) else nil }
		end
		return { title = "LUCKY WIN", words = text }
	elseif kind == "rebirth" then
		return { title = "REBIRTH!", words = if about.name then `{colored(about.name, "8FF08A")} started over` else text }
	elseif kind == "owner" then
		return { title = "FROM THE OWNER", words = text }
	elseif kind == "tip" then
		return { title = "DID YOU KNOW?", words = text }
	elseif kind == "problem" then
		return { title = if about.wait then "SLOW DOWN!" else "NOT SENT", words = text }
	end
	return { title = "", words = if about.name then `{colored(about.name, if kind == "join" then "B4FFE6" else "D5D2EA")} {if kind == "join" then "joined" else "left"}` else text }
end

-- pop-ups that everybody gets are kept as a line too: Notices kind -> kind here
ChatNews.FromPopups = { luckyWin = "lucky", owner = "owner" } :: { [string]: string }

ChatNews.TipSeconds = 420 -- a tip this often, and only when nobody has said anything for a while
ChatNews.QuietSeconds = 60
ChatNews.WaitSeconds = 8 -- how long SLOW DOWN counts

-- `touch` has no keys to name
function ChatNews.tips(touch: boolean): { string }
	return {
		if touch then "Tap the speech bubble at the top to talk to everyone here." else "Press / to talk to everyone here.",
		"Open the chat and press a name to see that player.",
		"Write @ and a name to call somebody.",
		"You can visit other players' Arcades. Open their card and press VISIT.",
	}
end

function ChatNews.welcome(name: string, back: boolean): string
	return if back then `Welcome back, {name}!` else `Welcome to Smash a Toy, {name}!`
end

function ChatNews.joined(name: string): string
	return `{name} joined`
end

function ChatNews.left(name: string): string
	return `{name} left`
end

function ChatNews.rebirth(name: string, count: number): string
	return `{name} reached rebirth {count}!`
end

return ChatNews
