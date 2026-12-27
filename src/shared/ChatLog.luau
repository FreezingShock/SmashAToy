--!strict
-- What has been said in this server since joining, for the chat window (src/client/Chat.luau). Pure.
-- Roblox reports a message of your own twice: on its way, then filtered. `put` keeps it as one.
local ChatLog = {}

export type Entry = {
	id: string,
	seq: number, -- 1 for the first thing said
	at: number, -- seconds, on whatever clock the caller uses
	kind: "player" | "system" | "whisper",
	from: number?, -- the sender's UserId
	text: string,
	sending: boolean?,
	failed: boolean?,
	news: string?, -- a line from the arcade: a name in ChatNews.Kinds
	info: any?, -- and what it is about (ChatNews.Info)
	count: number?, -- how often it was said in a row; none is once
	mention: boolean?, -- it names this player
}
export type Log = { entries: { Entry }, byId: { [string]: Entry }, seq: number }

ChatLog.MaxLetters = 200 -- Roblox refuses longer messages
ChatLog.Keep = 5000
ChatLog.RepeatSeconds = 60 -- the same words from the same player within this long are one line with "x3"

function ChatLog.new(): Log
	return { entries = {}, byId = {}, seq = 0 }
end

-- Adds an entry, or brings the one with the same id up to date. True when it is new.
function ChatLog.put(log: Log, id: string, new: { at: number, kind: any, from: number?, text: string, sending: boolean?, failed: boolean?, news: string?, info: any?, mention: boolean? }): (Entry, boolean)
	local old = log.byId[id]
	if old then
		if new.text ~= "" then
			old.text = new.text
		end
		old.sending, old.failed = new.sending, new.failed
		return old, false
	end
	local last = log.entries[#log.entries]
	if last and new.from and last.from == new.from and last.kind == new.kind and last.text == new.text and not new.sending and not new.failed
		and not last.sending and not last.failed and new.at - last.at <= ChatLog.RepeatSeconds then
		last.count, last.at = (last.count or 1) + 1, new.at
		return last, false
	end
	log.seq += 1
	local entry: Entry = { id = id, seq = log.seq, at = new.at, kind = new.kind, from = new.from, text = new.text,
		sending = new.sending, failed = new.failed,
		news = new.news, info = new.info, mention = new.mention }
	log.byId[id] = entry
	table.insert(log.entries, entry)
	-- dropped in one go now and then, because taking the first item off a long list moves all the others
	if #log.entries > ChatLog.Keep * 1.2 then
		local first = #log.entries - ChatLog.Keep + 1
		for i = 1, first - 1 do
			log.byId[log.entries[i].id] = nil
		end
		log.entries = table.move(log.entries, first, #log.entries, 1, {})
	end
	return entry, true
end

-- takes an entry out again: a message that was on its way and got refused
function ChatLog.drop(log: Log, id: string)
	local at = table.find(log.entries, log.byId[id])
	if at then
		table.remove(log.entries, at)
		log.byId[id] = nil
	end
end

-- the `count`-th newest entry
function ChatLog.newest(log: Log, count: number): Entry?
	return log.entries[#log.entries - count + 1]
end

-- The newest `count` entries, newest first; `newsOnly` leaves out what players say
function ChatLog.recent(log: Log, count: number, newsOnly: boolean?): { Entry }
	local out = {}
	for i = #log.entries, 1, -1 do
		if #out >= count then
			break
		end
		local entry = log.entries[i]
		if not newsOnly or entry.kind == "system" then
			table.insert(out, entry)
		end
	end
	return out
end

local ESCAPES = { ["&lt;"] = "<", ["&gt;"] = ">", ["&quot;"] = '"', ["&apos;"] = "'", ["&amp;"] = "&" }

-- Roblox hands players' words over escaped for rich text. This gives back what they typed.
function ChatLog.plain(text: string): string
	return (string.gsub(text, "&%a+;", ESCAPES))
end

local MARKS = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }

-- Any words a player had a hand in go through this before a RichText label, so nobody can color, resize or
-- fake a line. Takes plain words; line breaks become spaces, so one message cannot pose as two.
function ChatLog.safe(text: string): string
	return (string.gsub(string.gsub(text, "%c+", " "), `[&<>"']`, MARKS))
end

-- whether `text` calls somebody by "@name", their user name or display name, as a whole word
function ChatLog.mentions(text: string, names: { string }): boolean
	local words = string.lower(text)
	for _, name in names do
		local from, to = string.find(words, "@" .. string.lower(name), 1, true)
		if from and to and name ~= "" and not string.find(string.sub(words, to + 1, to + 1), "[%w_]") then
			return true
		end
	end
	return false
end

-- What the player typed, ready to send: one line, no spaces round it, not too long. nil when nothing is left.
function ChatLog.clean(text: string): string?
	local line = string.gsub(string.gsub(text, "%c+", " "), "^%s*(.-)%s*$", "%1")
	local letters = utf8.len(line)
	if not letters or letters == 0 then
		return nil
	end
	if letters > ChatLog.MaxLetters then
		line = string.sub(line, 1, utf8.offset(line, ChatLog.MaxLetters + 1) :: number - 1)
	end
	return line
end

-- What to tell the sender, by the name of Roblox's TextChatMessageStatus
local PROBLEMS: { [string]: string } = {
	Floodchecked = "Slow down a little, then send it again.",
	TextFilterFailed = "Roblox could not check that message. Try again.",
	ModerationTimeout = "Roblox has paused your chat for a while.",
	MessageTooLong = "That message is too long.",
	InvalidPrivacySettings = "Chat settings do not allow that message.",
	InvalidTextChannelPermissions = "You cannot chat here.",
}
function ChatLog.problem(status: string): string?
	if status == "Success" or status == "Sending" then
		return nil
	end
	return PROBLEMS[status] or "That message was not sent."
end

-- The status in a line Roblox itself writes when it refuses a message, by its Metadata (the words are translated);
-- nil for any other line
function ChatLog.refusal(metadata: string?, text: string): string?
	local status = string.match(metadata or "", "^Roblox%.MessageStatus%.%a+%.(%a+)$")
	return status or (if string.find(text, "^You must wait before sending") then "Floodchecked" else nil)
end

return ChatLog
