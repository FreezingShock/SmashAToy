-- The analytics funnels: what each step waits for, and that the game sends them in order, once.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local Rules = load("Rules")
local FunnelSteps = load("FunnelSteps")

-- the dashboard holds ten funnels, the onboarding and the shop among them
check(#FunnelSteps.Milestones + 2 == 10, "ten funnels")
local names = {}
for _, funnel in { FunnelSteps.Onboarding, table.unpack(FunnelSteps.Milestones) } do
	check(not names[funnel.name], "funnel names are their own: " .. funnel.name)
	names[funnel.name] = true
	check(#funnel.steps >= 4, funnel.name .. " has stages")
	local fresh, marks = Rules.newData(), {}
	check(funnel.steps[1].done(fresh, marks), funnel.name .. " starts with everyone")
	check(not funnel.steps[2].done(fresh, marks), funnel.name .. ": a new player is no further")
	for _, step in funnel.steps do
		check(#step.name <= 30, "short enough to read: " .. step.name)
	end
end

-- everything reached: every step of every funnel answers yes
local full = Rules.newData()
full.tier, full.clawStage, full.rebirths, full.earned, full.playSeconds = 7, 3, 5, 1e8, 1e5
full.drops, full.cannonTier, full.cannons, full.workerRolls, full.grabs, full.sold = 99, 3, 99, 9, 99, true
full.crew = { "w1", "w2", "w3", "w4" }
full.workers = { w1 = { level = 5 } }
for i = 1, 60 do
	full.won["toy" .. i] = 1
end
for i = 1, 14 do
	full.tools["tool" .. i] = true
end
for _, funnel in { FunnelSteps.Onboarding, table.unpack(FunnelSteps.Milestones) } do
	for _, step in funnel.steps do
		check(step.done(full, { played = true, hit = true, broken = 2 }), `{funnel.name}: {step.name} can be reached`)
	end
end

-- in the game
local game = Arcade.start()
local function sent(funnel: string): { any }
	local out = {}
	for _, event in Mock.funnels do
		if event.funnel == funnel then
			table.insert(out, event)
		end
	end
	return out
end

Mock.step(2)
check(#sent("Onboarding") == 1 and sent("Onboarding")[1].name == "Joined", "a new player enters the onboarding")
for _, funnel in FunnelSteps.Milestones do
	check(#sent(funnel.name) == 1, "and each funnel once: " .. funnel.name)
end

game.buttonNamed("^ PLAY$").Activated:Fire()
Mock.step(3)
check(#sent("Onboarding") == 2 and sent("Onboarding")[2].name == "Pressed PLAY", "PLAY is counted")

game.smashAll()
Mock.step(3)
local at = sent("Onboarding")
check(#at == 4 and at[3].name == "Hit a toy" and at[4].name == "Broke first toy", "the first toy, hit and broken")
game.collectAll()

-- collecting them sells them; then the claw, and the second toy
game.play(1, false)
Mock.step(3)
at = sent("Onboarding")
check(at[5] and at[5].name == "Sold parts" and at[6] and at[6].name == "Played the claw", "sold and played, in order")
game.smashAll()
Mock.step(3)
check(sent("Onboarding")[7].name == "Broke second toy", "the second toy")
for index, event in sent("Onboarding") do
	check(event.step == index, "steps go out in order, once")
end

-- the shop: each visit is its own, and only its own steps are taken
game.toServer:FireServer("shopSeen", "open")
game.toServer:FireServer("shopSeen", "item")
game.toServer:FireServer("shopSeen", "item")
game.toServer:FireServer("shopSeen", "nonsense")
Mock.step(0.5)
local visit = sent("Robux Shop")
check(#visit == 2 and visit[1].step == 1 and visit[2].step == 2 and visit[1].id == visit[2].id, "one visit, each step once")

-- the screen tells it by itself: a window opened from the menu is a visit
Mock.step(11)
local had = #sent("Robux Shop")
Mock.require(Arcade.client:FindFirstChild("Hud")).open("shop")
Mock.step(1)
local now = sent("Robux Shop")
check(#now == had + 1 and now[#now].step == 1 and now[#now].id ~= visit[1].id, "opening the shop starts a visit")

-- leaving and coming back sends nothing again
local before = #Mock.funnels
game.rejoin()
Mock.step(12)
local again = 0
for index = before + 1, #Mock.funnels do
	local event = Mock.funnels[index]
	if event.step == 1 then
		again += 1
	end
end
check(again == 0, "no funnel starts over on rejoining")

Arcade.done("funnel")
