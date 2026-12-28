-- lune run tests/progress   (from the game folder)
-- Progress that must survive the awkward moments: dying, leaving and shutdown in the middle of a
-- smash, a claw go or a sale; no coins; the same press twice; a quick rejoin; a save full of things
-- this build does not know.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local saves = require("./saves")

-- the server alone: no client answers for the player, so each message is exactly what a test sends
local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
math.randomseed(7)

local server, _, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local Economy = Mock.require(shared:FindFirstChild("Economy"))
local Rules = Mock.require(shared:FindFirstChild("Rules"))
local Config = Mock.require(shared:FindFirstChild("Config"))
local Workers = Mock.require(shared:FindFirstChild("Workers"))
-- tickets arrive only when a test hands them out, and every toy is plain
Economy.Tickets.every, Economy.Tickets.premium = 1e9, 1e9
Economy.Tickets.chance = { 0, 0, 0, 0, 0, 0, 0 }
Mock.require(shared:FindFirstChild("Traits")).roll = function()
	return nil, nil
end
Mock.run(server)

local USER = 42
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = USER
player.Name, player.DisplayName = "Tester", "Tester"
Mock.Instance.new("PlayerGui", player)
local backpack = Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
local character = Mock.Instance.new("Model", Mock.workspace)
local rootPart = Mock.Instance.new("Part", character)
rootPart.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
local humanoid = Mock.Instance.new("Humanoid", character)
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.step(1)

local toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer")
local Loose = Mock.require(server:FindFirstChild("Loose"))
local Sessions = Mock.require(server:FindFirstChild("Sessions"))
local padPosition: any
for _, d in Mock.workspace.Factories:GetDescendants() do
	if d.Name == "PadTop" then
		local room = d
		while room.Parent ~= Mock.workspace.Factories do
			room = room.Parent
		end
		if room:GetAttribute("Owner") == USER then
			padPosition = d.Position
		end
	end
end
local function goTo(position: any)
	rootPart.CFrame = CF.new(position + V.new(0, 2, 0))
end
local function rejoin(change: ((any) -> ())?)
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	if change then
		saves.edit(USER, change)
	end
	players.PlayerAdded:Fire(player)
	Mock.step(1)
end

Mock.onKick = function() end

local function session(): any
	return Sessions.all[player]
end
local function data(): any
	return session().data
end
local function record(): any
	return saves.record(USER).Data
end
-- what `change` does to the save happens between two visits
local function fresh(change: ((any) -> ())?)
	rejoin(change)
	-- a new visit may be in the hall: the pad is what these tests stand at
	goTo(padPosition + V.new(0, 0, 9))
end
local function send(kind: string, payload: any?, wait: number?)
	toServer:FireServer(kind, payload)
	Mock.step(wait or 0.3)
end
local function swing()
	local hammer = character:FindFirstChild("Hammer") or backpack:FindFirstChild("Hammer")
	humanoid:EquipTool(hammer)
	goTo(padPosition + V.new(0, 0, 9))
	toServer:FireServer("swing", { tool = "hammer", aim = padPosition + V.new(0, 2, 0) })
end
-- the coins a player holds, plus what their bag and floor would sell for, in part value
local function parts(of: any): number
	local value = of.bagValue
	for _, piece in Loose.list(player) do
		value += piece.value
	end
	return value
end
local function goToClaw()
	local prompt = session().plot.prompts.claw.Parent
	goTo(prompt.Position)
end

-- running out of coins ------------------------------------------------------------------------
fresh(function(saved)
	saved.coins, saved.tickets = 0, 0
	saved.tier, saved.clawStage = 3, 1
end)
goToClaw()
send("play", 3)
check(session().game == nil and data().coins == 0, "a rarity you cannot pay for is refused, and nothing is taken")
send("play", 1)
check(session().game and data().coins == 0, "with no coins the cheapest claw is free, so nobody is stuck")
send("noshow")
check(session().game == nil and data().coins == 0, "and giving that go back pays nothing out")
local price = Economy.Upgrades.buyer.cost[data().upgrades.buyer + 1]
data().coins = price - 1
send("buy", "buyer")
check(data().coins == price - 1 and data().upgrades.buyer == 0, "one coin short buys nothing")
send("buyTool", "nuke")
check(data().coins == price - 1 and not data().tools.nuke, "nor a weapon")
data().coins = price
send("buy", "buyer")
check(data().coins == 0 and data().upgrades.buyer == 1, "exactly enough buys it and leaves nothing")

