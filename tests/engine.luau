-- lune run tests/engine          (from the game folder)
-- The engine tests (tools/engine/) on the stand-in, so a mistake in them shows here and not in Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("./mock")

math.randomseed(7)
local server, _, shared = Mock.loadProject(".")
server:FindFirstChild("Vendor"):FindFirstChild("LICENSE"):Destroy() -- Rojo leaves it out; the stand-in does not
local models = Mock.require(shared:FindFirstChild("ModelIds"))
for name in models do
	models[name] = 0
end
rawget(Mock.game:GetService("HttpService"), "_props").JSONEncode = function(_, value)
	return serde.encode("json", value)
end

local function load(path: string): any
	local environment = Mock.around(server)
	environment.game = setmetatable({ GameId = 1 }, {
		__index = function(_, key)
			local value = (Mock.game :: any)[key]
			return if type(value) == "function" then function(_, ...)
				return value(Mock.game, ...)
			end else value
		end,
	})
	return luau.load(fs.readFile(path), { debugName = path, environment = environment, injectGlobals = true })()
end

local tests = {}
for _, name in { "boot", "requires", "saves", "studiochecks" } do
	table.insert(tests, { name, load(`tools/engine/tests/{name}.luau`), 600 })
end
local harness = load("tools/engine/harness.luau")

local results
local environment = Mock.around(server)
environment.task.spawn(function()
	results = harness(tests, { live = 2, wait = 2 })
end)
for _ = 1, 600 do
	if results then
		break
	end
	Mock.step(1, 0.1)
end
assert(results, "FAILED: the harness never finished")
local failed = 0
for _, result in results do
	for _, line in result.failures do
		print(`{result.name}: {line}`)
		failed += 1
	end
end
for _, problem in Mock.errors do
	print(problem)
	failed += 1
end
assert(failed == 0, `FAILED: {failed} engine test failures on the stand-in`)
print(`OK: {#results} engine tests run on the stand-in`)
process.exit(0)
