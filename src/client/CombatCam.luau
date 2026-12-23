-- The camera of a fight. It leaves the player's own view to go round the toy with a combo, ride
-- beside a rocket or look up at a falling nuke, and comes back. The angles are in Shared/CombatShot.
-- Near moves are quick; anything further is a snap: it is there at once and bounces into place, the
-- way the player blinks round the toy. It stays out of the toy, other models, walls and the ground.
--
-- Roblox's camera keeps running the whole time and is never switched off: each frame the player's
-- own view is put back before Roblox reads it, and the fight's view is laid over the result. So
-- turning and zooming still work, walking still goes where the player's own view says, there is
-- nothing to unfreeze, and letting go always ends exactly where the player was looking.
-- It only looks. Attacks are never held up and never aimed by it.
--
--   CombatCam.strike(tool, target, from, strike, pace)   the player attacks the toy
--   CombatCam.shot(id, shot, at)                         their shot is on its way
--   CombatCam.hit(power)                                 a blow landed
--   CombatCam.stop()                                     another scene is about to take the camera
--   CombatCam.active()                                   true while the view is not the player's own
--   CombatCam.steady(ray)                                a pointer ray as the player's own view has it
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Combo = require(Shared:WaitForChild("Combo"))
local CombatShot = require(Shared:WaitForChild("CombatShot"))

local Anim = require(script.Parent.Anim)
local Attack = require(script.Parent.Attack)
local React = require(script.Parent.React)
local Settings = require(script.Parent.Settings)

local CombatCam = {}

local HOME = 14 -- how quickly the camera goes back
local HEAT = { 0.55 } -- how far it goes with the first strike; all the way after it
local WALK = 0.35 -- how far it still goes while the player walks
local SNAP = 8 -- studs: further than this it does not travel, it is just there
local SHORT, TURN = 1.6, 0.16 -- how far short of its place a snap lands, in studs and radians: the bounce
local AGAIN = 0.1 -- seconds between snaps at least
local ROOM = 2 -- studs kept clear of the toy
local BODY = 1.2 -- and of everything else
local SELF = 4.5 -- and of the player, with a big weapon in their hands
local LINGER = 0.15 -- seconds after the last strike before it turns back
local CLOSE = 3 -- the player's own camera is this near their head in first person
local AWAY = 90 -- studs from the pad: they were teleported
local LOOK = 0.1 -- seconds between looks for things in the way; a camera that has moved looks sooner
local MOVED = 0.75 -- studs
local SMALL = 3 -- studs: smaller things may pass between the camera and the toy

-- what is eased: how far the view is from the player's own, one number each
local ANGLE, HEIGHT, FAR, X, Y, Z, FOV, ROLL = 1, 2, 3, 4, 5, 6, 7, 8
local off, speed = table.create(8, 0), table.create(8, 0)

type Playing = {
	name: string, plan: CombatShot.Plan, began: number, delay: number, ends: number, side: number,
	shot: any, at: ((any, number) -> Vector3)?, to: Vector3, angle: number, last: boolean, style: number,
}

local playing: Playing? = nil
local waiting: Playing? = nil -- a lesser attack, for when the big one has landed
local on = false
local pad = Vector3.zero
local half = Vector3.one * 4
local own, ownFov = CFrame.identity, 70
local shown: CFrame? = nil -- what was put on screen; anything else there now is another script's
local body: Instance? = nil
local yaw0, pitch0, zoom0 = 0, 0, 0 -- the player's view as the fight began, to follow their turning
local side = 1
local combo = -1 -- which combo the side was picked for
local strikes = 0
local box = Vector3.zero -- the middle of the toy, from the pad
local clear, open, nextLook = 1, 1, 0 -- share of the way to the camera that is free of walls
local looked, snapped = Vector3.zero, 0

local function rootOf(): BasePart?
	local player = Players.LocalPlayer
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function turnOf(view: CFrame): (number, number)
	local look = view.LookVector
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end

local function reset()
	on, playing, waiting, shown, strikes, combo = false, nil, nil, nil, 0, -1
	for i = 1, 8 do
		off[i], speed[i] = 0, 0
	end
	clear, open = 1, 1
end

function CombatCam.active(): boolean
	return on
end

function CombatCam.stop()
	if on then
		local camera = Workspace.CurrentCamera
		if shown and camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CFrame, camera.FieldOfView = own, ownFov
		end
		reset()
	end
end

