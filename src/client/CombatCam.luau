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
--   CombatCam.final(position)                            the toy is finished: cut to it (client/FinalSmash)
--   CombatCam.stop()                                     another scene is about to take the camera
--   CombatCam.calm()                                     true during a combo: do not shake the view
--   CombatCam.active()                                   true while the view is not the player's own
--   CombatCam.steady(ray)                                a pointer ray as the player's own view has it
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Combo = require(Shared:WaitForChild("Combo"))
local CombatShot = require(Shared:WaitForChild("CombatShot"))

local Anim = require(script.Parent.Anim)
local Attack = require(script.Parent.Attack)
local Combos = require(script.Parent.Combos)
local Lens = require(script.Parent.Lens)
local React = require(script.Parent.React)
local Settings = require(script.Parent.Settings)

local CombatCam = {}

local HOME = 14 -- how quickly the camera goes back
local HEAT = { 0.55 } -- how far it goes with the first strike; all the way after it
local NEAR, DISTANT = 7, 42 -- studs from the player that still show them well
local HOLD = 2.2 -- seconds a combo's view stays at least, if it still shows the player
local SOON, MISSED = 1.2, 0.5 -- and if it has not shown them for that long
-- radians round and studs up from a seat that has lost the player, all under SNAP
local STEPS = { Vector2.new(0.12, 0), Vector2.new(-0.12, 0), Vector2.new(0.24, 0), Vector2.new(-0.24, 0), Vector2.new(0.2, 3), Vector2.new(-0.2, 3), Vector2.new(0.2, -3), Vector2.new(-0.2, -3) }
local LEAST, MOST = 0.45, 0.8 -- radians round the toy a new side moves the camera: seen as a jump, but never a big swing
local GENTLE, ARRIVES = 5, 1 -- how quickly it moves in at the start of a combo, and for how many seconds
local TOOL_GONE, TOOL_WHOLE = 4, 8 -- the player's own weapon this near the camera is see-through, whole further off
local WALK = 0.35 -- how far it still goes while the player walks
local SNAP = 8 -- studs: further than this it does not travel, it is just there
local SHORT, TURN = 1.6, 0.16 -- how far short of its place a snap lands, in studs and radians: the bounce
local AGAIN = 0.1 -- seconds between snaps at least
local ROOM = 2 -- studs kept clear of the toy
local BODY = 1.2 -- and of everything else
local LENS = 0.5 -- the least there ever is round the camera
-- where else to try when there is less: how much of the way out, and how many studs higher
local WAYS = { Vector2.new(0.85, 0), Vector2.new(0.7, 0), Vector2.new(1, 3), Vector2.new(0.5, 0), Vector2.new(0.7, 5), Vector2.new(1, 8) }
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
	shot: any, at: ((any, number) -> Vector3)?, to: Vector3,
	lasts: number?, -- a combo's strike by itself, without the wait for the next one
	seat: Vector3?, gaze: Vector3?, -- a combo's camera, and what it looks at
	cuts: { CombatShot.Cut }?, -- the finishing blow's places
}

local playing: Playing? = nil
local waiting: Playing? = nil -- a lesser attack, for when the big one has landed
local on = false
local pad, floorAt = Vector3.zero, CFrame.identity
local half = Vector3.one * 4
local own, ownFov = CFrame.identity, 70
local shown: CFrame? = nil -- what was put on screen; anything else there now is another script's
local body: Instance? = nil
local yaw0, pitch0, zoom0 = 0, 0, 0 -- the player's view as the fight began, to follow their turning
local side = 1
local strikes = 0
local box = Vector3.zero -- the middle of the toy, from the pad
local clear, open, nextLook = 1, 1, 0 -- share of the way to the camera that is free of walls
local under: { number }? = nil -- the player's own view in the last frame, in the same six numbers
local looked, snapped = Vector3.zero, 0
local lastStrike = 0
local attacked = -math.huge -- when this player last attacked, camera or not
local entered = 0 -- when the camera left the player's own view
local held_: Instance?, blades = nil, {} :: { BasePart } -- the weapon in hand and its parts
local lastSeen = 0
local cut, faced = 0, 0 -- when a combo last got a new view, and the side it was for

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

