--!strict
-- The smash meter: hits fill it, and a full meter starts a short frenzy of faster smashing.
-- Pure logic, so it can be tested outside Studio. It is never saved.

local Frenzy = {}

export type Rules = { Seconds: number, Full: number, PerToy: number, MaxPerHit: number }
export type State = { meter: number, ends: number, bought: boolean? }

function Frenzy.new(): State
	return { meter = 0, ends = 0 }
end

function Frenzy.left(state: State, now: number): number
	return math.max(0, state.ends - now)
end

-- `share` is the part of a whole toy that one hit took. True when this hit starts a frenzy.
function Frenzy.add(state: State, rules: Rules, share: number, now: number): boolean
	local left = Frenzy.left(state, now)
	-- a bought one is long, so the meter goes on filling: what is earned meanwhile is added to its end
	if share <= 0 or (left > 0 and not state.bought) then
		return false
	end
	state.meter += math.min(rules.MaxPerHit, share * rules.PerToy)
	if state.meter < rules.Full - 1e-6 then
		return false
	end
	state.meter = 0
	state.ends = now + left + rules.Seconds
	state.bought = left > 0
	return true
end

-- A bought one, `seconds` long: the meter keeps what is in it. False while one is running.
function Frenzy.start(state: State, seconds: number, now: number): boolean
	if Frenzy.left(state, now) > 0 then
		return false
	end
	state.ends = now + seconds
	state.bought = true
	return true
end

return Frenzy
