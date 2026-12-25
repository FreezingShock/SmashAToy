--!strict
-- What the arcade itself says in the chat: the welcome, who came and went, lucky wins, rebirths, tips.
-- Pure data; a new kind of line is one row here. Drawn by client/ChatLine, sent by client/ChatFeed.
-- These lines are ours and stay after Roblox takes over drawing players' messages (docs/reference/chat.md).
local ChatNews = {}

export type Kind = { icon: string, color: string }

ChatNews.Kinds = {
	welcome = { icon = "star", color = "FFE866" },
	join = { icon = "friends", color = "9FF2C8" },
	leave = { icon = "friends", color = "B9B0E0" },
	lucky = { icon = "luck", color = "FFD92E" },
	rebirth = { icon = "level", color = "D3C4FF" },
	owner = { icon = "bell", color = "FF9AA4" },
	tip = { icon = "info", color = "9BE9FF" },
	problem = { icon = "timer", color = "FFC183" }, -- why a message was not sent
} :: { [string]: Kind }

-- pop-ups that everybody gets are kept as a line too: Notices kind -> kind here
ChatNews.FromPopups = { luckyWin = "lucky", owner = "owner" } :: { [string]: string }

ChatNews.TipSeconds = 420 -- a tip this often, and only when nobody has said anything for a while
ChatNews.QuietSeconds = 60

-- `touch` has no keys to name
function ChatNews.tips(touch: boolean): { string }
	return {
		if touch then "Tap the chat button to talk to everyone here." else "Press / to talk to everyone here.",
		"Press a name in the chat to see that player.",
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
