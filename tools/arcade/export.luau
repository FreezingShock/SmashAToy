-- lune run tools/arcade/export <out folder> [winter] [the toy machines' rarity and stage, like Mythic 3, or new, or new pad for the smash zone alone]     (from the game folder)
-- A whole Arcade at each of its five stages, exactly as shared/ArcadeLooks makes it, for tools/arcade/shoot.mjs.
-- Writes arcade.json, and sign.json for render.mjs, whose pictures arcade.json names.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("../ui-preview/write")

local out = process.args[1]
Mock.require(Arcade.shared:FindFirstChild("Winter")).enabled = process.args[2] == "winter"
Mock.require(Arcade.shared:FindFirstChild("ArcadeColors")).List[1].color = roblox.Color3.fromHex("#1E96FF")
local game = Arcade.start()
game.enter()
Mock.require(Arcade.client:FindFirstChild("Settings")).set("particles", 1) -- a computer's room, with the small pieces
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local plot = session.plot
local World = Mock.require(Arcade.server.World)
local rarity, stage = process.args[3], tonumber(process.args[4]) or 1
World.skinCannon(plot, if rarity == "Mythic" or rarity == "Divine" then rarity else "Legendary", stage)
if rarity and rarity ~= "new" then
	World.skinClaw(plot, rarity, stage)
	World.skinDrop(plot, rarity, stage)
end
World.setStage(plot, 4, true, false)
Mock.workspace.CurrentCamera.CFrame = plot.origin * roblox.CFrame.new(0, 14, 30)
Mock.step(2)

local Looks = Mock.require(Arcade.shared:FindFirstChild("ArcadeLooks"))
-- "new" is a new player's room, as their own screen shows it: only what stands, and the buttons
local new = process.args[3] == "new"
if new then
	table.clear(session.data.built)
	session.data.built.pad, session.data.built.sell = true, process.args[4] ~= "pad"
	session.dirty = true
	Mock.require(Arcade.server.Room).refresh(session)
	Mock.step(12)
	Mock.workspace.CurrentCamera.CFrame = plot.origin * roblox.CFrame.new(0, 14, 30)
	Mock.step(4)
end
local AREAS = { "floor", "walls", "roof", "beams", "signs", "smash", "bench", "sell", "collection", "workers", "decor" }
local room, back = plot.model, plot.origin:Inverse()

local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local function row(cf: any, size: any, color: any, material: string, shape: string, clear: number, shine: number): { any }
	local list = { cf:GetComponents() }
	for i, v in list do
		list[i] = round(v)
	end
	return { list, { round(size.X), round(size.Y), round(size.Z) }, "#" .. color:ToHex(), material, shape, round(clear), round(shine) }
end
local function shape(d: any): string
	for _, child in d:GetChildren() do
		if child.ClassName == "SpecialMesh" then
			return child.MeshType.Name
		end
	end
	local own = rawget(d, "_props").Shape
	return if d.ClassName == "WedgePart" then "Wedge" elseif own then own.Name else "Block"
end

local fixed, areas, sources, objects = {}, {}, {}, {}
for _, area in AREAS do
	sources[area], objects[area] = {}, {}
end
sources.table, objects.table = {}, {} -- the Blueprint Table
local signs, boards = {}, {}
local function shown(d: any): boolean
	return (d.LocalTransparencyModifier or 0) < 0.5
end
local taken = {}
for _, d in room:GetDescendants() do
	if d:IsA("BasePart") and not new then
		taken[d] = true
		local area = Looks.areaOf(room, d)
		local material = rawget(d, "_props").Material
		if area then
			table.insert(sources[area], { name = d.Name, at = back * d.CFrame, size = d.Size, color = d.Color or roblox.Color3.new(1, 1, 1), material = if material then material.Name else "SmoothPlastic" })
			table.insert(objects[area], d)
		elseif (d.Transparency or 0) < 0.98 and d.Color then
			table.insert(fixed, row(back * d.CFrame, d.Size, d.Color, if material then material.Name else "SmoothPlastic", shape(d), d.Transparency or 0, d.Reflectance or 0))
		end
	end
end
-- what the player's own screen adds: toys in the machines and on the shelves, claws over the zones
for _, d in Mock.workspace:GetDescendants() do
	if d:IsA("BasePart") and not taken[d] and shown(d) and (d.Transparency or 0) < 0.98 and d.Color then
		local at = (back * d.CFrame).Position
		if math.abs(at.X) < (if new then 49 else 47.5) and math.abs(at.Z) < (if new then 49 else 47.5) and at.Y > -1 then
			local material = rawget(d, "_props").Material
			table.insert(fixed, row(back * d.CFrame, d.Size, d.Color, if material then material.Name else "SmoothPlastic", shape(d), d.Transparency or 0, 0))
		end
	end
end
for name, screen in write.signs({ room }, boards) do
	signs[name] = screen
end
local pictures = {}
for _, b in boards do
	if b.sign and b.sign.picture and not new then
		table.insert(pictures, { cf = row(back * roblox.CFrame.new(table.unpack(b.cf)), roblox.Vector3.zero, roblox.Color3.new(), "", "", 0, 0)[1], size = b.size, face = b.sign.face, picture = b.sign.picture })
	end
end
for _, area in AREAS do
	local list, stages = sources[area], {}
	local function find(name: string): { any }
		if area == "decor" then
			return Looks.whole(room:FindFirstChild(name), back)
		end
		local found = {}
		for _, source in list do
			if source.name == name then
				table.insert(found, source)
			end
		end
		return found
	end
	for stage = 1, 5 do
		local parts, counts = {}, {}
		for i, source in list do
			counts[source.name] = (counts[source.name] or 0) + 1
			local d = objects[area][i]
			local paint = Looks.paint(area, stage, source, counts[source.name])
			if (d.Transparency or 0) < 0.98 and not (paint and paint.hide) then
				table.insert(parts, row(source.at, source.size, paint and paint.color or source.color, paint and paint.material or source.material, shape(d), d.Transparency or 0, paint and paint.shine or 0))
			end
		end
		local pieces = Looks.pieces(area, stage, find, function()
			return true
		end)
		for _, piece in pieces do
			table.insert(parts, row(piece.at, piece.size, piece.color, piece.material, piece.shape or "Block", piece.clear or 0, piece.shine or 0))
		end
		stages[stage] = if new then {} else parts
		print(area, stage, `{#list} parts repainted, {#pieces} added`)
	end
	areas[area] = stages
end
fs.writeDir(out)
fs.writeFile(out .. "/arcade.json", serde.encode("json", { areas = areas, fixed = fixed, signs = pictures }))
fs.writeFile(out .. "/sign.json", serde.encode("json", { screens = signs, images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true) }))
print("errors", #Mock.errors, Mock.errors[1])
process.exit(0)
