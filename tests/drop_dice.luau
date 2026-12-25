-- lune run tests/drop_dice   (from the game folder)
-- The dice at Toy Drop through the real client: every ordinary roll, the star specials and a DIVINE ROLL, watched
-- and skipped. The drop itself is in tests/drop_play.luau.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, shared = Arcade.check, Arcade.shared
local V, CF, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local Config, Drop, Economy = load("Config"), load("Drop"), load("Economy")
local Drift = load("Drift")
local K = Config.Drop
K.Aim, K.Longest = 5, 7 -- the two waits, shorter than in the game

local game = Arcade.start()
game.enter()
local last, player, plot = game.last, game.player, game.plot
local machine = plot:FindFirstChild("DropMachine")
local origin = machine:GetAttribute("Origin")
local camera = Mock.workspace.CurrentCamera
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local DropGame = Mock.require(Arcade.client:FindFirstChild("DropGame"))

local function standAt(model: any)
	game.goTo(model:FindFirstChild("PromptPoint", true).Position)
	camera.CFrame = CF.new(origin * V.new(0, 8, 20))
end
local function trigger(model: any, name: string)
	standAt(model)
	model:FindFirstChild("PromptPoint", true):FindFirstChild(name).Triggered:Fire(player)
	Mock.step(0.3)
end
local function press(key: string?)
	Mock.bound.ToyDrop("ToyDrop", Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode[key or "Space"] })
end
local function untilTrue(what: string, seconds: number, test: () -> any)
	local finish = Mock.now + seconds
	while not test() do
		assert(Mock.now < finish, "FAILED: waited too long for " .. what)
		Mock.step(1 / 60)
	end
end
local function open()
	table.clear(last)
	trigger(game.plot:FindFirstChild("CapsuleStand"), "DropOdds")
	check(last.openDrop, "the machine opens its menu")
	game.click("Play")
	Mock.step(0.3 + Config.Insert.Time)
end
local places = {}
for _, d in machine:GetDescendants() do
	if d:IsA("BasePart") then
		places[d] = d.CFrame
	end
end
local function restored(): boolean
	for part, at in places do
		if part.Parent and ((part.CFrame.Position - at.Position).Magnitude > 1e-3 or part.LocalTransparencyModifier == 1) then
			return false
		end
	end
	return player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16 and camera.CameraType == Enum.CameraType.Custom and not DropGame.playing()
end

-- one drop with these dice, from the chute to the room
local function play(cards: { any }, skip: boolean)
	session.data.pad, session.data.stash = nil, {}
	if session.pad then
		ToyPad.finish(session)
	end
	session.data.capsules, session.data.diceCount = 5, #cards
	Drift.roll = function()
		return table.clone(cards)
	end
	open()
	local held = #session.data.stash + (if session.pad then 1 else 0)
	press()
	Mock.step(0.3)
	local rolled = last.dropRolls
	check(#rolled.hits == #cards, "the server says when each die hits")
	if skip then
		press()
		Mock.step(0.1)
		check((DropGame.phase() == "cards") == (Drift.top(cards) == 9), "a press skips the dice, but never a DIVINE ROLL")
	end
	untilTrue("the fall after the dice", 24, function()
		return DropGame.phase() == "fall"
	end)
	check(not Mock.workspace:FindFirstChild("ClawDice"), "no dice are left over")
	local shown = game.texts()
	untilTrue("the win", 8, function()
		return last.result
	end)
	local _, lean, lit = Drop.deal(Economy, last.dropAim.cups, last.dropAim.lit, rolled.rolls.cards)
	local path = Drop.path(Economy, rolled.column, lean, rolled.rolls, table.create(Drop.Rows, 0))
	check(last.result.id == rolled.cups[Drop.cupAt(path[#path])].id, "the toy the server announced for that cup is won")
	check(last.result.pegs == Drop.touched(path, lit), "with the gold pegs the dice lit")
	check(#Mock.errors == 0, Mock.errors[1] or "")
	Mock.step(1)
	local came = #session.data.stash + (if session.pad then 1 else 0) - held
	untilTrue("the way back", 14, function()
		press()
		return not DropGame.playing()
	end)
	check(restored(), "everything is put back")
	Mock.step(0.5)
	return last.result, shown, came
end

local scramble = { id = "scramble", star = true, order = { 3, 4, 5, 6, 7, 1, 2 } }
local result, shown, came = play({ { id = "gust_left" }, { id = "shift", way = "right" }, { id = "pegs" }, { id = "nudge" }, { id = "star", star = true }, scramble,
	{ id = "trait", star = true, trait = "celestial" } }, false)
check(string.find(shown, "Celestial", 1, true), "every cup has the trait")
check(result.trait == "celestial" and came == 1, "and so has the one that is won")

local cards = { { id = "twin", star = true }, { id = "gust_right" }, { id = "jackpot" }, { id = "divine", trait = "galaxy" } }
result, shown, came = play(cards, true)
check(result.tier == Drift.Divine and result.trait == "galaxy" and result.size, "a DIVINE ROLL makes it Divine, with a trait and a size")
check(result.dice == 10 * Economy.Drift.divineValue, "worth what the dice say")
check(came == 2, `and its twin came along ({came})`)

Arcade.done("Toy Drop dice")