-- Studio's recorder (client/CamTrace) listens here; nil in the game
CombatCam.trace = nil :: ((string, { [string]: any }?) -> ())?
local wanted: Vector3?, aimed: Vector3? = nil, nil -- the camera's place and what it looks at in the last frame, from the pad

local function tell(name: string, details: { [string]: any }?)
	if CombatCam.trace then
		CombatCam.trace(name, details)
	end
end

-- the player's own weapon swings past the camera; it must not cover the view. Without `eye`, all of it is back.
local function clearWeapon(eye: Vector3?)
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool ~= held_ or not eye then
		for _, part in blades do
			part.LocalTransparencyModifier = if part:GetAttribute("Away") then 1 else 0
		end
		held_ = nil
		table.clear(blades)
	end
	if not eye or not tool then
		return
	end
	if not held_ then
		held_ = tool
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(blades, part)
			end
		end
	end
	for _, part in blades do
		local far = (part.Position - eye).Magnitude - part.Size.Magnitude / 2
		local amount = if part:GetAttribute("Away") then 1 -- thrown (Attack.hide)
			else math.round(math.clamp((TOOL_WHOLE - far) / (TOOL_WHOLE - TOOL_GONE), 0, 1) * 10) / 10
		if part.LocalTransparencyModifier ~= amount then
			part.LocalTransparencyModifier = amount
		end
	end
end

-- the stage looks of an Arcade answer no ray, so the guard watches them for every shot
local lens = Lens.new({}, "ArcadeLooks")

local function reset(why: string)
	lens.restore()
	clearWeapon(nil)
	if on then
		tell("reset", { why = why })
	end
	wanted, aimed = nil, nil
	on, playing, waiting, shown, strikes = false, nil, nil, nil, 0
	for i = 1, 8 do
		off[i], speed[i] = 0, 0
	end
	clear, open, under = 1, 1, nil
end

function CombatCam.active(): boolean
	return on
end

-- what the camera is doing, for the recorder
function CombatCam.look(): { phase: string, shown: CFrame?, own: CFrame?, wanted: Vector3?, focus: Vector3? }
	return { phase = if not on then "off" elseif playing then playing.name else "home", shown = if on then shown else nil,
		own = if on then own else nil, wanted = wanted, focus = aimed }
end

function CombatCam.stop(why: string?)
	if on then
		local camera = Workspace.CurrentCamera
		if shown and camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CFrame, camera.FieldOfView = own, ownFov
		end
		reset(why or "stopped")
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

local function solid(part: BasePart): boolean
	return part.Transparency < 0.5
end

local function people(): { Instance }
	local skip: { Instance } = {}
	for _, someone in Players:GetPlayers() do
		if someone.Character then
			table.insert(skip, someone.Character)
		end
	end
	return skip
end

-- the players and the toy, which are kept clear of in their own way
local function ignored(): { Instance }
	local skip = people()
	local toy = React.toy()
	if toy then
		table.insert(skip, toy)
	end
	return skip
end

local function inside(spot: Vector3, reach: number, skip: { Instance }): boolean
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = skip
	for _, part in Workspace:GetPartBoundsInRadius(spot, reach, around) do
		if solid(part) then
			return true
		end
	end
	return false
end

-- Roblox pulls its camera in to the player's head when something stands close behind them, which
-- happens a lot beside a big toy. That is no first person: only a view they zoomed in themselves is.
local function firstPerson(camera: Camera, head: Vector3): boolean
	if (camera.CFrame.Position - head).Magnitude >= CLOSE then
		return false
	end
	local last = UserInputService:GetLastInputType()
	if last ~= Enum.UserInputType.Touch and last ~= Enum.UserInputType.Gamepad1 then
		return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter -- as Roblox does with a mouse in first person
	end
	return not inside(head - camera.CFrame.LookVector * CLOSE, BODY, people())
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
	pad, floorAt = floor.Position, floor
	measure(toy :: Model)
	if on then
		return true
	end
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local zoom = (camera.CFrame.Position - head).Magnitude
	if firstPerson(camera, head) then
		return false
	end
	reset("enter")
	entered = os.clock()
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