function CombatCam.steady(ray: any): any
	if not on or not shown then
		return ray
	end
	local change = own * shown:Inverse()
	return { Origin = change * ray.Origin, Direction = change:VectorToWorldSpace(ray.Direction) }
end

local function measure(toy: Model)
	local at, size = toy:GetBoundingBox()
	-- toys stand square to the world, so a quarter turn is the most there is
	half = if math.abs(at.RightVector.X) < 0.5 then Vector3.new(size.Z, size.Y, size.X) / 2 else size / 2
	box = at.Position - pad
end

-- gets ready to show this pad; false if the camera should stay with the player
local function enter(): boolean
	local root = rootOf()
	local toy = root and React.toy()
	local floor = toy and toy:GetAttribute("Floor")
	local camera = Workspace.CurrentCamera
	if not floor or not root or Anim.reduced() or not Settings.on("cinema") or camera.CameraType == Enum.CameraType.Scriptable then
		return false
	end
	pad = floor.Position
	measure(toy :: Model)
	if on then
		return true
	end
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local zoom = (camera.CFrame.Position - head).Magnitude
	if zoom < CLOSE then
		return false
	end
	reset()
	on, body, own, ownFov = true, root.Parent, camera.CFrame, camera.FieldOfView
	yaw0, pitch0 = turnOf(own)
	zoom0 = zoom
	return true
end

-- a big shot keeps the camera until it has landed; whatever comes meanwhile waits its turn
local function take(new: Playing)
	local now = os.clock()
	if playing and new.plan.rank < playing.plan.rank and now < playing.began + playing.delay + playing.plan.lock then
		waiting = new
	else
		playing, waiting = new, nil
	end
end

function CombatCam.strike(info: any, target: Vector3, from: Vector3?, strike: number?, pace: number?)
	if not enter() then
		return
	end
	local now, data = os.clock(), AttackPose.get(info.id)
	local lasts = info.interval * (pace or 1)
	strikes += 1
	if not data.combo or not strike then
		-- the shot itself follows in a moment
		take({ name = "ready", plan = CombatShot.Plans.ready, began = now, delay = data.hit, ends = now + data.hit + 0.5, side = side,
			to = target - pad, angle = 0, last = false, style = 1 })
		return
	end
	local n = strike // data.combo.length
	if n ~= combo then
		combo = n
		side = -side
	end
	local at = (from or (rootOf() :: BasePart).Position) - pad
	take({ name = "swing", plan = CombatShot.Plans.swing, began = now, delay = data.hit, ends = now + lasts * 1.15 + LINGER, side = side,
		to = target - pad, angle = math.atan2(at.X, at.Z), last = Combo.strike(data, strike).last, style = n % CombatShot.Styles + 1 })
end

function CombatCam.shot(id: string, shot: any, at: ((any, number) -> Vector3)?)
	local plan = CombatShot.Plans[id]
	if not plan or not enter() then
		return
	end
	side = -side
	take({ name = id, plan = plan, began = os.clock(), delay = shot.delay, ends = os.clock() + shot.delay + plan.stay, side = side,
		shot = shot, at = at, to = shot.to - pad, angle = 0, last = false, style = 1 })
end

-- a blow punches the view in, a blast throws it back
function CombatCam.hit(info: any)
	if not on then
		return
	end
	local power = math.min(info.shake, 2) * Settings.get("shake") * Settings.get("cinema")
	speed[FOV] += (if info.blast then 90 else -70) * power
	speed[FAR] += (if info.blast then 24 else -18) * power
end

local function sceneOf(play: Playing, now: number): CombatShot.Scene
	local root = rootOf() :: BasePart
	local stand = root.Position - pad
	local t = now - play.began
	local to = play.to
	local at = if play.at then play.at(play.shot, t) - pad else to
	return {
		t = t, delay = play.delay, side = play.side, stand = stand, me = (Attack.from(root.Parent :: Model) or root.Position) - pad,
		from = if play.shot then play.shot.from - pad else stand, to = to, half = half, at = at,
		last = play.last, angle = play.angle, style = play.style,
	}
end

local function solid(part: BasePart): boolean
	return part.Transparency < 0.5
end

