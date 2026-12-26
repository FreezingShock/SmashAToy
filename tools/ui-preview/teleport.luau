-- lune run tools/ui-preview/teleport <out folder> [phone|desktop] [seed]     (from the game folder)
-- Films the voxel teleport in the real arcade on the test engine: hall to room twice, then
-- a death and respawn. Writes world.json (the map), film.json (cubes, camera and cover for each frame) and
-- ui.json (the play screen), for teleport.mjs.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local out, phone = process.args[1], process.args[2] == "phone"
math.randomseed(tonumber(process.args[3]) or 11)
local server, client, shared = Mock.loadProject(".")
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local images = write.images(load, true)
local camera = Mock.workspace.CurrentCamera
if phone then
	camera.ViewportSize = roblox.Vector2.new(844, 390)
	local input = rawget(Mock.game:GetService("UserInputService"), "_props")
	input.TouchEnabled, input.KeyboardEnabled = true, false
end
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name, player.DisplayName = "nate", "nate"
rawget(player, "_props").UserId = 42
local gui = Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
local character = load("Cast").build("pip", Mock.workspace, CF.new(0, 0, 0))
character:SetAttribute("CastId", nil)
Mock.Instance.new("Humanoid", character)
local body = character:FindFirstChild("HumanoidRootPart")
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)

-- the mock has no joints, so the pieces are carried along by hand
local offsets = {}
for _, joint in character:GetDescendants() do
	if joint.ClassName == "Motor6D" then
		offsets[joint.Part1] = { from = joint.Part0, at = joint.C0 * joint.C1:Inverse() }
	end
end
local function place(part: any): any
	local link = offsets[part]
	if link then
		part.CFrame = place(link.from) * link.at
	end
	return part.CFrame
end
local rigid = {}
for part in offsets do
	place(part)
end
for _, part in character:GetDescendants() do
	if part:IsA("BasePart") and part ~= body then
		rigid[part] = body.CFrame:ToObjectSpace(part.CFrame)
	end
end
local function stand(at: any)
	body.CFrame = at
	for part, offset in rigid do
		part.CFrame = at * offset
	end
end

-- PLAY
for _, d in gui:GetDescendants() do
	if d.ClassName == "TextLabel" and d.Text == "PLAY" then
		local button = d
		while button and button.ClassName ~= "TextButton" do
			button = button.Parent
		end
		button.Activated:Fire()
		break
	end
end
Mock.step(2)
local ui = write.gui(gui:FindFirstChild("FactoryHud"))
ui.class, ui.Size, ui.BackgroundTransparency = "Frame", { 1, 0, 1, 0 }, 1

local spawn = CF.new(0, 3, 0)
for _, d in Mock.workspace:GetDescendants() do
	if d.ClassName == "SpawnLocation" then
		spawn = CF.new(d.Position + V.new(0, 3, 0)) * d.CFrame.Rotation
	end
end
stand(spawn)
local function follow()
	local look = body.CFrame.LookVector
	camera.CFrame = CF.lookAt(body.Position - look * 12 + V.new(0, 6, 0), body.Position + V.new(0, 1.5, 0))
end
character.Parent = nil
local world = write.world(Mock.workspace)
character.Parent = Mock.workspace

local function part(d: any): any
	local c = d.Color
	return { cf = write.round({ d.CFrame:GetComponents() }), size = write.round({ d.Size.X, d.Size.Y, d.Size.Z }), color = { c.R * 255, c.G * 255, c.B * 255 } }
end
local toServer = Mock.game:GetService("ReplicatedStorage").ToServer
local frames = {}
for frame = 0, 209 do
	if frame == 8 or frame == 72 then
		toServer:FireServer("goRoom")
	elseif frame == 136 then
		character:FindFirstChildOfClass("Humanoid").Died:Fire()
	elseif frame == 181 then
		player.CharacterAdded:Fire(character)
	end
	follow()
	Mock.step(1 / 30)
	stand(body.CFrame)
	follow()
	local parts, cells, bits = {}, {}, {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 and d.LocalTransparencyModifier < 0.5 then
			table.insert(parts, part(d))
		end
	end
	local folder = Mock.workspace:FindFirstChild("WarpVoxels")
	for _, d in if folder then folder:GetChildren() else {} do
		if d.Transparency < 0.5 then
			table.insert(parts, part(d))
		end
	end
	local screen = gui:FindFirstChild("Teleport")
	local back = false
	for _, f in if screen then screen:GetChildren() else {} do
		if f.Name == "VoxelBack" then
			back = f.Visible
		elseif f.Visible then
			local c = f.BackgroundColor3 or f.ImageColor3
			local cube = f.Name ~= "Voxel"
			table.insert(if cube then bits else cells, { f.Position.X.Offset, f.Position.Y.Offset, f.Size.X.Offset, f.Rotation, math.round((if cube and f.ImageColor3 then f.ImageColor3 else c).R * 255),
				math.round((if cube and f.ImageColor3 then f.ImageColor3 else c).G * 255), math.round((if cube and f.ImageColor3 then f.ImageColor3 else c).B * 255) })
		end
	end
	table.insert(frames, { camera = write.round({ camera.CFrame:GetComponents() }), parts = parts, cells = cells, bits = bits, back = back })
end
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, view = { camera.ViewportSize.X, camera.ViewportSize.Y } }))
fs.writeFile(out .. "/ui.json", serde.encode("json", { images = images, screens = { [if phone then "hud-phone" else "hud"] = ui } }))
print(#frames, "frames")
