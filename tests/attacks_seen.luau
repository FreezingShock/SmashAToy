-- lune run tests/attacks_seen
-- One player's attack on a real server, watched by another: they are told of it, somebody far away
-- is not, and the toy breaks when the weapon lands rather than when the button goes down.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local server, _, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local function load(name: string): any
	return Mock.require(shared:FindFirstChild(name))
end
local Rules, Tools, AttackPose = load("Rules"), load("Tools"), load("AttackPose")
Mock.run(server)
local players = Mock.game:GetService("Players")

local function join(id: number): (any, any)
	saves.put(id, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, won = {}, upgrades = {}, tools = { drill = true, dynamite = true },
		pad = { id = "world_tree", mult = 1, removed = 0 } },
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = id
	player.Name, player.DisplayName = "Player" .. id, "Player" .. id
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	local character = Mock.Instance.new("Model", Mock.workspace)
	Mock.Instance.new("Part", character).Name = "HumanoidRootPart"
	Mock.Instance.new("Humanoid", character)
	player.Character = character
	player.Parent = players
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	return player, character
end
local smasher, body = join(1)
local watcher, eyes = join(2)
local plot
for _, room in Mock.workspace.Factories:GetChildren() do
	plot = if room:GetAttribute("Owner") == 1 then room else plot
end
local pad
for _, d in plot:GetDescendants() do
	pad = if d.Name == "PadTop" then d.Position else pad
end
local toyFolder = plot:FindFirstChild("Toy")
check(#toyFolder:GetChildren() > 0, "there is a toy to smash")

local remotes = Mock.game:GetService("ReplicatedStorage")
local toServer, toClient = remotes:FindFirstChild("ToServer"), remotes:FindFirstChild("ToClient")
local heard: { { kind: string, data: any } } = {}
toClient.OnClientEvent:Connect(function(kind, data)
	table.insert(heard, { kind = kind, data = data })
end)
local function count(kind: string): number
	local n = 0
	for _, message in heard do
		if message.kind == kind and message.data.who == smasher then
			n += 1
		end
	end
	return n
end
-- the mock delivers messages to one player: the watcher
Mock.localPlayer = watcher
local function attack(id: string, far: boolean, ping: number, extra: { [string]: any }?)
	local tool = Tools.get(id)
	for _, d in body:GetChildren() do
		if d.ClassName == "Tool" then
			d:Destroy()
		end
	end
	Mock.run(server:FindFirstChild("ToolView")).new(tool).Parent = body
	body:FindFirstChild("HumanoidRootPart").CFrame = CF.new(pad + V.new(0, 0, 9))
	eyes:FindFirstChild("HumanoidRootPart").CFrame = CF.new(pad + V.new(if far then 900 else 20, 0, 9))
	heard, Mock.ping = {}, ping
	local press: { [string]: any } = { tool = id, aim = pad + V.new(0, 3, 0) }
	for key, value in extra or {} do
		press[key] = value
	end
	toServer.OnServerEvent:Fire(smasher, "swing", press)
	Mock.step(0.04, 1 / 240)
end

for _, id in { "hammer", "drill" } do
	local hit = AttackPose.get(id).hit
	attack(id, false, 0)
	Mock.step(hit - 0.05, 1 / 240)
	check(count("attack") == 1, "a player nearby sees the " .. id .. " start") -- sent the moment it was allowed
	check(count("hit") == 0, "nothing breaks while the " .. id .. " is still on its way")
	Mock.step(0.08, 1 / 240)
	check(count("hit") == 1, "it breaks when the " .. id .. " lands")
	Mock.step(1)
	attack(id, true, 0)
	Mock.step(0.5)
	check(count("attack") == 0 and count("hit") == 0, "a player far away is not bothered by the " .. id)
	Mock.step(1)
end

-- the hit says how much of the toy came off and what it is worth, for the number on screen
attack("hammer", false, 0)
Mock.step(0.5)
for _, message in heard do
	if message.kind == "hit" then
		local hit = message.data
		check(hit.share > 0 and hit.share <= 1 and hit.worth > 0, `a hit carries its share and worth, got {hit.share} and {hit.worth}`)
	end
end
check(count("hit") == 1, "one swing, one hit")
Mock.step(1)

-- a slow connection waits less on the server, because the swing began a trip earlier
attack("hammer", false, 0.15)
Mock.step(0.06, 1 / 240)
check(count("hit") == 1, "ping comes off the wind-up")
Mock.step(1)

-- a combo: others see the same strike from the same side, and nonsense is dropped
local function seen(): any
	for _, message in heard do
		if message.kind == "attack" then
			return message.data
		end
	end
	return nil
end
attack("hammer", false, 0, { from = pad + V.new(0, 3, -18), strike = 12 })
check(seen().strike == 12 and seen().from == pad + V.new(0, 3, -18), "others see the same strike, from the same side")
Mock.step(1)
for _, bad in { { from = "x", strike = "x" }, { from = V.new(0 / 0, 0, 0), strike = 0 / 0 }, { from = pad + V.new(9000, 0, 0), strike = -1 }, { strike = 1.5 }, { strike = math.huge } } do
	attack("hammer", false, 0, bad)
	check(seen() and seen().from == nil and seen().strike == nil, "a strike that makes no sense is left out")
	Mock.step(1)
end

attack("dynamite", false, 0)
Mock.step(AttackPose.get("dynamite").hit + 0.05, 1 / 240)
check(count("launch") == 1 and count("hit") == 0, "a throw is seen by others before it goes off")
Mock.step(Tools.get("dynamite").delay)
check(count("hit") == 1, "and then it goes off")

print(`OK: {passed} checks passed`)
process.exit(0)
