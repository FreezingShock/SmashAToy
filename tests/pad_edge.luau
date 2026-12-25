-- lune run tests/pad_edge
-- A player who swings a close-up weapon on or beside the smash pad, even inside the toy, slides out
-- to the edge of the pad: for a tiny toy and the widest Colossal one, and the hits still land.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Tools, Rules, Config = load("Tools"), load("Rules"), load("Config")
local HALF = load("MapLayout").smashBay.padSize / 2

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 7, won = {}, upgrades = {}, tools = owned,
	pad = { id = "world_tree", mult = 1, removed = 0, size = "colossal" } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local set, session, worldTree = ToyPad.set, nil, nil
ToyPad.set = function(s, toy, ...)
	session, worldTree = s, toy
	return set(s, toy, ...)
end
local game = Arcade.start()
game.enter()
local character, root, humanoid, backpack = game.character, game.rootPart, game.humanoid, game.backpack
local pad = game.find("PadTop").Position

local PadEdge = Mock.require(Arcade.client:FindFirstChild("PadEdge"))
for x = -18, 18 do
	for z = -18, 18 do
		local goal = PadEdge.goal(V.new(x, 3, z))
		if math.max(math.abs(x), math.abs(z)) > HALF + 1 then
			check(goal == nil, `{x}, {z} is off the pad and stays`)
		elseif goal then
			local out = math.max(math.abs(goal.X), math.abs(goal.Z))
			check(out > HALF and out > Config.MaxToyWidth / 2 + 1, `{x}, {z} ends off the pad and clear of any toy`)
			check((goal * V.new(1, 0, 1)).Magnitude <= Config.Attack.Stand + 1e-3, `{x}, {z} ends within reach`)
		end
	end
end
for _, tool in Tools.List do
	if tool.kind == "swing" then
		check(V.new(Config.Attack.Stand, 4, 0).Magnitude < tool.reach, `{tool.id} reaches the toy from the edge`)
	end
end

local hits = 0
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind)
	if kind == "hit" then
		hits += 1
	end
end)
local function hold(name: string)
	humanoid:UnequipTools()
	for _, held in character:GetChildren() do
		if held:IsA("Tool") then
			held.Parent = backpack
		end
	end
	local item = backpack:FindFirstChild(name)
	item.Parent = character
	return item
end
local function press(item, from, seconds: number)
	Mock.step(1, 1 / 60) -- the last swing is over
	root.CFrame = CF.new(pad + from)
	Mock.step(0.3, 1 / 60)
	hits = 0
	item.Activated:Fire()
	Mock.step(seconds, 1 / 60)
	item.Deactivated:Fire()
	return root.Position - pad
end

for _, size in { "colossal", "tiny" } do
	ToyPad.set(session, worldTree, 1, 0, nil, size)
	Mock.step(1, 1 / 60)
	local item = hold(Tools.get("hammer").name)
	for _, from in { V.new(0, 3, 0), V.new(5, 3, -2), V.new(-11, 3, 11) } do
		local at = press(item, from, 1.6)
		check(math.max(math.abs(at.X), math.abs(at.Z)) > HALF, `{size}: from {from} the player ends off the pad, {at}`)
		check(hits >= 2, `{size}: from {from} the hits land, {hits}`)
		check(root.CFrame.LookVector:Dot((at * V.new(-1, 0, -1)).Unit) > 0.9, `{size}: from {from} they face the toy`)
	end
	check(math.abs((press(item, V.new(3, 1.8, 16), 1) - V.new(3, 1.8, 16)).Magnitude) < 1e-3, `{size}: off the pad nobody is moved`)
	check((press(hold(Tools.get("zapper").name), V.new(9, 3, 9), 1) - V.new(9, 3, 9)).Magnitude < 1e-3, `{size}: shooting moves nobody`)
end

-- with Reduce Motion the body cannot jump to the toy, so the player stays close to a small one
Mock.require(Arcade.client:FindFirstChild("Anim")).reduced = function()
	return true
end
local _, size = game.toyFolder:GetChildren()[1]:GetBoundingBox()
local wide = math.max(size.X, size.Z) / 2
local at = press(hold(Tools.get("hammer").name), V.new(1, 3, 0), 1.2)
local out = math.max(math.abs(at.X), math.abs(at.Z))
check(out > wide + 1 and out < wide + 3, `Reduce Motion: they step just out of the toy, {out} for {wide}`)
check(hits >= 1, "Reduce Motion: and hit it")

Arcade.done("pad edge")
