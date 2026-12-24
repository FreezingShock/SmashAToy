-- Buying steps at a machine's upgrade card (the claw, Toy Drop, the Toy Cannon): stages 1 to 3, then
-- the next rarity. A tap buys at once, and the machine rebuilds once the tapping stops, so several
-- quick taps play one animation from the old look to the last one. A new rarity does not wait.
-- What differs between the machines is a Kind; one machine of a room rebuilds at a time.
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
	refresh: (any) -> (), -- redraws what else in the room depends on the claw's rarity
}
export type Kind = {
	machine: string, -- "claw", "drop" or "cannon": its model in the plot, its prompts and the message
	model: string, -- its field on the plot
	name: string,
	notice: string, -- a kind in Notices
	here: (any) -> (number, number), -- the save's tier and stage
	path: (any) -> { Rules.ClawStop },
	buy: (any, number) -> any,
	wait: (any) -> string?, -- the claw machine's rarity it needs, or nil at the very top
	stock: (any) -> (), -- dresses the machine and fills it
	empty: (plot: any) -> (), -- the machine as a free room shows it
}

local MachineUpgrade = {}

MachineUpgrade.Idle = 0.9 -- seconds without a tap before the machine rebuilds

local host: Host

function MachineUpgrade.init(given: Host)
	host = given
end

local function percent(stage: number): number
	return math.round((Economy.StageValue[stage] - 1) * 100)
end

function MachineUpgrade.new(kind: Kind): any
	local made = {}

	local function prompts(plot: any, on: boolean)
		plot.prompts[kind.machine].Enabled = on
	end

	-- shows what the machine does not yet: one rebuild from its look to where the save is
	local function rebuild(session: any)
		if session.animating or not host.alive(session) then
			return
		end
		local data, plot = session.data, session.plot
		local machine: Model = plot[kind.model]
		local tier, stage = kind.here(data)
		local shownRarity, shownStage = machine:GetAttribute("Rarity"), machine:GetAttribute("Stage")
		local shownTier = table.find(Rarity.Order, shownRarity) or 0
		if tier == shownTier and stage == shownStage then
			session.morphing = false
			prompts(plot, true)
			return
		end
		session.animating = true
		local newRarity = tier > shownTier
		local grand = if newRarity then 3 else Morph.grand(stage)
		local skip = DevFlags.skip("cutscenes")
		-- a stage rebuilds quicker, and nothing takes the camera for it
		local times = if skip then nil else Morph.times(grand)
		local crumble = if times then Morph.when(times, grand, not newRarity, times.crumble) else 0
		local total = if times then Morph.when(times, grand, not newRarity, times.total) else 0
		for _, player in (if skip then {} else Players:GetPlayers()) :: { Player } do
			host.send(player, "clawUpgrade", {
				machine = kind.machine,
				room = plot.model.Name,
				origin = machine:GetAttribute("Origin"),
				from = { rarity = shownRarity, stage = shownStage },
				to = { rarity = Rarity.Order[tier], stage = stage },
				tier = tier,
				fromTier = shownTier,
				grand = grand,
				newRarity = newRarity,
				bonus = percent(stage),
				mine = player == session.player,
			})
		end
		task.delay(crumble, function()
			if host.alive(session) then
				kind.stock(session)
				session.dirty = true
			end
		end)
		task.delay(total, function()
			session.animating = false
			rebuild(session) -- taps made meanwhile
		end)
	end

	-- `target` is a step's index on the path (Rules.clawIndex); nil buys the next one. It costs the
	-- sum of the steps in between, and nothing happens unless all of it can be paid.
	function made.buy(session: any, target: any?)
		if session.game or (session.morphing and session.upgrading ~= kind.machine) then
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
		local newRarity = step.tier > kind.here(data)
		kind.buy(data, step.index)
		session.morphing, session.upgrading, session.dirty = true, kind.machine, true
		prompts(plot, false) -- the machine cannot be played until it has caught up
		local tap = (session.tap or 0) + 1
		session.tap = tap
		if newRarity or DevFlags.skip("cutscenes") then
			rebuild(session)
		else
			task.delay(MachineUpgrade.Idle, function()
				if session.tap == tap then
					rebuild(session)
				end
			end)
		end
	end

	-- the room is free again
	function made.reset(plot: any)
		prompts(plot, true)
		kind.empty(plot)
	end

	return made
end

-- true while a purchase has not finished showing
function MachineUpgrade.busy(session: any): boolean
	return session.morphing == true
end

return MachineUpgrade
