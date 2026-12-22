-- lune run tools/ui-preview/line <out folder>     (from the game folder)
-- Films the ceiling line of waiting toys: a toy breaks, the arm brings the next, a new one comes out
-- of the hatch, and one is sent to the front. Draw the sign with
--   node tools/ui-preview/render.mjs <out>/sign.json <out>/signs
-- and then the film with trail.mjs.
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
local toys = { "sir_quackers", "snowglobe_yeti", "crab_fort", "arcade_ape", "ramen_panda", "shark_truck" }
game.rejoin(function(data)
	table.clear(data.stash)
	for i, id in toys do
		data.stash[i] = { id = id, mult = 1, removed = 0, trait = if i == 2 then "golden" elseif i == 6 then "galaxy" else nil }
	end
	data.pad, data.starter = { id = "burger_frog", mult = 1, removed = 0 }, true
end)
Mock.step(4)
local plot = game.plot
local frame = plot.Conveyor:GetAttribute("Frame")

-- everything that moves in this film is drawn frame by frame, the rest once
local function moving(): { any }
	local list = {}
	local function add(from: any)
		for _, d in from:GetDescendants() do
			if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 then
				table.insert(list, d)
			end
		end
	end
	for _, folder in { plot.Conveyor.Queue, plot.Toy, Mock.workspace.LineClaws } do
		add(folder)
	end
	for _, d in plot.Conveyor:GetChildren() do
		if d.Name == "HatchDoor" then
			add(d)
		elseif d.Name == "HatchLift" then
			table.insert(list, d)
		end
	end
	return list
end
local first, skip = moving(), {}
for _, d in first do
	skip[d] = d.Transparency
	d.Transparency = 1
end
local world = {}
local back = frame:Inverse()
for _, p in write.world(Mock.workspace) do
	local at = back * V.new(p.cf[1], p.cf[2], p.cf[3])
	if math.abs(at.X) < 50 and math.abs(at.Z) < 50 and p.cf[2] < 36 then
		table.insert(world, p)
	end
end
for d, was in skip do
	d.Transparency = was
end

-- the sign over the hatch, drawn by render.mjs first and then put on its board
do
	local face = plot.Conveyor.Screen
	local gui = face:FindFirstChildOfClass("SurfaceGui")
	local sharp = gui.PixelsPerStud
	local screen = write.gui(gui)
	screen.BackgroundTransparency = 1
	screen.view = { math.round(face.Size.X * sharp), math.round(face.Size.Y * sharp) }
	fs.writeDir(out)
	fs.writeFile(out .. "/sign.json", serde.encode("json", { images = {}, screens = { toy_line = screen } }))
	for i = #world, 1, -1 do
		if world[i].sign and #world[i].sign.text > 0 and math.abs(world[i].cf[1] - face.Position.X) + math.abs(world[i].cf[3] - face.Position.Z) < 0.1 then
			table.remove(world, i)
		end
	end
	table.insert(world, { cf = write.round({ face.CFrame:GetComponents() }), size = { face.Size.X, face.Size.Y, face.Size.Z }, color = { 34, 36, 52 }, t = face.Transparency,
		sign = { text = "TOY LINE", color = { 255, 196, 61 }, face = "Back", picture = "toy_line" } })
end

local Sessions, ToyPad = Mock.require(Arcade.server.Sessions), Mock.require(Arcade.server.ToyPad)
local function emptyPad()
	ToyPad.clear(Sessions.all[game.player])
end

local FPS = 24
local shots = {
	play = { V.new(3, 11, 29.5), V.new(-10, 9, -4) },
	hatch = { V.new(-23, 8.5, -8), V.new(-29.5, 6, -25) },
	line = { V.new(-2, 14, 17), V.new(-18, 15, -7) },
	side = { V.new(26, 14, 16), V.new(-6, 9, -2) },
	sign = { V.new(-28.4, 6.9, -23.4), V.new(-33.7, 6.1, -28.7) },
}
local frames = {}
local function film(shot: string, seconds: number)
	local a, b = shots[shot][1], shots[shot][2]
	local camera = CF.lookAt(frame * a, frame * b)
	Mock.workspace.CurrentCamera.CFrame = camera
	for _ = 1, math.round(seconds * FPS) do
		Mock.step(1 / FPS)
		local parts = {}
		for _, d in moving() do
			local c = d.Color
			table.insert(parts, { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ d.Size.X, d.Size.Y, d.Size.Z }),
				color = { c.R * 255, c.G * 255, c.B * 255 }, m = if d.Material and d.Material.Name == "Neon" then "Neon" else nil,
				s = if d.Shape and d.Shape.Name == "Cylinder" then "Cylinder" else nil })
		end
		table.insert(frames, { camera = write.round({ camera:GetComponents() }), parts = parts })
	end
end
film("sign", 1 / FPS)
film("play", 0.6)
emptyPad() -- an empty pad calls the next one
film("play", 5)
film("hatch", 0.2)
emptyPad()
film("hatch", 5)
film("line", 0.4)
for _, d in plot.Conveyor:GetDescendants() do
	if d.ClassName == "ProximityPrompt" and math.abs((back * d.Parent.Position).Z + 16.2) < 0.1 then
		d.Triggered:Fire(game.player)
	end
end
film("line", 2)
film("side", 0.2)
emptyPad()
film("side", 4)
fs.writeDir(out)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = FPS, view = { 1280, 720 } }))
print(#frames, "frames", #world, "parts", #frames[1].parts, "moving")
print(#Mock.errors, Mock.errors[1])
process.exit(0)
