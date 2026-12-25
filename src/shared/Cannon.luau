--!strict
-- Toy Cannon, the third toy machine: five rows of toys slide past, and the first toy a ball touches is
-- won. Pure rules, shared so the client can play a shot at once with the same answer the server gives:
-- both work out where everything is from the server's clock, and fly the ball in the same fixed steps.
--
-- Places are in the field's own units: x to the right, y up from the deck, z away from the player, with
-- the muzzle at (0, 1.5, 0). Config.Cannon says how those become studs.
local Drift = require(script.Parent.Drift)
local Drop = require(script.Parent.Drop)
local Rules = require(script.Parent.Rules)
local Pool = require(script.Parent.Pool)
local Traits = require(script.Parent.Traits)

local Cannon = {}

Cannon.Half = 7.5 -- a row slides from -Half to Half and comes back in on the other side
Cannon.Muzzle = Vector3.new(0, 1.5, 0)
local STEP = 1 / 120
local LONGEST = 5 -- seconds a ball can fly
local BACK, FRONT = 24.5, -1

export type Toy = { id: string, trait: string?, size: string?, row: number, x: number, -- x: where it stands at the start
	rarity: number?, chance: number?, new: boolean?, gift: boolean?, had: string?, was: number?, lifted: number? } -- as Drop.Cup
export type Shot = { yaw: number, power: number, at: number } -- at: seconds into the round
export type Flight = {
	path: { Vector3 }, -- the ball, one place for every Cannon.Step
	seconds: number,
	hit: number?, -- the toy, by its place in the list
	ring: number?, -- when it went through the gold ring
	bump: number?, -- when it struck the bumper
}

Cannon.Step = STEP

-- the toys ------------------------------------------------------------------------------------------

local anyTrait = 0
for _, trait in Traits.Always do
	anyTrait += 1 / trait.oneIn
end

-- the chance that a toy in this row has a trait
function Cannon.traitChance(economy: any, row: number, luck: number?): number
	local times = economy.Cannon.rows[row].traits
	return if times then math.min(1, anyTrait * times * (luck or 1)) else 1
end

-- the chance of one trait for a toy in this row. A season's trait comes on top of the others, as often
-- as on any machine, and not in a row where every toy has a trait anyway
function Cannon.chanceOf(economy: any, row: number, trait: Traits.Trait, luck: number?): number
	local share = Cannon.traitChance(economy, row, luck)
	if not trait.season then
		return share * Drop.starChance(trait)
	end
	return if Traits.inSeason(trait) then math.min(1 - share, (luck or 1) / trait.oneIn) else 0
end

-- a trait for a toy in this row, or none
local function rollTrait(economy: any, row: number, roll: number, luck: number?): string?
	local share = Cannon.traitChance(economy, row, luck)
	for _, trait in Traits.Always do
		roll -= share * Drop.starChance(trait)
		if roll < 0 then
			return trait.id
		end
	end
	if share == 1 then
		return Traits.Always[1].id
	end
	for _, trait in Traits.List do
		if trait.season then
			roll -= Cannon.chanceOf(economy, row, trait, luck)
			if roll < 0 then
				return trait.id
			end
		end
	end
	return nil
end

