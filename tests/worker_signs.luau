-- Leveling workers up where they are: the staged sign over each zone, the upgrade card in reach of it, the
-- small tag over a walking worker, and the little figure that says whose zone it is.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load
local Economy, Workers = load("Economy"), load("Workers")

local game = Arcade.start()
game.enter()
local player, rejoin, plot = game.player, game.rejoin, game.plot
local prompts = Mock.game:GetService("ProximityPromptService")
local keyboard = roblox.Enum.ProximityPromptInputType.Keyboard

local function session(): any
	return Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
end

local function record(kind: string): any
	return { kind = kind, name = kind, level = 1, stars = 1, look = 1 }
end

rejoin(function(data)
	data.coins, data.tier, data.pad, data.stash, data.vault = 0, 3, nil, {}, {}
	data.workers, data.crew, data.starter = { t1 = record("basher"), t2 = record("ninja") }, { "t1", "t2" }, true
	data.tickets, data.capsules, data.fuses, data.bagVoxels, data.bagValue = 0, 0, 0, 0, 0
end)
Mock.require(Arcade.server:FindFirstChild("World")).furnishAll()
plot = session().plot.model

local function zone(i: number): any
	return plot.Stations:FindFirstChild("Station" .. i)
end
local function rich(coins: number)
	session().data.coins = coins
	session().dirty = true
	Mock.step(1)
end
local function goTo(at: any)
	game.goTo(at)
	Mock.step(1)
end
local function find(name: string): { any }
	local out = {}
	for _, d in Mock.game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do
		if d.Name == name then
			table.insert(out, d)
		end
	end
	return out
end
local function part(root: any, name: string): any
	return root:FindFirstChild(name, true)
end

check(zone(1).PromptPoint.WorkerUpgrade.Enabled and zone(2).PromptPoint.WorkerUpgrade.Enabled, "a zone with a worker has its prompt on")
check(not zone(3).PromptPoint.WorkerUpgrade.Enabled, "and an empty one does not")

local at = zone(1).PromptPoint.Position
goTo(at + V.new(0, 3, 40))
check(#find("WorkerSign") == 2, "one sign over each zone with a worker")
local function sign(): any
	for _, gui in find("WorkerSign") do
		if gui.Adornee == zone(1).PromptPoint then
			return gui
		end
	end
	return nil
end
check(sign().Enabled and part(sign(), "Badge").Visible and not part(sign(), "Plate").Visible, "from far it is a badge")
check(part(sign(), "Level").Text == "LV 1", "with the level")
goTo(at + V.new(0, 3, 16))
check(part(sign(), "Plate").Visible and not part(sign(), "Badge").Visible, "closer it is a plate")
check(part(sign(), "Step").Text == "LV 1 → 2" and part(sign(), "Name").Text == "BASHER", "with the name and the level now and next")
local plates = 0
for _, gui in find("WorkerSign") do
	plates += if part(gui, "Plate").Visible then 1 else 0
end
check(plates == 1, "only the nearest zone says more than its badge")

local statues = {}
for _, d in Mock.workspace:GetDescendants() do
	if d.Name == "WorkerStatue" then
		table.insert(statues, d)
	end
end
check(#statues == 2, "a figure of each worker stands in its zone")

-- in reach, the upgrade card takes over and levels them up
local price = Workers.cost("basher", 1)
rich(price)
goTo(at + V.new(0, 3, 3))
prompts.PromptShown:Fire(zone(1).PromptPoint.WorkerUpgrade, keyboard)
Mock.step(0.8)
local card = game.gui:FindFirstChild("UpgradeCard", true)
check(card ~= nil, "the card opens in reach")
check(not sign().Enabled, "and the sign has gone into it")
card:FindFirstChild("Buy", true).Activated:Fire()
Mock.step(0.5)
check(session().data.workers.t1.level == 2 and session().data.coins == 0, "its button levels the worker up for the price")
prompts.PromptHidden:Fire(zone(1).PromptPoint.WorkerUpgrade)
Mock.step(0.6)
check(sign().Enabled, "walking off brings the sign back")

-- a walking worker's tag: put the player beside one that is away from its zone
rich(1e9)
local WorkerView = Mock.require(Arcade.client:FindFirstChild("WorkerView"))
local tagged = false
for _ = 1, 600 do
	Mock.step(0.25)
	for i, uid in { "t1", "t2" } do
		local model = WorkerView.model(session().data and session().plot.index, uid)
		local root = model and model.PrimaryPart
		local home = zone(i).PromptPoint.Position
		if root and (V.new(root.Position.X - home.X, 0, root.Position.Z - home.Z)).Magnitude > 8 then
			game.goTo(root.Position + V.new(3, 0, 0))
			Mock.step(0.05)
			tagged = #find("WorkerTag") == 1
			if tagged then
				break
			end
		end
	end
	if tagged then
		break
	end
end
check(tagged, "a worker walking about shows its tag to someone beside it")
if tagged then
	local tag = find("WorkerTag")[1]
	local prompt = tag.Adornee:FindFirstChild("WorkerTag")
	local uid = prompt:GetAttribute("OwnTag")
	local level = session().data.workers[uid].level
	local worker = session().data.workers[uid]
	check(part(tag, "Step").Text == `{string.upper(worker.name)}  LV {level} → {level + 1}`, "its name, the level now and next")
	local plate = tag.Adornee.Parent.Head.WorkerPlate
	check(plate.MaxDistance < 1, "its overhead name steps aside")
	prompts.PromptTriggered:Fire(prompt)
	Mock.step(0.3)
	check(session().data.workers[uid].level == level + 1, "its key levels them up")
	goTo(at + V.new(200, 0, 0))
	Mock.step(0.3)
	game.goTo(at + V.new(0, 3, 16))
	Mock.step(1)
	local model = WorkerView.model(session().plot.index, uid)
	local said = model and model.Head.WorkerPlate
	check(said and said.MaxDistance > 1, "and its name is back")
	check(said and said:FindFirstChildOfClass("TextLabel").Text == `{worker.name}  Lv {level + 1}`, "saying the new level")
end
goTo(at + V.new(200, 0, 0))
check(#find("WorkerTag") == 0, "nothing follows you across the hall")

Arcade.done("worker_signs")