-- the same press twice ------------------------------------------------------------------------
fresh(function(saved)
	saved.coins, saved.tier, saved.clawStage = 1e9, 6, 1
	saved.tools, saved.toolLevels, saved.upgrades, saved.workers = {}, {}, {}, {}
	saved.claimed = {}
end)
local function twice(kind: string, payload: any?)
	toServer:FireServer(kind, payload)
	Mock.step(0.12) -- a fast double click, past the flood guard
	toServer:FireServer(kind, payload)
	Mock.step(0.3)
end

local coins = data().coins
twice("buyTool", "bat")
local Tools = Mock.require(shared:FindFirstChild("Tools"))
check(coins - data().coins == Tools.get("bat").cost, "a weapon is charged once")

local uid = Workers.add(data(), { kind = "sweeper", name = "Dot", level = 1, stars = 1, look = 1 })
coins = data().coins
local trained = Workers.cost("sweeper", 1)
send("trainWorker", uid)
check(data().workers[uid].level == 2 and coins - data().coins == trained, "a worker's level is charged once")

local step = Rules.nextClawStep(data(), Economy)
coins = data().coins
twice("clawUp", Rules.clawIndex(Economy, step.tier, step.stage))
check(coins - data().coins == step.cost, "a claw step is charged once")
Mock.step(8)

-- level buttons buy one level for each press: that is what they are for
coins = data().coins
local level = data().upgrades.magnet
twice("buy", "magnet")
check(data().upgrades.magnet == level + 2, "two presses on a level button buy two levels")
check(coins - data().coins == Economy.Upgrades.magnet.cost[level + 1] + Economy.Upgrades.magnet.cost[level + 2],
	"and charge each level's own price")

-- spam never takes more than there is
data().coins = 100
for _ = 1, 30 do
	toServer:FireServer("buy", "bag")
	toServer:FireServer("upgradeTool", "hammer")
	toServer:FireServer("buyTool", "nuke")
	Mock.step(0.1)
end
check(data().coins >= 0, "coins never go below zero")

-- a book reward, spammed
data().won = {}
local Codex = Mock.require(shared:FindFirstChild("Codex"))
local ToyList = Mock.require(server:FindFirstChild("ToyList"))
for id in ToyList.byId do
	data().won[id] = 1
end
local reward
for _, set in ToyList.book do
	for _, milestone in set.milestones do
		if not reward and set.category == "tools" then
			reward = milestone
		end
	end
end
do
	-- the toys' set rewards come by themselves, once
	local toys = 0
	for _, pay in Mock.require(shared:FindFirstChild("Economy")).CodexRewards.toys do
		toys += pay[1] + pay[2]
	end
	data().claimed = {}
	local before = data().coins
	session().dirty = true
	Mock.step(2)
	check(data().coins - before >= toys and data().claimed["toys:Divine:full"], "full toy shelves pay without a press")
	before = data().coins
	session().dirty = true
	Mock.step(2)
	check(data().coins - before < toys, "and only once")
	for _, set in ToyList.book do
		for _, entry in if set.category == "tools" then set.entries else {} do
			data().tools[entry.id] = true
		end
	end
	check(reward, "there is a reward to claim")
	coins = data().coins
	for _ = 1, 5 do
		send("claim", reward.id, 0.1)
	end
	check(data().coins - coins == reward.coins, "a book reward pays once")
end

-- dying ---------------------------------------------------------------------------------------
fresh(function(saved)
	saved.coins, saved.tickets = 500, 1
	saved.tier, saved.clawStage, saved.workers = 1, 1, {}
	saved.pad, saved.stash = nil, {}
	saved.upgrades = {}
end)
goToClaw()
send("play", 1)
check(session().game and data().tickets == 1, "nothing is spent while picking")
send("drop", { toy = 1, time = Mock.now })
check(data().tickets == 0, "a ticket pays for the go at the grab")
local won = data().wins
humanoid.Died:Fire()
Mock.step(0.3)
check(session().game == nil and data().tickets == 0 and data().wins == won + 1 and data().pad, "dying after the grab keeps the toy, and the ticket is spent")

