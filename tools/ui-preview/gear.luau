-- lune run tools/ui-preview/gear <out folder> [gear id] [level before] [level after]     (from the game folder)
-- The gear upgrades standing in an Arcade, from the game's own code: world.json with a still of every
-- stand for world.mjs, or with a gear id a film of it going up for trail.mjs. In the film only the
-- gear moves: the plate and the lit ring keep the look they had before.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")

local out, only, first, final = table.unpack(process.args)
local FPS = 24
local server, client, shared = Mock.loadProject(".")
local CF = roblox.CFrame
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name, player.DisplayName = "Tester", "Tester"
rawget(player, "_props").UserId = 42
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
local root = Mock.Instance.new("Part", character)
root.Name = "HumanoidRootPart"
root.Transparency = 1
Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.step(0.5)
Mock.game:GetService("ReplicatedStorage").ToServer:FireServer("ready")
Mock.step(0.5)

local session = Mock.require(server:FindFirstChild("Sessions")).all[player]
local Room = Mock.require(server:FindFirstChild("Room"))
local GearStands = Mock.require(client:FindFirstChild("GearStands"))
local GearInfo = Mock.require(shared:FindFirstChild("GearInfo"))
local levels = session.data.upgrades
if only then
	levels[only] = tonumber(first) or 0
else -- one of each tier
	local Tiers = Mock.require(shared:FindFirstChild("Tiers"))
	for i, id in { "dice", "bag", "buyer", "magnet", "core", "frenzy" } do
		if id == "dice" then
			session.data.diceKind, session.data.diceCount = 5, 5
		else
			levels[id] = Tiers.start(i - 1, GearInfo.max(id))
		end
	end
end
Room.refresh(session)

local stands = {}
for _, d in session.plot.model.Gear:GetDescendants() do
	if d:GetAttribute("Id") then
		stands[d:GetAttribute("Id")] = d
	end
end
local function run(seconds: number)
	for _ = 1, math.ceil(seconds * FPS) do
		Mock.step(1 / FPS)
		GearStands.update(false)
	end
end
-- the player's own camera: behind and above them, `side` studs to the side
local function eyeOf(id: string, away: number, side: number, up: number)
	local at = stands[id]:GetAttribute("At")
	root.CFrame = CF.new((at * CF.new(side, 0.4, away)).Position)
	return CF.lookAt((at * CF.new(side, up, away)).Position, (at * CF.new(0, 1.7, 0)).Position)
end

local spots = {}
local function spot(name: string, cam: any)
	local at = write.round({ cam:GetComponents() })
	table.insert(spots, { name = name, from = at, to = at, fov = 60 })
end
root.CFrame = CF.new((session.plot.origin * CF.new(-30, 3, 10)).Position)
run(1.5)
fs.writeDir(out)
if only then
	local camera = eyeOf(only, 8.5, 2.5, 4)
	run(1.5)
	session.data.coins = 1e12
	local still = {}
	for _, part in stands[only].Look:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Podium" then
			still[part] = part.Transparency
			part.Transparency = 1
		end
	end
	local world = write.world(Mock.workspace)
	for part, was in still do
		part.Transparency = was
	end
	local frames = {}
	local function film(seconds: number)
		for _ = 1, math.ceil(seconds * FPS) do
			Mock.step(1 / FPS)
			GearStands.update(false)
			local parts = {}
			local function add(from: any)
				for _, part in from:GetDescendants() do
					if part.Name ~= "Podium" and part:IsA("BasePart") and part.Transparency < 0.98 and (part.LocalTransparencyModifier or 0) < 1 then
						local c = part.Color
						table.insert(parts, { cf = write.round({ part.CFrame:GetComponents() }), size = write.round({ part.Size.X, part.Size.Y, part.Size.Z }),
							color = write.round({ c.R * 255, c.G * 255, c.B * 255 }), m = part.Material.Name, s = part.Shape and part.Shape.Name })
					end
				end
			end
			add(stands[only].Look)
			for _, folder in Mock.workspace:GetChildren() do
				if folder.Name == "GearMorph" then
					add(folder)
				end
			end
			table.insert(frames, { parts = parts, camera = write.round({ camera:GetComponents() }) })
		end
	end
	film(0.6)
	for level = levels[only] + 1, tonumber(final) or levels[only] + 1 do
		local tier = GearInfo.tier(only, levels[only])
		levels[only] = level
		Room.refresh(session)
		film(if GearInfo.tier(only, level) > tier then 6 else 2.6)
	end
	fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = FPS, view = { 960, 540 } }))
	fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = {} }))
	print(#frames, "frames")
	process.exit(0)
end
for id in stands do
	local cam = eyeOf(id, 11, 3, 4.5)
	run(1.2)
	spot(id, cam)
end
local o = session.plot.origin
root.CFrame = CF.new((o * CF.new(-30, 3, 0)).Position)
run(1.5)
spot("wall", CF.lookAt((o * CF.new(-16, 9, 6)).Position, (o * CF.new(-46, 4, 0)).Position))
spot("door", CF.lookAt((o * CF.new(2, 11, 14)).Position, (o * CF.new(0, 4, 46)).Position))
spot("room", CF.lookAt((o * CF.new(30, 15, 0)).Position, (o * CF.new(-34, 3, 8)).Position))
local world = write.world(Mock.workspace)
fs.writeFile(out .. "/world.json", serde.encode("json", { parts = world, spots = spots }))
print(#world, "parts")
process.exit(0)
