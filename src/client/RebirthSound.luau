-- What the trip to the rebirth area sounds like, by moment. A moment plays its own sound from
-- Shared/Sounds once that exists. Until then it plays what is listed here, borrowed from the rest of
-- the game. A moment `within` another is part of that one's own, longer sound, and silent beside it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Sounds"))

local Fx = require(script.Parent.Fx)

local RebirthSound = {}

type Moment = { within: string?, borrowed: { { any } } } -- sound, pitch

RebirthSound.Moments = {
	rebirth_apart = { borrowed = { { "up_swirl", 0.7 } } }, -- the camera leaves, the body comes apart
	rebirth_open = { borrowed = { { "brace_perfect", 0.6 }, { "anvil_call", 0.6 } } }, -- light between the doors, then they swing
	rebirth_doors = { within = "rebirth_open", borrowed = { { "boom", 0.7 }, { "claw_motor", 0.6 } } },
	rebirth_dive = { borrowed = { { "reveal_fall" } } }, -- into the shaft
	rebirth_title = { borrowed = { { "up_word" }, { "up_cheer", 0.9 } } }, -- just before REBIRTH 3 lands
	rebirth_arrive = { borrowed = { { "reveal_dark" }, { "reveal_show", 0.8 } } }, -- the shaft ends, the galaxy lights up
	star_run = { borrowed = { { "beat_good" } } }, -- buying: each step of the light up the branch, higher and higher
	star_gather = { borrowed = { { "up_swirl", 1.3 } } }, -- voxels rush together
	star_buy_1 = { borrowed = { { "up_built" }, { "bought" } } }, -- the button bursts open: small, bigger, one of the three great ones
	star_buy_2 = { borrowed = { { "up_built" }, { "bought" } } },
	star_buy_3 = { borrowed = { { "up_built" }, { "bought" }, { "up_cheer" } } },
	star_wake = { borrowed = { { "arrow_gold" } } }, -- an upgrade that can be bought now lights up
	rebirth_fold = { within = "rebirth_hatch", borrowed = { { "up_crumble", 0.8 } } }, -- GO BACK UP: the buttons fold away
	rebirth_hatch = { borrowed = { { "claw_motor", 0.6 }, { "up_word", 0.7 } } }, -- one square of light, far above
	rebirth_rise = { borrowed = { { "up_swirl", 0.6 } } },
	rebirth_rebuild = { borrowed = { { "up_cubes" } } }, -- the body, out in the Arcade again
	rebirth_shut = { borrowed = { { "anvil_land", 0.8 } } }, -- the pad slams
} :: { [string]: Moment }

local function own(id: string): boolean
	return Sounds.get(id) ~= nil and Fx.ready(id)
end

-- which burst an upgrade gets
function RebirthSound.star(node: any): string
	return if node.big then "star_buy_3" elseif node.cost > 3 then "star_buy_2" else "star_buy_1"
end

function RebirthSound.play(id: string, pitch: number?)
	local moment = RebirthSound.Moments[id]
	if own(id) then
		Fx.play(id, pitch)
	elseif not moment.within or not own(moment.within) then
		for _, borrowed in moment.borrowed do
			Fx.play(borrowed[1], (borrowed[2] or 1) * (pitch or 1))
		end
	end
end

return RebirthSound
