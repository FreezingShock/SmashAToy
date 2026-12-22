-- lune run tools/machines/sign <out.json>: the claw upgrade board at a few points of the path, each
-- with its claw machine, for tools/machines/sign.mjs to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local models = shared:FindFirstChild("Models")
local Sign = Mock.run(models:FindFirstChild("Claws"):FindFirstChild("Sign"))
local Catalog = Mock.run(models:FindFirstChild("Catalog"))

local function solid(parts: { any }): { any }
	local out = {}
	for _, part in parts do
		local copy = table.clone(part)
		local rot = part.rot or { 0, 0, 0 }
		local cf = roblox.CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		copy.matrix = { select(4, cf:GetComponents()) }
		table.insert(out, copy)
	end
	return out
end

local out = {}
for _, state in {
	{ "common1", "claw_common_1", { tier = 1, stage = 1, cost = 30, bonus = "Stage 2: toys +5%", afford = true } },
	{ "rare3", "claw_rare_3", { tier = 3, stage = 3, cost = 12500, bonus = "Epic claw", afford = false } },
	{ "max", "claw_divine_3", { tier = 7, stage = 3 } },
} do
	table.insert(out, { name = state[1], sign = solid(Sign.parts(state[3])), claw = solid(Catalog.get(state[2]).parts) })
end
fs.writeFile(process.args[1], serde.encode("json", out))
