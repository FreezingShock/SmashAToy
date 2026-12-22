-- lune run tools/ui-preview/world <out.json>     (from the game folder)
-- Builds the real arcade on the test engine, with one player in it, and writes down every part,
-- sign and title-tour camera for world.mjs.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local server, _, shared = Mock.loadProject(".")
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name, player.DisplayName = "Tester", "Tester"
rawget(player, "_props").UserId = 42
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
Mock.Instance.new("Part", character).Name = "HumanoidRootPart"
Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.step(0.5)
Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("ready")
Mock.step(0.5)

local room = 1
for _, plot in Mock.workspace.Factories:GetChildren() do
	if plot:GetAttribute("Owner") == 42 then
		room = tonumber(string.match(plot.Name, "%d+")) or 1
	end
end
character.Parent = nil

local function round(list: { number }): { number }
	for i, v in list do
		list[i] = math.round(v * 1000) / 1000
	end
	return list
end
local function words(part: any): any
	for _, gui in part:GetChildren() do
		if gui.ClassName == "SurfaceGui" then
			for _, label in gui:GetDescendants() do
				if label.ClassName == "TextLabel" and label.Text and label.Text ~= "" then
					local c = label.TextColor3
					local face = rawget(gui, "_props").Face
					return { text = label.Text, color = { c.R * 255, c.G * 255, c.B * 255 }, face = if face then face.Name else "Front" }
				end
			end
		end
	end
	return nil
end
local parts = {}
for _, d in Mock.workspace:GetDescendants() do
	if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 then
		local props = rawget(d, "_props")
		local c = d.Color
		if c then
			local glow = nil
			for _, light in d:GetChildren() do
				if light.ClassName == "PointLight" or light.ClassName == "SpotLight" then
					glow = { light.Range, light.Brightness }
				end
			end
			table.insert(parts, { cf = round({ d.CFrame:GetComponents() }), size = round({ d.Size.X, d.Size.Y, d.Size.Z }),
				color = round({ c.R * 255, c.G * 255, c.B * 255 }), t = d.Transparency, m = if props.Material then props.Material.Name else nil,
				s = if props.Shape then props.Shape.Name else nil, light = glow, sign = words(d), class = d.ClassName })
		end
	end
end
local Tour = Mock.require(shared:FindFirstChild("Tour"))
local spots = {}
for _, spot in Tour.spots(room, 0) do
	table.insert(spots, { name = spot.name, from = round({ spot.from:GetComponents() }), to = round({ spot.to:GetComponents() }) })
end
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, spots = spots, seconds = Tour.Seconds, fade = Tour.Fade }))
print(#parts, "parts", room)
