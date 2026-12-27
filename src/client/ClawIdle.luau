-- Keeps the claw machines and their signs moving: turning crowns, swaying tentacles, chasing
-- lights. What moves and how is in the model specs (Models/PartAnim); this plays it nearby only.
-- The claw machines are creatures: their eyes follow the player who stands near, or what `gaze` says,
-- and `cheer` puts stars in them.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = Shared:WaitForChild("Models")
local Builds = require(Shared:WaitForChild("Builds"))
local PartAnim = require(Models:WaitForChild("PartAnim"))

local Pace = require(script.Parent.Pace)
local Settings = require(script.Parent.Settings)
local Unbuilt = require(script.Parent.Unbuilt)

local ClawIdle = {}

local NEAR, LIGHT_NEAR = 110, 45 -- studs from the camera; the second on a slow device
local TICK, LIGHT_TICK, SCAN = 1 / 30, 1 / 12, 0.5
local BEHIND = 30 -- studs past the camera's own plane before a whole machine counts as out of sight
local CALM_SPEED = 0.15 -- most blinks per second when the player turns flashing down
local NOTICE = 45 -- studs at which a machine's eyes find the player
local DARK = 0.3 -- how much of its color a light keeps when it is off

type Moving = { part: BasePart, anim: any, rest: CFrame, model: Instance, color: Color3, reach: number }

-- Not weak-keyed: Roblox can drop such an entry while its part is still in the world, and the part
-- would be read again mid-move. `forget` empties them instead.
local known: { [BasePart]: Moving } = {}
local moving: { Moving } = {}
local nextTick, nextScan = 0, 0
local thinned: { [Instance]: string } = {}
local faces: { [Instance]: { gaze: Vector3?, joy: number } } = {} -- `joy`: until when, by os.clock

-- the model a part belongs to is the one that knows where it stands
local function owner(part: Instance): Instance?
	local node = part.Parent
	while node and not node:GetAttribute("Origin") do
		node = node.Parent
	end
	return node
end

local function face(machine: Instance): { gaze: Vector3?, joy: number }
	local found = faces[machine] or { joy = 0 }
	faces[machine] = found
	return found
end

-- the machine's eyes follow this point in the world; nil: back to whoever stands near
function ClawIdle.gaze(machine: Instance, at: Vector3?)
	face(machine).gaze = at
end

function ClawIdle.cheer(machine: Instance, seconds: number)
	face(machine).joy = os.clock() + seconds
end

local function mood(machine: Instance, origin: CFrame, player: Vector3?, now: number): PartAnim.Mood
	local own = faces[machine]
	local at = own and own.gaze or player
	if at and (at - origin.Position).Magnitude > NOTICE then
		at = nil
	end
	return { gaze = if at then origin:PointToObjectSpace(at) else nil, joy = own ~= nil and own.joy > now }
end

-- what has left the game is put back as it was, so that it reads true if it comes back
local function forget()
	for part, entry in known do
		if not part:IsDescendantOf(game) then
			part.Color = entry.color
			known[part] = nil
		end
	end
	for machine in faces do
		if not machine:IsDescendantOf(game) then
			faces[machine] = nil
		end
	end
	for machine in thinned do
		if not machine:IsDescendantOf(game) then
			for _, part in machine:GetDescendants() do
				if part:IsA("BasePart") and part:GetAttribute("Detail") then
					part.LocalTransparencyModifier = 0
				end
			end
			thinned[machine] = nil
		end
	end
end

local function scan()
	forget()
	moving = {}
	for _, part in CollectionService:GetTagged(PartAnim.Tag) do
		local entry = known[part]
		if not entry then
			local anim, rest = PartAnim.read(part)
			local model = owner(part)
			if anim and rest and model then
				entry = { part = part, anim = anim, rest = rest, model = model, color = part.Color, reach = part.Size.Magnitude / 2 }
				known[part] = entry
			end
		end
		if entry and part:IsDescendantOf(Workspace) then
			table.insert(moving, entry)
		end
	end
end

-- on a slow device, other players' machines lose their small decorations
local function thin(light: boolean)
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		local hide = light and plot:GetAttribute("Owner") ~= Players.LocalPlayer.UserId
		for _, name in { "ClawMachine", "DropMachine", "CannonMachine", "WorkerChute", "ClawStand", "DropStand", "CannonStand" } do
			local machine = plot:FindFirstChild(name)
			local look = machine and `{machine:GetAttribute("Look")} {hide}`
			local id = machine and Builds.thingOf(plot, machine)
			if not machine or thinned[machine] == look or id and not Unbuilt.stands(plot, id) then
				continue
			end
			if hide or thinned[machine] then
				for _, part in machine:GetDescendants() do
					if part:IsA("BasePart") and part:GetAttribute("Detail") then
						part.LocalTransparencyModifier = if hide then 1 else 0
					end
				end
			end
			thinned[machine] = look
		end
	end
end

function ClawIdle.update()
	local now = os.clock()
	if now < nextTick then
		return
	end
	local light = Pace.light()
	nextTick = now + (if light then LIGHT_TICK else TICK)
	if now >= nextScan then
		nextScan = now + SCAN
		scan()
		thin(light)
	end
	local near = if light then LIGHT_NEAR else NEAR
	local camera = Workspace.CurrentCamera.CFrame
	local eye, look = camera.Position, camera.LookVector
	local calm = Settings.on("calm")
	local server = Workspace:GetServerTimeNow()
	local time = server % 3600
	local origins: { [Instance]: CFrame | false } = {}
	local parts, frames = {}, {}
	local moods: { [Instance]: PartAnim.Mood } = {}
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local player = head and head.Position
	for _, m in moving do
		local origin = origins[m.model]
		if origin == nil then
			local at = m.model:GetAttribute("Origin")
			origin = if at and (at.Position - eye).Magnitude < near and (at.Position - eye):Dot(look) > -BEHIND then at else false
			origins[m.model] = origin
		end
		-- a clock must be right from across the hall, and it is only a few parts
		local clock = m.anim.kind == "hand"
		if clock and not origin then
			origin = m.model:GetAttribute("Origin")
		end
		if origin and m.part.Parent then
			if m.anim.kind == "blink" then
				-- a light wholly behind the camera is left as it is
				if (m.part.Position - eye):Dot(look) < -m.reach then
					continue
				end
				local speed = m.anim.speed
				local a = if calm and speed > CALM_SPEED then table.clone(m.anim) else m.anim
				if a ~= m.anim then
					a.speed = CALM_SPEED
				end
				m.part.Color = m.color:Lerp(Color3.new(0, 0, 0), (1 - DARK) * (1 - PartAnim.glow(a, time)))
			else
				local how = nil
				if PartAnim.Face[m.anim.kind] then
					how = moods[m.model] or mood(m.model, origin, player, now)
					moods[m.model] = how
				end
				table.insert(parts, m.part)
				table.insert(frames, origin * PartAnim.frame(m.anim, if clock then server else time, m.rest, how))
			end
		end
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return ClawIdle
