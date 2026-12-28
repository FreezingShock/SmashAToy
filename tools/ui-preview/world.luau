-- lune run tools/ui-preview/world <out.json>     (from the game folder)
-- Builds the real arcade on the test engine, with one player in it, and writes down every part,
-- sign and title-tour camera for world.mjs.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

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

local parts, round = write.world(Mock.workspace), write.round
local Tour = Mock.require(shared:FindFirstChild("Tour"))
local spots = {}
for _, spot in Tour.spots(room, 0) do
	table.insert(spots, { name = spot.name, from = round({ spot.from:GetComponents() }), to = round({ spot.to:GetComponents() }) })
end
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, spots = spots, seconds = Tour.Seconds, fade = Tour.Fade }))
print(#parts, "parts", room)
