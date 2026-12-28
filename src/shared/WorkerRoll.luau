--!strict
-- One ride down the Worker Chute, as pure rules. A new worker falls through the floors of a tower. Each
-- floor is a row of trapdoors, as wide as they are likely, and the one they land on opens:
--   up      one rarity better          star    one star better
--   spark   a trait (a second one keeps the rarer of two)      coffee   one level more to start with
-- What is rolled for a floor besides where they land: wind blows them over, a shift slides the doors,
-- a gold floor doubles the chance of an up door, and a twin floor counts its door twice.
-- Once a ride the player may use the fan: the floor is rolled again.
--
-- The server rolls a floor at a time, so nobody can look ahead. The chances are the same for everyone,
-- shown in the menu (`odds`), and a ride always ends with a worker.
local Economy = require(script.Parent.Economy)
local Workers = require(script.Parent.Workers)

local WorkerRoll = {}

export type Door = { id: string, from: number, to: number } -- its share of the row, 0 to 1
export type Floor = {
	event: string,
	doors: { Door },
	start: number, -- where they would have landed, 0 to 1
	x: number, -- and where they do
	door: string, -- the id of the door there
}
export type Ride = {
	floor: number, -- floors done
	rarity: number,
	stars: number,
	sparks: number,
	level: number,
	fan: boolean, -- still unused
	sure: boolean, -- this ride ends Rare or better
	now: Floor?, -- rolled, not yet through
}

local K = Economy.Workers.roll
WorkerRoll.Floors = K.floors

WorkerRoll.DoorInfo = {
	up = { name = "RARER", icon = "up", color = { 96, 232, 96 } },
	star = { name = "STAR", icon = "star", color = { 255, 206, 56 } },
	spark = { name = "TRAIT", icon = "shiny", color = { 255, 94, 214 } },
	coffee = { name = "LEVEL", icon = "xp", color = { 74, 178, 255 } },
} :: { [string]: { name: string, icon: string, color: { number } } }

function WorkerRoll.event(id: string): any
	for _, event in K.events do
		if event.id == id then
			return event
		end
	end
	return nil
end

-- the chance of each door on a floor, for someone of this rarity
local function chances(rarity: number, event: any): { { id: string, share: number } }
	local up = math.min(1, (K.up[rarity] or 0) * (event.up or 1))
	local left = 1 - up
	return {
		{ id = "star", share = left * K.star },
		{ id = "up", share = up },
		{ id = "coffee", share = left * (1 - K.star - K.spark) },
		{ id = "spark", share = left * K.spark },
	}
end

function WorkerRoll.begin(since: number): Ride
	return { floor = 0, rarity = 1, stars = 1, sparks = 0, level = 1, fan = true, sure = since >= K.sure - 1, now = nil }
end

-- the rest of a sure ride has to go up from here
local function forced(ride: Ride): boolean
	return ride.sure and K.sureRarity - ride.rarity >= K.floors - ride.floor
end

