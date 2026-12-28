-- lune run tools/ui-preview/charms <out folder>     (from the game folder)
-- The charm cabinet with some charms found, and a film of one rising out of a Core. Draw the first with
-- world.mjs <out>/world.json <out>, the film with trail.mjs <out>.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")

local CF, V = roblox.CFrame, roblox.Vector3
local out, FPS = process.args[1], 24
local game = Arcade.start()
game.enter()
local Charms = Arcade.load("Charms")
game.rejoin(function(data)
	for i, row in Charms.Rows do
		for j, charm in row.charms do
			if i <= 2 or (i * 3 + j * 5) % 7 < 7 - i then
				data.charms[charm.id] = true
			end
		end
	end
end)
local middle = game.plot.Charms.Middle.CFrame
game.goTo((middle * CF.new(0, 1, 5)).Position)
Mock.step(4)
game.character.Parent = nil

local spots = {}
local function shot(name: string, from: any, at: any, view: { number }?)
	local c = write.round({ CF.lookAt((middle * from).Position, (middle * at).Position):GetComponents() })
	table.insert(spots, { name = name, from = c, to = c, view = view, fov = 60 })
end
shot("cabinet", CF.new(3, 9, 17), CF.new(0, 9, 0))
shot("corner", CF.new(18, 9, 30), CF.new(2, 8, 0))
shot("phone", CF.new(0, 8, 14), CF.new(0, 9, 0), { 844, 390 })
fs.writeDir(out)
local world = write.world(Mock.workspace)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = spots }))

-- the find, by itself on the floor in front of the pad
local CharmFind = Mock.require(Arcade.client:FindFirstChild("CharmFind"))
local at = game.padPosition + V.new(0, 0.4, 16)
local camera = Mock.workspace.CurrentCamera
camera.CFrame = CF.lookAt(at + V.new(3, 7, 14), at + V.new(0, 4, 0))
game.goTo(at + V.new(3, 0, 12))
local old = {}
for _, d in Mock.workspace:GetDescendants() do
	old[d] = true
end
CharmFind.show({ id = process.args[2] or "headphones", at = at, found = 4 })
local frames = {}
for _ = 1, math.floor(4 * FPS) do
	Mock.step(1 / FPS, 1 / FPS)
	local parts = {}
	for _, d in Mock.workspace:GetDescendants() do
		if not old[d] and d:IsA("BasePart") and (d.Name == "CharmLight" or d.Parent and string.find(d.Parent.Name, "^Charm_")) then
			local c, size = d.Color, d.Size
			table.insert(parts, { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ size.X, size.Y, size.Z }),
				color = { c.R * 255, c.G * 255, c.B * 255 }, m = if d.Material == roblox.Enum.Material.Neon then "Neon" else nil, t = d.Transparency })
		end
	end
	table.insert(frames, { scene = "find", camera = write.round({ camera.CFrame:GetComponents() }), parts = parts })
end
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = FPS, view = { 1280, 720 } }))
print(#world, "parts in the world", #frames, "frames")
process.exit(0)
