-- lune run tools/ui-preview/arcades <out.json>     (from the game folder)
-- Every Arcade's entrance from the hall, with a name on each sign. Draw it with:
--   node tools/ui-preview/world.mjs <out.json> <out folder>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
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

local names = { "NATE", "PIXELPAM", "CLAWKING42", "TOYBOSS", "BLOCKBUSTER_LONGNAME", nil }
local Layout = Mock.require(shared:FindFirstChild("MapLayout"))
local spots = {}
for i, room in Layout.rooms do
	local plot = Mock.workspace.Factories["Plot" .. i]
	local sign = plot.Front.Sign:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel")
	sign.Text = if names[i] then names[i] .. "'S ARCADE" else "OPEN ARCADE"
	local out = if room.z < 0 then 1 else -1
	local door = room.z + out * (Layout.roomSize / 2 + 1)
	local from = CFrame.lookAt(Vector3.new(room.x, 8, door + out * 27), Vector3.new(room.x, 12, door))
	local c = write.round({ from:GetComponents() })
	table.insert(spots, { name = "arcade" .. i, from = c, to = c })
end
-- trusses and door spots keep clear of the entrances (Ceiling, Showcase); drop any a branch still has
for _, d in Mock.workspace.Factories:GetDescendants() do
	local name = d.Name
	if name == "Truss" or name == "Strut" or name == "SpotCan" or name == "SpotLens" or name == "SpotStem" then
		for _, room in Layout.rooms do
			local at = d.Parent and d.Position
			if at and math.abs(at.X - room.x) < 8 and math.abs(at.Z) < math.abs(room.z) - Layout.roomSize / 2 then
				d.Parent = nil
			end
		end
	end
end
local parts = write.world(Mock.workspace)
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, spots = spots }))
print(#parts, "parts")