data().tickets = 0
goToClaw()
send("play", 1)
check(data().coins == 500, "no coins are taken while picking")
send("drop", { toy = 1, time = Mock.now })
local paid = 500 - data().coins
humanoid.Died:Fire()
Mock.step(0.3)
check(paid > 0 and data().coins == 500 - paid and data().wins == won + 2, "the same for coins")

-- leaving in the middle of a claw go
data().coins = 500
goToClaw()
send("play", 1)
send("drop", { toy = 1, time = Mock.now })
local left = data().coins
check(left < 500, "the fee is taken at the grab")
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(record().coins == left and record().wins == won + 3, "leaving after the grab saves the toy that was won")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- dying with a swing in the air
fresh(function(saved)
	saved.pad = { id = Economy.Start.toy, mult = 1, removed = 0 }
	saved.coins, saved.tickets, saved.stash, saved.workers, saved.upgrades = 0, 0, {}, {}, {}
end)
Mock.step(3)
swing()
Mock.step(1)
local standing, floor = data().pad.removed, parts(data())
swing()
Mock.step(0.04)
humanoid.Died:Fire()
Mock.step(2)
check(data().pad and data().pad.removed >= standing and parts(data()) >= floor - 1e-6, "dying mid-smash keeps the toy and every part")

-- leaving in the middle of a swing --------------------------------------------------------------
local function toyFor(saved: any)
	saved.coins, saved.tier, saved.clawStage = 0, 1, 1
	saved.pad = { id = Economy.Start.toy, mult = 1, removed = 0 }
	saved.stash, saved.workers, saved.upgrades = {}, {}, {}
	saved.bagValue, saved.bagVoxels, saved.bagCores = 0, 0, {}
	saved.starter = true
end
fresh(toyFor)
Mock.step(3)
swing()
Mock.step(1)
check(data().pad.removed > 0, "the hit landed")
local removed, value = data().pad.removed, parts(data())
check(value > 0, "and left parts")
swing()
Mock.step(0.04) -- the hammer is still in the air
players.PlayerRemoving:Fire(player)
Mock.step(2)
check(record().pad.removed == removed, "a swing still in the air when you leave takes nothing off the toy")
check(math.abs(record().bagValue - value) < 1e-6, "and every part on the floor is in the bag")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- leaving as the last hit pops the Core: the Core is banked with the rest
fresh(toyFor)
Mock.step(3)
local view = session().pad
while view.grid.count - view.grid.coreCount > 1 do
	view:remove(view.grid:nearest(view.grid.gx / 2, view.grid.gy, view.grid.gz / 2, 1))
end
swing()
Mock.step(1)
check(session().pad == nil, "the toy is finished")
local core = 0
for _, piece in Loose.list(player) do
	core += if piece.core then 1 else 0
end
check(core == 1, "and its Core is in the air")
value = parts(data())
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(record().pad == nil and math.abs(record().bagValue - value) < 1e-6, "leaving then keeps the Core's value")
check(next(record().bagCores) ~= nil, "and counts it")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- a sale and leaving in the same moment: paid once, never both or neither
fresh(function(saved)
	toyFor(saved)
	saved.pad = nil
	saved.bagValue, saved.bagVoxels = 80, 5
end)
local Sales = Mock.require(server:FindFirstChild("Sales"))
Sales.sell(session())
Sales.sell(session())
local held = data().coins
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
check(held > 0 and record().coins == held and record().bagValue < 1, "a bag is sold exactly once")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- leaving and coming straight back, before the last write is through
fresh(function(saved)
	saved.coins = 777
end)
data().coins = 778
players.PlayerRemoving:Fire(player)
players.PlayerAdded:Fire(player) -- no time between
Mock.step(Config.Save.LoadTimeout, 0.5)
check(session() and data().coins == 778, "a quick rejoin gets the newest save and plays on")