local function sceneOf(play: Playing, now: number): CombatShot.Scene
	local root = rootOf() :: BasePart
	local stand = root.Position - pad
	local t = now - play.began
	local to = play.to
	local at = if play.at then play.at(play.shot, t) - pad else to
	return {
		t = t, delay = play.delay, side = play.side, stand = stand, me = (Attack.from(root.Parent :: Model) or root.Position) - pad,
		from = if play.shot then play.shot.from - pad else stand, to = to, half = half, at = at,
		seat = play.seat or Vector3.zero, gaze = play.gaze or to, cuts = play.cuts,
	}
end

-- how far along `way` the first thing stands that hides what is behind it; small loose things do not
local function blocked(from: Vector3, way: Vector3, skip: { Instance }): number?
	local toy = React.toy()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local passed = table.clone(skip)
	for _ = 1, 6 do
		params.FilterDescendantsInstances = passed
		local hit = Workspace:Raycast(from, way, params)
		if not hit then
			return nil
		end
		local part = hit.Instance :: BasePart
		if solid(part) and (math.max(part.Size.X, part.Size.Y, part.Size.Z) > SMALL or (toy and part:IsDescendantOf(toy))) then
			return (hit.Position - from).Magnitude
		end
		table.insert(passed, part)
	end
	return nil
end

-- whether a camera at `eye` shows the player when they hit from `where`; both from the pad
local function shows(eye: Vector3, where: Vector3, people: { Instance }): boolean
	local face = where + Vector3.new(0, 1.5, 0)
	local way = eye - face
	return way.Magnitude > NEAR and way.Magnitude < DISTANT
		and not CombatShot.shaded(floorAt:PointToObjectSpace(pad + face), floorAt:PointToObjectSpace(pad + eye)) and not blocked(pad + face, way, people)
end

