-- Buying steps at the board beside Toy Drop or the Toy Cannon: stages 1 to 3, then the next rarity, never
-- past the claw machine's. It works like the claw's (ClawUpgrade) and plays the same animation on its
-- machine; one machine of a room at a time. What differs between the two is a Kind.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DevFlags = require(Shared.DevFlags)
local Economy = require(Shared.Economy)
local Morph = require(Shared.Morph)
local Rarity = require(Shared.Rarity)
local Rules = require(Shared.Rules)

export type Host = {
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	alive: (any) -> boolean,
}
export type Kind = {
	machine: string, -- "drop" or "cannon": its model in the plot, its prompts and the message
	name: string,
	notice: string, -- a kind in Notices
	here: (any) -> (number, number), -- the save's tier and stage
	path: (any) -> { Rules.ClawStop },
	buy: (any, number) -> any,
	bonus: (step: Rules.ClawStop, percent: number) -> string, -- what a step brings, for the board
	wait: (any) -> string?, -- the claw machine's rarity it needs, or nil at the very top
	stock: (any) -> (), -- dresses the machine and fills it
	board: (plot: any, progress: any) -> (),
	empty: (plot: any) -> (), -- the machine as a free room shows it
	fresh: { tier: number, stage: number }, -- where a new player starts
}

local MachineUpgrade = {}

local host: Host

function MachineUpgrade.init(given: Host)
	host = given
end

local function percent(stage: number): number
	return math.round((Economy.StageValue[stage] - 1) * 100)
end

local function setPrompts(kind: Kind, plot: any, on: boolean)
	plot.prompts[kind.machine].Enabled, plot.prompts[kind.machine .. "Up"].Enabled = on, on
end

function MachineUpgrade.new(kind: Kind): any
	local made = {}

	local function progress(data: any): any
		local tier, stage = kind.here(data)
		local step = kind.path(data)[1]
		return { tier = tier, stage = stage, claw = data.tier, cost = step and step.cost, afford = step ~= nil and data.coins >= step.cost,
			bonus = if step then kind.bonus(step, percent(step.stage)) else nil }
	end

	function made.sign(session: any)
		kind.board(session.plot, progress(session.data))
	end

	-- `target` is a step's index on the path (Rules.clawIndex); nil buys the next one
	function made.buy(session: any, target: any?)
		if session.game or session.morphing then
			return
		end
		local data, plot = session.data, session.plot
		local path = kind.path(data)
		if not path[1] then
			local needs = kind.wait(data)
			host.toast(session.player, if needs then `Upgrade your claw machine to {needs} first.` else `Your {kind.name} is at the very top!`,
				if needs then "warn" else "good", { kind = kind.notice })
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
		local machine: Model = plot[kind.machine]
		local before = { rarity = machine:GetAttribute("Rarity"), stage = machine:GetAttribute("Stage") }
		local newRarity = step.tier > kind.here(data)
		local grand = if newRarity then 3 else Morph.grand(step.stage)
		kind.buy(data, step.index)
		session.morphing, session.dirty = true, true
		setPrompts(kind, plot, false)
		local skip = DevFlags.skip("cutscenes")
		local times = if skip then { crumble = 0, total = 0 } else Morph.times(grand)
		for _, player in (if skip then {} else Players:GetPlayers()) :: { Player } do
			host.send(player, "clawUpgrade", {
				machine = kind.machine,
				room = plot.model.Name,
				origin = machine:GetAttribute("Origin"),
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
				kind.stock(session)
				made.sign(session)
			end
		end)
		task.delay(times.total, function()
			session.morphing = false
			if host.alive(session) then
				setPrompts(kind, plot, true)
			end
		end)
	end

	-- the room is free again
	function made.reset(plot: any)
		setPrompts(kind, plot, true)
		kind.empty(plot)
		kind.board(plot, { tier = kind.fresh.tier, stage = kind.fresh.stage, claw = 1 })
	end

	return made
end

return MachineUpgrade
