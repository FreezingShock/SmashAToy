-- lune run tools/ui-preview/trail <out folder> [still]     (from the game folder)
-- Films the goal trail in the real arcade on the test engine: somebody follows it home, to the claw
-- machine, the smash pad, loose parts and the counter. Writes world.json and film.json for trail.mjs.
-- `still` films it with reduced motion.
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
local root = game.rootPart
game.character.Parent = nil
local world = write.world(Mock.workspace)
local function module(folder: any, name: string): any
	return Mock.require(folder:FindFirstChild(name))
end
local Highlighter = module(Arcade.client, "Highlighter")
local Guide, Walkways = module(Arcade.client, "Guide"), module(Arcade.shared, "Walkways")
module(Arcade.client, "Panorama").active = function()
	return false
end
local Layout = module(Arcade.shared, "MapLayout")
module(Arcade.client, "Anim").setReducedMotion(process.args[2] == "still")

local body = Mock.Instance.new("Model", Mock.workspace)
local person = module(Arcade.shared, "Cast").build("pip", body, CF.new(0, 0, 0))
local middle = person:FindFirstChild("HumanoidRootPart")
local placed = {}
local joints = {}
for _, joint in person:GetDescendants() do
	if joint.ClassName == "Motor6D" then
		joints[joint.Part1] = { from = joint.Part0, at = joint.C0 * joint.C1:Inverse() }
	end
end
local function settle(part: any): any
	local link = joints[part]
	if link then
		part.CFrame = settle(link.from) * link.at
	end
	return part.CFrame
end
for part in joints do
	settle(part)
end
for _, part in person:GetDescendants() do
	if part:IsA("BasePart") then
		placed[part] = middle.CFrame:ToObjectSpace(part.CFrame)
	end
end

local room = Layout.rooms[1]
local function here(x: number, z: number): any
	return V.new(room.x + x, 3, room.z + z)
end
local scenes = {
	{ name = "door", target = "door", from = V.new(-96, 3, 8), to = here(0, 48), seconds = 4 },
	{ name = "win", target = "claw", from = here(18, 40), to = here(-38, 27), seconds = 3 },
	{ name = "smash", target = "pad", from = here(-32, 34), to = here(0, 0), seconds = 2 },
	{ name = "grab", target = "pad", from = here(2, 34), to = here(0, 0), seconds = 2 },
	{ name = "sell", target = "sell", from = here(-20, 20), to = here(32, 32), seconds = 4 },
	{ name = "rusty", target = "cart", from = V.new(-36, 3, -14), to = game.last.state.cart, seconds = 4 },
}
local FPS = 24
local function part(d: any): any
	local c = d.Color
	return { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ d.Size.X, d.Size.Y, d.Size.Z }),
		color = { c.R * 255, c.G * 255, c.B * 255 }, m = if d.Name == "TrailVoxel" or d.Name == "Glow" then "Neon" else nil }
end
local camera = Mock.workspace.CurrentCamera
local frames = {}
for _, scene in scenes do
	local field = Walkways.field(scene.to, { [1] = 0 })
	local at, heading = scene.from, nil
	for frame = 1, scene.seconds * FPS do
		local route = Walkways.route(field, at)
		local _, way = Walkways.at(route, route.length)
		heading = if heading then heading:Lerp(way, 0.12).Unit else way
		if frame > FPS * 0.5 and Walkways.away(field, at) > 0 then
			local step = Walkways.at(route, math.max(0, route.length - 16 / FPS))
			at = V.new(step.X, 3, step.Z)
		end
		local stand = CF.lookAt(at, at + heading)
		for d, offset in placed do
			d.CFrame = stand * offset
		end
		camera.CFrame = CF.lookAt(at - heading * 14 + V.new(0, 12, 0), at + heading * 7)
		Mock.now += 1 / FPS
		root.CFrame = stand
		Guide.setGoal({ spot = scene.to, kind = if scene.name == "rusty" then "sell" else scene.name, target = scene.target, room = 1, level = 0 })
		Guide.update(1 / FPS)
		Highlighter.update(1 / FPS)
		local parts = {}
		for d in placed do
			if (d.Transparency or 0) < 0.9 then
				table.insert(parts, part(d))
			end
		end
		for _, name in { "GoalTrail", "VoxelGlow" } do
			local folder = Mock.workspace:FindFirstChild(name)
			for _, d in if folder then folder:GetDescendants() else {} do
				if (d.Name == "TrailVoxel" or d.Name == "Glow" and d.Transparency < 0.4) and d.Position.Y < 100 then
					table.insert(parts, part(d))
				end
			end
		end
		table.insert(frames, { scene = scene.name, camera = write.round({ camera.CFrame:GetComponents() }), parts = parts })
	end
	for _ = 1, 10 do
		Mock.now += 0.1
		Guide.setGoal(nil)
		Guide.update(0.1)
		Highlighter.update(0.1)
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = FPS, view = { 1280, 720 } }))
print(#frames, "frames")