function CombatCam.strike(info: any, target: Vector3, from: Vector3?, strike: number?, pace: number?)
	attacked = os.clock()
	local plan = CombatShot.Plans[info.id]
	if plan and plan.direct then
		return -- its shot takes the camera
	end
	if not enter() then
		tell("not entered")
		return
	end
	local now, data = os.clock(), AttackPose.get(info.id)
	local lasts = info.interval * (pace or 1)
	if not data.combo or not strike then
		-- the shot itself follows in a moment
		strikes += 1
		take({ name = "ready", plan = CombatShot.Plans.ready, began = now, delay = data.hit, ends = now + data.hit + 0.5, side = side,
			to = target - pad })
		return
	end
	local ends = now + math.max(lasts * 1.15, Combo.wait(info.interval) * (pace or 1)) + LINGER
	local character = (rootOf() :: BasePart).Parent :: Model
	local here = (Attack.goal(character) or from or (rootOf() :: BasePart).Position) - pad
	local all = people()
	-- The first blows come from the player's side, and the camera stays about where they have it. It moves
	-- when they blink to another side, once, and otherwise only if it has lost sight of them.
	local old = playing and playing.name == "swing" and playing
	local face, stops = Combos.side()
	local view = shown or Workspace.CurrentCamera.CFrame
	local seat = old and old.seat or view.Position - pad
	local held = if old then now - cut else math.huge
	local seen = shows(seat, here, all)
	if seen then
		lastSeen = now
	end
	local lost = not seen and (held > HOLD or (held > SOON and now - lastSeen > MISSED)) -- time for a better place
	if face ~= faced and held < HOLD and seen then
		-- it moved a moment ago, and sees this side too: the jump waits for a later strike
	elseif not old or face ~= faced or lost then
		-- where the blows on this side come from, low and high: nobody knows yet which
		local blows = {}
		-- the side itself: one blow can land well off it, so where the body is now does not say
		local source = (from or pad + here) - pad
		local toward = 0
		for _, degrees in stops do
			toward += math.rad(degrees) / #stops
			local a = math.atan2(source.X, source.Z) + math.rad(degrees)
			local out = CombatShot.clear(a, box, half, 2)
			for _, high in { 3, half.Y * 1.5 } do
				table.insert(blows, Vector3.new(math.sin(a) * out, high, math.cos(a) * out))
			end
		end
		local seats = CombatShot.seats(CFrame.Angles(0, toward, 0) * source, half, view.LookVector)
		if face == 0 or face == faced then -- the same place, only higher, is worth a lot
			table.insert(seats, { at = Vector3.new(seat.X, math.max(seat.Y, CombatShot.level(half)), seat.Z), cost = -12 })
		end
		local skip, best, was = ignored(), math.huge, seat
		for _, one in seats do
			local at, cost = one.at, one.cost
			local top = math.max(CombatShot.ceiling(floorAt:PointToObjectSpace(pad + at)), if old then 0 else view.Position.Y - pad.Y)
			if at.Y > top or cost >= best or inside(pad + at, BODY, skip) then
				continue
			end
			if old and face ~= faced then
				local round = math.abs(wrap(math.atan2(at.X, at.Z) - math.atan2(was.X, was.Z)))
				cost += math.max(0, LEAST - round) * 60 + math.max(0, round - MOST) * 60
			end
			cost += if shows(at, here, all) then 0 else 40
			for _, blow in blows do
				if cost >= best then
					break
				end
				cost += if shows(at, blow, all) then 0 else 30 / #blows
			end
			if cost < best then
				seat, best = at, cost
			end
		end
		cut, faced = now, face
	elseif not seen then
		-- too soon for a jump: a short step to the side or up may be enough, and it glides there
		local skip = ignored()
		for _, step in STEPS do
			local at = CFrame.Angles(0, step.X, 0) * seat + Vector3.yAxis * step.Y
			at = Vector3.new(at.X, math.max(at.Y, CombatShot.Low), at.Z)
			if at.Y <= CombatShot.ceiling(floorAt:PointToObjectSpace(pad + at)) and shows(at, here, all) and not inside(pad + at, BODY, skip) then
				seat = at
				break
			end
		end
	end
	local gaze = CombatShot.gaze(seat, here, target - pad, if old and cut ~= now then old.gaze else nil)
	tell("strike", { n = strike, face = face, body = here, target = target - pad, seat = seat, seen = seen, held = held, gap = now - lastStrike,
		new = cut == now, ends = ends - now })
	lastStrike = now
	take({ name = "swing", plan = CombatShot.Plans.swing, began = now, delay = data.hit, ends = ends, side = side,
		to = target - pad, seat = seat, gaze = gaze, lasts = lasts * 1.15 + LINGER })
end

-- seconds since this player last attacked
function CombatCam.quiet(): number
	return os.clock() - attacked
end

-- the name of the view that is on
function CombatCam.playing(): string?
	return if playing then playing.name else nil
end

-- The toy is finished: cut to the burst, then to what it dropped (CombatShot.Views.final). The toy is
-- gone by now, so this goes by the pad and the size measured while it was being hit. False when the
-- camera is off, in first person, or was never on this pad.
-- `choose` is asked for the two places to look from: it knows what stands round the pad.
function CombatCam.final(position: Vector3, choose: ((Vector3, CombatShot.Scene) -> { CombatShot.Cut })?): boolean
	local root, camera = rootOf(), Workspace.CurrentCamera
	if not root or ((position - pad) * Vector3.new(1, 0, 1)).Magnitude > 20 or (root.Position - pad).Magnitude > AWAY then
		return false
	elseif Anim.reduced() or not Settings.on("cinema") or camera.CameraType == Enum.CameraType.Scriptable then
		return false
	end
	if not on then
		local head = root.Position + Vector3.new(0, 1.5, 0)
		if firstPerson(camera, head) then
			return false
		end
		reset("enter")
		on, body, own, ownFov = true, root.Parent, camera.CFrame, camera.FieldOfView
		yaw0, pitch0 = turnOf(own)
		zoom0 = (own.Position - head).Magnitude
	end
	local now, plan = os.clock(), CombatShot.Plans.final
	entered, waiting = now, nil
	playing = { name = "final", plan = plan, began = now, delay = 0, ends = now + plan.stay, side = side,
		to = position - pad }
	if choose then
		(playing :: Playing).cuts = choose(pad, sceneOf(playing :: Playing, now))
	end
	side = -side
	return true
