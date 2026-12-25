-- The Arcade's stages: what they cost and give, saves, buying one on the server, and how a room changes on the
-- screen, watched and unwatched (docs/areas/arcade_looks.md).
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check, load = Arcade.check, Arcade.load
local Economy, Stages, Looks, Motion, Rules, Builds = load("Economy"), load("ArcadeStages"), load("ArcadeLooks"), load("ArcadeMotion"), load("Rules"), load("Builds")
Mock.require(Arcade.shared:FindFirstChild("Winter")).enabled = false -- the plain Classic Arcade; tests/winter_arcade has the snowy one

-- prices and bonuses ----------------------------------------------------------------------------------------
check(#Economy.Arcade.cost == Stages.Top - 1, "a price for every step")
for i = 2, #Economy.Arcade.cost do
	check(Economy.Arcade.cost[i] > Economy.Arcade.cost[i - 1] * 3, "each far dearer than the last")
end
for _, part in Stages.List do
	check(Economy.Arcade.gives[part.gives] and Stages.Gives[part.gives], `{part.id} gives something`)
	check(not part.after or Builds.get(part.after), `{part.id} belongs to a thing that exists`)
end
local data = Rules.newData()
check(Stages.of(data, "floor") == 1 and Stages.write(data) == "", "a new Arcade is Classic")
check(Rules.harder(data) == 1 and Rules.salesLift(data) == 1 and Stages.bonus(data, "crew") == 0, "and gives nothing")
local gear = Rules.gearCost(data, Economy, "claw", 0)
data.arcade = { floor = 3, smash = 5, bench = 5, collection = 2 }
check(math.abs(Rules.salesLift(data) - 1.02) < 1e-9, "two steps of the floor are 2% on every sale")
check(math.abs(Rules.harder(data) - 1.1) < 1e-9, "a Cosmic smash zone hits 10% harder")
check(Rules.gearCost(data, Economy, "claw", 0) == math.ceil(gear * 0.9), "gear is cheaper at a Cosmic workbench")
check(Rules.nextCost(data, Economy, "claw") == Rules.gearStep(data, Economy, "claw").cost(0), "the same price everywhere")
check(math.abs(Rules.toyBonus(data, Economy, {}) - 0.02) < 1e-9, "and the collection's bonus")
check(Stages.read(Stages.write(data)).smash == 5 and Stages.read("floor=9,nope=2,,x").floor == 5 and Stages.read("nope=2").nope == nil, "the room's attribute reads back")

-- saves
check(next(Rules.sanitize({ coins = 5 }, Economy).arcade) == nil, "a save from before has a Classic Arcade")
local kept = Rules.sanitize({ arcade = { floor = 4, walls = 99, roof = 0 / 0, beams = "x", signs = -3, later = 3, sell = 2.7 } }, Economy).arcade
check(kept.floor == 4 and kept.walls == 5 and kept.roof == nil and kept.beams == nil and kept.signs == nil and kept.sell == 2, "bad stages are put right")
check(kept.later == 3, "a part this build does not know stays")
data.arcade.floor = 3
data.tier, data.run = #Economy.ToyTiers, 1e15
if Rules.rebirth(data, Economy, function()
	return 1
end) then
	check(data.arcade.floor == 3, "the look stays through a rebirth")
end

-- how things move: every piece ends where it began to be drawn, and nothing flies off
local kinds = {}
for _, part in Stages.List do
	for stage = 1, Stages.Top do
		for _, piece in Looks.pieces(part.id, stage, function()
			return {}
		end, function()
			return true
		end) do
			if piece.move then
				kinds[piece.move] = true
				check((piece.move ~= "orbit" and piece.move ~= "turn") or piece.pivot, `{part.id}: what goes round has a middle`)
				local a, b = Motion.place(piece, 0).Position, Motion.place(piece, 7.3).Position
				check(piece.move == "orbit" or (a - b).Magnitude < 2, `{part.id} {stage}: {piece.move} stays put`)
				local color, clear = Motion.light(piece, 3.1)
				check(color and clear >= 0 and clear <= 1, "a light that can be drawn")
			end
			check(math.min(piece.size.X, piece.size.Y, piece.size.Z) >= 0.02, `{part.id} {stage}: no piece too thin to draw`)
		end
	end
end
check(kinds.chase and kinds.twinkle and kinds.sway and kinds.bob, "they do move")
check(Motion.grow(0) < 0.1 and math.abs(Motion.grow(1) - 1) < 1e-9 and Motion.grow(0.6) > 1, "a piece pops in past its size and settles")
check(Motion.when(0, 50) < Motion.when(25, 50) and Motion.when(50, 50) <= Motion.Spread.charge + Motion.Spread.across + 1e-9, "nearest first")

-- in the game ----------------------------------------------------------------------------------------------
local game = Arcade.start()
game.enter()
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[game.player]
local plot, saved = session.plot.model, session.data
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
local function stand()
	Mock.workspace.CurrentCamera.CFrame = session.plot.origin * roblox.CFrame.new(0, 14, 30)
end
stand()
Mock.step(2)
local function folder(): any
	local home = Mock.workspace:FindFirstChild("ArcadeLooks")
	return home and home:FindFirstChild(plot.Name)
end
check(folder() and #folder():GetChildren() > 30, "the rugs, lamps and pennants are there from the start")
local floor = plot.Shell:FindFirstChild("Floor")
local before = floor.Color
local classic = #folder():GetChildren()

saved.coins = 10
game.toServer:FireServer("upgradeArcade", "floor")
Mock.step(0.3)
check(Stages.of(saved, "floor") == 1 and saved.coins == 10, "not without the coins")
local offer = game.player:FindFirstChild("PlayerGui"):FindFirstChild("NoThanks", true) -- of the coins that would cover it (tests/deals)
if offer then
	offer.Activated:Fire()
end
for _, bad in { 7, "nope", {}, 0 / 0 } :: { any } do
	game.toServer:FireServer("upgradeArcade", bad)
end
saved.coins = 1e6
saved.built.shelves = nil
game.toServer:FireServer("upgradeArcade", "collection")
Mock.step(0.3)
check(Stages.of(saved, "collection") == 1, "nor for a thing that does not stand")
saved.built.shelves = true
local purse = saved.coins
game.toServer:FireServer("upgradeArcade", "floor")
Mock.step(0.2)
check(Stages.of(saved, "floor") == 2 and purse - saved.coins == Economy.Arcade.cost[1], "bought, for its price")
check(plot:GetAttribute("Stages") == "floor=2", "and the room says so")
stand()
Mock.step(0.3)
check(floor.Color ~= before or #folder():GetChildren() > classic, "the light sets off")
Mock.step(4)
local neon = #folder():GetChildren()
check(floor.Color ~= before and neon > classic, `a Neon floor: {neon} pieces, {classic} before`)

-- behind a window it waits
Hud.open("upgrades", { tab = "arcade" })
Mock.step(0.5)
local color = floor.Color
game.toServer:FireServer("upgradeArcade", "floor")
Mock.step(1.5)
check(Stages.of(saved, "floor") == 3 and floor.Color == color, "nothing changes behind the window")
Hud.closePanel()
Mock.step(4)
check(floor.Color ~= color, "and everything once it is closed")

-- every part at every stage, then far away and back
for stage = 2, 5 do
	for _, part in Stages.List do
		saved.arcade[part.id] = stage
	end
	session.dirty = true
	Mock.require(Arcade.server:FindFirstChild("Room")).refresh(session)
	stand()
	Mock.step(6)
	local n = #folder():GetChildren()
	print("stage", stage, n, "pieces")
	check(n < 2600, "not more than a phone can take")
end
Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.new(5000, 10, 0)
Mock.step(1)
check(folder() == nil, "no pieces far away")
stand()
Mock.step(2)
check(#folder():GetChildren() > 300, "and all of them back again")
check(plot:FindFirstChild("BlueprintTable"), "the Blueprint Table stands")

-- six players: a neighbor's room has its looks too, but a phone gets the pieces of the nearest one only
do
	local input = rawget(Mock.game:GetService("UserInputService"), "_props")
	local touch = input.TouchEnabled
	local Settings = Mock.require(Arcade.client:FindFirstChild("Settings"))
	Settings.set("particles", 1) -- off, as the suites have it, is the light way too
	local full = plot:GetAttribute("Stages")
	local all = {}
	for _, other in plot.Parent:GetChildren() do
		if string.match(other.Name, "^Plot%d+$") and other ~= plot then
			table.insert(all, { plot = other, built = other:GetAttribute("Built"), stages = other:GetAttribute("Stages") })
			other:SetAttribute("Built", plot:GetAttribute("Built"))
			other:SetAttribute("Stages", full)
		end
	end
	local function rooms(): (number, number)
		local count, pieces = 0, 0
		for _, one in Mock.workspace.ArcadeLooks:GetChildren() do
			count, pieces = count + 1, pieces + #one:GetChildren()
		end
		return count, pieces
	end
	local worst = { [true] = 0, [false] = 0 }
	for _, phone in { false, true } do
		input.TouchEnabled = phone
		for x = -132, 132, 66 do -- down the hall and between the rooms
			for _, z in { -100, 0, 100 } do
				Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.new(x, 14, z)
				Mock.step(2)
				worst[phone] = math.max(worst[phone], (if Mock.workspace:FindFirstChild("ArcadeLooks") then rooms() else 0))
			end
		end
	end
	print("rooms with pieces at once", worst[false], "on a computer,", worst[true], "on a phone")
	check(worst[false] == 2 and worst[true] == 1, "never all six")
	input.TouchEnabled = touch
	Settings.set("particles", 0)
	for _, one in all do
		one.plot:SetAttribute("Built", one.built)
		one.plot:SetAttribute("Stages", one.stages)
	end
	stand()
	Mock.step(2)
end

-- pictures for the menu
local View = Mock.require(Arcade.client:FindFirstChild("ArcadeView"))
for _, part in Stages.List do
	for stage = 1, Stages.Top do
		local n = #View.bits({ area = part.id, stage = stage })
		check(n > 3 and n < 1700, `{part.id} {stage} has a picture, of {n} parts`)
	end
end
-- the room goes back when its owner leaves
session.plot.model:SetAttribute("Stages", nil)
session.plot.model:SetAttribute("Owner", nil)
Mock.step(1)
check(floor.Color == before, "a free room is as it was built")
Arcade.done("Arcade stage")
