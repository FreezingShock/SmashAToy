-- lune run tests/combos
-- Holding left click with every swung weapon, through the real client and server: with no toy near
-- it still swings its combo, near one the body goes round the toy and breaks it, and letting go
-- always ends with the body standing where the character is, which is the edge of the pad.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Tools, Rules, Config = load("Tools"), load("Rules"), load("Config")

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, won = {}, upgrades = {}, tools = owned,
	pad = { id = "world_tree", mult = 1, removed = 0 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local character, root, humanoid, backpack = game.character, game.rootPart, game.humanoid, game.backpack
local pad = game.find("PadTop").Position
-- the fight camera has its own test, and its rays are slow in the mock engine
Mock.require(Arcade.client:FindFirstChild("Settings")).set("cinema", 0)

-- enough of a body to pose: a trunk and a right arm
local trunk = Mock.Instance.new("Part", character)
trunk.Name, trunk.CanCollide, trunk.Massless = "LowerTorso", true, false
local hand = Mock.Instance.new("Part", character)
hand.Name = "RightHand"
local function joint(name: string, a, b, c0, c1)
	local m = Mock.Instance.new("Motor6D", b)
	m.Name, m.Part0, m.Part1, m.C0, m.C1, m.Transform = name, a, b, c0, c1, CF.identity
	return m
end
local waist = joint("Root", root, trunk, CF.new(0, -0.8, 0), CF.identity)
joint("RightShoulder", trunk, hand, CF.new(1, 1.4, 0), CF.new(-0.4, 1.6, 0))

local hits, last = 0, nil
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, data)
	if kind == "hit" then
		hits += 1
		last = data.position
	end
end)
local function hold(tool)
	humanoid:UnequipTools()
	for _, held in character:GetChildren() do
		if held:IsA("Tool") then
			held.Parent = backpack
		end
	end
	if tool.bare then
		return Arcade.fists()
	end
	local item = backpack:FindFirstChild(tool.name)
	item.Parent = character
	return item
end

-- holds the button and watches the body: how far it got from the character, and in how many of 8 directions
local function press(item, seconds: number, middle): (number, number)
	local far, sides = 0, {}
	hits = 0
	item.Activated:Fire()
	Mock.step(0.5, 1 / 60) -- time to slide off the pad
	local start = root.Position
	local till = Mock.now + seconds
	while Mock.now < till do
		Mock.step(1 / 30, 1 / 60)
		Mock.workspace.CurrentCamera.CFrame = CF.new(root.Position + V.new(0, 8, 14))
		local at = (root.CFrame * CF.new(waist.Transform.Position)).Position
		far = math.max(far, waist.Transform.Position.Magnitude)
		local out = (at - middle) * V.new(1, 0, 1)
		sides[math.floor(math.atan2(out.X, out.Z) / (math.pi / 4) + 0.5) % 8] = true
	end
	item.Deactivated:Fire()
	Mock.step(2.8, 1 / 60)
	local x, y, z = waist.Transform:ToOrientation()
	check(waist.Transform.Position.Magnitude + math.abs(x) + math.abs(y) + math.abs(z) < 1e-3, `{item.Name} ends standing up`)
	check((root.Position - start).Magnitude < 1e-3, `{item.Name} leaves the character where it was`)
	check(trunk.CanCollide and not trunk.Massless, `{item.Name} makes the body solid again`)
	local n = 0
	for _ in sides do
		n += 1
	end
	return far, n
end

local Combo = load("Combo")
local swung = 0
for _, tool in Tools.List do
	if tool.kind ~= "swing" then
		continue
	end
	swung += 1
	local item = hold(tool)
	root.CFrame = CF.new(0, 503, 6000) -- nothing anywhere near
	Mock.mouse.UnitRay = { Origin = root.Position + V.new(0, 8, 14), Direction = V.new(0, -0.3, -1).Unit }
	local far = press(item, 3, root.Position)
	check(far > 0.8 and far < 9, `{tool.id} fights the air with no toy near, {far}`)
	check(hits == 0, `{tool.id} breaks nothing out there`)

	root.CFrame = CF.new(pad + V.new(0, 3, 13))
	Mock.step(0.5, 1 / 60)
	local out, sides = press(item, tool.interval * load("AttackPose").get(tool.id).combo.length * 1.2 + 0.5, pad)
	check(hits >= 5, `{tool.id} hits the toy, {hits} times`)
	check(out > 12, `{tool.id} gets behind or above the toy, {out}`)
	check(sides >= 2, `{tool.id} comes from {sides} of 8 directions`)
	-- the whole way round takes too long to play, so the plan is read instead
	local spec, sidesSeen, before = load("AttackPose").get(tool.id).combo, {}, 0
	for n = 1, 400 do
		local _, middle = Combo.route(spec, n, n // 8)
		sidesSeen[middle] = true
		check(math.abs(middle - before) <= 45 and math.abs(middle) <= 90, `{tool.id} goes only to the next side, {before} to {middle}`)
		before = middle
	end
	check(sidesSeen[45] and sidesSeen[90] and sidesSeen[-45], `{tool.id} goes round both ways if held`)
	check((last - pad).Magnitude < Config.MaxToyHeight + 8, `{tool.id} hits the toy itself`)
end
check(swung == 6, "the fists and all five swung weapons were tried")

-- a side lasts as long whether the button is held or clicked for every strike
do
	local Combos = Mock.require(Arcade.client:FindFirstChild("Combos"))
	for _, case in { { "hammer", 0 }, { "hammer", 0.7 }, { "fists", 0.4 }, { "drill", 0 } } do
		local tool = Tools.get(case[1])
		Mock.step(4, 0.5)
		local gap, began, before = math.max(tool.interval, case[2]), Mock.now, 0
		local turns = 0
		for _ = 1, math.ceil(16 / gap) do
			Combos.take(tool)
			local side = Combos.side()
			if side ~= before then
				check(side == before + 1 and Mock.now - began > 2.8 and Mock.now - began < 4.4, `{tool.id} every {gap} s changes sides after {Mock.now - began} s`)
				began, before, turns = Mock.now, side, turns + 1
			end
			Mock.step(gap, gap)
		end
		check(turns >= 3, `{tool.id} every {gap} s changed sides {turns} times in 16 s`)
	end
end

-- the toy goes while the body is round the back of it, or the weapon is put away
local item = hold(Tools.get("hammer"))
item.Activated:Fire()
Mock.step(0.9, 1 / 60)
humanoid:UnequipTools()
item.Parent = backpack
Mock.step(0.2, 1 / 60)
check(waist.Transform.Position.Magnitude < 1e-3, "putting the weapon away brings the body back")

Arcade.done("combo")