end

function CombatCam.shot(id: string, shot: any, at: ((any, number) -> Vector3)?)
	attacked = os.clock()
	local plan = CombatShot.Plans[id]
	if not plan or not enter() then
		return
	end
	if not playing or plan.rank > 2 then
		side = -side -- one that fires fast stays on its side
	end
	take({ name = id, plan = plan, began = os.clock(), delay = shot.delay, ends = os.clock() + shot.delay + plan.stay, side = side,
		shot = shot, at = at, to = shot.to - pad })
end

-- true while a combo is on: a jolt with every blow is what makes people sick, so nothing shakes the view
function CombatCam.calm(): boolean
	return on and playing ~= nil and playing.name == "swing"
end

-- a blow punches the view in, a blast throws it back
function CombatCam.hit(info: any)
	if not on or CombatCam.calm() then
		return
	end
	local power = math.min(info.shake, 2) * Settings.get("shake") * Settings.get("cinema")
	speed[FOV] += (if info.blast then 90 else -70) * power
	speed[FAR] += (if info.blast then 24 else -18) * power
end

-- How much of the way from what is looked at to the camera it can go: not through a wall, and not
-- ending inside anything. The toy itself is kept clear of by CombatShot.clear.
local function lookRound(look: Vector3, eye: Vector3): number
	local way = eye - look
	local skip = ignored()
	local long, share = way.Magnitude, 1
	local stop = blocked(look, way, skip)
	if stop then
		share = math.max(0.1, (stop - BODY) / long)
	end
	-- something small, or something it started in, may still be round the camera
	for _ = 1, 8 do
		if share <= 0.1 or not inside(look + way * share, BODY, skip) then
			break
		end
		share = math.max(0.1, share - BODY * 1.5 / long)
	end
	return share
end

local function hasEnded(play: Playing, now: number, walking: boolean): boolean
	return now >= play.ends or (walking and now > play.began + (if play.lasts then play.lasts else play.delay + play.plan.lock))
end

