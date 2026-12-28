-- The hall's conveyor loop as numbers: one rectangle, travelled clockwise seen from above with
-- +X right and +Z down (north side toward +X). The server builds the surfaces that carry players
-- from it and the client draws the moving slats and arrows along it, so the two always agree.
local Layout = require(script.Parent.MapLayout)

local loop = Layout.beltLoop
local x0, x1, z0, z1 = loop.x0, loop.x1, loop.z0, loop.z1
local R = loop.width / 2 -- corners turn on this radius, inside a width x width square

local BeltPath = {}

local runX, runZ = x1 - x0 - 2 * R, z1 - z0 - 2 * R
local arc = math.pi / 2 * R

-- in travel order: a straight, then the corner that follows it
local legs = {
	{ length = runX, x = x0 + R, z = z0, dx = 1, dz = 0 },
	{ length = arc, cx = x1 - R, cz = z0 + R, from = -math.pi / 2 },
	{ length = runZ, x = x1, z = z0 + R, dx = 0, dz = 1 },
	{ length = arc, cx = x1 - R, cz = z1 - R, from = 0 },
	{ length = runX, x = x1 - R, z = z1, dx = -1, dz = 0 },
	{ length = arc, cx = x0 + R, cz = z1 - R, from = math.pi / 2 },
	{ length = runZ, x = x0, z = z1 - R, dx = 0, dz = -1 },
	{ length = arc, cx = x0 + R, cz = z0 + R, from = math.pi },
}

BeltPath.length = 2 * (runX + runZ) + 4 * arc

-- the centre of the belt `s` studs along the loop, and the direction of travel there
function BeltPath.at(s: number): (number, number, number, number)
	s %= BeltPath.length
	for _, leg: any in legs do
		if s <= leg.length then
			if leg.cx then
				local angle = leg.from + s / R
				local cos, sin = math.cos(angle), math.sin(angle)
				return leg.cx + R * cos, leg.cz + R * sin, -sin, cos
			end
			return leg.x + leg.dx * s, leg.z + leg.dz * s, leg.dx, leg.dz
		end
		s -= leg.length
	end
	return x0 + R, z0, 1, 0
end

return BeltPath
