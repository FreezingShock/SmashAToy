-- How big a room is at each expansion level, and where its fixtures stand. Pure numbers in the
-- room's own frame (origin = centre of the starting room, door toward +Z), from MapLayout.json.
-- The door wall never moves: the side walls move out and the back wall moves back.
local Layout = require(script.Parent.MapLayout)

local Rooms = {}

local BASE = Layout.roomSize

Rooms.MAX = #Layout.roomLevels - 1 -- expansion levels run 0..MAX

function Rooms.clamp(level: number): number
	return math.clamp(math.floor(level), 0, Rooms.MAX)
end

function Rooms.size(level: number): (number, number)
	local size = Layout.roomLevels[Rooms.clamp(level) + 1]
	return size.w, size.d
end

-- x of the side walls, and z of the back and door walls
function Rooms.bounds(level: number): (number, number, number)
	local w, d = Rooms.size(level)
	return w / 2, BASE / 2 - d, BASE / 2
end

-- whether a point of the world is inside room number `index`
function Rooms.contains(index: number, level: number, point: Vector3): boolean
	local room = Layout.rooms[index]
	local side, back, door = Rooms.bounds(level)
	local at = (CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0)):PointToObjectSpace(point)
	return math.abs(at.X) <= side and at.Z >= back and at.Z <= door
end

function Rooms.shelfWidth(spec: any, level: number): number
	return spec.w + Rooms.clamp(level) * Layout.shelfGrowth
end

-- z of the smash pad in a room `depth` deep: it stays in the middle as the back wall moves away
function Rooms.padZ(depth: number): number
	return Layout.smashBay.z - (depth - BASE) / 2
end

-- where the smash pad belongs at a level
function Rooms.padPosition(level: number): (number, number)
	local _, d = Rooms.size(level)
	return Layout.smashBay.x, Rooms.padZ(d)
end

-- where an item of MapLayout.items stands: those on a wall move with it
function Rooms.position(spec: any, level: number): (number, number)
	local w, d = Rooms.size(level)
	local x, z = spec.x, spec.z
	if spec.wall == "back" then
		z -= d - BASE
	elseif spec.wall == "left" then
		x -= (w - BASE) / 2
	elseif spec.wall == "front-right" then
		-- a corner by the door: only the side wall moves away from it
		x += (w - BASE) / 2
	elseif spec.wall == "back-right" then
		x += (w - BASE) / 2
		z -= d - BASE
	elseif spec.wall == "right" then
		x += (w - BASE) / 2
		-- the shelves keep their front end and grow toward the back
		z -= (Rooms.shelfWidth(spec, level) - spec.w) / 2
	end
	return x, z
end

return Rooms
