-- Buying Toy Drop's steps at the board beside it: stages 1 to 3, then the next rarity, never past the
-- claw machine's. It works like the claw's (ClawUpgrade) and plays the same animation on this machine;
-- one of the two at a time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DevFlags = require(Shared.DevFlags)
local Drop = require(Shared.Drop)
local Economy = require(Shared.Economy)
local Morph = require(Shared.Morph)
local Rarity = require(Shared.Rarity)
local DropGame = require(script.Parent.DropGame)
local World = require(script.Parent.World)

export type Host = {
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	alive: (any) -> boolean,
}

local DropUpgrade = {}

local host: Host

function DropUpgrade.init(given: Host)
	host = given
end

local function percent(stage: number): number
	return math.round((Economy.StageValue[stage] - 1) * 100)
end

local function progress(data: any): any
	local step = Drop.upgradePath(data, Economy)[1]
	return {
		tier = data.dropTier,
		stage = data.dropStage,
		claw = data.tier,
		cost = step and step.cost,
		afford = step ~= nil and data.coins >= step.cost,
		bonus = if not step
			then nil
			elseif step.stage > 1 then `Toys +{percent(step.stage)}%, {Drop.litPegs(Economy, step.stage)} gold pegs`
			else `{Rarity.Order[step.tier]} toys`,
	}
end

function DropUpgrade.sign(session: any)
	World.setDropSign(session.plot, progress(session.data))
end

-- `target` is a step's index on the path (Rules.clawIndex); nil buys the next one
function DropUpgrade.buy(session: any, target: any?)
	if session.game or session.morphing then
		return
	end
	local data, plot = session.data, session.plot
	local path = Drop.upgradePath(data, Economy)
	if not path[1] then
		local following = Rarity.Order[data.dropTier + 1]
		host.toast(session.player, if following then `Upgrade your claw machine to {following} first.` else "Your Toy Drop is at the very top!",
			if following then "warn" else "good", { kind = "capsule" })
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
	local before = { rarity = plot.drop:GetAttribute("Rarity"), stage = plot.drop:GetAttribute("Stage") }
	local newRarity = step.tier > data.dropTier
	local grand = if newRarity then 3 else Morph.grand(step.stage)
	Drop.upgradeTo(data, Economy, step.index)
	session.morphing, session.dirty = true, true
	plot.prompts.drop.Enabled, plot.prompts.dropUp.Enabled = false, false
	local skip = DevFlags.skip("cutscenes")
	local times = if skip then { crumble = 0, total = 0 } else Morph.times(grand)
	for _, player in (if skip then {} else Players:GetPlayers()) :: { Player } do
		host.send(player, "clawUpgrade", {
			machine = "drop",
			room = plot.model.Name,
			origin = plot.drop:GetAttribute("Origin"),
			from = before,
			to = { rarity = Rarity.Order[step.tier], stage = step.stage },
			tier = step.tier,
			grand = grand,
			newRarity = newRarity,
			bonus = percent(step.stage),
			mine = player == session.player,
		})
	end
	task.delay(times.crumble, function()
		if host.alive(session) then
			DropGame.stock(session)
			DropUpgrade.sign(session)
		end
	end)
	task.delay(times.total, function()
		session.morphing = false
		if host.alive(session) then
			plot.prompts.drop.Enabled, plot.prompts.dropUp.Enabled = true, true
		end
	end)
end

-- the room is free again
function DropUpgrade.reset(plot: any)
	plot.prompts.drop.Enabled, plot.prompts.dropUp.Enabled = true, true
	World.skinDrop(plot, "Common", 1)
	World.setDropSign(plot, progress({ tier = 1, dropTier = 1, dropStage = 1, coins = 0 }))
end

return DropUpgrade
