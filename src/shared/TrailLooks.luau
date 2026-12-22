--!strict
-- What the goal trail is made of, as data: its colors for each goal, its shapes in voxels and the
-- numbers it moves by. client/GuideTrail.luau draws it; the way it takes is Walkways.
local ArcadeColors = require(script.Parent.ArcadeColors)

local TrailLooks = {}

export type Look = { main: Color3, colors: { Color3 }, spark: Color3 }

local hex = Color3.fromHex

-- `main` is the color of the same step on the guide card. `colors` run along the trail and back to
-- the first; `spark` is the pair of cubes that twist round it. Deep colors: neon glows paler than it is set.
TrailLooks.Goals = {
	win = { main = hex("#10C4FF"), colors = { hex("#00E1FF"), hex("#1478FF"), hex("#7A2BFF"), hex("#FF2BD6") }, spark = hex("#FFE11A") },
	smash = { main = hex("#FF8A14"), colors = { hex("#FFC400"), hex("#FF6A00"), hex("#FF1F4B"), hex("#FF2BB8") }, spark = hex("#18E6FF") },
	grab = { main = hex("#8A4DFF"), colors = { hex("#6A35FF"), hex("#C52BFF"), hex("#FF3C9E"), hex("#1FA2FF") }, spark = hex("#5CFF3B") },
	sell = { main = hex("#5CFF3B"), colors = { hex("#1BFF6B"), hex("#A6FF00"), hex("#FFD000"), hex("#00E0A0") }, spark = hex("#FFC21A") },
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
	return { main = color, spark = Color3.new(1, 1, 1),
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

TrailLooks.CUBE = 0.84 -- studs along a cube's side
TrailLooks.STEP = 0.95 -- from one cube to the next; the gap is what makes them read as voxels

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
	gap = 5.5, -- studs between arrowheads
	speed = 9, -- studs a second toward the goal
	length = 95, -- studs shown ahead of the player
	phoneLength = 55,
	grow = 130, -- studs a second when it shoots out from the player
	fade = 0.18, -- seconds to leave
	pulse = 1.5, -- seconds between the waves that run along it
	pulseSpeed = 70,
	stripe = 40, -- studs for all the colors to pass once
}

return TrailLooks
