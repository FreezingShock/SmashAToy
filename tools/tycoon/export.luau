-- lune run tools/tycoon/export <out folder>     (from the game folder)
-- One Arcade taken apart for the tycoon button mockup: the empty room, and every thing that a button
-- will build, each with its own parts, all in the room's own space (door toward +Z). Writes room.json,
-- and sign.json for render.mjs, whose pictures room.json names.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")

local out = process.args[1]
Arcade.tickets = true
Mock.require(Arcade.shared:FindFirstChild("ArcadeColors")).List[1].color = roblox.Color3.fromHex("#1E96FF")
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local World = Mock.require(Arcade.server.World)
local plot = session.plot
session.data.tickets, session.data.capsules = 3, 2
session.dirty = true
Mock.step(1)
World.skinCannon(plot, "Legendary", 1)
World.setStage(plot, 4, true, true)
Mock.workspace.CurrentCamera.CFrame = plot.origin * roblox.CFrame.new(0, 14, 30)
Mock.step(2)

local model, back = plot.model, plot.origin:Inverse()
local gear = model.Gear
local function named(name: string): { any }
	local list = {}
	for _, d in model:GetChildren() do
		if d.Name == name then
			table.insert(list, d)
		end
	end
	return list
end
local stand = plot.model.Bay:FindFirstChild("RebirthStand")
-- the order is the order they are looked for: a part goes to the first thing that holds it
local THINGS = {
	{ "rebirth", { stand } }, { "pad", { model.Bay } }, { "sell", { model.Sell } },
	{ "claw", { model.ClawMachine, model.TicketStand, model.MachineSign } },
	{ "drop", { model.DropMachine, model.CapsuleStand } },
	{ "cannon", { model.CannonMachine, model:FindFirstChild("FuseStand") } },
	{ "chute", { model.WorkerChute, model.WallSigns:FindFirstChild("workers") } },
	{ "zone1", { model.Stations:FindFirstChild("Station1") } }, { "zone2", { model.Stations:FindFirstChild("Station2") } },
	{ "zone3", { model.Stations:FindFirstChild("Station3") } }, { "zone4", { model.Stations:FindFirstChild("Station4") } },
	{ "rail", named("Conveyor") },
	{ "bench", { gear:FindFirstChild("gear-bench"), model.Upgrades, model.WallSigns:FindFirstChild("workbench") } },
	{ "bags", { gear:FindFirstChild("gear-bag"), model.WallSigns:FindFirstChild("bags") } },
	{ "buyer", { gear:FindFirstChild("gear-buyer") } },
	{ "shelves", { model.Shelves } }, { "charms", { model.Charms } }, { "keepers", { model.KeeperShelf } },
	{ "stage", { model.Decor } }, { "decor", { model.Dressing } }, { "toy", { model.Toy } },
	{ "room", { model.Shell, model.Front } },
}

local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local world = {} -- filled by write.signs with the boards that wear a picture
local screens = {}
local result = {}
local taken = {}
local function shape(d: any): string?
	for _, child in d:GetChildren() do
		if child.ClassName == "SpecialMesh" then
			return child.MeshType.Name
		end
	end
	local own = rawget(d, "_props").Shape
	return if d.ClassName == "WedgePart" then "Wedge" elseif own and own.Name ~= "Block" then own.Name else nil
end
local function place(cf: any): { number }
	local list = { (back * cf):GetComponents() }
	for i, v in list do
		list[i] = round(v)
	end
	return list
end
local function inside(d: any, name: string): boolean
	while d and d ~= Mock.workspace do
		if d.Name == name then
			return true
		end
		d = d.Parent
	end
	return false
end
local function read(d: any): any
	local c, props = d.Color, rawget(d, "_props")
	local actor = d:FindFirstAncestorWhichIsA("Model")
	return { cf = place(d.CFrame), size = { round(d.Size.X), round(d.Size.Y), round(d.Size.Z) },
		color = { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }, m = if props.Material then props.Material.Name else nil,
		s = shape(d), t = if (d.Transparency or 0) > 0 then round(d.Transparency) else nil, n = d.Name,
		who = if actor and string.find(actor.Name, "Character") then actor.Name else nil, g = if d.Parent ~= model then d.Parent.Name else nil }
end
for _, thing in THINGS do
	local parts = {}
	for _, root in thing[2] do
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 and not taken[d] and d.Color then
				taken[d] = true
				local part = read(d)
				if thing[1] == "room" and inside(d, "Roof") then
					part.roof = true
				end
				table.insert(parts, part)
			end
		end
	end
	local boards = {}
	for name, screen in write.signs(thing[2], boards) do
		screens[`{thing[1]}_{name}`] = screen
	end
	local signs = {}
	for _, b in boards do
		if b.sign and b.sign.picture and not (thing[1] == "pad" and stand and false) then
			local cf = roblox.CFrame.new(table.unpack(b.cf))
			table.insert(signs, { cf = place(cf), size = b.size, face = b.sign.face, picture = `{thing[1]}_{b.sign.picture}` })
		end
	end
	result[thing[1]] = { parts = parts, signs = signs }
	print(thing[1], #parts, "parts", #signs, "signs")
end
-- what the player's own screen adds: toys in the machines, tickets on the stands, claws over the zones
local extra = {}
local half = 50
for _, d in Mock.workspace:GetDescendants() do
	if d:IsA("BasePart") and not taken[d] and (d.Transparency or 0) < 0.98 and d.Color then
		local at = (back * d.CFrame).Position
		if math.abs(at.X) < half and math.abs(at.Z) < half and not inside(d, "Hall") then
			local part = read(d)
			local names, up = {}, d.Parent
			while up and up ~= Mock.workspace do
				table.insert(names, 1, up.Name)
				up = up.Parent
			end
			part.path = table.concat(names, "/")
			table.insert(extra, part)
		end
	end
end
local paths = {}
for _, p in extra do
	paths[p.path] = (paths[p.path] or 0) + 1
end
for path, n in paths do
	print("extra", path, n)
end
result.extra = { parts = extra, signs = {} }
fs.writeDir(out)
fs.writeFile(out .. "/room.json", serde.encode("json", result))
fs.writeFile(out .. "/sign.json", serde.encode("json", { screens = screens, images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true) }))
print("errors", #Mock.errors, Mock.errors[1])
process.exit(0)
