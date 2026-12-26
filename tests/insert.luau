-- lune run tests/insert            (from the game folder)
-- What a play costs going into the machine (client/Insert): the openings on every machine, then a ticket, a
-- coin, a capsule and a fuse played through the real client, watched, skipped and called off.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local check, shared, client = Arcade.check, Arcade.shared, Arcade.client
local V, CF = roblox.Vector3, roblox.CFrame

local models = shared:FindFirstChild("Models")
local Config, Economy = Mock.require(shared:FindFirstChild("Config")), Mock.require(shared:FindFirstChild("Economy"))
local Intake = Mock.require(models:FindFirstChild("Intake"))
local T = Config.Insert
check(T.Time < 1, "the whole insert takes less than a second")

-- the openings: there at every rarity and stage, with nothing in front of them ----------------------------------
local function near(a, b, far: number): boolean
	return (a - b).Magnitude < far
end
local function covered(parts: { any }, at): string?
	for _, part in parts do
		local rot = part.rot or { 0, 0, 0 }
		local place = CF.new(part.pos[1], part.pos[2], part.pos[3]) * CF.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		local p = place:PointToObjectSpace(at)
		if math.abs(p.X) < part.size[1] / 2 and math.abs(p.Y) < part.size[2] / 2 and math.abs(p.Z) < part.size[3] / 2 and (part.transparency or 0) < 0.9 then
			return part.name
		end
	end
	return nil
end
for _, case in
	{
		{ "ClawMachines", "ticket", "ReaderSlot", Intake.Reader, 1 },
		{ "ClawMachines", "coin", "CoinSlot", Intake.Coin, 1 },
		{ "DropMachines", "capsule", "TubeMouth", Intake.Tube, 1 },
		{ "CannonMachines", "fuse", "FuseHole", Intake.Breech, 5 },
	} :: { { any } }
do
	local Machines = Mock.require(models:FindFirstChild(case[1]))
	local way = Intake.Ways[case[2]]
	for i, rarity in Mock.require(shared:FindFirstChild("Rarity")).Order do
		for stage = 1, if i >= case[5] then 3 else 0 do
			local parts, found = Machines.parts(rarity, stage), false
			for _, part in parts do
				found = found or part.name == case[3] and near(V.new(part.pos[1], part.pos[2], part.pos[3]), case[4], 0.35)
			end
			check(found, `the {rarity} {stage} machine has its {case[3]}`)
			for step = 0, 4 do
				-- from a bit further out than it waits, to just before the opening
				local out = way.at.Position - way.push.Unit * 0.5
				local at = out:Lerp(way.mouth - way.push.Unit * 0.15, step / 4)
				local by = covered(parts, at)
				check(not by, `{by} is in the way of the {case[2]} on {rarity} {stage}`)
			end
		end
	end
end

-- played ----------------------------------------------------------------------------------------------------------
Arcade.tickets = true
local game = Arcade.start()
game.enter()
local player, plot, last = game.player, game.plot, game.last
local claw = ClawPlayer.new(player, plot)
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local data = session.data
local Plays = Mock.require(client:FindFirstChild("Plays"))
local ToyMachines = Mock.require(Arcade.shared:FindFirstChild("ToyMachines"))
local games = {}
for _, name in { "ClawGame", "DropGame", "CannonGame" } do
	games[name] = Mock.require(client:FindFirstChild(name))
end
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
data.tier, data.cannonTier, data.cannonStage, data.fuses, data.coins = 6, 5, 2, 5, 1e6
Mock.require(Arcade.server:FindFirstChild("CannonGame")).stock(session)
session.dirty = true
Mock.step(0.5)

local function flying(): any
	return Mock.workspace:FindFirstChild("Inserting")
end
-- asks the server for a play, standing at the machine `id`, and stops as soon as the thing is on its way
local function begin(id: string, message: string, payload: any?)
	table.clear(last)
	game.goTo(plot:FindFirstChild(ToyMachines.get(id).machine):FindFirstChild("PromptPoint", true).Position)
	Mock.step(0.2)
	game.toServer:FireServer(message, payload)
	for _ = 1, 30 do
		Mock.step(1 / 60)
		if games.ClawGame.playing() then -- any of the three
			return
		end
	end
	error("the server took no payment for " .. message)
end
local function middle(model: any)
	local parts = model:GetChildren()
	return parts[1].Position
end
local function cleared(what: string)
	Mock.step(T.Glow + 0.1)
	check(flying() == nil and Mock.workspace:FindFirstChild("IntakeGlow") == nil, what .. ": nothing is left lying about")
end
local machineOf = { ClawGame = "ClawMachine", DropGame = "DropMachine", CannonGame = "CannonMachine" }
local begins = { ticket = "aim", coin = "aim", capsule = "chute", fuse = "dice" }

local function watch(kind: string, id: string, name: string, message: string, payload: any?)
	local way, played = Intake.Ways[kind], games[name]
	local origin = plot:FindFirstChild(machineOf[name]):GetAttribute("Origin")
	begin(id, message, payload)
	check(played.phase() == "insert" and flying(), `the {kind} is on its way`)
	local from = middle(flying())
	check(near(from, origin * Intake.Floats[id], 3) and Plays.shown(id) == nil, `the {kind} that floated there leaves`)
	check(player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "the player stands still")
	Mock.step(T.Fly)
	check(near(middle(flying()), origin * way.at.Position, 0.6), `the {kind} comes to its opening`)
	Mock.step(T.Time - T.Fly)
	check(played.phase() == begins[kind], `then the game is on (it is {played.phase()})`)
	check(Mock.workspace:FindFirstChild("IntakeGlow"), "on a machine that is still lit")
	return origin
