-- lune run tests/studiocheck
-- The Studio check runs on the mock engine: every check loads and reports, none crashes.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local _, _, shared = Mock.loadProject(root)
local module = shared:FindFirstChild("StudioCheck")
local folder = shared:FindFirstChild("StudioChecks")
local passed = 0
for _, child in folder:GetChildren() do
	local check = Mock.require(child)
	assert(type(check.run) == "function" and #check.contexts > 0, child.Name .. " is not a check")
	passed += 1
end
-- the whole server run, on the mock clock
assert(module, "StudioCheck exists")
local report
Mock.task.spawn(function()
	report = Mock.require(module).run("Server", { seconds = 0.1 })
end)
for _ = 1, 100 do
	if report then
		break
	end
	Mock.step(0.05)
end
assert(report, "the run finishes")
for _, name in { "fps", "models", "errors" } do
	assert(string.find(report, " " .. name .. ":", 1, true), name .. " reported")
end
assert(string.find(report, "3 checks, 0 failed", 1, true), report)
assert(string.find(report, "PASS models: built", 1, true), report)
passed += 1
print(`OK: {passed} checks passed`)
process.exit(0)
