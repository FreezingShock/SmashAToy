-- Sprinting's numbers and stamina, plain math so tests can step it. client/Sprint.luau reads the
-- keys, moves the player and draws the bar.
local Sprint = {}

Sprint.Speed = 26 -- studs a second; walking is StarterPlayer.CharacterWalkSpeed (16)
Sprint.Seconds = 6 -- of running on a full bar
Sprint.Refill = 4 -- seconds from empty back to full
Sprint.Delay = 0.8 -- seconds after running before the bar starts to refill
Sprint.Recover = 0.3 -- an emptied bar must fill this far before you can run again

export type State = { stamina: number, rest: number, tired: boolean }

function Sprint.new(): State
	return { stamina = 1, rest = 0, tired = false }
end

-- `wanting` is the key or button, `moving` whether the player is walking anywhere. Returns
-- whether they run for this step.
function Sprint.step(state: State, dt: number, wanting: boolean, moving: boolean): boolean
	if wanting and moving and not state.tired then
		state.stamina = math.max(0, state.stamina - dt / Sprint.Seconds)
		state.rest = Sprint.Delay
		if state.stamina <= 0 then
			state.tired = true
		end
		return true
	end
	-- the part of this step left after the rest is over refills
	local spare = math.max(0, dt - state.rest)
	state.rest = math.max(0, state.rest - dt)
	state.stamina = math.min(1, state.stamina + spare / Sprint.Refill)
	if state.stamina >= Sprint.Recover then
		state.tired = false
	end
	return false
end

return Sprint
