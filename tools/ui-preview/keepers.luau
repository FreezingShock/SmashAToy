-- lune run tools/ui-preview/keepers <out folder>     (from the game folder)
-- The KEEPERS shelf with two owned and one of them out, then a film of it coming back to the pad. Draw the
-- signs with  node tools/ui-preview/render.mjs <out>/sign.json <out>/signs  and the film with trail.mjs.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local game = Arcade.start()
game.enter()
game.rejoin(function(data)
	data.pad, data.starter, data.tier = nil, true, 4
	data.keepers, data.keeperOut = { pinata_pal = true, bop_bear = true }, "pinata_pal"
	table.clear(data.stash)
end)
Mock.step(4)
local plot = game.plot
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local ToyPad = Mock.require(Arcade.server.ToyPad)
local floor = plot.Toy:FindFirstChildOfClass("Model"):GetAttribute("Floor")
local shelf = plot.KeeperShelf:GetAttribute("At1")
Mock.workspace.CurrentCamera.CFrame = CF.lookAt((shelf * CF.new(3, 0, 20)).Position, shelf.Position)
Mock.step(3) -- the shelf fills, one toy at a time

local function moving(): { any }
	local list = {}
	for _, d in plot.Toy:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 then
			table.insert(list, d)
		end
	end
	return list
end
ToyPad.finish(session)
Mock.step(6)
local world = {}
for _, p in write.world(Mock.workspace) do
	if (V.new(p.cf[1], 0, p.cf[3]) - V.new(floor.X, 0, floor.Z)).Magnitude < 60 and p.cf[2] < 36 then
		table.insert(world, p)
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/sign.json", serde.encode("json", { images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true), screens = write.signs({ plot.KeeperShelf }, world) }))

local FPS = 24
local frames = {}
local function film(from: any, at: any, seconds: number)
	local camera = CF.lookAt(from, at)
	Mock.workspace.CurrentCamera.CFrame = camera
	for _ = 1, math.max(1, math.round(seconds * FPS)) do
		Mock.step(1 / FPS)
		local parts = {}
		for _, d in moving() do
			local c = d.Color
			table.insert(parts, { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ d.Size.X, d.Size.Y, d.Size.Z }),
				color = { c.R * 255, c.G * 255, c.B * 255 }, m = if d.Material and d.Material.Name == "Neon" then "Neon" else nil })
		end
		table.insert(frames, { camera = write.round({ camera:GetComponents() }), parts = parts })
	end
end
film((shelf * CF.new(2.6, 2.5, 19)).Position, (shelf * CF.new(2.6, 0.5, 0)).Position, 0)
film((shelf * CF.new(26, 6, 24)).Position, (shelf * CF.new(2, 0, 4)).Position, 0)
session.data.keeperClock = 0
film(floor.Position + V.new(-4, 9, 22), floor.Position + V.new(0, 5, 0), 5.5)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = FPS, view = { 1280, 720 } }))
print(#frames, "frames", #world, "parts")
print(#Mock.errors, Mock.errors[1])
process.exit(0)
