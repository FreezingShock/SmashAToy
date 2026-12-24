-- lune run tools/ui-preview/stands <out folder>     (from the game folder)
-- The three stands to play from, beside their machines at three rarities, for signs and trail.mjs like
-- keepers.luau: frames 0 to 2 the claw's, 3 to 5 Toy Drop's, 6 to 8 the Toy Cannon's. `film <id>` after the
-- folder films one of them bobbing instead.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out, filmed = process.args[1], if process.args[2] == "film" then process.args[3] or "tickets" else nil
Arcade.tickets = true
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local World = Mock.require(Arcade.server.World)
local data = session.data
data.tickets, data.capsules, data.fuses, data.cannonTier, data.cannonStage = 23, 26, 17, 5, 1
data.tier, data.clawStage = 7, 1
session.dirty = true
Mock.step(1)
local plot = session.plot

local STANDS = { { id = "tickets", name = "TicketStand", machine = "ClawMachine" }, { id = "capsules", name = "CapsuleStand", machine = "DropMachine" }, { id = "fuses", name = "FuseStand", machine = "CannonMachine" } }
local LOOKS = { { "Common", "Rare", "Epic" }, { "Uncommon", "Common", "Mythic" }, { "Legendary", "Mythic", "Divine" } }
local function skin(i: number, rarity: string)
	(if i == 1 then World.skinClaw elseif i == 2 then World.skinDrop else World.skinCannon)(plot, rarity, 2)
end
skin(3, "Legendary")
session.dirty = true
Mock.step(1)

local function parts(root: any): { any }
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 then
			local c = d.Color
			table.insert(list, { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ d.Size.X, d.Size.Y, d.Size.Z }), color = { c.R * 255, c.G * 255, c.B * 255 },
				m = if d.Material and d.Material.Name == "Neon" then "Neon" else nil, s = if d.Shape and d.Shape.Name ~= "Block" then d.Shape.Name else nil,
				t = if d.Transparency > 0 then d.Transparency else nil })
		end
	end
	return list
end

local world = {}
for _, p in write.world(Mock.workspace) do
	table.insert(world, p)
end
local still = {}
for i, s in STANDS do
	if not filmed or filmed == s.id then
		for _, name in { s.name, s.machine } do
			still[name] = plot.model:FindFirstChild(name)
		end
	end
end
-- what changes from frame to frame is left out of the world
local gone = {}
for _, model in still do
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			gone[d] = d.Transparency
			d.Transparency = 1
		end
	end
end
world = {}
local pad = session.plot.padPosition
for _, p in write.world(Mock.workspace) do
	if (V.new(p.cf[1], 0, p.cf[3]) - V.new(pad.X, 0, pad.Z)).Magnitude < 75 and p.cf[2] < 30 then
		table.insert(world, p)
	end
end
for d, was in gone do
	d.Transparency = was
end

local frames = {}
local function shoot(i: number)
	local s = STANDS[i]
	local at = plot.model:FindFirstChild(s.name):GetAttribute("Origin")
	local camera = CF.lookAt((at * CF.new(if i == 3 then 0.8 else 2.6, 6.4, 10)).Position, (at * CF.new(-0.6, 4.5, 0)).Position)
	Mock.workspace.CurrentCamera.CFrame = camera
	Mock.step(if filmed then 1 / 24 else 0.9)
	local list = {}
	for _, model in still do
		for _, p in parts(model) do
			table.insert(list, p)
		end
	end
	table.insert(frames, { camera = write.round({ camera:GetComponents() }), parts = list })
end
if filmed then
	for i, s in STANDS do
		if s.id == filmed then
			for _ = 1, 96 do
				shoot(i)
			end
		end
	end
else
	for i in STANDS do
		for _, rarity in LOOKS[i] do
			skin(i, rarity)
			shoot(i)
		end
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/sign.json", serde.encode("json", { images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true), screens = write.signs({ plot.model:FindFirstChild("TicketStand"), plot.model:FindFirstChild("CapsuleStand"), plot.model:FindFirstChild("FuseStand") }, world) }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 24, view = { 1280, 720 } }))
print(#frames, "frames", #world, "parts", #frames[1].parts, "moving", #Mock.errors, Mock.errors[1])
process.exit(0)
