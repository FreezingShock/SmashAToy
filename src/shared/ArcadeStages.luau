--!strict
-- Pure: the parts of an Arcade that coins restyle, each through five stages, and what every step gives.
-- What a stage looks like: shared/ArcadeLooks. A player's are `data.arcade`, { [part] = stage }; a part that is
-- not in it is at stage 1, as built. They survive a rebirth.
local Builds = require(script.Parent.Builds)
local Economy = require(script.Parent.Economy)
local Tiers = require(script.Parent.Tiers)

local Stages = {}

export type Part = {
	id: string,
	name: string,
	about: string,
	icon: string,
	gives: string, -- what a step lifts: a key of Economy.Arcade.gives and of Stages.Gives
	after: string?, -- the thing it is part of, which has to stand first (shared/Builds)
}

Stages.List = {
	{ id = "floor", name = "Floor", about = "What everyone walks on", icon = "map", gives = "sales" },
	{ id = "walls", name = "Walls", about = "Brick, rails and the art above them", icon = "room", gives = "sales" },
	{ id = "roof", name = "Roof", about = "The ceiling and what hangs from it", icon = "star", gives = "sales" },
	{ id = "beams", name = "Beams", about = "Pillars, corners and ceiling beams", icon = "expand", gives = "sales" },
	{ id = "signs", name = "Signs", about = "Every big sign in your Arcade", icon = "bell", gives = "sales" },
	{ id = "decor", name = "Decorations", about = "Rugs, door lamps and pennants", icon = "shiny", gives = "sales", after = "plants" },
	{ id = "sell", name = "Sell Stand", about = "The Smash Bank, grander every time", icon = "coins", gives = "sales", after = "sell" },
	{ id = "smash", name = "Smash Zone", about = "The ground your toys stand on", icon = "hammer", gives = "damage", after = "pad" },
	{ id = "bench", name = "Workbench", about = "Where your gear stands", icon = "anvil", gives = "gear", after = "bench" },
	{ id = "collection", name = "Collection", about = "The shelves for your toys", icon = "trophy", gives = "toys", after = "shelves" },
	{ id = "workers", name = "Worker Stations", about = "Where your crew smashes", icon = "friends", gives = "crew", after = "zone1" },
} :: { Part }

local byId: { [string]: Part } = {}
for _, part in Stages.List do
	byId[part.id] = part
end

-- the words for what a step lifts; `down` when less is better
Stages.Gives = {
	sales = { name = "Every sale" }, damage = { name = "Damage" }, gear = { name = "Gear prices", down = true },
	toys = { name = "Toy bonus" }, crew = { name = "Crew earnings" },
} :: { [string]: { name: string, down: boolean? } }

-- Each stage wears the colors of a tier (shared/Tiers), by its place in this list. There is no steel one.
Stages.Tiers = { 0, 2, 3, 4, 5 }
Stages.Top = #Stages.Tiers
-- the light a stage arrives with: what its look glows in, which for Neon is not its tier's green
Stages.Glow = { "#ffffff", "#ff3dc8", "#ffc23a", "#8ff5ff", "#a45cff" }

function Stages.get(id: any): Part?
	return if type(id) == "string" then byId[id] else nil
end

function Stages.name(stage: number): string
	return if stage == 1 then "CLASSIC" else Tiers.get(Stages.Tiers[stage]).name
end

-- `data` is a save or the state message
function Stages.of(data: any, id: string): number
	return math.clamp((data.arcade and data.arcade[id]) or 1, 1, Stages.Top)
end

-- whether the thing it is part of stands
function Stages.open(data: any, id: string): boolean
	local after = byId[id].after
	return after == nil or Builds.has(data, after)
end

function Stages.price(id: string, stage: number): number?
	return Economy.Arcade.cost[stage]
end

-- what a part adds at a stage, as a share
function Stages.share(id: string, stage: number): number
	return (stage - 1) * Economy.Arcade.gives[byId[id].gives]
end

-- everything that lifts one thing, together
function Stages.bonus(data: any, gives: string): number
	local total = 0
	for _, part in Stages.List do
		if part.gives == gives then
			total += Stages.share(part.id, Stages.of(data, part.id))
		end
	end
	return total
end

-- how many parts have reached a stage
function Stages.count(data: any, stage: number): number
	local n = 0
	for _, part in Stages.List do
		n += if Stages.of(data, part.id) >= stage then 1 else 0
	end
	return n
end

-- `data.arcade` of a loaded save. Parts this version does not know stay.
function Stages.sanitize(saved: any): { [string]: number }
	local out = {}
	for id, stage in if type(saved) == "table" then saved else {} do
		if type(id) == "string" and type(stage) == "number" and stage == stage and stage >= 2 then
			out[id] = math.min(math.floor(stage), Stages.Top)
		end
	end
	return out
end

-- a room's attribute "Stages", which tells every screen how it looks: "floor=2,sell=4"
function Stages.write(data: any): string
	local out = {}
	for _, part in Stages.List do
		local stage = Stages.of(data, part.id)
		if stage > 1 then
			table.insert(out, `{part.id}={stage}`)
		end
	end
	return table.concat(out, ",")
end

function Stages.read(word: string?): { [string]: number }
	local out = {}
	for id, stage in string.gmatch(word or "", "(%w+)=(%d+)") do
		if byId[id] then
			out[id] = math.clamp(tonumber(stage) :: number, 1, Stages.Top)
		end
	end
	return out
end

return Stages
