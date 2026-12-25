-- lune run tools/ui-preview/stands <out folder>     (from the game folder)
-- The three toy machines with the stand that upgrades each, for signs and trail.mjs like keepers.luau:
-- frames 0 to 2 show each whole machine with a player (and `old` after the folder adds the outline of the
-- upgrade board of PR 225 for scale), 3 to 5 the claw's stand at three stages, 6 to 8 Toy Drop's, 9 to 11
-- the Toy Cannon's. `film <id>` after the folder films one while the coins reach the next step.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out, filmed = process.args[1], if process.args[2] == "film" then process.args[3] or "claw" else nil
local old = process.args[2] == "old"
Arcade.tickets = true
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local World = Mock.require(Arcade.server.World)
local data = session.data
data.tickets, data.capsules, data.fuses, data.cannonTier, data.cannonStage = 23, 26, 17, 5, 1
data.tier, data.clawStage, data.coins = 7, 1, 10 ^ 15
session.dirty = true
Mock.step(1)
local plot = session.plot

local STANDS = Mock.require(Arcade.shared:FindFirstChild("ToyMachines")).List
local LOOKS = {
	{ { "Common", 1 }, { "Rare", 2 }, { "Epic", 3 } },
	{ { "Uncommon", 1 }, { "Epic", 2 }, { "Mythic", 3 } },
	{ { "Legendary", 1 }, { "Mythic", 2 }, { "Divine", 3 } },
}
-- the machine and the save both, since the stand says what is next
local function skin(i: number, rarity: string, stage: number)
	local tier = table.find(Mock.require(Arcade.shared:FindFirstChild("Rarity")).Order, rarity)
	if i == 1 then
		data.tier, data.clawStage, data.dropTier, data.dropStage, data.cannonTier, data.cannonStage = tier, stage, 1, 1, 0, 0
	else
		data.tier, data.clawStage = 7, 3
		if i == 2 then
			data.dropTier, data.dropStage = tier, stage
		else
			data.cannonTier, data.cannonStage = tier, stage
		end
	end
	(if i == 1 then World.skinClaw elseif i == 2 then World.skinDrop else World.skinCannon)(plot, rarity, stage)
	if i ~= 1 then
		World.skinClaw(plot, "Divine", 3)
	end
	session.dirty = true
	Mock.step(0.6)
end
skin(3, "Legendary", 1)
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
		for _, name in { s.stand, s.machine } do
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
local pad, front = session.plot.padPosition, plot.model:FindFirstChild("DropStand"):GetAttribute("Origin")
for _, p in write.world(Mock.workspace) do
	if (V.new(p.cf[1], 0, p.cf[3]) - V.new(pad.X, 0, pad.Z)).Magnitude < 75 and p.cf[2] < 30
		and not ((front:PointToObjectSpace(V.new(p.cf[1], p.cf[2], p.cf[3]))).Z > 8 and p.cf[2] > 3 and p.cf[2] < 19) then -- signs before the camera
		table.insert(world, p)
	end
end
for d, was in gone do
	d.Transparency = was
end

-- a plain figure as tall as a player, and the outline of the old board
local function scale(at: any): { any }
	local list = {}
	local function block(x: number, y: number, z: number, w: number, h: number, d: number, color: { number }, neon: boolean?)
		table.insert(list, { cf = write.round({ (at * CF.new(x, y, z)):GetComponents() }), size = { w, h, d }, color = color, m = if neon then "Neon" else nil })
	end
	for _, side in { -0.5, 0.5 } do
		block(5 + side, 1, 5, 0.95, 2, 1, { 40, 70, 160 })
		block(5 + side * 3, 3, 5, 0.95, 2, 1, { 245, 205, 60 })
	end
	block(5, 3, 5, 2, 2, 1, { 30, 150, 90 })
	block(5, 4.6, 5, 1.2, 1.2, 1.2, { 245, 205, 60 })
	if old then
		for _, side in { -1, 1 } do
			block(side * 4.3, 7, -1, 0.16, 14, 0.16, { 255, 90, 110 }, true)
			block(0, 7 + side * 7, -1, 8.7, 0.16, 0.16, { 255, 90, 110 }, true)
		end
	end
	return list
end

local frames, signs, worded = {}, {}, {}
local function shoot(i: number, whole: boolean?)
	local s = STANDS[i]
	local at = plot.model:FindFirstChild(s.stand):GetAttribute("Origin")
	local camera = if whole then CF.lookAt((at * CF.new(-2, 8, 19)).Position, (at * CF.new(-3.6, 7.6, 0)).Position)
		else CF.lookAt((at * CF.new(1.6, 6.6, 13)).Position, (at * CF.new(-0.8, 4.7, 0)).Position)
	Mock.workspace.CurrentCamera.CFrame = camera
	Mock.step(if filmed then 1 / 24 else 1)
	local list = if whole then scale(at) else {}
	for _, one in STANDS do
		for _, name in { one.stand, one.machine } do
			for _, p in parts(plot.model:FindFirstChild(name)) do
				table.insert(list, p)
			end
		end
	end
	for _, d in Mock.workspace:GetChildren() do
		if d.Name == "Play" then
			for _, p in parts(d) do
				table.insert(list, p)
			end
		end
	end
	-- the words change with the stand, so each frame has its own
	if not filmed or #frames == 0 or #frames == 45 then
		local seen = {}
		for f = #frames, if filmed then (if #frames == 0 then 44 else 95) else #frames do
			table.insert(seen, f)
		end
		local own = {}
		for name, screen in write.signs({ plot.model:FindFirstChild("ClawStand"), plot.model:FindFirstChild("DropStand"), plot.model:FindFirstChild("CannonStand") }, own) do
			signs[`f{#frames}_{name}`] = screen
		end
		for _, p in own do
			p.sign.picture, p.sign.frames = `f{#frames}_{p.sign.picture}`, seen
			table.insert(worded, p)
		end
	end
	table.insert(frames, { camera = write.round({ camera:GetComponents() }), parts = list })
end
if filmed then
	for i, s in STANDS do
		if s.id == filmed then
			for f = 1, 96 do
				if f == 1 or f == 40 then
					data.coins = if f == 1 then 0 else 10 ^ 15
					session.dirty = true
				end
				shoot(i)
			end
		end
	end
else
	for i in STANDS do
		skin(i, LOOKS[i][1][1], 1)
		shoot(i, true)
	end
	for i in STANDS do
		for _, look in LOOKS[i] do
			skin(i, look[1], look[2])
			shoot(i)
		end
	end
end
table.move(worded, 1, #worded, #world + 1, world)
fs.writeDir(out)
fs.writeFile(out .. "/sign.json", serde.encode("json", { images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true), screens = signs }))
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 24, view = { 1280, 720 } }))
print(#frames, "frames", #world, "parts", #frames[1].parts, "moving", #Mock.errors, Mock.errors[1])
process.exit(0)
