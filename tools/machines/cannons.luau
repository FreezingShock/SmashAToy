-- lune run tools/machines/cannons <out.json>: every Toy Cannon, the covered one and its upgrade board at
-- a few points of the path, for tools/machines/cannons.mjs to draw.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local _, _, shared = Mock.loadProject(".")
local models = shared:FindFirstChild("Models")
local Cannons = Mock.run(models:FindFirstChild("CannonMachines"))
local Sign = Mock.run(models:FindFirstChild("Cannons"):FindFirstChild("Sign"))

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

local machines, signs = { { name = "cannon_covered", stage = 0, parts = solid(Cannons.parts("Covered", 0)) } }, {}
for _, rarity in Cannons.Order do
	for stage = 1, Cannons.MaxStage do
		local parts = Cannons.parts(rarity, stage)
		print(rarity, stage, #parts)
		table.insert(machines, { name = Cannons.id(rarity, stage), stage = stage, parts = solid(parts) })
	end
end
for _, state in
	{
		{ tier = 0, stage = 0, claw = 3 },
		{ tier = 0, stage = 0, claw = 6, cost = 500000, bonus = "Legendary toys, fast" },
		{ tier = 6, stage = 1, claw = 6, cost = 336000, bonus = "Toys +5%" },
		{ tier = 7, stage = 3, claw = 7 },
	} :: { any }
do
	table.insert(signs, { parts = solid(Sign.parts(state)) })
end
fs.writeFile(process.args[1], serde.encode("json", { machines = machines, signs = signs }))
