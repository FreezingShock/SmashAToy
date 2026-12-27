-- lune run tests/claw_safe            (from the game folder)
-- Two things a claw play may never do: begin without its machine in sight, and lose a toy that was already won.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local check = Arcade.check

local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
Economy.Start.built = Mock.newPlayer.built -- the suites' player has everything; this one starts empty
Economy.Start.coins = 1000
local Builds = Mock.require(Arcade.shared:FindFirstChild("Builds"))

local game = Arcade.start()
local plot, player = game.plot, game.player
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local Claw = Mock.require(Arcade.server:FindFirstChild("ClawGame"))
local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
game.enter()
Mock.step(6)
local session = Sessions.all[player]
local claws = ClawPlayer.new(player, plot)

-- parts of the machine that should be seen and are not
local function missing(): (number, number)
	local off, all = 0, 0
	for _, d in plot.ClawMachine:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 and not d:FindFirstAncestor("Top") and not d:FindFirstAncestor("Front") then
			all += 1
			off += if d.LocalTransparencyModifier >= 1 then 1 else 0
		end
	end
	return off, all
end
local function beside()
	game.goTo(plot.ClawMachine:FindFirstChild("PromptPoint", true).Position + roblox.Vector3.new(0, 2, 0))
	Mock.step(0.1)
end
local function begin()
	claws.last, claws.picked = {}, nil
	game.toServer:FireServer("play", 1)
	Mock.step(0.2)
	check(session.game and claws:playing(), "the play is on")
end
local function die()
	player.Character:FindFirstChildOfClass("Humanoid").Died:Fire()
	Mock.step(0.3)
end

-- a brand-new player -----------------------------------------------------------------------------------
beside()
game.toServer:FireServer("play", 1)
Mock.step(0.3)
check(not session.game, "no play before the machine is bought")
local off, all = missing()
check(all > 20 and off == all, "it is not there yet")

local at = Builds.get("claw").at
game.goTo((session.plot.origin * roblox.CFrame.new(at[1], 1, at[2])).Position)
Mock.step(0.5)
check(session.data.built.claw and not Unbuilt.stands(plot, "claw"), "bought, and its show is on the way")
beside()
begin()
for _ = 1, 40 do
	off = missing()
	check(off == 0, `the first play has the whole machine in sight, {off} parts missing`)
	Mock.step(0.1)
end
local flying = 0
for _, d in Mock.workspace.BuildButtons:GetChildren() do
	flying += if d.Name == "Piece" then 1 else 0
end
check(flying < 120, `no building blocks fly through the picture, {flying}`)
Claw.back(session)
Mock.step(0.5)
off = missing()
check(off == 0, "and it stays when the play is left")

-- the machine's eyes turn to stars on a win, also when the show is cut short (a Studio test
-- with cutscenes skipped does that) ------
local function stars(): number
	local star = plot.ClawMachine:FindFirstChild("JoyStar", true)
	return plot.ClawMachine:GetAttribute("Origin"):PointToObjectSpace(star.Position).Z
end
local cut = false
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind)
	if cut and kind == "result" then
		Mock.require(Arcade.client:FindFirstChild("ClawGame")).leave() -- before the show gets another frame, as Roblox does it
	end
end)
for _, now in { false, true } do
	cut = now
	session.data.pad, session.data.stash = nil, {}
	if session.pad then
		ToyPad.finish(session)
	end
	beside()
	begin()
	Mock.step(1.5)
	local hidden, out = stars(), 0
	claws:press()
	for _ = 1, 150 do
		Mock.step(0.1)
		out = math.max(out, stars() - hidden)
	end
	check(claws.last.result ~= nil and not claws:playing(), "the toy is won and the machine is left")
	check(out > 1, `stars in its eyes, show {if cut then "cut short" else "seen"}`)
	Mock.step(12)
	check(math.abs(stars() - hidden) < 0.01, "and they go again")
end
cut = false

-- called off before GRAB, a play costs nothing and wins nothing
session.data.coins = 5000
local wins = session.data.wins
begin()
die()
check(not session.game and session.data.wins == wins and session.data.coins == 5000, "a pick called off is free")

-- dying or leaving after GRAB: the light has chosen, so the toy is theirs ----------------------------------
for _, way in { "die", "leave" } do
	session.data.pad, session.data.stash = nil, {}
	if session.pad then
		ToyPad.finish(session)
	end
	beside()
	begin()
	Mock.step(1.5)
	claws:press()
	Mock.step(0.5)
	check(session.game and session.game.phase == "drift", "the dice run")
	local due = claws.pit.toys[claws.last.drift.lit].id
	wins = session.data.wins
	local paid = session.data.coins
	if way == "die" then
		die()
		check(not claws:playing(), "the picture is given back")
	else
		game.rejoin()
		session = Sessions.all[player]
	end
	check(session.data.wins == wins + 1 and not session.game, `{way}: the toy counts as won`)
	check(session.data.pad and session.data.pad.id == due, `{way}: and it is on the pad`)
	check(session.data.coins >= paid and session.data.coins <= paid + 5000, `{way}: nothing more is taken`)
	if way == "die" then
		Mock.step(4)
		check(not session.unseen, "die: and it can be smashed")
	end
end

Arcade.done("safe claw play")
