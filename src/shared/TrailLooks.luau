--!strict
-- What the goal trail is made of, as data: its colors for each goal, its shapes in voxels and the
-- numbers it moves by. client/GuideTrail.luau draws it; the way it takes is Walkways.
local ArcadeColors = require(script.Parent.ArcadeColors)

local TrailLooks = {}

export type Look = { main: Color3, colors: { Color3 }, bare: boolean? }

local hex = Color3.fromHex

-- `main` is the color of the same step on the guide card. `colors` run along the trail and back to
-- the first. Deep colors: neon glows paler than it is set. `bare`: no big arrow over the goal.
TrailLooks.Goals = {
	win = { main = hex("#10C4FF"), colors = { hex("#00E1FF"), hex("#1478FF"), hex("#7A2BFF"), hex("#FF2BD6") } },
	-- Nate wants no arrow pointing down at the smash pad: the trail and the outline say where
	smash = { bare = true, main = hex("#FF8A14"), colors = { hex("#FFC400"), hex("#FF6A00"), hex("#FF1F4B"), hex("#FF2BB8") } },
	-- loose parts left to fetch, and the way to an upgrade
	grab = { main = hex("#8A4DFF"), colors = { hex("#6A35FF"), hex("#C52BFF"), hex("#FF3C9E"), hex("#1FA2FF") } },
	upgrade = { main = hex("#8A4DFF"), colors = { hex("#6A35FF"), hex("#C52BFF"), hex("#FF3C9E"), hex("#1FA2FF") } },
	sell = { main = hex("#5CFF3B"), colors = { hex("#1BFF6B"), hex("#A6FF00"), hex("#FFD000"), hex("#00E0A0") } },
} :: { [string]: Look }

-- The way home runs through that Arcade's own color, its two neighbours and nearly white, so it
-- stands out from an entrance lit in the same color.
function TrailLooks.of(goal: string, room: number): Look
	local look = TrailLooks.Goals[goal]
	if look then
		return look
	end
	local color = ArcadeColors.of(room)
	local h, s, v = color:ToHSV()
	return { main = color,
		colors = { color, Color3.fromHSV((h + 0.1) % 1, s, 1), color:Lerp(Color3.new(1, 1, 1), 0.7), Color3.fromHSV((h - 0.12) % 1, s, 1) } }
end

TrailLooks.SHADES = 32

-- the whole run of colors in small steps, so a cube is only recolored when its step changes
function TrailLooks.ramp(colors: { Color3 }): { Color3 }
	local out = table.create(TrailLooks.SHADES)
	for i = 0, TrailLooks.SHADES - 1 do
		local place = i / TrailLooks.SHADES * #colors
		local a = math.floor(place)
		table.insert(out, colors[a + 1]:Lerp(colors[(a + 1) % #colors + 1], place - a))
	end
	return out
end

-- The trail is a quiet hint, not a show. Nate found cubes of 0.84 too busy and 0.6 too small.
TrailLooks.CUBE = 0.72 -- studs along a cube's side
TrailLooks.STEP = 0.74 -- from one cube to the next: a hairline shows, and the arrow stays one piece
TrailLooks.BIG = 0.98 -- the cubes of the arrow over the goal, times those on the floor

-- one arrowhead: cubes across (x) and along the way (z), in steps
TrailLooks.Chevron = { { 0, 1 }, { -1, 0 }, { 0, 0 }, { 1, 0 }, { -2, -1 }, { -1, -1 }, { 1, -1 }, { 2, -1 } }

-- the big arrow over the goal, from the top row down
TrailLooks.Arrow = {
	"..###..",
	"..###..",
	"..###..",
	"#######",
	".#####.",
	"..###..",
	"...#...",
}

TrailLooks.Trail = {
	gap = 8, -- studs between arrowheads
	speed = 6, -- studs a second toward the goal
	length = 50, -- studs shown ahead of the player
	phoneLength = 40,
	grow = 130, -- studs a second when it shoots out from the player
	fade = 0.18, -- seconds to leave
	pulse = 3, -- seconds between the waves that run along it
	pulseSpeed = 45,
	stripe = 60, -- studs for all the colors to pass once
}

return TrailLooks
