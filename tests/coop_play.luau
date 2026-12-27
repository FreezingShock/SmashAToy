-- lune run tests/coop_play
-- Helping in somebody's Arcade with the whole client running: the click goes for their toy, the health
-- bar shows it, and walking home gives back your own.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Tools, Rules = load("Tools"), load("Rules")

local function save(id: number, toy: string)
	saves.put(id, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, won = {}, upgrades = {}, tools = { blaster = true, drill = true },
		pad = { id = toy, mult = 1, removed = 0 } },
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
end
save(Arcade.USER, "burger_frog")
save(7, "world_tree")
local game = Arcade.start()
game.enter()
local function client(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local React, Coop, Hud = client("React"), client("Coop"), client("Hud")

-- the owner, away in the hall
local host = Mock.Instance.new("Player")
rawget(host, "_props").UserId = 7
host.Name, host.DisplayName = "Mia", "Mia"
Mock.Instance.new("PlayerGui", host)
Mock.Instance.new("Backpack", host)
local body = Mock.Instance.new("Model", Mock.workspace)
Mock.Instance.new("Part", body).Name = "HumanoidRootPart"
Mock.Instance.new("Humanoid", body)
body.HumanoidRootPart.CFrame = CF.new(0, 3, 0)
host.Character = body
host.Parent = game.players
game.players.PlayerAdded:Fire(host)
Mock.step(1)
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local mia, me = Sessions.all[host], Sessions.all[game.player]
check(mia and me, "both are playing")
body.HumanoidRootPart.CFrame = CF.new(0, 3, 0)

local function shownToy(): string
	for _, d in game.gui:GetDescendants() do
		if d.Name == "ToyName" then
			return d.Text
		end
	end
	return ""
end
local home, away = me.plot.padPosition, mia.plot.padPosition
game.rootPart.CFrame = CF.new(home + V.new(0, 3, 17))
Mock.step(1)
check(React.toy().Name == "burger_frog" and Coop.owner() == Arcade.USER, "at home the player's own toy is the one to hit")
local own = shownToy()

game.rootPart.CFrame = CF.new(away + V.new(0, 3, 17))
Mock.step(1.5)
check(React.toy().Name == "world_tree" and Coop.owner() == 7, "in Mia's Arcade it is hers")
check(shownToy() ~= own and shownToy() == mia.pad.toy.name, `the health bar shows it, got "{shownToy()}"`)
check(Hud.nearPad(), "and counts them as standing by it")

mia.unseen = true
Mock.step(0.3)
check(Coop.visit() and not Coop.visit().toy, "a toy she just won and has not seen yet stays a surprise")
mia.unseen = false
Mock.step(0.3)
check(Coop.visit().toy and shownToy() == mia.pad.toy.name, "until she has")

local function attack(id: string)
	game.humanoid:UnequipTools()
	local tool = game.backpack:FindFirstChild(Tools.get(id).name) or game.character:FindFirstChild(Tools.get(id).name)
	check(tool, "the player owns the " .. id)
	tool.Parent = game.character
	Mock.step(0.6)
	tool.Activated:Fire()
	Mock.step(1)
	tool.Deactivated:Fire()
	Mock.step(1.5)
end
local mine = me.pad.grid.count
for _, id in { "hammer", "drill", "blaster" } do
	local left = mia.pad.grid.count
	attack(id)
	check(mia.pad.grid.count < left, `the {id} breaks Mia's toy`)
end
check(me.pad.grid.count == mine, "and not their own")

game.rootPart.CFrame = CF.new(home + V.new(0, 3, 17))
Mock.step(1.5)
check(Coop.owner() == Arcade.USER and shownToy() == own, "home again, the bar is their own toy's")
attack("hammer")
check(me.pad == nil or me.pad.grid.count < mine, "which can be smashed as before")
check(#Mock.errors == 0, "no errors: " .. table.concat(Mock.errors, " | "))

Arcade.done("co-op play")
