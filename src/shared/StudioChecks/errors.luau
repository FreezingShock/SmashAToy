-- Errors this side has printed since the playtest started. Runs last, so it catches the checks too.

-- Expected in a place with API access to data stores turned off. Ignored in Studio only.
local STUDIO_ONLY = "StudioAccessToApisNotAllowed"

return {
	contexts = { "Server", "Client" },
	order = 90,
	run = function()
		local seen, list = {}, {}
		local studio = game:GetService("RunService"):IsStudio()
		for _, entry in game:GetService("LogService"):GetLogHistory() do
			local expected = studio and string.find(entry.message, STUDIO_ONLY, 1, true) ~= nil
			if entry.messageType == Enum.MessageType.MessageError and not expected and not seen[entry.message] then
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
