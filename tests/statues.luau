-- lune run tests/statues: each Arcade has a pedestal across the belt, and its owner stands on it, giant and idling.
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local CF, V = roblox.CFrame, roblox.Vector3
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, _, shared = Mock.loadProject(".")
Mock.run(server)
local Layout = Mock.require(shared:FindFirstChild("MapLayout"))
local ArcadeColors = Mock.require(shared:FindFirstChild("ArcadeColors"))
local players = Mock.game:GetService("Players")
local hall = Mock.workspace.Factories.Hall
local loop = Layout.beltLoop

for n, room in Layout.rooms do
	local pedestal = hall.Pedestals["Pedestal" .. n]
	local top = pedestal.Top
	check(math.abs(top.Position.X - room.x) < 0.01, `pedestal {n} is straight across from its door`)
	local z = math.abs(top.Position.Z) + Layout.statuePedestals.size / 2
	check(z < loop.z1 - loop.width / 2 and math.sign(top.Position.Z) == math.sign(room.z), `pedestal {n} is across the belt, on its own side`)
	check(pedestal.Lip.Color == ArcadeColors.of(n), `pedestal {n} glows its Arcade's colour`)
	check(pedestal.Outline.Transparency == 0, `pedestal {n} shows the outline of a player while its Arcade is empty`)
end

-- a small stand-in for an avatar, five studs tall
local function avatar(): any
	local model = Mock.Instance.new("Model", Mock.workspace)
	local function part(name: string, size: any, y: number): any
		local p = Mock.Instance.new("Part", model)
		p.Name, p.Size, p.CFrame = name, size, CF.new(0, y, 0)
		return p
	end
	part("HumanoidRootPart", V.new(2, 2, 1), 3).Transparency = 1
	part("Torso", V.new(2, 2, 1), 3)
	part("Head", V.new(1, 1, 1), 4.5)
	part("Legs", V.new(2, 2, 1), 1)
	Mock.Instance.new("Humanoid", model)
	return model
end

local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 42
player.Name, player.DisplayName = "Tester", "Tester"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
player.Character = avatar()
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.step(12)

local n = 0
for _, plot in Mock.workspace.Factories:GetChildren() do
	if plot:GetAttribute("Owner") == 42 then
		n = tonumber(string.match(plot.Name, "%d+")) or 0
	end
end
local statue = Mock.workspace.Statues:FindFirstChild("AvatarStatue" .. n)
check(statue, "the owner's statue stands")
local low, high = math.huge, -math.huge
for _, part in statue:GetChildren() do
	if part:IsA("BasePart") and part.Transparency < 1 then
		low, high = math.min(low, part.Position.Y - part.Size.Y / 2), math.max(high, part.Position.Y + part.Size.Y / 2)
	end
end
check(math.abs(low - 4) < 0.05, "its feet are on the pedestal")
check(high - low > 12 and high < 23, "it is huge and under the roof")
check(statue.HumanoidRootPart.Anchored and not statue.Torso.Anchored, "only the root is anchored, so it can animate")
local outward = statue.HumanoidRootPart.CFrame.LookVector.Z
check(hall.Pedestals["Pedestal" .. n].Outline.Transparency == 1, "the outline makes way for the statue")
check(math.sign(outward) == math.sign(Layout.rooms[n].z), "it faces its Arcade")
check(statue.Humanoid:FindFirstChildOfClass("Animator"), "it has an animator for the idle")
check(hall.Pedestals["Pedestal" .. n].Plate:FindFirstChildOfClass("SurfaceGui"):FindFirstChildOfClass("TextLabel").Text == "Tester", "its name is on the plate")

player.Parent = nil
players.PlayerRemoving:Fire(player)
Mock.step(1)
check(not Mock.workspace.Statues:FindFirstChild("AvatarStatue" .. n), "the statue leaves with its owner")
check(hall.Pedestals["Pedestal" .. n].Outline.Transparency == 0, "and the outline is back")

print(`statues: {passed} checks passed`)