end
local function callOff(name: string)
	Mock.require(Arcade.server:FindFirstChild("DropGame")).leave(session)
	Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient"):FireClient(player, "cancel")
	Mock.step(0.1)
	check(not games[name].playing(), "the game is called off")
end

local tickets = data.tickets
watch("ticket", "claw", "ClawGame", "play", 6)
check(data.tickets == tickets and last.aim.item == "ticket", "the ticket goes in, and is not spent before the grab")
check(claw.last.aim.deadline - Mock.now > Economy.Qte.aimTime - 0.2, "the insert takes nothing off the clock")
callOff("ClawGame")
check(data.tickets == tickets, "and comes back when the game is called off")
cleared("a ticket")

-- called off on the way
begin("claw", "play", 6)
callOff("ClawGame")
check(data.tickets == tickets and Plays.shown("claw") == "ticket", "called off on the way: the ticket floats at the machine again")
cleared("called off")

-- a new player's first play is never skipped (client/ClawGame)
begin("claw", "play", 6)
Mock.step(T.Skip)
claw:press()
check(games.ClawGame.phase() == "insert" and flying(), "a press on a first play skips nothing")
callOff("ClawGame")
cleared("first play")
data.grabs = 1

-- a press skips it, and does nothing else
begin("claw", "play", 6)
Mock.step(T.Skip)
claw:press()
check(games.ClawGame.phase() == "aim" and not flying(), "a press goes straight to the game")
Mock.step(0.3)
check(not last.drift and games.ClawGame.phase() == "aim", "and does not let the claw go")
callOff("ClawGame")
cleared("skipped")

-- the server let go by itself while the screen stood still
begin("claw", "play", 6)
Mock.require(Arcade.server:FindFirstChild("ClawGame")).drop(session, { toy = 6, time = Mock.now })
Mock.step(0.1)
check(games.ClawGame.phase() == "drift" and not flying(), "the game goes along with a server that did not wait")
callOff("ClawGame")
cleared("overtaken")
Mock.step(20)

-- the last ticket, then coins
data.tickets, session.dirty = 1, true
Mock.step(0.3)
begin("claw", "play", 6)
check(flying() and data.tickets == 1, "the last ticket goes in too")
Mock.step(1)
callOff("ClawGame")
data.tickets, session.dirty = 0, true
Mock.step(0.5)
check(Plays.shown("claw") == "coin", "without tickets a coin floats there")
watch("coin", "claw", "ClawGame", "play", 6)
check(last.aim.item == "coin" and last.aim.fee > 0, "a play without tickets costs coins")
callOff("ClawGame")
cleared("a coin")

local capsules = data.capsules
watch("capsule", "drop", "DropGame", "dropPlay")
check(data.capsules == capsules - 1, "one capsule is paid")
check(not flying(), "the capsule is in the machine")
callOff("DropGame")
cleared("a capsule")

ToyPad.finish(session)
Mock.step(1)
watch("fuse", "cannon", "CannonGame", "cannonPlay")
check(data.fuses == 4, "one fuse is paid")
check(flying(), "the fuse stays in the breech")
callOff("CannonGame")
cleared("a fuse")

-- a press on PLAY shows at once, before the server has answered, and comes down again if no play follows
local service = Mock.game:GetService("ProximityPromptService")
ToyPad.finish(session)
data.tickets, session.dirty = 3, true
Mock.step(2)
for _, entry in ToyMachines.List do
	local point = plot:FindFirstChild(entry.machine):FindFirstChild("PromptPoint", true)
	local name = string.sub(entry.machine, 1, -8)
	local floats = plot:FindFirstChild(entry.machine):GetAttribute("Origin") * Intake.Floats[entry.id]
	check(Plays.at(entry.id).Position.Y < floats.Y + 0.2, `nothing hops at the {entry.id} yet`)
	service.PromptTriggered:Fire(point:FindFirstChild(name .. "Odds"), player)
	Mock.step(0.15)
	check(Plays.at(entry.id).Position.Y < floats.Y + 0.2, "ODDS moves nothing")
	local _, _, model = Plays.shown(entry.id)
	service.PromptTriggered:Fire(point:FindFirstChild(name), player)
	Mock.step(0.15)
	check(Plays.at(entry.id).Position.Y > floats.Y + 0.5, `the {entry.one} hops at the press`)
	if entry.id == "claw" then
		begin("claw", "play", 6)
		check(flying() == model, "and the very one that hopped goes in")
		callOff("ClawGame")
	else
		Mock.step(1.5)
		check(Plays.at(entry.id).Position.Y < floats.Y + 0.2 and select(3, Plays.shown(entry.id)) == model, "without an answer it comes down again")
	end
end

-- less motion: no flight at all
Mock.require(client:FindFirstChild("Anim")).setReducedMotion(true)
begin("drop", "dropPlay")
check(games.DropGame.phase() == "chute" and not flying(), "with less motion the game starts right away")
callOff("DropGame")

-- a death destroys every gui in PlayerGui that resets on spawn, and the count's board must not be one
do
	local boards = 0
	for _, gui in game.gui:GetChildren() do
		if gui.Name == "PlaysLeft" then
			boards += 1
			check(gui.ResetOnSpawn == false, "the count stays through a death")
		end
	end
	check(boards > 0, "a machine says how many plays are left")
end

Arcade.done("insert")
