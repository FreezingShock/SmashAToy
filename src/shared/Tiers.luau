--!strict
-- The six tiers that weapons, gear and workers climb. A tier is a fifth of a thing's levels, and
-- reaching one changes how the thing looks (Models/TierLook.luau) and what it can do.
-- Pure data: the names, the colors and the sums.
local Tiers = {}

export type Tier = {
	name: string,
	face: string, -- a color of Theme.Faces for buttons and plates
	main: { number }, -- what the body leans toward
	trim: { number }, -- bands and edges
	glow: { number }, -- lit pieces, and the word the cubes spell
	blend: number, -- how far the body leans, 0 to 1
	grand: number, -- how big the voxel shift is, 1 to 3 (ClawMorph)
}

-- List[1] is tier 0, what everything starts as
Tiers.List = {
	{ name = "BASIC", face = "grey", main = { 150, 146, 178 }, trim = { 190, 188, 210 }, glow = { 214, 208, 255 }, blend = 0, grand = 1 },
	{ name = "STEEL", face = "cyan", main = { 128, 152, 190 }, trim = { 226, 236, 250 }, glow = { 120, 226, 255 }, blend = 0.55, grand = 1 },
	{ name = "NEON", face = "lime", main = { 44, 34, 92 }, trim = { 124, 255, 91 }, glow = { 124, 255, 91 }, blend = 0.6, grand = 1 },
	{ name = "GOLD", face = "yellow", main = { 255, 190, 40 }, trim = { 255, 240, 150 }, glow = { 255, 217, 46 }, blend = 0.72, grand = 2 },
	{ name = "CRYSTAL", face = "pink", main = { 240, 130, 240 }, trim = { 220, 250, 255 }, glow = { 255, 120, 225 }, blend = 0.66, grand = 2 },
	{ name = "COSMIC", face = "violet", main = { 54, 26, 128 }, trim = { 90, 235, 255 }, glow = { 190, 120, 255 }, blend = 0.8, grand = 3 },
} :: { Tier }
Tiers.Top = #Tiers.List - 1

-- the tier of a level, 0 to Top; the last level is always the top tier
function Tiers.of(level: number, max: number): number
	return math.clamp(math.floor(level * Tiers.Top / max + 1e-6), 0, Tiers.Top)
end

-- the level a tier starts at
function Tiers.start(tier: number, max: number): number
	return math.ceil(tier * max / Tiers.Top - 1e-6)
end

-- the level that the next tier starts at, or nil at the top
function Tiers.next(level: number, max: number): number?
	local tier = Tiers.of(level, max)
	return if tier < Tiers.Top then Tiers.start(tier + 1, max) else nil
end

function Tiers.get(tier: number): Tier
	return Tiers.List[tier + 1]
end

return Tiers
