-- How an attack moves: reads the data in Shared/Attacks/<tool>. The server uses `hit` to time the
-- break; client/Attack plays the rest. Pure, so tests and previews run the same code.
--
-- An attack:
--   hit     seconds from the press to the moment the weapon touches the toy (or lets go of a shot)
--   bare    true for the Fists: nothing is held, and `tip` is in the punching hand
--   grip    height on the model where the hand holds it
--   off     where the left hand holds it, for two-handed tools
--   brace   true when that hand only joins in for the attack, and swings free in between
--   tip     the point that meets the toy; tipOn names the group it is on
--   far     true for a weapon that shoots or throws: the body turns to the toy but stays put
--   points  other named places on the model, for effects ("muzzle"); add `on` for a group
--   joints  { name = { at = pivot on the model, parent = another joint? } } for each moving group
--   spins   { name = { x, y, z } } degrees a second while attacking; slows down afterwards
--   chain   names of joints that hang and whip like a chain, from the hand outward
--   carry   the pose of the arms between attacks
--   moves   used one after another. Each is a list of { seconds, pose, ease? }
--   combo   instead of moves, for a close-up weapon: the style Shared/Combo makes its strikes up from
--   trail   { a, b, on?, from, to, life?, sheds? }: a streak behind the weapon, between two times, in the
--           colors of its stage; `sheds` is a looping effect at the tip for as long
--   work    a looping effect at the tip while the weapon runs
--   aura    a looping effect at the tip all the time, from the third stage up
--   idle    { name = { x, y, z } } degrees a second a joint turns all the time
--   twirls  true: the player turns the handle now and then while standing still
--   swirl   where the top stages' light goes round it (client/StageIdle)
--   hide    { name = { from, to } }: a group that is out of the hand between two times
--   thrown  true when a hidden group is the weapon itself, so its idle glow goes with it
--   buzz    studs the whole body rattles while attacking
--   freeze  seconds the pose holds still at the hit
--   jolt    { away, down } studs the toy jumps
--   events  { { seconds, name } }: calls that function in client/Attacks/<tool>
-- A pose, in degrees (studs for hop). Positive x raises an arm or leg forward, positive z moves it
-- to the right, negative body x leans forward, positive y turns left:
--   body, waist, head, right, left, rightElbow, leftElbow, rightLeg, leftLeg, rightKnee, leftKnee
--   hop { x, y, z }, tool (about the grip), and any joint: { rx, ry, rz, px?, py?, pz? }
--   flail { angle, side }: where a chain points, 0 down, 90 forward, 180 up
-- Channels a key leaves out keep moving toward the next key that names them.
local AttackPose = {}

export type Pose = { [string]: { number } }
export type Key = { any }

local folder = script.Parent:WaitForChild("Attacks")
local ZERO = { 0, 0, 0, 0, 0, 0 }
local cache: { [string]: any } = {}

AttackPose.Channels = {
	"body", "waist", "head", "right", "left", "rightElbow", "leftElbow", "rightLeg", "leftLeg",
	"rightKnee", "leftKnee", "hop", "tool", "flail",
}

function AttackPose.get(id: string): any
	local found = cache[id]
	if not found then
		found = table.clone(require(folder:WaitForChild(id)) :: any)
		found.grip = found.grip or 0
		found.joints = found.joints or {}
		found.points = found.points or {}
		found.carry = found.carry or {}
		cache[id] = found
	end
	return found
end

local Ease: { [string]: (number) -> number } = {
	linear = function(t)
		return t
	end,
	smooth = function(t)
		return t * t * (3 - 2 * t)
	end,
	-- slow, then fast: a blow
	into = function(t)
		return t * t * t
	end,
	-- fast, then slow: a recovery
	out = function(t)
		return 1 - (1 - t) ^ 3
	end,
}
AttackPose.Ease = Ease

local function mix(a: { number }, b: { number }, t: number): { number }
	local out = {}
	for i = 1, 6 do
		local from = a[i] or 0
		out[i] = from + ((b[i] or 0) - from) * t
	end
	return out
end

function AttackPose.length(move: { Key }): number
	return move[#move][1]
end

-- the pose `t` seconds into a move that started from the pose `from`
function AttackPose.sample(move: { Key }, from: Pose, t: number): Pose
	local names: { [string]: boolean } = {}
	for name in from do
		names[name] = true
	end
	for _, key in move do
		for name in key[2] do
			names[name] = true
		end
	end
	local out: Pose = {}
	for name in names do
		local lastTime, last = 0, from[name] or ZERO
		local value: { number }? = nil
		local named = false
		for _, key in move do
			local goal = key[2][name]
			if goal then
				named = true
				if t < key[1] then
					local along = (t - lastTime) / math.max(key[1] - lastTime, 1e-4)
					value = mix(last, goal, Ease[key[3] or "smooth"](along))
					break
				end
				lastTime, last = key[1], goal
			end
		end
		-- left over from the attack before: let it go
		if not named then
			value = mix(last, ZERO, Ease.smooth(math.min(1, t / move[1][1])))
		end
		out[name] = value or last
	end
	return out
end

-- every channel of both poses, `t` of the way from a to b
function AttackPose.blend(a: Pose, b: Pose, t: number): Pose
	local out: Pose = {}
	for name, value in a do
		out[name] = mix(value, b[name] or ZERO, t)
	end
	for name, value in b do
		if not a[name] then
			out[name] = mix(ZERO, value, t)
		end
	end
	return out
end

-- full turns taken out, so the next move does not unwind them
function AttackPose.unwound(pose: Pose): Pose
	local out: Pose = {}
	for name, value in pose do
		local copy = table.clone(value)
		if name ~= "hop" then
			for i = 1, math.min(3, #copy) do
				copy[i] = (copy[i] + 180) % 360 - 180
			end
		end
		out[name] = copy
	end
	return out
end

function AttackPose.turn(value: { number }?): CFrame
	local v = value or ZERO
	return CFrame.new(v[4] or 0, v[5] or 0, v[6] or 0)
		* CFrame.Angles(math.rad(v[1] or 0), math.rad(v[2] or 0), math.rad(v[3] or 0))
end

function AttackPose.vector(value: { number }?): Vector3
	local v = value or ZERO
	return Vector3.new(v[1] or 0, v[2] or 0, v[3] or 0)
end

return AttackPose
