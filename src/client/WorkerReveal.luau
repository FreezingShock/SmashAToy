-- What the reveal says about a new worker: who they are, how good, and what they are best at, on the same
-- labels, name and cards as a toy's (RevealCards.present).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Workers = require(Shared:WaitForChild("Workers"))

local RevealCards = require(script.Parent.RevealCards)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local WorkerReveal = {}

-- `data` is the server's "rideDone": worker, first, working, stations
function WorkerReveal.show(s: any, data: any, current: () -> boolean)
	local worker: Workers.Record = data.worker
	local kind = Workers.kind(worker.kind) :: any
	local trait = Workers.trait(worker.trait)
	local stats: any = Workers.stats(worker)
	local chips: { any } = { Tag.rarity(Workers.rarityName(kind)) }
	local special = WorkerCard.traitSpec(worker.trait)
	if special then
		special.sparkle = true
		table.insert(chips, special)
	end
	if data.first then
		table.insert(chips, { tag = "new", text = "New!" })
	end
	-- what this kind is best at, and the next best
	local order = table.clone(Workers.StatOrder)
	table.sort(order, function(a, b)
		return (kind.good[a] or 1) > (kind.good[b] or 1)
	end)
	local function stat(id: string): any
		local info = Workers.StatInfo[id]
		return { title = info.name, icon = info.icon, color = if (kind.good[id] or 1) > 1 then C.gold else C.blue, text = WorkerCard.times(stats[id]), right = true, stamp = id == order[1], perfect = true }
	end
	RevealCards.present(s, {
		chips = chips,
		name = `{worker.name} the {kind.name}`,
		glow = s.accent,
		won = {},
		cards = {
			{ title = "Stars", icon = "star", color = C.gold, text = `{worker.stars} OF {Workers.MaxStars}` },
			if trait then { title = `{trait.name}: {trait.about}`, icon = "shiny", color = WorkerCard.rgb(trait.color), text = "TRAIT", tint = WorkerCard.rgb(trait.color) }
				else { title = "Starts at", icon = "xp", color = C.blue, text = `LEVEL {worker.level}` },
			stat(order[1]),
			stat(order[2]),
		},
		note = if data.working then { text = "Already at work", icon = "friends" } 
			elseif data.stations == 0 then { text = "Build a Worker Station", icon = "friends" }
			else { text = "Waiting on the bench", icon = "friends" },
	}, current)
end

return WorkerReveal
