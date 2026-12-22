-- Buying the claw machine's steps at the sign beside it: stages 1 to 3, then the next rarity.
-- One step, a skip to any later one, or as far as the coins go: always one animation.
-- The coins go at once; the machine itself changes when the crumbling part of the animation is over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Morph = require(Shared.Morph)
local DevFlags = require(Shared.DevFlags)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local ClawGame = require(script.Parent.ClawGame)
local World = require(script.Parent.World)

export type Host = {
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	alive: (any) -> boolean,
	refresh: (any) -> (), -- redraws what else in the room depends on the rarity
}

local ClawUpgrade = {}

local host: Host

function ClawUpgrade.init(given: Host)
	host = given
end

local function percent(stage: number): number
	return math.round((Economy.StageValue[stage] - 1) * 100)
end

function ClawUpgrade.sign(session: any)
	local data = session.data
	local step = Rules.nextClawStep(data, Economy)
	World.setClawSign(session.plot, {
		tier = data.tier,
		stage = data.clawStage,
		cost = step and step.cost,
		afford = step ~= nil and data.coins >= step.cost,
		bonus = if not step
			then nil
			elseif step.stage > 1 then `Stage {step.stage}: toys +{percent(step.stage)}%`
			else `{Economy.ToyTiers[step.tier].rarity} claw`,
	})
end

-- true while the animation plays: the machine cannot be used
function ClawUpgrade.busy(session: any): boolean
	return session.morphing == true
end

-- `target` is a step's index on the path (Rules.clawIndex); nil buys the next one. It costs the
-- sum of the steps in between, and nothing happens unless all of it can be paid.
function ClawUpgrade.buy(session: any, target: any?)
	if session.game or session.morphing then
		return
	end
	local data, plot = session.data, session.plot
	local path = Rules.clawPath(data, Economy)
	if not path[1] then
		host.toast(session.player, "Your claw machine is at the very top!", "good",
			{ kind = "top", machine = `claw_{string.lower(session.plot.machine:GetAttribute("Rarity"))}_1` })
		return
	end
	local step = if target == nil then path[1] else nil
	for _, stop in path do
		if stop.index == target then
			step = stop
		end
	end
	if not step then
		return -- not a step ahead of this player
	end
	if data.coins < step.total then
		host.toast(session.player, "This upgrade still needs", "warn", { kind = "broke", amount = math.ceil(step.total - data.coins) })
		return
	end
	local before = { rarity = plot.machine:GetAttribute("Rarity"), stage = plot.machine:GetAttribute("Stage") }
	local newRarity = step.tier > data.tier
	local grand = if newRarity then 3 else Morph.grand(step.stage)
	Rules.upgradeClawTo(data, Economy, step.index)
	session.morphing, session.dirty = true, true
	plot.prompts.claw.Enabled, plot.prompts.clawUp.Enabled = false, false
	-- a Studio test that skips cutscenes changes the machine at once and shows nothing
	local skip = DevFlags.skip("cutscenes")
	local times = if skip then { crumble = 0, total = 0 } else Morph.times(grand)
	for _, player in (if skip then {} else Players:GetPlayers()) :: { Player } do
		host.send(player, "clawUpgrade", {
			room = plot.model.Name,
			origin = plot.machine:GetAttribute("Origin"),
			from = before,
			to = { rarity = Economy.ToyTiers[step.tier].rarity, stage = step.stage },
			tier = step.tier,
			grand = grand,
			newRarity = newRarity,
			bonus = percent(step.stage),
			mine = player == session.player,
		})
	end
	task.delay(times.crumble, function()
		if host.alive(session) then
			ClawGame.stock(session, step.tier)
			ClawUpgrade.sign(session)
			host.refresh(session)
		end
	end)
	task.delay(times.total, function()
		session.morphing = false
		if host.alive(session) then
			plot.prompts.claw.Enabled, plot.prompts.clawUp.Enabled = true, true
		end
	end)
end

-- the room is free again
function ClawUpgrade.reset(plot: any)
	plot.prompts.claw.Enabled, plot.prompts.clawUp.Enabled = true, true
	World.skinClaw(plot, "Common", 1)
	World.setClawSign(plot, { tier = 1, stage = 1, cost = Economy.ToyTiers[1].stageCost[1], bonus = `Stage 2: toys +{percent(2)}%` })
end

return ClawUpgrade
