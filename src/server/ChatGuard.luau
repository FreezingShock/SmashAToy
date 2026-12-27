-- Keeps one player from filling everybody's chat. Roblox filters and slows messages too; this is the game's own
-- limit on top. It never needs the words, so it goes on working when Roblox stops giving them to scripts (2027).
local Players = game:GetService("Players")

local ChatGuard = {}

ChatGuard.Most = 10 -- messages from one player...
ChatGuard.Window = 15 -- ...within this many seconds

type Record = { times: { number }, verdicts: { [string]: boolean } }
local records: { [number]: Record } = {}

-- Whether to deliver `message`. Roblox asks once for every listener, so the answer for one message stays the same.
function ChatGuard.allows(message: any, now: number?): boolean
	local source = message and message.TextSource
	if not source then
		return true
	end
	local at = now or os.clock()
	local record = records[source.UserId]
	if not record then
		record = { times = {}, verdicts = {} }
		records[source.UserId] = record
	end
	local id = message.MessageId
	if id and record.verdicts[id] ~= nil then
		return record.verdicts[id]
	end
	while record.times[1] and at - record.times[1] >= ChatGuard.Window do
		table.remove(record.times, 1)
	end
	if #record.times == 0 then
		table.clear(record.verdicts) -- everybody has been asked about those long ago
	end
	local fine = #record.times < ChatGuard.Most
	if fine then
		table.insert(record.times, at)
	end
	if id then
		record.verdicts[id] = fine
	end
	return fine
end

Players.PlayerRemoving:Connect(function(player)
	records[player.UserId] = nil
end)

return ChatGuard