-- Rolls the next floor, or this one again with the fan.
function WorkerRoll.floor(ride: Ride, random: () -> number): Floor
	local must = forced(ride)
	local event = K.events[1]
	if not must then
		local roll = random()
		for _, one in K.events do
			event = one
			roll -= one.chance
			if roll < 0 then
				break
			end
		end
	end
	local list = chances(ride.rarity, event)
	-- the row starts somewhere new each time; the order of the doors stays, so a floor is quick to read
	local order = math.floor(random() * #list)
	local doors, at = {}, 0
	for i = 1, #list do
		local one = list[(i + order - 1) % #list + 1]
		local share = if must then (if one.id == "up" then 1 else 0) else one.share
		if share > 0 then
			table.insert(doors, { id = one.id, from = at, to = at + share })
			at += share
		end
	end
	doors[#doors].to = 1
	local x = math.clamp(random(), 0, 0.99999)
	local landed = doors[#doors].id
	for _, door in doors do
		if x < door.to then
			landed = door.id
			break
		end
	end
	local start = x
	if event.wind then
		start = math.clamp(x - event.wind * K.gust, 0.04, 0.96)
	end
	local floor = { event = event.id, doors = doors, start = start, x = x, door = landed }
	ride.now = floor
	return floor
end

function WorkerRoll.canFan(ride: Ride): boolean
	return ride.fan and ride.now ~= nil and not forced(ride)
end

function WorkerRoll.blow(ride: Ride, random: () -> number): Floor?
	if not WorkerRoll.canFan(ride) then
		return nil
	end
	ride.fan = false
	return WorkerRoll.floor(ride, random)
end

-- Falls through the open door. Returns true when that was the last floor.
-- `count` is for showing a door that counts twice one at a time.
function WorkerRoll.through(ride: Ride, count: number?): boolean
	local floor = ride.now
	if not floor then
		return ride.floor >= K.floors
	end
	local times = count or WorkerRoll.event(floor.event).times or 1
	if floor.door == "up" then
		ride.rarity = math.min(#Economy.ToyTiers, ride.rarity + times)
	elseif floor.door == "star" then
		ride.stars = math.min(Workers.MaxStars, ride.stars + times)
	elseif floor.door == "spark" then
		ride.sparks += times
	else
		ride.level = math.min(Workers.MaxLevel, ride.level + times)
	end
	ride.now = nil
	ride.floor += 1
	return ride.floor >= K.floors
end

-- whether a ride came out at the rarity that a sure one is about
function WorkerRoll.lucky(ride: Ride): boolean
	return ride.rarity >= K.sureRarity
end

local function pickTrait(random: () -> number): number
	local total = 0
	for _, trait in Workers.Traits do
		total += trait.weight
	end
	local roll = random() * total
	for i, trait in Workers.Traits do
		roll -= trait.weight
		if roll < 0 then
			return i
		end
	end
	return 1
end

-- who comes out at the bottom
function WorkerRoll.worker(ride: Ride, random: () -> number): Workers.Record
	local pool = Workers.ByRarity[ride.rarity]
	local best = 0
	for _ = 1, ride.sparks do
		best = math.max(best, pickTrait(random)) -- the list runs from common to rare
	end
	return {
		kind = pool[math.min(#pool, 1 + math.floor(random() * #pool))].id,
		name = Workers.Names[math.min(#Workers.Names, 1 + math.floor(random() * #Workers.Names))],
		level = ride.level,
		stars = ride.stars,
		trait = if best > 0 then Workers.Traits[best].id else nil,
		look = 1 + math.floor(random() * 999999),
		job = nil,
		weapon = nil,
	}
end

-- The chance of each rarity, exactly, for a ride without the fan and without the sure one.
function WorkerRoll.odds(): { number }
	local now = { 1 }
	local top = #Economy.ToyTiers
	for i = 2, top do
		now[i] = 0
	end
	for _ = 1, K.floors do
		local after = table.create(top, 0)
		for rarity, chance in now do
			for _, event in K.events do
				local up = math.min(1, (K.up[rarity] or 0) * (event.up or 1))
				local to = math.min(top, rarity + (event.times or 1))
				after[to] += chance * event.chance * up
				after[rarity] += chance * event.chance * (1 - up)
			end
		end
		now = after
	end
	return now
end

-- and of ending up with any trait
function WorkerRoll.traitOdds(): number
	local now, top = { 1 }, #Economy.ToyTiers
	for i = 2, top do
		now[i] = 0
	end
	for _ = 1, K.floors do
		local after = table.create(top, 0)
		for rarity, chance in now do
			for _, event in K.events do
				local up = math.min(1, (K.up[rarity] or 0) * (event.up or 1))
				after[math.min(top, rarity + (event.times or 1))] += chance * event.chance * up
				after[rarity] += chance * event.chance * (1 - up) * (1 - K.spark)
			end
		end
		now = after
	end
	local none = 0
	for _, chance in now do
		none += chance
	end
	return 1 - none
end

return WorkerRoll
