-- Winter on this player's screen: snowflakes falling round them in the hall, a light snowfall in an Arcade that
-- asks for one, and the slow fade of the fairy lights (parts tagged "WinterTwinkle", each with a "Phase").
-- A hanging snowflake (tag "WinterFlake") fades away while the camera is close to it.
-- Weak devices leave out the smallest pieces (tag "WinterFine"). Does nothing while Winter.enabled is off.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("MapLayout"))
local Winter = require(Shared:WaitForChild("Winter"))
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local WinterFx = {}

local TURNS = 3 -- the bulbs take turns: a third of them changes at each step
local STEP = 1 / 30
local FAR = 120 -- studs: bulbs further off hold still
local DIM = 0.6 -- how far a bulb fades
local PHONE = 0.45 -- of a computer's snowfall
local FALL_FROM = Layout.wall.height - 2.5

local GONE, WHOLE = 5, 11 -- studs from the camera: a snowflake nearer than the first is unseen, past the second whole
local ROOF = Layout.wall.height - 2 -- a camera above this looks in from outside, and client/Roofs hides what hangs there

type Bulb = { part: BasePart, color: Color3, dark: Color3, phase: number, at: Vector3 }

local groups: { { Bulb } } = {}
local where: { [Instance]: { any } } = {}
local filling = 0
local flakes: { [BasePart]: number } = {} -- how far each has faded
local clock, wait, turn = 0, 0, 0
local wasStill = false
local sky: Part? = nil
local fall: any = nil
local room: { part: Part, handle: any }? = nil

local function add(part: Instance)
	if not part:IsA("BasePart") or where[part] then
		return
	end
	filling = filling % TURNS + 1
	local color = part.Color
	local bulb = { part = part, color = color, dark = color:Lerp(Color3.new(0, 0, 0), DIM), phase = (part:GetAttribute("Phase") or 0) * 2 * math.pi, at = part.Position }
	table.insert(groups[filling], bulb)
	where[part] = groups[filling]
end

local function remove(part: Instance)
	local group = where[part]
	where[part] = nil
	for i, bulb in group or {} do
		if bulb.part == part then
			group[i] = group[#group]
			group[#group] = nil
			return
		end
	end
end

-- A snowflake is wide and glows, so one the camera passes through would fill the screen.
local function fadeFlakes(eye: Vector3)
	local outside = eye.Y > ROOF
	for part, faded in flakes do
		if outside and part:HasTag("Roof") then
			flakes[part] = 0 -- Roofs has hidden it, and shows it whole again
			continue
		end
		local off = (part.Position - eye).Magnitude
		local want = if off >= WHOLE then 0 else math.clamp((WHOLE - off) / (WHOLE - GONE), 0, 1)
		if want ~= faded then
			flakes[part] = want
			part.LocalTransparencyModifier = want
		end
	end
end

-- an unseen sheet that flakes fall from
local function sheet(name: string, at: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = at
	part.Parent = Workspace
	return part
end

local function amount(): number
	return if Particles.phone() then PHONE else 1
end

-- A light snowfall over an Arcade: `area` is { cframe = its middle at the roof, size }, `rate` the flakes a
-- second on a computer. nil stops it. Turned down on phones and by the Particles setting.
function WinterFx.roomSnow(area: { cframe: CFrame, size: Vector3 }?, rate: number?)
	if room then
		room.handle.stop()
		room.part:Destroy()
		room = nil
	end
	if area and Winter.enabled then
		local part = sheet("RoomSnow", area.cframe.Position)
		room = { part = part, handle = Particles.attach("snowfall_room", part, { amount = (rate or 10) / 10 * amount() }) }
	end
end

function WinterFx.init()
	if not Winter.enabled then
		return
	end
	for i = 1, TURNS do
		groups[i] = {}
	end
	CollectionService:GetInstanceAddedSignal("WinterTwinkle"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("WinterTwinkle"):Connect(remove)
	for _, part in CollectionService:GetTagged("WinterTwinkle") do
		add(part)
	end
	local function flake(part: Instance)
		if part:IsA("BasePart") then
			flakes[part] = 0
		end
	end
	CollectionService:GetInstanceAddedSignal("WinterFlake"):Connect(flake)
	CollectionService:GetInstanceRemovedSignal("WinterFlake"):Connect(function(part)
		flakes[part :: BasePart] = nil
	end)
	for _, part in CollectionService:GetTagged("WinterFlake") do
		flake(part)
	end
	if Particles.phone() then
		local function drop(part: Instance)
			task.defer(part.Destroy, part) -- only on this screen
		end
		CollectionService:GetInstanceAddedSignal("WinterFine"):Connect(drop)
		for _, part in CollectionService:GetTagged("WinterFine") do
			drop(part)
		end
	end
end

local function snowfall(eye: Vector3)
	local inside = math.abs(eye.Z) < Layout.hall.concourseHalfWidth + 6 and math.abs(eye.X) < Layout.hall.maxX + 6 and eye.Y < 60 and eye.Y > -20
	if inside and not fall then
		sky = sky or sheet("Snowfall", Vector3.new(0, FALL_FROM, 0))
		fall = Particles.attach("snowfall", sky :: Part, { amount = amount() })
	end
	if fall then
		fall.rate(if inside then 1 else 0)
		if inside then
			(sky :: Part).Position = Vector3.new(eye.X, FALL_FROM, eye.Z)
		end
	end
end

function WinterFx.update(dt: number)
	if not Winter.enabled then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	clock += dt
	wait += dt
	if wait < STEP then
		return
	end
	wait = 0
	snowfall(eye)
	fadeFlakes(eye)

	local still = Settings.on("calm") or not Settings.on("mood")
	if still and wasStill then
		return
	end
	wasStill = still
	if still then
		for _, group in groups do
			for _, bulb in group do
				bulb.part.Color = bulb.color
			end
		end
		return
	end
	turn = turn % TURNS + 1
	for _, bulb in groups[turn] do
		local to = bulb.at - eye
		local ahead = to:Dot(look)
		if ahead > -4 and ahead < FAR then -- what is behind the camera can wait
			bulb.part.Color = bulb.dark:Lerp(bulb.color, 0.5 + 0.5 * math.cos(clock * 1.7 + bulb.phase))
		end
	end
end

return WinterFx