-- a save holding things this build does not know ------------------------------------------------
fresh(function(saved)
	toyFor(saved)
	saved.pad = { id = Economy.Start.toy, mult = 1, removed = 5, trait = "from_the_future", size = "enormous" }
	saved.stash = { { id = "not_a_toy", mult = 3, removed = 2 }, { id = Economy.Start.toy, mult = 2, removed = 0, trait = "from_the_future" } }
	saved.won = { not_a_toy = 2, [Economy.Start.toy] = 1 }
	saved.finds = { [Economy.Start.toy] = { ["from_the_future:enormous"] = 1 } }
	saved.workers = { w9 = { kind = "from_the_future", level = 3, name = "Zed", job = "juggle", trait = "sticky" } }
	saved.tools = { laser = true }
	saved.toolLevels = { laser = 4 }
	saved.boosts = { from_the_future = 30 }
	saved.boostFull = { from_the_future = 30 }
	saved.settings = { from_the_future = 1 }
	saved.bagCores = { Cosmic = 2 }
end)
Mock.step(5)
check(session() and session().pad, "it joins, with the toy on the pad")
check(#Mock.errors == 0, "without an error")
players.PlayerRemoving:Fire(player)
Mock.step(0.5)
local kept = record()
check(kept.won.not_a_toy == 2 and kept.tools.laser and kept.workers.w9.kind == "from_the_future" and kept.workers.w9.trait == "sticky", "and all of it is still saved")
check(kept.pad.trait == "from_the_future" and kept.pad.size == "enormous", "the toy keeps its unknown trait")
local unknown = false
for _, entry in kept.stash do
	unknown = unknown or entry.id == "not_a_toy"
end
check(unknown, "and the unknown toy stays in the inventory")
players.PlayerAdded:Fire(player)
Mock.step(1)

-- the server shutting down ----------------------------------------------------------------------
-- last: a ProfileStore that has begun closing takes no more players. The write is slow, as a real one
-- is, so anything the game still does before it lands would be saved.
local function shutdownWith(setUp: () -> (), meanwhile: () -> ()): (any, any)
	setUp()
	local mine = session()
	Mock.writeDelay = 2
	Mock.shutdown()
	Mock.step(0.2)
	meanwhile()
	Mock.step(10)
	Mock.writeDelay = nil
	return saves.record(USER), mine
end

local before: any
local closed = shutdownWith(function()
	fresh(function(saved)
		toyFor(saved)
		saved.coins, saved.tickets = 500, 0
		saved.bagValue, saved.bagVoxels = 40, 4
		saved.workers = { w1 = { kind = "sweeper", name = "Dot", level = 1, stars = 1, look = 1 } }
		saved.crew = { "w1" }
	end)
	Mock.step(3)
	swing()
	Mock.step(1)
	swing() -- still in the air as the server closes
	Mock.step(0.1) -- past the flood guard
	goToClaw()
	toServer:FireServer("play", 1) -- and a claw go just paid for, at its grab
	Mock.step(0.3)
	toServer:FireServer("drop", { toy = 1, time = Mock.now })
	Mock.step(0.04)
	check(session().game and data().coins < 500, "a claw go is under way")
	before = { removed = data().pad.removed, value = parts(data()), coins = data().coins, wins = data().wins }
end, function()
	for _, kind in { "play", "buy" } do
		toServer:FireServer(kind, if kind == "play" then 1 else "magnet")
		Mock.step(0.2)
	end
	local sell = session() and session().plot.prompts.sell
	if sell then
		sell.Triggered:Fire(player)
	end
	swing()
end)
check(closed.MetaData.ActiveSession == nil, "shutdown lets the save go")
check(closed.Data.coins == before.coins and closed.Data.upgrades.magnet == 0, "nothing is bought, charged or sold once the server is closing")
check(closed.Data.wins == before.wins + 1 and #closed.Data.stash == 1, "the claw go that was under way saves its toy")
check(closed.Data.pad.removed == before.removed, "and no more comes off the toy")
check(math.abs(closed.Data.bagValue - before.value) < 1e-6, "with every part that was on the floor in the bag")

for _, warning in Mock.warnings do
	print("warning: " .. warning)
end
print(`OK: {passed} progress checks passed`)
