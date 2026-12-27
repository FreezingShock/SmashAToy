-- Starts the real server script in the real engine, with nobody in it, and reads what it printed.
-- The build turns server/init.server.luau into a module for this (run.py); nothing else differs.

-- Roblox refusing an asset the test experience does not own is not a fault in the code
local function permission(message: string): boolean
	local lower = string.lower(message)
	return string.find(lower, "asset", 1, true) ~= nil
		and (string.find(lower, "failed to load", 1, true) ~= nil or string.find(lower, "permission", 1, true) ~= nil
			or string.find(lower, "not authorized", 1, true) ~= nil)
end

return function(t)
	local log = game:GetService("LogService")
	local before = #log:GetLogHistory()
	require(game:GetService("ServerScriptService").Game)
	task.wait(t.options.wait or 8) -- lets the first ticks and spawned work run

	local history = log:GetLogHistory()
	local seen, warned = {}, 0
	for i = before + 1, #history do
		local entry = history[i]
		local message = entry.message
		if entry.messageType == Enum.MessageType.MessageError and not permission(message) and not seen[message] then
			seen[message] = true
			t.check(false, `error: {message}`)
		elseif entry.messageType == Enum.MessageType.MessageWarning and not seen[message] then
			seen[message] = true
			warned += 1
			if warned <= 15 then
				t.note(`warning: {message}`)
			end
		end
	end

	local parts = 0
	for _, object in workspace:GetDescendants() do
		if object:IsA("BasePart") then
			parts += 1
		end
	end
	t.check(parts > 500, `the world was not built: only {parts} parts in Workspace`)
	t.note(`{parts} parts in the world, {warned} different warnings`)
end