-- How much of the way from what is looked at to the camera it can go: not through a wall, and not
-- ending inside anything. The toy itself is kept clear of by CombatShot.clear.
local function lookRound(look: Vector3, eye: Vector3): number
	local way = eye - look
	local skip: { Instance } = {}
	for _, someone in Players:GetPlayers() do
		if someone.Character then
			table.insert(skip, someone.Character)
		end
	end
	local toy = React.toy()
	if toy then
		table.insert(skip, toy)
	end
	local long, share = way.Magnitude, 1
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local passed = table.clone(skip)
	for _ = 1, 6 do
		params.FilterDescendantsInstances = passed
		local hit = Workspace:Raycast(look, way, params)
		if not hit then
			break
		end
		local part = hit.Instance :: BasePart
		if solid(part) and math.max(part.Size.X, part.Size.Y, part.Size.Z) > SMALL then
			share = math.max(0.1, ((hit.Position - look).Magnitude - BODY) / long)
			break
		end
		table.insert(passed, part)
	end
	-- something small, or something it started in, may still be round the camera
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = skip
	for _ = 1, 8 do
		local free = true
		for _, part in Workspace:GetPartBoundsInRadius(look + way * share, BODY, around) do
			if solid(part) then
				free = false
				break
			end
		end
		if free or share <= 0.1 then
			break
		end
		share = math.max(0.1, share - BODY * 1.5 / long)
	end
	return share
end

local function hasEnded(play: Playing, now: number, walking: boolean): boolean
	return now >= play.ends or (walking and play.name ~= "swing" and now > play.began + play.delay + play.plan.lock)
end

-- before Roblox moves its camera: the player's own view goes back, so nothing of ours gets into it
local function before()
	if not on then
		return
	end
	local camera, root = Workspace.CurrentCamera, rootOf()
	if camera.CameraType == Enum.CameraType.Scriptable then
		reset() -- another scene has it
	elseif shown and ((camera.CFrame.Position - shown.Position).Magnitude > 0.01 or camera.CFrame.LookVector:Dot(shown.LookVector) < 0.9999) then
		camera.FieldOfView = ownFov
		reset() -- something turned the player's view, which is theirs to keep
	elseif not root or root.Parent ~= body or (root.Position - pad).Magnitude > AWAY then
		CombatCam.stop()
	elseif shown then
		camera.CFrame, camera.FieldOfView = own, ownFov
	end
end

