-- lune run tests/cannon_dice   (from the game folder)
-- The dice at the Toy Cannon through the real client: every ordinary roll, the star specials, a rank up and a
-- Vault Buster. The round itself is in tests/cannon_play.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Cannon, Config, Economy = load("Cannon"), load("Config"), load("Economy")
local K, RULES = Config.Cannon, Economy.Cannon
K.Aim = 5 -- shorter than in the game

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local camera = Mock.workspace.CurrentCamera
local function serverModule(name: string)
	return Mock.require(Arcade.server:FindFirstChild(name))
end
local ToyPad = serverModule("ToyPad")
local session = serverModule("Sessions").all[player]
local data = session.data
local CannonGame = Mock.require(Arcade.client:FindFirstChild("CannonGame"))
data.tier, data.cannonTier, data.cannonStage, data.fuses = 6, 5, 2, 5
serverModule("CannonGame").stock(session)
session.dirty = true
Mock.step(0.3)
local machine = plot:FindFirstChild("CannonMachine")
local origin = machine:GetAttribute("Origin")

local function hold(key: string?)
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function letGo(key: string?)
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.End, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function untilTrue(what: string, seconds: number, test: () -> any)
	local finish = Mock.now + seconds
	while not test() do
		assert(Mock.now < finish, "FAILED: waited too long for " .. what)
		Mock.step(1 / 60)
	end
end
-- on to the first ball
local function dice()
	check(CannonGame.phase() == "dice" and last.cannonRolls, "the dice roll before the first ball")
	Mock.step(K.Skip + 0.05)
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.Space })
	Mock.bound.ToyCannon("ToyCannon", Enum.UserInputState.End, { KeyCode = Enum.KeyCode.Space })
	Mock.step(0.05)
	check(CannonGame.phase() == "aim", "a press skips them")
end
local function open(watch: boolean?)
	table.clear(last)
	local point = game.plot:FindFirstChild("CannonMachine"):FindFirstChild("PromptPoint")
	game.goTo(point.Position)
	camera.CFrame = CF.new(origin * V.new(0, 8, 14))
	point:FindFirstChild("CannonOdds").Triggered:Fire(player)
	Mock.step(0.3)
	check(last.openCannon, "the machine opens its menu")
	game.click("Play")
	Mock.step(0.3 + Config.Insert.Time)
	if not watch then
		dice()
	end
end
-- no wind, so the shots below can be worked out for straight ahead
Cannon.winds = function(rules)
	return table.create(rules.Cannon.balls, 0)
end
-- and dice that do nothing, unless a test asks for some
local Drift = load("Drift")
local asked: { any } = { { id = "none" }, { id = "none" }, { id = "none" } }
Drift.roll = function()
	return table.clone(asked)
end
-- holds until letting go now, straight ahead, would do what `test` wants
local function shoot(what: string, test: (Cannon.Flight) -> boolean)
	local aim = last.cannonAim
	hold()
	local began = Mock.now
	untilTrue(what, 4, function()
		local held = Mock.now - began
		if held < K.Tap + 0.02 then
			return false
		end
		local rolled = session.game.rolled
		local shot = { yaw = 0, power = Cannon.power(rolled.rules, held), at = Mock.now - aim.start }
		return test(Cannon.fly(rolled.rules, rolled.toys, shot, rolled.winds[session.game.ball]))
	end)
	letGo()
end
local function miss(flight): boolean
	return flight.hit == nil
end
local function hit(flight): boolean
	return flight.hit ~= nil
end
local places = {} -- of the parts the game moves; the crown turns by itself
for _, name in { "Barrel", "Ring", "Bumper", "Doors" } do
	for _, d in machine:FindFirstChild(name):GetDescendants() do
		if d:IsA("BasePart") then
			places[d] = d.CFrame
		end
	end
end
local function restored(): boolean
	for part, at in places do
		if part.Parent and (part.CFrame.Position - at.Position).Magnitude > 1e-3 then
			return false
		end
	end
	return player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16 and camera.CameraType == Enum.CameraType.Custom and not CannonGame.playing()
end

-- what the dice do to the machine, all of it, and two rare rolls
local size = #session.range.toys
for turn, cards in {
	{ { id = "gust_left" }, { id = "fuse" }, { id = "bigball" }, { id = "slow" }, { id = "extra" }, { id = "scramble", star = true, order = {} }, { id = "trait", star = true, trait = "celestial" } },
	{ { id = "twin", star = true }, { id = "gust_right" }, { id = "rankup" }, { id = "vault" } },
} :: { { any } } do
	for i = 1, if cards[6] then size else 0 do
		cards[6].order[i] = i % size + 1
	end
	asked = cards
	data.diceCount = #cards
	data.pad, data.stash, data.fuses = nil, {}, 3
	if session.pad then
		ToyPad.finish(session)
	end
	session.dirty = true
	Mock.step(0.3)
	open(true)
	local line = #data.stash + (if session.pad then 1 else 0)
	untilTrue("the first ball after the dice", 16, function()
		return CannonGame.phase() == "aim"
	end)
	check(not Mock.workspace:FindFirstChild("ClawDice"), "no dice are left over")
	Mock.step(0.8)
	local rolled = session.game.rolled
	if turn == 1 then
		check(rolled.rules.Cannon.balls == RULES.balls + 1, "one more ball")
		check(player:FindFirstChild("PlayerGui"):FindFirstChild("Ball4", true), "and it is on the screen")
	else
		check(rolled.toys[1].was and rolled.toys[1].rarity == rolled.toys[1].was + 1, "every toy goes up a rarity")
	end
	shoot("a hit", hit)
	untilTrue("the win", 4, function()
		return last.result
	end)
	check(not last.result.missed, "the server saw the same hit")
	if turn == 1 then
		check(last.result.trait == "celestial", "with the trait the stars gave")
	else
		check(last.result.dice == 100, "a hundred times the worth")
		check(#data.stash + (if session.pad then 1 else 0) >= line + 2, "and its twin came along")
	end
	check(#Mock.errors == 0, Mock.errors[1] or "")
	untilTrue("the end", 16, function()
		if CannonGame.playing() then
			hold()
		end
		return not CannonGame.playing()
	end)
	check(restored(), "everything is put back after the dice")
	Mock.step(0.5)
end
Arcade.done("Toy Cannon dice")
