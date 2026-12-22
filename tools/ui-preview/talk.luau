-- lune run tools/ui-preview/talk <out folder> [character,character] [font set]     (from the game folder)
-- Holds real conversations in the real arcade and writes down each camera shot (world.json, for
-- world.mjs) and the screen over it (ui.json, for render.mjs). talk.sh turns both into pictures.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local saves = require("../../tests/saves")
local write = require("./write")

local out, only = process.args[1], process.args[2]
local server, client, shared = Mock.loadProject(".")
local images = write.images(function(name)
	return Mock.require(shared:FindFirstChild(name))
end, true)
write.fonts(Mock.require(client:FindFirstChild("Theme")), process.args[3])
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name, player.DisplayName = "nate", "nate"
rawget(player, "_props").UserId = 42
local gui = Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
local body = Mock.Instance.new("Part", character)
body.Name = "HumanoidRootPart"
body.Color = roblox.Color3.new()
Mock.Instance.new("Attachment", body).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
saves.edit(42, function(data)
	data.bagValue, data.bagVoxels = 1240, 200
end)
players.PlayerAdded:Fire(player)
Mock.step(1)

local last: any = nil
Mock.game:GetService("ReplicatedStorage").ToClient.OnClientEvent:Connect(function(kind, data)
	if kind == "talk" then
		last = data
	end
end)

-- a buyer behind a counter has their Talk prompt on the counter, sharing a card with Sell
local function talkPrompt(model)
	local own = model.PrimaryPart:FindFirstChild("Talk")
	if own then
		return own
	end
	local room = if model.Parent.Name == "Sell" then model.Parent else Mock.workspace
	for _, d in room:GetDescendants() do
		if d.Name == "Talk" and d:IsA("ProximityPrompt") and d:GetAttribute("PromptGroup") == model.Name then
			return d
		end
	end
	return nil
end

-- puts every piece of a character where its joints say
local function pose(model: any)
	local done = { [model.PrimaryPart] = true }
	for _ = 1, 4 do
		for _, joint in model:GetDescendants() do
			if joint.ClassName == "Motor6D" and done[joint.Part0] and not done[joint.Part1] then
				joint.Part1.CFrame = joint.Part0.CFrame * joint.C0 * joint.C1:Inverse()
				done[joint.Part1] = true
			end
		end
	end
end

local camera = Mock.workspace.CurrentCamera
local screens, spots = {}, {}
local function shoot(name: string)
	local view = camera.ViewportSize
	local from = write.round({ camera.CFrame:GetComponents() })
	table.insert(spots, { name = name, from = from, to = from, fov = camera.FieldOfView, view = { view.X, view.Y } })
	screens[name] = write.gui(gui:FindFirstChild("Dialogue"):FindFirstChild("Root"))
end

local models, order = {}, {}
for _, d in Mock.workspace:GetDescendants() do
	local id = d:GetAttribute("CastId")
	local room = d
	while room and not room:GetAttribute("Owner") and room.Name ~= "Hall" do
		room = room.Parent
	end
	if id and room and (room.Name == "Hall" or room:GetAttribute("Owner") == 42) and talkPrompt(d) then
		models[id] = d
		table.insert(order, id)
	end
end
table.sort(order)
for _, id in order do
	local model = models[id]
	if only and only ~= "" and not table.find(string.split(only, ","), id) then
		continue
	end
	for _, phone in { true, false } do
		camera.ViewportSize = if phone then roblox.Vector2.new(844, 390) else roblox.Vector2.new(1280, 720)
		rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = phone
		Mock.lastInput = if phone then roblox.Enum.UserInputType.Touch else nil
		body.CFrame = model.PrimaryPart.CFrame * roblox.CFrame.new(1, 0, -7)
		Mock.step(0.5)
		talkPrompt(model).Triggered:Fire(player)
		Mock.step(4)
		shoot(id .. (if phone then "-phone" else ""))
		if not phone then
			pose(model)
			-- every answer that goes on talking
			for i = #last.choices, 1, -1 do
				local serial = last.serial
				Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("choose", { index = i, serial = serial })
				Mock.step(4)
				if last.serial ~= serial and gui.Dialogue.Root:FindFirstChild("Talk") then
					shoot(`{id}-{i}`)
					Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("choose", { index = #last.choices, serial = last.serial })
					Mock.step(1)
				elseif not gui.Dialogue.Root:FindFirstChild("Talk") then
					-- it opened a window or moved the player: come back and carry on
					Mock.step(1)
					body.CFrame = model.PrimaryPart.CFrame * roblox.CFrame.new(1, 0, -7)
					talkPrompt(model).Triggered:Fire(player)
					Mock.step(1)
				end
			end
		end
		body.CFrame = roblox.CFrame.new(0, 500, 0)
		Mock.step(1)
	end
end
character.Parent = nil
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = write.world(Mock.workspace), spots = spots }))
fs.writeFile(out .. "/ui.json", serde.encode("json", { images = images, screens = screens }))
print(#spots, "shots")