-- after Roblox has moved it: the fight's view goes over the top
local function after(dt: number)
	if not on then
		return
	end
	local camera, now = Workspace.CurrentCamera, os.clock()
	local root = rootOf()
	if not root or camera.CameraType == Enum.CameraType.Scriptable then
		return
	end
	own, ownFov = camera.CFrame, camera.FieldOfView
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local zoom = (own.Position - head).Magnitude
	if zoom < CLOSE or Anim.reduced() or not Settings.on("cinema") then
		CombatCam.stop() -- they went into first person, or switched it off
		return
	end

	-- the player's view, in the same terms as a shot
	local eye = own.Position - pad
	local middle = Vector3.new(0, half.Y, 0)
	local look = eye + own.LookVector * math.clamp((eye - middle).Magnitude, 8, 60)
	local far = (eye * Vector3.new(1, 0, 1)).Magnitude
	local angle = math.atan2(eye.X, eye.Z)

	local humanoid = (root.Parent :: Model):FindFirstChildOfClass("Humanoid")
	local walking = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	if waiting and playing and now >= playing.began + playing.delay + playing.plan.lock then
		playing, waiting = if waiting.ends > now then waiting else playing, nil
	end
	if playing and hasEnded(playing, now, walking) then
		playing = nil
	end
	local play = playing
	local goal, rate = { 0, 0, 0, 0, 0, 0, 0, 0 }, HOME
	if play then
		local want = CombatShot.fit(CombatShot.Views[play.name](sceneOf(play, now)))
		rate = play.plan.rate
		local much = if play.plan.rank > 1 then 1 else HEAT[strikes] or 1
		if play.last then
			much = 1
		end
		if walking and play.plan.rank == 1 then
			much = math.min(much, WALK)
		end
		local share = much * Settings.get("cinema")
		-- turning and zooming their own camera turns and zooms this one
		local yaw, pitch = turnOf(own)
		local turned = wrap(yaw - yaw0)
		local lifted = -math.sin(pitch - pitch0) * want.far
		local height = math.clamp(want.height + lifted, CombatShot.Lowest, CombatShot.Highest)
		local back = math.clamp(want.far + (zoom - zoom0) * 0.6, 6, CombatShot.Furthest)
		local to = wrap(want.angle + turned - angle) * share
		goal[ANGLE] = off[ANGLE] + wrap(to - off[ANGLE]) -- the nearest way round from where it is now
		goal[HEIGHT], goal[FAR] = (height - eye.Y) * share, (back - far) * share
		goal[X], goal[Y], goal[Z] = (want.look.X - look.X) * share, (want.look.Y - look.Y) * share, (want.look.Z - look.Z) * share
		goal[FOV], goal[ROLL] = (want.fov - ownFov) * share, want.roll * share
	else
		off[ANGLE] = wrap(off[ANGLE])
		strikes, combo = 0, -1
	end

	-- too far to travel: be there at once, a little short of it, and let the spring bounce in
	local a0, a1, r0, r1 = angle + off[ANGLE], angle + goal[ANGLE], far + off[FAR], far + goal[FAR]
	local leap = Vector3.new(math.sin(a1) * r1 - math.sin(a0) * r0, goal[HEIGHT] - off[HEIGHT], math.cos(a1) * r1 - math.cos(a0) * r0)
	if leap.Magnitude > SNAP and now - snapped > AGAIN then
		snapped, nextLook = now, 0
		for i = 1, 8 do
			local short = if i == ANGLE then TURN elseif i == ROLL then 0 elseif i == FOV then 5 else SHORT
			off[i], speed[i] = goal[i] + math.clamp(off[i] - goal[i], -short, short), 0
		end
	end
	local moving = 0
	for i = 1, 8 do
		off[i], speed[i] = CombatShot.spring(off[i], speed[i], goal[i], rate, dt)
		local studs = if i == ANGLE or i == ROLL then 20 else 1
		moving = math.max(moving, (math.abs(off[i]) + math.abs(speed[i]) * 0.1) * studs)
	end
	if not play and moving < 0.03 then
		reset() -- home: what is on screen is the player's own view again
		return
	end

	-- how much of this view is ours: the last bit of the way home is the player's own camera, which
	-- Roblox already keeps out of things
	local ours = if play then 1 else math.min(1, moving / 3)
	local a, r = angle + off[ANGLE], math.max(1, far + off[FAR])
	local height = eye.Y + off[HEIGHT]
	height += math.max(0, CombatShot.Lowest - height) * ours
	local bodies = { root.Position - pad, (Attack.from(root.Parent :: Model) or root.Position) - pad }
	local focus = look + Vector3.new(off[X], off[Y], off[Z])
	local function place(share: number): Vector3
		local at = focus + (Vector3.new(math.sin(a) * r, height, math.cos(a) * r) - focus) * share
		local turn = math.atan2(at.X, at.Z)
		local out = (at * Vector3.new(1, 0, 1)).Magnitude
		out += math.max(0, CombatShot.clear(turn, box, half, ROOM) - out) * ours
		at = Vector3.new(math.sin(turn) * out, at.Y + math.max(0, CombatShot.Lowest - at.Y) * ours, math.cos(turn) * out)
		-- over the player rather than through them
		for _, who in bodies do
			local flat = ((at - who) * Vector3.new(1, 0, 1)).Magnitude
			if flat < SELF then
				local over = who.Y + math.sqrt(SELF * SELF - flat * flat)
				at += Vector3.yAxis * math.max(0, over - at.Y) * ours
			end
		end
		return at
	end
	local free = place(1)
	if now >= nextLook or (free - looked).Magnitude > MOVED then
		nextLook, looked = now + LOOK, free
		local toy = React.toy()
		if toy then
			measure(toy :: Model)
		end
		open = lookRound(pad + focus, pad + free)
	end
	-- in at once, or it would be seen passing through; out again gently
	clear = if open < clear then open else clear + (open - clear) * (1 - math.exp(-8 * dt))
	local at = place(1 - (1 - clear) * ours)
	if (at - focus).Magnitude < 0.5 then
		shown = own
		return
	end
	local view = CFrame.lookAt(pad + at, pad + focus) * CFrame.Angles(0, 0, off[ROLL])
	camera.CFrame, camera.FieldOfView = view, math.clamp(ownFov + off[FOV], 30, 100)
	shown = camera.CFrame
end

function CombatCam.init()
	RunService:BindToRenderStep("CombatCamBefore", Enum.RenderPriority.First.Value, FrameCost.wrap("combatCamBefore", before))
	RunService:BindToRenderStep("CombatCamAfter", Enum.RenderPriority.Camera.Value + 1, FrameCost.wrap("combatCam", after))
end

return CombatCam
