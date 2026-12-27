-- lune run tools/ui-preview/cosmos <out folder> [phone] [first] [bright]     (from the game folder)
-- The rebirth area from the game's own code: world.json with the room for world.mjs, and ui.json with
-- the tree over it for render.mjs. `first` shows it on the first visit, with nothing bought,
-- `bright` as the camera falls into it, before the lights dim behind the buttons. `film` also writes
-- film.json: 6 seconds of the room by itself, for trail.mjs. The star particles are drawn as small voxels.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out = process.args[1]
local function rgb(c: any): { number }
	return write.round({ c.R * 255, c.G * 255, c.B * 255 })
end
local phone, first = table.find(process.args, "phone") ~= nil, table.find(process.args, "first") ~= nil
local _, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local images = write.images(load, true)
for name, entry in load("ParticleIds") do
	entry.id = "rbxassetid://picture_" .. name
	images[entry.id] = `art/particles/png/{name}.png`
end
local stepTweens = require("./tweens")(Mock)
local view = if phone then { 844, 390 } else { 1280, 720 }
local camera = Mock.workspace.CurrentCamera
camera.ViewportSize = roblox.Vector2.new(view[1], view[2])
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
Mock.Instance.new("PlayerGui", player)
Mock.require(client:FindFirstChild("Hud")).init(function() end, function() end)
local Cosmos, Tree = Mock.require(client:FindFirstChild("Cosmos")), Mock.require(client:FindFirstChild("RebirthTree"))

local room = Cosmos.new(Mock.workspace, if phone then Cosmos.Budgets.phone else Cosmos.Budgets.full)
local tree = Tree.new(room, function() end, function() end)
local owned = {}
for _, id in if first then {} else { "big_bang", "meteor_arm", "lucky_star", "supernova", "ticket_comet", "head_start", "aftershock" } do
	owned[id] = true
end
camera.FieldOfView = Tree.Fov
camera.CFrame = Cosmos.Origin * tree.view()
tree.draw({ rebirths = if first then 1 else 4, stars = if first then 3 else 9, tree = owned })
tree.show()
for _ = 1, 40 do
	tree.update(0.1)
	camera.CFrame = Cosmos.Origin * tree.view()
	tree.update(0)
	stepTweens()
	Mock.step(0.1)
end
room:update(3, 3)
if not table.find(process.args, "bright") then
	room:dim(Tree.Dim)
end

local function shot(name: string, frame: any, fov: number): any
	local at = write.round({ frame:GetComponents() })
	return { name = name, from = at, to = at, fov = fov, view = { view[1] * 2, view[2] * 2 } }
end
local O = Cosmos.Origin
local spots = {
	shot("tree", O * tree.view(), Tree.Fov),
	shot("dive", O * CF.lookAt(V.new(0, 150, 62), V.new(0, 40, -20)), 74),
	shot("arrive", O * CF.lookAt(V.new(0, 70, 62), V.new(0, 30, -60)), 70),
}
fs.writeDir(out)

local sky = require("./sky")(Mock)
local sprinkled, lamps, glows = sky.sprinkled, sky.lamps, sky.glows
if table.find(process.args, "film") then
	local moving = {}
	for _, list in { room.swirl, room.beams } do
		for _, part in list do
			table.insert(moving, part)
		end
	end
	for i = 1, #room.cubes, 2 do
		table.insert(moving, room.cubes[i])
	end
	for _, star in room.stars do
		for _, part in star.parts do
			table.insert(moving, part)
		end
	end
	local frames, fps = {}, 20
	local from = write.round({ (O * CF.lookAt(V.new(0, 52, 70), V.new(0, 34, -60))):GetComponents() })
	for i = 0, 6 * fps - 1 do
		room:update(3 + i / fps, 1 / fps)
		local parts = sprinkled(3 + i / fps)
		for _, part in moving do
			local c = part.Color
			table.insert(parts, { cf = write.round({ part.CFrame:GetComponents() }), size = write.round({ part.Size.X, part.Size.Y, part.Size.Z }), color = rgb(c), m = "Neon" })
		end
		table.insert(frames, { parts = parts, camera = from })
	end
	for _, part in moving do
		part.Parent = nil
	end
	fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = fps, view = { 1280, 720 } }))
	fs.writeFile(out .. "/world.json", serde.encode("json", { parts = write.world(Mock.workspace), spots = {}, space = true, lamps = lamps, glows = glows }))
	process.exit(0)
end
local parts = write.world(Mock.workspace)
for _, star in sprinkled(3) do
	table.insert(parts, star)
end
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = parts, spots = spots, space = true, lamps = lamps, glows = glows }))
local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui"):FindFirstChild("Root")
for _, child in gui:GetChildren() do
	if child:IsA("GuiObject") and child.Name ~= "RebirthTree" then
		child.Visible = false
	end
end
fs.writeFile(out .. "/ui.json", serde.encode("json", { images = images, screens = { [if phone then "tree-phone" else "tree"] = write.gui(gui) } }))
print(`{#room.folder:GetDescendants()} things in the room`)
