-- lune run tools/dump_looks <out.json> [kind:look ...]
-- What the named workers wear in the game (colors and Roblox catalog ids), for art/blender/thumbkit/people.py.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../tests/mock")

local _, _, shared = Mock.loadProject(".")
local Looks = Mock.require(shared:FindFirstChild("WorkerLooks"))
local out = {}
for i = 2, #process.args do
	local kind, look = string.match(process.args[i], "^([%w_]+):?(%d*)$")
	assert(kind and Looks.Kinds[kind], "unknown worker kind " .. process.args[i])
	local plain = {}
	for key, value in Looks.outfit(kind, tonumber(look) or 1) do
		plain[key] = if typeof(value) == "Color3" then { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) } else value
	end
	out[process.args[i]] = plain
end
fs.writeFile(process.args[1], serde.encode("json", out))
