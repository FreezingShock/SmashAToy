-- lune run tools/ui-preview/worker_signs <out folder> [phone]     then: node tools/ui-preview/world.mjs <out>/world.json <out>
-- and node tools/ui-preview/render.mjs <out>/ui.json <out>/ui "" <out> 1, which lays the screen over the places (W=844 H=390
-- in front of the first for a phone). Leveling workers up where they are (client/WorkerSigns): the badge over a zone
-- from far, the plate closer, the upgrade card in reach, and the tag over a walking worker.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF, V2, UDim2 = roblox.Vector3, roblox.CFrame, roblox.Vector2, roblox.UDim2

local folder, phone = process.args[1], process.args[2] == "phone"
local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)
local game = Arcade.start()
game.enter()
local client = Arcade.client
local Hud, Camera = Mock.require(client:FindFirstChild("Hud")), Mock.workspace.CurrentCamera
local service = Mock.game:GetService("ProximityPromptService")
local size = if phone then V2.new(844, 390) else V2.new(1280, 720)
local device = rawget(Mock.game:GetService("UserInputService"), "_props")
device.TouchEnabled, device.KeyboardEnabled = phone, not phone
Camera.ViewportSize = V2.new(1000, 500)
Hud.resize()
Camera.ViewportSize = size
Hud.resize()

local function record(kind: string, name: string, level: number): any
	return { kind = kind, name = name, level = level, stars = 2, look = 1 }
end
game.rejoin(function(data)
	data.coins, data.tier, data.pad, data.stash, data.vault = 0, 3, nil, {}, {}
	data.workers = { t1 = record("basher", "Biscuit", 3), t2 = record("ninja", "Juno", 1), t3 = record("chef", "Mochi", 5), t4 = record("robot", "Bolt", 2) }
	data.crew, data.starter = { "t1", "t2", "t3", "t4" }, true
end)
Mock.require(Arcade.server:FindFirstChild("World")).furnishAll()
local session: any = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local plot = session.plot.model
Mock.step(8, 0.1)

local screenRoot = game.gui.FactoryHud.Root
local factor = screenRoot:FindFirstChildOfClass("UIScale").Scale
local TALL = 2 * math.tan(math.rad(35))
local screens, spots = {}, {}

local function playerGuiHasTag(): boolean
	return Mock.game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("WorkerTag") ~= nil
end
local function point(i: number): any
	return plot.Stations:FindFirstChild("Station" .. i).PromptPoint
end
local function rich(coins: number)
	session.data.coins = coins
	session.dirty = true
	Mock.step(1)
end

local function capture(name: string)
	local key = if phone then name .. "-phone" else name
	local screen = write.gui(screenRoot)
	local playerGui = Mock.game:GetService("Players").LocalPlayer.PlayerGui
	for _, view in playerGui:GetChildren() do
		if view.ClassName ~= "BillboardGui" or not view.Adornee or view.Enabled == false then
			continue
		end
		local at = Camera.CFrame:PointToObjectSpace(view.Adornee.Position + view.StudsOffsetWorldSpace) + (view.StudsOffset or V.zero)
		if at.Z >= -1 or -at.Z > (view.MaxDistance or 1000) then
			continue
		end
		local x, y = size.X / 2 + at.X / -at.Z * size.Y / TALL, size.Y / 2 - at.Y / -at.Z * size.Y / TALL
		local spot = Mock.Instance.new("Frame")
		spot.BackgroundTransparency, spot.AnchorPoint, spot.ZIndex = 1, V2.new(0.5, 0.5), -5
		spot.Position, spot.Size = UDim2.fromOffset(x / factor, y / factor), view.Size
		local scale = Mock.Instance.new("UIScale", spot)
		scale.Scale = 1 / factor
		local node, inner = write.gui(spot), write.gui(view)
		inner.class, inner.Size, inner.Position, inner.BackgroundTransparency = "Frame", { 1, 0, 1, 0 }, { 0, 0, 0, 0 }, 1
		table.insert(node.children, inner)
		if view.Name == "WorkerTag" then
			node.ZIndex, inner.ZIndex = 0, 0
		end
		table.insert(screen.children, 1, node)
	end
	screens[key] = screen
	local from = write.round({ Camera.CFrame:GetComponents() })
	table.insert(spots, { name = key, from = from, to = from, fov = 70, view = { size.X, size.Y } })
end

-- the player `studs` in front of a zone, seen over their shoulder
local function stand(i: number, studs: number, aside: number?)
	local at = point(i)
	local out = -at.CFrame.LookVector
	local body = V.new(at.Position.X, 3, at.Position.Z) + out * studs + at.CFrame.RightVector * (aside or 0)
	game.rootPart.CFrame = CF.new(body)
	local eye = body + out * 9 + V.new(0, 7, 0)
	Camera.CFrame = CF.lookAt(eye, V.new(at.Position.X, 3.5, at.Position.Z))
end
local function wait(seconds: number)
	for _ = 1, math.round(seconds * 30) do
		Mock.step(1 / 30, 1 / 30)
	end
end

rich(400)
stand(2, 34)
wait(2)
capture("1-far")
stand(2, 14)
wait(2)
capture("2-closer")
rich(1e6)
stand(1, 4)
service.PromptShown:Fire(point(1).WorkerUpgrade, roblox.Enum.ProximityPromptInputType[if phone then "Touch" else "Keyboard"])
wait(1.5)
capture("3-in-reach")
service.PromptHidden:Fire(point(1).WorkerUpgrade)
wait(1)

local WorkerView = Mock.require(client:FindFirstChild("WorkerView"))
for _ = 1, 900 do
	wait(0.2)
	local done = false
	for i, uid in session.data.crew do
		local model = WorkerView.model(session.plot.index, uid)
		local root = model and model.PrimaryPart
		local home = point(i).Position
		if root and V.new(root.Position.X - home.X, 0, root.Position.Z - home.Z).Magnitude > 10 then
			local body = V.new(root.Position.X + 3, 3, root.Position.Z + 4)
			game.rootPart.CFrame = CF.new(body)
			Camera.CFrame = CF.lookAt(body + V.new(1, 6, 10), root.Position + V.new(0, 3, 0))
			wait(0.06)
			if playerGuiHasTag() then
				done = true
				break
			end
		end
	end
	if done then
		capture("4-walking")
		break
	end
end

fs.writeDir(folder)
fs.writeFile(folder .. "/ui.json", serde.encode("json", { images = images, screens = screens }))
fs.writeFile(folder .. "/world.json", serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
print(#spots, "pictures")
process.exit(0)
