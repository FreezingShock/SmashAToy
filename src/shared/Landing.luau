--!strict
-- How likely a picked toy is to end as each toy in the claw machine, counted over every way the player's dice
-- can fall, with the same rules that play them (Drift.play and Claw.settle), so the odds shown can never drift
-- from the game. Exact, apart from a scramble landing the claw where two toys overlap. Pure: no Instances.
local Claw = require(script.Parent.Claw)
local Drift = require(script.Parent.Drift)

local Landing = {}

type State = { x: number, z: number, stars: number, mixes: number, weight: number }

-- Returns the chance of each toy (by its index in `pit`, adding up to 1) when toy `picked` is picked with the
-- dice of `set`. `shapes` runs parallel to `pit`.
function Landing.odds(config: any, economy: any, pit: { Claw.Prize }, shapes: { Claw.Shape }, set: Drift.Set, picked: number): { number }
	local prize = pit[picked]
	local states: { [number]: State } = {}
	local function add(into: { [number]: State }, x: number, z: number, stars: number, mixes: number, weight: number)
		local key = (math.floor(x * 1000 + 20000.5) * 100000 + math.floor(z * 1000 + 20000.5)) * 16 + stars * 2 + mixes
		local state = into[key]
		if state then
			state.weight += weight
		else
			into[key] = { x = x, z = z, stars = stars, mixes = mixes, weight = weight }
		end
	end
	add(states, prize.x, prize.z, 0, 0, 1)
	-- only the faces that move something matter: all others leave the claw where it hangs
	local faces, still = {}, 1
	for _, one in Drift.chances(economy, set) do
		if one.id == "star" or one.id == "pull" or table.find(Drift.Ways, one.id) then
			table.insert(faces, one)
			still -= one.chance
		end
	end
	table.insert(faces, { id = "hold", chance = still })
	for _ = 1, set.count do
		local next: { [number]: State } = {}
		for _, state in states do
			for _, one in faces do
				local face = one.id
				local stars = state.stars + (if face == "star" then 1 else 0)
				local card: Drift.Card = { id = "none" }
				if face == "pull" then
					card = { id = "pull", x = prize.x, z = prize.z }
				elseif face ~= "hold" and face ~= "star" then
					card = { id = "push", way = face }
				end
				local moved = Drift.play(config, economy, { card }, 1, state.x, state.z, pit)
				-- the fourth star scrambles, once
				local mixes = if face == "star" and stars == 4 then 1 else state.mixes
				add(next, moved.x, moved.z, stars, mixes, state.weight * one.chance)
			end
		end
		states = next
	end
	local n = #pit
	local out = table.create(n, 0)
	for _, state in states do
		local spot = Claw.settle(config, pit, shapes, state.x, state.z)
		for i = 1, n do
			-- a scramble moves every toy, so each other one is as likely to be under the claw
			local here = if state.mixes == 0 then (if i == spot then 1 else 0) else (if i == spot then 0 else 1 / (n - 1))
			out[i] += state.weight * here
		end
	end
	return out
end

-- the chance of each star special in a play: a trait on every toy, a twin grab, a scramble
function Landing.specials(economy: any, set: Drift.Set): { trait: number, twin: number, scramble: number }
	local count, star = set.count, economy.Drift.star
	local function atLeast(need: number): number
		local total = 0
		for k = need, count do
			local ways = 1
			for i = 1, k do
				ways *= (count - k + i) / i
			end
			total += ways * star ^ k * (1 - star) ^ (count - k)
		end
		return total
	end
	-- the third star sets one of trait or twin, the fifth the other
	local one = (atLeast(3) + atLeast(5)) / 2
	return { trait = one, twin = one, scramble = atLeast(4) }
end

return Landing