-- before Roblox moves its camera: the player's own view goes back, so nothing of ours gets into it
local function before()
	if not on then
		return
	end
	local camera, root = Workspace.CurrentCamera, rootOf()
	if camera.CameraType == Enum.CameraType.Scriptable then
		reset("another scene has it")
	elseif shown and ((camera.CFrame.Position - shown.Position).Magnitude > 0.01 or camera.CFrame.LookVector:Dot(shown.LookVector) < 0.9999) then
		camera.FieldOfView = ownFov
		tell("moved", { by = camera.CFrame.Position - shown.Position, turn = (camera.CFrame.LookVector - shown.LookVector).Magnitude })
		reset("someone turned the view") -- something turned the player's view, which is theirs to keep
	elseif not root or root.Parent ~= body or (root.Position - pad).Magnitude > AWAY then
		CombatCam.stop("away")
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
	if firstPerson(camera, head) or Anim.reduced() or not Settings.on("cinema") then
		CombatCam.stop("first person") -- they went into first person, or switched it off
		return
	end

	-- the player's view, in the same terms as a shot
	local eye = own.Position - pad
	local middle = Vector3.new(0, half.Y, 0)
	local look = eye + own.LookVector * math.clamp((eye - middle).Magnitude, 8, 60)
	local far = (eye * Vector3.new(1, 0, 1)).Magnitude
	local angle = math.atan2(eye.X, eye.Z)

	-- Their own view moves too: an attack slides them off the pad. The fight's view stays where it is.
	local base = { angle, eye.Y, far, look.X, look.Y, look.Z }
	if playing and under then
		for i, value in base do
			off[i] += if i == ANGLE then wrap(under[i] - value) else under[i] - value
		end
	end
	under = base

	local humanoid = (root.Parent :: Model):FindFirstChildOfClass("Humanoid")
	local walking = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	if waiting and playing and now >= playing.began + playing.delay + playing.plan.lock then
		playing, waiting = if waiting.ends > now then waiting else playing, nil
	end
	if playing and hasEnded(playing, now, walking) then
		playing = nil
		tell("ended", { late = now - lastStrike })
	end
	local play = playing
	-- The finishing blow cuts from place to place and back, and never travels: the places were picked
	-- clear, and the way between them was not.
	if play and play.name == "final" then
		local want = CombatShot.fit(CombatShot.Views.final(sceneOf(play, now)))
		local at = Vector3.new(math.sin(want.angle) * want.far, want.height, math.cos(want.angle) * want.far)
		camera.CFrame = CFrame.lookAt(pad + at, pad + want.look) * CFrame.Angles(0, 0, want.roll)
		camera.FieldOfView = want.fov
		for i = 1, 8 do
			off[i], speed[i] = 0, 0
		end
		under, shown, wanted, aimed = nil, camera.CFrame, at, want.look
		clearWeapon(camera.CFrame.Position)
		lens.look(camera.CFrame)
		return
	end
	local goal, rate = { 0, 0, 0, 0, 0, 0, 0, 0 }, HOME
	if play then
		local want = CombatShot.Views[play.name](sceneOf(play, now))
		if play.name ~= "swing" then
			want = CombatShot.fit(want) -- a combo's seat was picked where there is room
		end
		rate = if play.name == "swing" and now - entered < ARRIVES then GENTLE else play.plan.rate
		local much = if play.plan.rank > 1 then 1 else HEAT[strikes] or 1
		if play.name == "swing" then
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
		local height = math.clamp(want.height + lifted, CombatShot.Lowest, math.max(want.height, CombatShot.Highest))
		local back = math.clamp(want.far + (if play.name == "swing" then 0 else (zoom - zoom0) * 0.6), math.min(want.far, 6), math.max(want.far, CombatShot.Furthest))
		local to = wrap(want.angle + turned - angle) * share
		goal[ANGLE] = off[ANGLE] + wrap(to - off[ANGLE]) -- the nearest way round from where it is now
		goal[HEIGHT], goal[FAR] = (height - eye.Y) * share, (back - far) * share
		goal[X], goal[Y], goal[Z] = (want.look.X - look.X) * share, (want.look.Y - look.Y) * share, (want.look.Z - look.Z) * share
		goal[FOV], goal[ROLL] = (if play.name == "swing" then 0 else want.fov - ownFov) * share, want.roll * share
	else
		off[ANGLE] = wrap(off[ANGLE])
		strikes = 0
	end

	local calm = CombatCam.calm()
	-- too far to travel: be there at once, a little short of it, and let the spring bounce in
	local a0, a1, r0, r1 = angle + off[ANGLE], angle + goal[ANGLE], far + off[FAR], far + goal[FAR]
	local leap = Vector3.new(math.sin(a1) * r1 - math.sin(a0) * r0, goal[HEIGHT] - off[HEIGHT], math.cos(a1) * r1 - math.cos(a0) * r0)
	if leap.Magnitude > SNAP and now - snapped > AGAIN then
		snapped, nextLook = now, 0
		tell("snap", { studs = leap.Magnitude, turn = math.deg(math.abs(wrap(a1 - a0))), phase = if play then play.name else "home" })
		for i = 1, 8 do
			local short = if i == ANGLE then TURN elseif i == ROLL then 0 elseif i == FOV then 5 else SHORT
			short *= if calm then 0.3 else 1
			off[i], speed[i] = goal[i] + math.clamp(off[i] - goal[i], -short, short), 0
		end
	end
	local moving, bounce = 0, if calm then 0.95 else nil
	for i = 1, 8 do
		off[i], speed[i] = CombatShot.spring(off[i], speed[i], goal[i], rate, dt, bounce)
		local studs = if i == ANGLE or i == ROLL then 20 else 1
		moving = math.max(moving, (math.abs(off[i]) + math.abs(speed[i]) * 0.1) * studs)
	end
	if not play and moving < 0.03 then
		reset("home") -- home: what is on screen is the player's own view again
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
	-- never up behind the beams, unless the player's own camera is there already
	local function below(at: Vector3): Vector3
		local top = CombatShot.ceiling(floorAt:PointToObjectSpace(pad + at))
		return Vector3.new(at.X, math.min(at.Y, math.max(top, eye.Y)), at.Z)
	end
	local function place(share: number): Vector3
		local at = focus + (Vector3.new(math.sin(a) * r, height, math.cos(a) * r) - focus) * share
		local turn = math.atan2(at.X, at.Z)
		local out = (at * Vector3.new(1, 0, 1)).Magnitude
		if at.Y < box.Y + half.Y + ROOM then
			out += math.max(0, CombatShot.clear(turn, box, half, ROOM) - out) * ours
		end
		at = Vector3.new(math.sin(turn) * out, at.Y + math.max(0, CombatShot.Lowest - at.Y) * ours, math.cos(turn) * out)
		-- over the player rather than through them
		for _, who in bodies do
			local flat = ((at - who) * Vector3.new(1, 0, 1)).Magnitude
			if flat < SELF then
				local over = who.Y + math.sqrt(SELF * SELF - flat * flat)
				at += Vector3.yAxis * math.max(0, over - at.Y) * ours
			end
		end
		return below(at)
	end
	local free = place(1)
	if now >= nextLook or (free - looked).Magnitude > MOVED then
		nextLook, looked = now + LOOK, free
		-- A combo's seat was looked at when it was picked; a post passing by must not shove it about. On the
		-- way home what it looks at sinks into the floor, and looking round from there pushed it into the player.
		open = if calm or not play then 1 else lookRound(pad + focus, pad + free)
	end
	-- in at once, or it would be seen passing through; out again gently
	clear = if open < clear then open else clear + (open - clear) * (1 - math.exp(-8 * dt))
	local at = place(1 - (1 - clear) * ours)
	-- keeping off the toy and the player can push it into something else: look at the very spot
	local skip = ignored()
	if inside(pad + at, LENS, skip) then
		if not play then
			reset("no room near home") -- nearly home, and Roblox keeps the player's own view out of things
			return
		end
		local found = false
		for _, change in WAYS do
			local other = below(place(clear * change.X) + Vector3.yAxis * change.Y)
			if not inside(pad + other, LENS, skip) then
				at, found = other, true
				break
			end
		end
		if not found then
			tell("no room", { at = at })
			-- better to stay a moment where it was than to show the player's own view, which may be squeezed
			if shown then
				camera.CFrame = shown
			else
				shown = own
			end
			return
		end
	end
	wanted, aimed = at, focus
	if (at - focus).Magnitude < 0.5 then
		shown = own
		return
	end
	local view = CFrame.lookAt(pad + at, pad + focus) * CFrame.Angles(0, 0, off[ROLL])
	camera.CFrame, camera.FieldOfView = view, math.clamp(ownFov + off[FOV], 30, 100)
	shown = camera.CFrame
	clearWeapon(view.Position)
	if play then
		lens.look(view)
	else
		lens.restore() -- on the way home, with the room whole
	end
end

function CombatCam.init()
	RunService:BindToRenderStep("CombatCamBefore", Enum.RenderPriority.First.Value, FrameCost.wrap("combatCamBefore", before))
	RunService:BindToRenderStep("CombatCamAfter", Enum.RenderPriority.Camera.Value + 1, FrameCost.wrap("combatCam", after))
end

return CombatCam
