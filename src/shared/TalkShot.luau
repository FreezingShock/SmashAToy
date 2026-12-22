-- The camera angles of a conversation, as pure math so tests can check them. An angle says how much
-- of the character to show and from which side; the character always stands left of the middle, clear
-- of the answers on the right and the speech bar below. Which angle a line uses is in Dialogue.luau.
local TalkShot = {}

export type Shot = {
	turn: number, -- degrees round from the way the character faces; + is their left
	lift: number, -- studs the camera sits above their eyes
	tall: number, -- studs of the scene seen from top to bottom, at the character
	fov: number,
}

TalkShot.List = {
	hello = { turn = 24, lift = 0.5, tall = 8, fov = 40 }, -- hat to waist
	tell = { turn = -22, lift = 0.3, tall = 7, fov = 38 }, -- from the other side
	close = { turn = 12, lift = 0, tall = 5.6, fov = 32 }, -- for a tip or a secret
	wide = { turn = 32, lift = 1.6, tall = 10.5, fov = 46 }, -- them and what is around them
} :: { [string]: Shot }

-- where the eyes land on screen, from the middle (-1 left, 1 right; -1 bottom, 1 top)
TalkShot.At = Vector2.new(-0.26, 0.26)
TalkShot.Seconds = 0.7 -- to swing to a new angle
TalkShot.Push = 0.07 -- then the camera creeps this much closer...
TalkShot.PushSeconds = 7 -- ...over this long
TalkShot.Nearest = 4 -- studs; never closer than this
-- Things this close to the camera (a shop's display stand) are hidden while talking: they fill the
-- view from the side, where the line of sight to the character never touches them.
TalkShot.Clutter = 4.5
TalkShot.ClutterSize = 10 -- studs; anything longer is the room itself and stays
local ROOM = 0.5 -- studs kept free behind the camera
local TURN_TO_YOU = math.rad(25) -- how far an angle follows a player who is off to one side

local function flat(v: Vector3): Vector3
	local level = Vector3.new(v.X, 0, v.Z)
	return if level.Magnitude > 0.01 then level.Unit else Vector3.new(0, 0, -1)
end

local function angle(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

-- the way the angles are measured from: where the character faces, turned a little toward the player
function TalkShot.front(facing: Vector3, toPlayer: Vector3): Vector3
	local face, you = angle(flat(facing)), angle(flat(toPlayer))
	local off = (you - face + math.pi) % (2 * math.pi) - math.pi
	return CFrame.Angles(0, face + math.clamp(off, -TURN_TO_YOU, TURN_TO_YOU), 0).LookVector
end

-- how far back the camera stands
function TalkShot.distance(shot: Shot): number
	return shot.tall / 2 / math.tan(math.rad(shot.fov) / 2)
end

-- where the camera stands; `side` is -1 to look from the mirrored side
function TalkShot.eye(eyes: Vector3, front: Vector3, shot: Shot, side: number, distance: number): Vector3
	local out = CFrame.Angles(0, math.rad(shot.turn) * side, 0):VectorToWorldSpace(front)
	return eyes + out * distance + Vector3.new(0, shot.lift, 0)
end

-- The view from there, and its field of view. From a shorter distance (something was in the way) it
-- widens, so as much of the character still shows.
function TalkShot.view(eyes: Vector3, eye: Vector3, shot: Shot, aspect: number): (CFrame, number)
	local distance = (eye - eyes).Magnitude
	local up = shot.tall / 2 / distance
	local at = CFrame.lookAt(eye, eyes)
	local turned = at * CFrame.Angles(0, math.atan(TalkShot.At.X * up * aspect), 0) * CFrame.Angles(-math.atan(TalkShot.At.Y * up), 0, 0)
	-- level again: the two turns together lean a little
	return CFrame.lookAt(eye, eye + turned.LookVector), math.deg(math.atan(up)) * 2
end

-- Picks the side and distance. `clear(from, to)` says how many studs from `from` are free.
function TalkShot.place(eyes: Vector3, front: Vector3, shot: Shot, clear: (Vector3, Vector3) -> number): (number, number)
	local want = TalkShot.distance(shot)
	local bestSide, best = 1, -1
	for _, side in { 1, -1 } do
		-- half a stud of air behind the lens
		local behind = TalkShot.eye(eyes, front, shot, side, want + ROOM)
		local free = math.min(want, clear(eyes, behind) - ROOM)
		if free > best + 0.5 then
			bestSide, best = side, free
		end
		if free >= want then
			break
		end
	end
	return bestSide, math.clamp(best, math.min(TalkShot.Nearest, want), want)
end

return TalkShot
