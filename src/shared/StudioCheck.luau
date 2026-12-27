-- One-call health check of a running playtest, for whoever tests the game in Studio.
-- With Play running, execute once in each datamodel:
--   return require(game.ReplicatedStorage.Shared.StudioCheck).run("Server")
--   return require(game.ReplicatedStorage.Shared.StudioCheck).run("Client")
-- A feature adds its own check as a new file in StudioChecks/, so no shared file needs editing.
-- A check is { contexts = { "Server" }, order = 50, run = function(options) return ok, detail end }.
local StudioCheck = {}

function StudioCheck.run(context: "Server" | "Client", options: { seconds: number? }?): string
	local checks = {}
	local lines = {}
	local failed = 0
	for _, module in script.Parent.StudioChecks:GetChildren() do
		local ok, check = pcall(require, module)
		if not ok then
			failed += 1
			table.insert(lines, `FAIL {module.Name}: did not load: {check}`)
		elseif table.find(check.contexts, context) then
			table.insert(checks, { name = module.Name, order = check.order or 50, run = check.run })
		end
	end
	table.sort(checks, function(a, b)
		if a.order ~= b.order then
			return a.order < b.order
		end
		return a.name < b.name
	end)
	for _, check in checks do
		local ran, ok, detail = pcall(check.run, options or {})
		if not ran then
			ok, detail = false, ok
		end
		if not ok then
			failed += 1
		end
		table.insert(lines, `{if ok then "PASS" else "FAIL"} {check.name}: {detail}`)
	end
	table.insert(lines, 1, `StudioCheck {context}: {#checks} checks, {failed} failed`)
	local report = table.concat(lines, "\n")
	print(report)
	return report
end

return StudioCheck
