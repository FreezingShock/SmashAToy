-- The workers' smash zones along the back wall: four small copies of the big one. Each has its own pad,
-- and its own claw on a rail that fetches a toy out of a pit and sets it on the pad (shared/ZoneLift
-- has the motion, client/ZoneClaws draws it). This module only builds them and switches their lights:
--
--   Stations.get(plot)                      the room's zones, in MapLayout.stations order
--   Stations.setState(plot, i, state, name) "locked" (nobody works here), "idle" or "working"; whose it is.
--                                           While somebody does, the zone's prompt levels them up
--   Stations.scaleFor(toy)                  ToyView scale that fits a toy on a zone's pad
--   Stations.reset(plot)                    empties every zone when the room is freed
--   Stations.setLevel(plot, level)          keeps them on the back wall of a room that has grown
--
-- A zone is 13 x 10 studs, origin at the floor centre, front toward +Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local ZoneLift = require(ReplicatedStorage.Shared.ZoneLift)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local Stations = {}

Stations.ToySize = 5.4 -- studs, the longest side of a toy on a station

export type State = "locked" | "idle" | "working"

export type Station = {
	model: Model,
	toy: Folder, -- parent for the station's ToyView
	toyCFrame: CFrame, -- centre of the toy's floor, ready for ToyView.new
	standPosition: Vector3, -- floor spot where the worker stands
	lookAt: Vector3, -- what the worker faces
	state: State,
	owner: string?, -- the name on its sign
	sign: PixelSign.Sign,
}

local WIDE = 13
local PAD_X, PAD_Z, PAD_TOP, PAD_SIZE = ZoneLift.Pad.X, ZoneLift.Pad.Z, ZoneLift.Pad.Y, 6.6
local PIT_X, PIT_SIZE = ZoneLift.Pit.X, 4

local DARK = Color3.fromRGB(34, 36, 52)
local MAT = Color3.fromRGB(56, 58, 78)
local DECK = Color3.fromRGB(78, 82, 104)
local BOARD = Color3.fromRGB(92, 66, 150)
local STEEL = Color3.fromRGB(154, 167, 184)
local WOOD = Color3.fromRGB(150, 104, 70)
local YELLOW = Color3.fromRGB(255, 196, 61)
local OFF = Color3.fromRGB(92, 94, 108)
local CREAM = Color3.fromRGB(255, 246, 220)
local LAMP = Color3.fromRGB(255, 244, 220)

