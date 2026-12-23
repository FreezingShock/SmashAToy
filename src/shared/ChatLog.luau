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
}
export type Log = { entries: { Entry }, byId: { [string]: Entry }, seq: number }

ChatLog.MaxLetters = 200 -- Roblox refuses longer messages
ChatLog.Keep = 5000
ChatLog.GroupSeconds = 60 -- the same player within this long shares one name

function ChatLog.new(): Log
	return { entries = {}, byId = {}, seq = 0 }
end

-- Adds an entry, or brings the one with the same id up to date. True when it is new.
function ChatLog.put(log: Log, id: string, new: { at: number, kind: any, from: number?, text: string, sending: boolean?, failed: boolean? }): (Entry, boolean)
	local old = log.byId[id]
	if old then
		if new.text ~= "" then
			old.text = new.text
		end
		old.sending, old.failed = new.sending, new.failed
		return old, false
	end
	log.seq += 1
	local entry: Entry = { id = id, seq = log.seq, at = new.at, kind = new.kind, from = new.from, text = new.text,
		sending = new.sending, failed = new.failed }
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

-- whether `older` goes under the name that `newer`, the one said right after it, already shows
function ChatLog.joined(newer: Entry?, older: Entry): boolean
	return newer ~= nil and older.kind ~= "system" and newer.kind == older.kind and newer.from == older.from
		and newer.at - older.at <= ChatLog.GroupSeconds
end

-- the `count`-th newest entry
function ChatLog.newest(log: Log, count: number): Entry?
	return log.entries[#log.entries - count + 1]
end

local ESCAPES = { ["&lt;"] = "<", ["&gt;"] = ">", ["&quot;"] = '"', ["&apos;"] = "'", ["&amp;"] = "&" }

-- Roblox hands players' words over escaped for rich text. They are drawn as plain text, so nobody
-- can color or resize their own.
function ChatLog.plain(text: string): string
	return (string.gsub(text, "&%a+;", ESCAPES))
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

return ChatLog
