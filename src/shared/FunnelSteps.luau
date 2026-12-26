--!strict
-- Pure: the funnels on the Creator Hub (Analytics > Funnels) and when each of their steps is reached.
-- server/Funnels.luau sends them. A step is read from the save wherever it can be, so the features that
-- change the save need no code for it. A player moves down a funnel strictly in order, since Roblox
-- counts every earlier step as done when a later one arrives. Step numbers are what the dashboard keys
-- on: add new steps at the end, and keep names once the game is published.
local Builds = require(script.Parent.Builds)
local Economy = require(script.Parent.Economy)
local Prestige = require(script.Parent.Prestige)
local Rules = require(script.Parent.Rules)

export type Step = { name: string, done: (data: any, marks: { [string]: any }) -> boolean }
export type Funnel = { name: string, steps: { Step } }

local FunnelSteps = {}

local function step(name: string, done: (any, { [string]: any }) -> boolean): Step
	return { name = name, done = done }
end

local function joined(): Step
	return step("Joined", function()
		return true
	end)
end

local function count(set: any): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- steps that only ask whether a number has got this far
local function ladder(name: string, read: (any) -> number, marks: { { any } }): Funnel
	local steps = { joined() }
	for _, mark in marks do
		local need: number = mark[1]
		table.insert(steps, step(mark[2], function(data)
			return read(data) >= need
		end))
	end
	return { name = name, steps = steps }
end

local function claw(tier: number, stage: number, name: string): Step
	return step(name, function(data)
		return data.rebirths > 0 or data.tier > tier or (data.tier == tier and data.clawStage >= stage)
	end)
end

local function boughtSomething(data: any): boolean
	if Rules.spent(data, Economy) > 0 or next(data.tools) ~= nil then
		return true
	end
	for id, level in data.toolLevels do
		if level > ((Economy.Start.weapons :: any)[id] or 0) then
			return true
		end
	end
	return false
end

-- Roblox's own onboarding funnel: only players who were new when they were first counted
FunnelSteps.Onboarding = {
	name = "Onboarding",
	steps = {
		joined(),
		step("Pressed PLAY", function(_, marks)
			return marks.played == true
		end),
		step("Hit a toy", function(_, marks)
			return marks.hit == true
		end),
		step("Broke first toy", function(_, marks)
			return (marks.broken or 0) >= 1
		end),
		step("Sold parts", function(data)
			return data.sold
		end),
		step("Played the claw", function(data)
			return data.grabs >= 1
		end),
		step("Broke second toy", function(_, marks)
			return (marks.broken or 0) >= 2
		end),
		step("Bought first upgrade", boughtSomething),
		step("Built the Workbench", function(data)
			return Builds.has(data, "bench")
		end),
		step("Built the Toy Drop", function(data)
			return Builds.has(data, "drop")
		end),
	},
} :: Funnel

-- the shop is told by the screen, one go at a time (server/Funnels)
FunnelSteps.Shop = { name = "Robux Shop", steps = { "Opened shop", "Looked at an item", "Pressed buy", "Bought" } }

local function weapons(data: any): number
	return 1 + count(data.tools) -- the hammer
end

local claws = { joined(), claw(1, 2, "Common claw stage 2"), claw(1, 3, "Common claw stage 3") }
for tier = 2, #Economy.ToyTiers do
	table.insert(claws, claw(tier, 1, `{Economy.ToyTiers[tier].rarity} claw`))
end

FunnelSteps.Milestones = {
	{ name = "Claw Machine", steps = claws },
	ladder("Weapons", weapons, {
		{ 2, "Got 2nd weapon" }, { 3, "Has 3 weapons" }, { 5, "Has 5 weapons" }, { 8, "Has 8 weapons" }, { 11, "Has 11 weapons" },
	}),
	ladder("Coins Earned", function(data)
		return data.earned
	end, {
		{ 500, "Earned 500" }, { 2e3, "Earned 2 thousand" }, { 1e4, "Earned 10 thousand" }, { 5e4, "Earned 50 thousand" },
		{ 2.5e5, "Earned 250 thousand" }, { 1e6, "Earned 1 million" }, { 1e7, "Earned 10 million" },
	}),
	ladder("Toys Collected", function(data)
		return count(data.won)
	end, {
		{ 1, "Won 1 toy" }, { 3, "Won 3 toys" }, { 5, "Won 5 toys" }, { 10, "Won 10 toys" }, { 20, "Won 20 toys" },
		{ 30, "Won 30 toys" }, { 50, "Won 50 toys" },
	}),
	ladder("Time Played", function(data)
		return data.playSeconds
	end, {
		{ 60, "1 minute" }, { 180, "3 minutes" }, { 300, "5 minutes" }, { 600, "10 minutes" }, { 1200, "20 minutes" },
		{ 1800, "30 minutes" }, { 3600, "1 hour" }, { 7200, "2 hours" },
	}),
	{ name = "Drop and Cannon", steps = {
		joined(),
		step("Played Toy Drop", function(data)
			return data.drops >= 1
		end),
		step("Played Toy Drop 10 times", function(data)
			return data.drops >= 10
		end),
		step("Built Toy Cannon", function(data)
			return data.cannonTier >= 1 or data.cannons >= 1
		end),
		step("Fired Toy Cannon", function(data)
			return data.cannons >= 1
		end),
		step("Fired it 10 times", function(data)
			return data.cannons >= 10
		end),
	} },
	{ name = "Workers", steps = {
		joined(),
		step("Rode the Worker Chute", function(data)
			return data.workerRolls >= 1
		end),
		step("Put a worker to work", function(data)
			return #data.crew >= 1
		end),
		step("Leveled up a worker", function(data)
			for _, worker in data.workers do
				if worker.level >= 2 then
					return true
				end
			end
			return false
		end),
		step("Has 2 workers working", function(data)
			return #data.crew >= 2
		end),
		step("Has 4 workers working", function(data)
			return #data.crew >= 4
		end),
	} },
	{ name = "Rebirth", steps = {
		joined(),
		step("Got the Divine claw", function(data)
			return data.rebirths > 0 or data.tier >= Prestige.Tier
		end),
		step("Ready to rebirth", function(data)
			return data.rebirths > 0 or (Prestige.ready(data))
		end),
		step("1st rebirth", function(data)
			return data.rebirths >= 1
		end),
		step("2nd rebirth", function(data)
			return data.rebirths >= 2
		end),
		step("3rd rebirth", function(data)
			return data.rebirths >= 3
		end),
		step("5th rebirth", function(data)
			return data.rebirths >= 5
		end),
	} },
} :: { Funnel }

return FunnelSteps