local function buildOne(parent: Instance, frame: CFrame, accent: Color3, number: number): Station
	local model = Build.model(parent, "Station" .. number)

	local function part(
		name: string,
		dims: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		extra: { [string]: any }?
	): Part
		local props: { [string]: any } =
			{ Name = name, Size = dims, CFrame = frame * CFrame.new(x, y, z), Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(model, props)
	end
	local function decor(
		name: string,
		dims: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		material: Enum.Material?
	): Part
		return part(name, dims, x, y, z, color, {
			Material = material or Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
	end
	local function disc(diameter: number, x: number, y: number, z: number, color: Color3, material: Enum.Material): Part
		local p = decor("Disc", Vector3.new(0.04, diameter, diameter), x, y, z, color, material)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		return p
	end
	local Neon = Enum.Material.Neon

	decor("Mat", Vector3.new(WIDE - 0.2, 0.02, 9.8), 0, 0.05, 0, MAT, Enum.Material.Fabric)
	for i = 0, WIDE - 1 do
		decor("Edge", Vector3.new(1, 0.06, 0.5), -WIDE / 2 + 0.5 + i, 0.08, 4.65, if i % 2 == 0 then YELLOW else DARK)
	end

	-- back board with spare tools on it
	part("Board", Vector3.new(WIDE - 0.4, 6, 0.4), 0, 3, -4.8, BOARD)
	decor("Glow", Vector3.new(WIDE - 0.2, 0.25, 0.6), 0, 6.1, -4.8, accent, Neon)
	decor("Handle", Vector3.new(0.35, 2.2, 0.2), -1.4, 3.1, -4.5, WOOD, Enum.Material.Wood)
	decor("HammerHead", Vector3.new(1.4, 0.7, 0.4), -1.4, 4.4, -4.45, STEEL, Enum.Material.Metal)
	decor("Blade", Vector3.new(2.4, 0.9, 0.12), 1.4, 3.8, -4.52, STEEL, Enum.Material.Metal)
	decor("Grip", Vector3.new(0.7, 1.2, 0.3), 2.9, 3.8, -4.48, YELLOW)
	for i = 0, 2 do
		decor("Stick", Vector3.new(0.3, 1.5, 0.3), 4.4 + i * 0.35, 3.4, -4.45, Color3.fromRGB(235, 70, 80))
	end
	decor("Strap", Vector3.new(1.15, 0.3, 0.4), 4.75, 3.4, -4.45, DARK)

	-- low rails keep the sides tidy and leave the front open
	for _, sx in { -1, 1 } do
		part("Rail", Vector3.new(0.3, 0.3, 5), sx * 6.3, 1.3, -2.1, STEEL, { Material = Enum.Material.Metal })
		for _, z in { -4.4, 0.2 } do
			part("RailPost", Vector3.new(0.3, 1.2, 0.3), sx * 6.3, 0.6, z, DARK)
		end
	end

	-- the small pad
	part("PadBase", Vector3.new(PAD_SIZE, 0.4, PAD_SIZE), PAD_X, 0.2, PAD_Z, DARK)
	decor("Glow", Vector3.new(PAD_SIZE - 0.2, 0.15, PAD_SIZE - 0.2), PAD_X, 0.475, PAD_Z, accent, Neon)
	part("StationPad", Vector3.new(PAD_SIZE - 0.5, PAD_TOP - 0.55, PAD_SIZE - 0.5), PAD_X, 0.55 + (PAD_TOP - 0.55) / 2, PAD_Z, DECK,
		{ Material = Enum.Material.DiamondPlate })
	disc(4.6, PAD_X, PAD_TOP + 0.01, PAD_Z, accent, Neon).Name = "Glow"
	disc(4, PAD_X, PAD_TOP + 0.02, PAD_Z, DECK, Enum.Material.SmoothPlastic)

	-- the pit toys come out of: a lit rim round a black hole
	part("PitFloor", Vector3.new(PIT_SIZE - 0.4, 0.06, PIT_SIZE - 0.4), PIT_X, 0.1, PAD_Z, Color3.fromRGB(8, 8, 14), { CanQuery = false })
	for _, s in { -1, 1 } do
		local half = PIT_SIZE / 2 - 0.2
		part("PitWall", Vector3.new(0.4, 0.9, PIT_SIZE), PIT_X + s * half, 0.45, PAD_Z, DARK)
		part("PitWall", Vector3.new(PIT_SIZE - 0.8, 0.9, 0.4), PIT_X, 0.45, PAD_Z + s * half, DARK)
		decor("Glow", Vector3.new(0.3, 0.12, PIT_SIZE - 0.1), PIT_X + s * half, 0.95, PAD_Z, accent, Neon)
		decor("Glow", Vector3.new(PIT_SIZE - 0.8, 0.12, 0.3), PIT_X, 0.95, PAD_Z + s * half, accent, Neon)
	end

	-- the rail the claw runs on, over the pit and the pad
	local rail = ZoneLift.Rail
	for _, sx in { -1, 1 } do
		part("RailLeg", Vector3.new(0.6, rail + 0.7, 0.6), sx * 6.1, (rail + 0.7) / 2, -4.1, DARK)
		decor("RailArm", Vector3.new(0.5, 0.5, 4), sx * 6.1, rail + 0.4, -2.4, DARK)
	end
	decor("ClawRail", Vector3.new(12.6, 0.6, 1.1), 0, rail + 0.35, PAD_Z, STEEL, Enum.Material.Metal)
	decor("Glow", Vector3.new(12.6, 0.16, 0.2), 0, rail + 0.35, PAD_Z + 0.62, accent, Neon)
	local lens = decor("LampLens", Vector3.new(1.6, 0.12, 0.5), PAD_X, rail - 0.02, PAD_Z - 0.2, LAMP, Neon)
	local lamp = Instance.new("PointLight")
	lamp.Range = 16
	lamp.Color = LAMP
	lamp.Shadows = false
	lamp.Parent = lens

	-- high enough that the worker's name tag, in front of it, never covers it (tests/characters looks)
	local sign = PixelSign.new(model, { name = "Sign", at = frame * CFrame.new(0, rail + 1.7, PAD_Z + 0.2), size = Vector3.new(9, 1.5, 0.3), title = `ZONE {number}`, rim = accent,
		step = 0.12, back = "panel" })

	-- in reach of it the client opens the upgrade card for whoever works here (client/UpgradeCard)
	local point = part("PromptPoint", Vector3.one, PAD_X, 1.6, PAD_Z + PAD_SIZE / 2 + 0.6, DARK,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local prompt = Build.prompt(point, "WorkerUpgrade", "Upgrade", "Worker", "machine",
		{ UpgradeCard = "worker:" .. number })
	prompt.MaxActivationDistance = 6 -- close up, so walking past a zone brings no card
	prompt.Enabled = false

	-- whose zone it is: a little figure of the worker stands on this (client/WorkerView)
	part("StatuePlinth", Vector3.new(2.6, 0.8, 2.6), -5.1, 0.4, 3.2, DARK, { CanCollide = false })
	decor("Glow", Vector3.new(2.3, 0.14, 2.3), -5.1, 0.84, 3.2, accent, Neon)

	local toy = Instance.new("Folder")
	toy.Name = "StationToy"
	toy.Parent = model

	local function at(x: number, y: number, z: number): Vector3
		return (frame * CFrame.new(x, y, z)).Position
	end
	return {
		model = model,
		toy = toy,
		-- toys face -Z in their data, so turn them to face the front
		toyCFrame = frame * CFrame.new(PAD_X, PAD_TOP, PAD_Z) * CFrame.Angles(0, math.pi, 0),
		standPosition = at(PAD_X, 0, PAD_Z + 5),
		lookAt = at(PAD_X, PAD_TOP, PAD_Z),
		state = "locked" :: State,
		sign = sign,
	}
end

local function paint(station: Station, accent: Color3, number: number)
	local state = station.state
	for _, d in station.model:GetDescendants() do
		if d.Name == "Glow" and d:IsA("BasePart") then
			d.Color = if state == "locked" then OFF else accent
			d.Material = if state == "locked" then Enum.Material.SmoothPlastic else Enum.Material.Neon
		elseif d.Name == "LampLens" and d:IsA("BasePart") then
			d.Material = if state == "locked" then Enum.Material.SmoothPlastic else Enum.Material.Neon
			d.Color = if state == "locked" then OFF else LAMP
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = state ~= "locked" -- nobody works here, so there is nobody to level up
		elseif d:IsA("PointLight") then
			d.Enabled = state ~= "locked"
			d.Brightness = if state == "working" then 2 else 0.6
		end
	end
	station.sign.write(if station.owner then string.upper(`{station.owner}'s zone`) else `ZONE {number}`, if state == "locked" then OFF else CREAM)
	station.sign.tint(if state == "locked" then OFF else accent)
end

-- the floor centre and facing of station `spot` in a room expanded `level` times
local function frameOf(origin: CFrame, spot: any, level: number): CFrame
	local x, z = Rooms.position(spot, level)
	return origin * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(spot.yaw), 0)
end

local rooms: { [Model]: { list: { Station }, accent: Color3, origin: CFrame, level: number } } = {}

function Stations.build(model: Model, origin: CFrame, accent: Color3)
	local folder = Instance.new("Folder")
	folder.Name = "Stations"
	folder.Parent = model
	local list = {}
	for i, spot in Layout.stations do
		list[i] = buildOne(folder, frameOf(origin, spot, 0), accent, i)
		paint(list[i], accent, i)
	end
	rooms[model] = { list = list, accent = accent, origin = origin, level = 0 }
end

-- moves the stations, and anything standing on them, with the back wall
function Stations.setLevel(plot: { model: Model }, level: number)
	local room = rooms[plot.model]
	if not room or room.level == level then
		return
	end
	for i, station in room.list do
		local spot = Layout.stations[i]
		local shift = frameOf(room.origin, spot, level) * frameOf(room.origin, spot, room.level):Inverse()
		station.model:PivotTo(shift * station.model:GetPivot())
		station.toyCFrame = shift * station.toyCFrame
		station.standPosition = shift * station.standPosition
		station.lookAt = shift * station.lookAt
	end
	room.level = level
end

function Stations.get(plot: { model: Model }): { Station }
	local room = rooms[plot.model]
	return if room then room.list else {}
end

function Stations.setState(plot: { model: Model }, index: number, state: State, owner: string?)
	local room = rooms[plot.model]
	local station = room and room.list[index]
	if not room or not station or (station.state == state and station.owner == owner) then
		return
	end
	station.state, station.owner = state, owner
	paint(station, room.accent, index)
end

function Stations.scaleFor(toy: any): number
	return Stations.ToySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3])
end

function Stations.reset(plot: { model: Model })
	for i, station in Stations.get(plot) do
		station.toy:ClearAllChildren()
		Stations.setState(plot, i, "locked")
	end
end

return Stations
