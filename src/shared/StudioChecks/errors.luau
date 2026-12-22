-- Errors this side has printed since the playtest started. Runs last, so it catches the checks too.
return {
	contexts = { "Server", "Client" },
	order = 90,
	run = function()
		local seen, list = {}, {}
		for _, entry in game:GetService("LogService"):GetLogHistory() do
			if entry.messageType == Enum.MessageType.MessageError and not seen[entry.message] then
				seen[entry.message] = true
				table.insert(list, entry.message)
			end
		end
		if #list > 0 then
			return false, `{#list} different errors: {table.concat(list, " | ", 1, math.min(#list, 8))}`
		end
		return true, "no errors"
	end,
}
