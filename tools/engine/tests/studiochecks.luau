-- The server half of StudioCheck (src/shared/StudioChecks/): builds every toy, machine and tool, and whatever
-- checks features add there later.
return function(t)
	local StudioCheck = require(game:GetService("ReplicatedStorage").Shared.StudioCheck)
	local report = StudioCheck.run("Server")
	for line in string.gmatch(report, "[^\n]+") do
		if string.sub(line, 1, 4) == "FAIL" then
			t.check(false, line)
		else
			t.note(line)
		end
	end
end