-- a toy for every place, from the picks of the pool (Pool.picks); those above the machine's rarity `tier`
-- stand on the back rows. `random` returns 0 to 1, never 1.
function Cannon.fill(economy: any, picks: { Pool.Pick }, tier: number, random: () -> number, luck: number?): { Toy }
	local plain, rare = {}, {}
	for _, pick in picks do
		table.insert(if pick.rarity > tier then rare else plain, pick)
	end
	table.move(rare, 1, #rare, #plain + 1, plain) -- the places are filled front row first
	local out: { Toy } = {}
	for index, row in economy.Cannon.rows do
		for i = 1, row.count do
			local pick = plain[#out + 1]
			local _, size = Traits.roll(random)
			local first = if index % 2 == 1 then 0.25 else 0.75
			local trait = rollTrait(economy, index, random(), luck)
			local traitShare
			if trait then
				traitShare = Cannon.chanceOf(economy, index, Traits.get(trait) :: Traits.Trait, luck)
			else
				traitShare = 1 - Cannon.traitChance(economy, index, luck)
				for _, other in Traits.List do
					if other.season then
						traitShare -= Cannon.chanceOf(economy, index, other, luck)
					end
				end
			end
			table.insert(out, { id = pick.id, trait = trait, size = size, row = index, rarity = pick.rarity, new = pick.new,
				chance = pick.share / 100 / pick.of * traitShare * Pool.sizeShare(size),
				x = Cannon.Half * (2 * (i - 1 + first) / row.count - 1) })
		end
	end
	return out
end

-- how many toys stand on the shelves
function Cannon.places(economy: any): number
	local count = 0
	for _, row in economy.Cannon.rows do
		count += row.count
	end
	return count
end

-- where a toy is `seconds` into the round. Every other row slides the other way.
function Cannon.toyAt(economy: any, toy: Toy, seconds: number): Vector3
	local row = economy.Cannon.rows[toy.row]
	local way = if toy.row % 2 == 1 then 1 else -1
	local slow = economy.Cannon.slow
	if slow and seconds > slow.at then
		seconds = slow.at + (seconds - slow.at) * slow.to
	end
	local x = (toy.x + Cannon.Half + way * row.speed * seconds) % (Cannon.Half * 2) - Cannon.Half
	return Vector3.new(x, row.y, row.z)
end

-- the bumper and the gold ring, which sweep in front of the rows
function Cannon.bumperAt(seconds: number): Vector3
	return Vector3.new(math.sin(seconds * 0.9) * 4.5, 3.9, 8.8)
end

function Cannon.ringAt(seconds: number): Vector3
	return Vector3.new(math.sin(seconds * 0.7 + 2) * 3.5, 4, 5)
end

-- a shot --------------------------------------------------------------------------------------------

-- 0 to 1 after holding for `seconds`: up, down, up again
function Cannon.power(economy: any, seconds: number): number
	local u = math.max(0, seconds) / economy.Cannon.charge % 2
	return if u < 1 then u else 2 - u
end

function Cannon.aim(economy: any, yaw: any): number
	local most = economy.Cannon.turn
	return if type(yaw) == "number" and yaw == yaw then math.clamp(yaw, -most, most) else 0
end

function Cannon.velocity(economy: any, yaw: number, power: number): Vector3
	local rules = economy.Cannon
	local speed = rules.speed[1] + (rules.speed[2] - rules.speed[1]) * power
	local flat = math.cos(rules.rise) * speed
	return Vector3.new(math.sin(yaw) * flat, math.sin(rules.rise) * speed, math.cos(yaw) * flat)
end

-- the power that carries a ball without wind straight to a row, for the marks on the power bar
function Cannon.powerFor(economy: any, row: number): number
	local rules, goal = economy.Cannon, economy.Cannon.rows[row]
	local flat = goal.z / math.cos(rules.rise)
	local speed = math.sqrt(rules.gravity / 2 * flat * flat / (Cannon.Muzzle.Y + goal.z * math.tan(rules.rise) - goal.y))
	return math.clamp((speed - rules.speed[1]) / (rules.speed[2] - rules.speed[1]), 0, 1)
end

-- a new wind for every ball: none at times, otherwise a push to the right (positive) or left. Gusts the dice
-- rolled come on top, never past the hardest it blows
function Cannon.winds(economy: any, random: () -> number): { number }
	local out, rules = {}, economy.Cannon
	for i = 1, rules.balls do
		local wind = if random() < rules.calm then 0 else (random() * 2 - 1) * rules.wind
		out[i] = math.clamp(wind + (rules.blow or 0), -rules.wind, rules.wind)
	end
	return out
end

-- the dice ------------------------------------------------------------------------------------------
-- The player's dice roll once a round, before the first ball (Drift, deck "cannon"); a rolled die is a card.

-- The rules of a round once its dice have hit, to hand to everything here in place of `economy`. `at` is when
-- the toys slow down, in seconds of the round.
function Cannon.rules(economy: any, cards: { Drift.Card }, at: number): any
	local rules = table.clone(economy.Cannon)
	local most = rules.most
	rules.charge *= math.max(most.charge, rules.fuse ^ Drift.count(cards, "fuse"))
	rules.reach = math.min(most.reach, rules.reach + rules.bigger * Drift.count(cards, "bigball"))
	rules.balls = math.min(most.balls, rules.balls + Drift.count(cards, "extra"))
	rules.slow = { at = at, to = math.max(most.slow, rules.slower ^ Drift.count(cards, "slow")) }
	rules.blow = rules.gust * (Drift.count(cards, "gust_right") - Drift.count(cards, "gust_left"))
	return setmetatable({ Cannon = rules }, { __index = economy })
end

-- The toys once the dice have hit; toy i stays toy i. What a rare roll makes of them comes after (Drift.turn).
function Cannon.deal(toys: { Toy }, cards: { Drift.Card }): { Toy }
	for _, card in cards do
		if card.id == "scramble" then
			local after = {}
			for i, toy in toys do
				local spot = toys[(card.order :: { number })[i]]
				local moved = table.clone(toy)
				moved.row, moved.x = spot.row, spot.x
				after[i] = moved
			end
			toys = after
		elseif card.id == "trait" then
			toys = Drift.gift(toys, card.trait :: string)
		end
	end
	return toys
end

-- the toy that comes along with toy `index` on a Twin Grab: the nearest other one of its row
function Cannon.beside(economy: any, toys: { Toy }, index: number, seconds: number): number
	local x = Cannon.toyAt(economy, toys[index], seconds).X
	local best, least = index, math.huge
	for i, toy in toys do
		if i ~= index and toy.row == toys[index].row then
			local off = math.abs(Cannon.toyAt(economy, toy, seconds).X - x)
			if off < least then
				best, least = i, off
			end
		end
	end
	return best
end

-- flies a ball until it touches a toy, or lands without one
function Cannon.fly(economy: any, toys: { Toy }, shot: Shot, wind: number): Flight
	local rules = economy.Cannon
	local at, v = Cannon.Muzzle, Cannon.velocity(economy, shot.yaw, shot.power)
	local out: Flight = { path = { at }, seconds = 0 }
	local t = 0
	while t < LONGEST do
		local before = at.Z
		v += Vector3.new(wind, -rules.gravity, 0) * STEP
		at += v * STEP
		t += STEP
		-- the walls of the booth send it back in
		if math.abs(at.X) > Cannon.Half then
			at = Vector3.new(math.clamp(at.X, -Cannon.Half, Cannon.Half), at.Y, at.Z)
			v = Vector3.new(-v.X * 0.6, v.Y, v.Z)
		end
		local now = shot.at + t
		if not out.ring then
			local ring = Cannon.ringAt(now)
			if before < ring.Z and at.Z >= ring.Z and Vector3.new(at.X - ring.X, at.Y - ring.Y, 0).Magnitude < rules.ring then
				out.ring = t
			end
		end
		if not out.bump then
			local away = at - Cannon.bumperAt(now)
			if math.abs(away.X) < 1 and math.abs(away.Y) < 0.65 and math.abs(away.Z) < 0.5 then
				out.bump = t
				v = Vector3.new(v.X + away.X * 3, math.abs(v.Y) * 0.5 + 2, v.Z * -0.4)
			end
		end
		table.insert(out.path, at)
		out.seconds = t
		for i, toy in toys do
			local away = at - Cannon.toyAt(economy, toy, now)
			local reach = rules.rows[toy.row].size / 2 + rules.reach
			if math.abs(away.Z) < rules.deep and math.abs(away.X) < reach and math.abs(away.Y) < reach then
				out.hit = i
				return out
			end
		end
		if at.Y < 0 or at.Z > BACK or at.Z < FRONT then
			return out
		end
	end
	return out
end

-- where the ball is `seconds` after the shot
function Cannon.along(flight: Flight, seconds: number): Vector3
	local i = math.clamp(seconds / STEP, 0, #flight.path - 1)
	local low = math.floor(i)
	return flight.path[low + 1]:Lerp(flight.path[math.min(low + 2, #flight.path)], i - low)
end

-- with every ball gone: the toy of the front row nearest the middle, without its trait unless the dice gave it
function Cannon.consolation(economy: any, toys: { Toy }, seconds: number): (number, Toy)
	local best, least = 1, math.huge
	for i, toy in toys do
		local off = math.abs(Cannon.toyAt(economy, toy, seconds).X)
		if toy.row == 1 and off < least then
			best, least = i, off
		end
	end
	local plain = table.clone(toys[best])
	plain.trait = if plain.gift then plain.trait else nil
	return best, plain
end

function Cannon.gold(economy: any, ringed: boolean): number
	return if ringed then 1 + economy.Cannon.ringValue else 1
end

-- fuses ---------------------------------------------------------------------------------------------

function Cannon.built(data: any): boolean
	return data.cannonTier > 0
end

-- the player started a frenzy; returns whether that made a fuse
function Cannon.frenzied(data: any, economy: any): boolean
	if not Cannon.built(data) or data.fuses >= economy.Cannon.max then
		return false
	end
	data.fuses += 1
	return true
end

-- the upgrade path ----------------------------------------------------------------------------------
-- The claw's own path rules (Rules.luau) again, as for Toy Drop. The first step builds the machine, as
-- Legendary I; before it the cannon counts as standing on the last step below that.

local ladders: { [number]: any } = {}
local FIRST = 5 -- Legendary
Cannon.First = FIRST

function Cannon.economy(economy: any, clawTier: number): any
	if not ladders[clawTier] then
		local rules = economy.Cannon
		local tiers = {}
		for tier = 1, if clawTier >= rules.needs then clawTier else FIRST - 1 do
			local info = economy.ToyTiers[tier]
			local function price(cost: number): number
				return math.floor(cost * rules.priceShare / 1000 + 0.5) * 1000
			end
			tiers[tier] = { rarity = info.rarity, unlockCost = if tier == FIRST then rules.build else price(info.unlockCost),
				stageCost = { price(info.stageCost[1]), price(info.stageCost[2]) } }
		end
		ladders[clawTier] = { ToyTiers = tiers, StageValue = economy.StageValue }
	end
	return ladders[clawTier]
end

-- the cannon's place on its path, in the words the claw's rules use
function Cannon.view(data: any): any
	if data.cannonTier == 0 then
		return { tier = FIRST - 1, clawStage = 3, coins = data.coins }
	end
	return { tier = data.cannonTier, clawStage = data.cannonStage, coins = data.coins }
end

function Cannon.upgradePath(data: any, economy: any): { Rules.ClawStop }
	return Rules.clawPath(Cannon.view(data), Cannon.economy(economy, data.tier))
end

-- the furthest step the coins reach, if any
function Cannon.upgradeReach(data: any, economy: any): Rules.ClawStop?
	return Rules.clawReach(Cannon.view(data), Cannon.economy(economy, data.tier))
end

-- buys every step up to `index` at the sum of their prices, or nothing at all
function Cannon.upgradeTo(data: any, economy: any, index: number): Rules.ClawStop?
	local view = Cannon.view(data)
	local stop = Rules.upgradeClawTo(view, Cannon.economy(economy, data.tier), index)
	if stop then
		data.coins, data.cannonTier, data.cannonStage = view.coins, view.tier, view.clawStage
	end
	return stop
end

return Cannon
