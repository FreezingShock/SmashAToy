-- Worker smash stations: small pads beside the main bay where a worker breaks toys of its own.
-- This module only builds them and switches their lights. What is broken there, what it pays and
-- how many are open belong to the workers code, which uses:
--
--   Stations.get(plot)                  the room's stations, in MapLayout.stations order
--   Stations.setActive(plot, i, on)     bright lights while its worker swings
--   Stations.setState(plot, i, state)   "locked", "idle" or "working"
--   Stations.scaleFor(toy)              ToyView scale that fits a toy on a station
--   Stations.reset(plot)                empties every station when the room is freed
--   Stations.setLevel(plot, level)      keeps them on the back wall of a room that has grown
--
-- A station is 10 x 10 studs, origin at the floor centre, front toward +Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Layout = require(ReplicatedStorage.Shared.MapLayout)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Build = require(script.Parent.Build)

local Stations = {}

Stations.ToySize = 5 -- studs, the longest side of a toy on a station

export type State = "locked" | "idle" | "working"

export type Station = {
	model: Model,
	toy: Folder, -- parent for the station's ToyView
	toyCFrame: CFrame, -- centre of the toy's floor, ready for ToyView.new
	standPosition: Vector3, -- floor spot where the worker stands
	lookAt: Vector3, -- what the worker faces
	state: State,
}

local PAD_X, PAD_Z, PAD_SIZE, PAD_TOP = -1.4, -0.6, 5.6, 0.8

local DARK = Color3.fromRGB(34, 36, 52)
local MAT = Color3.fromRGB(56, 58, 78)
local DECK = Color3.fromRGB(78, 82, 104)
local BOARD = Color3.fromRGB(92, 66, 150)
local STEEL = Color3.fromRGB(154, 167, 184)
local WOOD = Color3.fromRGB(150, 104, 70)
local YELLOW = Color3.fromRGB(255, 196, 61)
local OFF = Color3.fromRGB(92, 94, 108)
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

	decor("Mat", Vector3.new(9.8, 0.02, 9.8), 0, 0.05, 0, MAT, Enum.Material.Fabric)
	for i = 0, 9 do
		decor("Edge", Vector3.new(1, 0.06, 0.5), -4.5 + i, 0.08, 4.65, if i % 2 == 0 then YELLOW else DARK)
	end

	-- back board with the worker's tools on it
	part("Board", Vector3.new(10, 6, 0.4), 0, 3, -4.8, BOARD)
	decor("Glow", Vector3.new(10.2, 0.25, 0.6), 0, 6.1, -4.8, accent, Neon)
	-- hammer
	decor("Handle", Vector3.new(0.35, 2.2, 0.2), -3.2, 3.1, -4.5, WOOD, Enum.Material.Wood)
	decor("HammerHead", Vector3.new(1.4, 0.7, 0.4), -3.2, 4.4, -4.45, STEEL, Enum.Material.Metal)
	-- wrench
	decor("Wrench", Vector3.new(0.35, 2.2, 0.2), -1.4, 3.3, -4.5, STEEL, Enum.Material.Metal)
	for _, s in { -1, 1 } do
		decor("Jaw", Vector3.new(0.25, 0.6, 0.2), -1.4 + s * 0.35, 4.6, -4.5, STEEL, Enum.Material.Metal)
	end
	-- saw
	decor("Blade", Vector3.new(2.4, 0.9, 0.12), 1.2, 3.6, -4.52, STEEL, Enum.Material.Metal)
	decor("Grip", Vector3.new(0.7, 1.2, 0.3), 2.7, 3.6, -4.48, YELLOW)
	-- dynamite
	for i = 0, 2 do
		decor("Stick", Vector3.new(0.3, 1.5, 0.3), 3.5 + i * 0.35, 1.9, -4.45, Color3.fromRGB(235, 70, 80))
	end
	decor("Strap", Vector3.new(1.15, 0.3, 0.4), 3.85, 1.9, -4.45, DARK)

	-- low rails keep the sides tidy and leave the front open
	for _, sx in { -1, 1 } do
		part("Rail", Vector3.new(0.3, 0.3, 6), sx * 4.85, 1.3, -1.6, STEEL, { Material = Enum.Material.Metal })
		for _, z in { -4.4, -1.6, 1.2 } do
			part("RailPost", Vector3.new(0.3, 1.2, 0.3), sx * 4.85, 0.6, z, DARK)
		end
	end

	-- the small pad
	part("PadBase", Vector3.new(PAD_SIZE, 0.4, PAD_SIZE), PAD_X, 0.2, PAD_Z, DARK)
	decor("Glow", Vector3.new(PAD_SIZE - 0.2, 0.15, PAD_SIZE - 0.2), PAD_X, 0.475, PAD_Z, accent, Neon)
	part(
		"StationPad",
		Vector3.new(PAD_SIZE - 0.5, PAD_TOP - 0.55, PAD_SIZE - 0.5),
		PAD_X,
		0.55 + (PAD_TOP - 0.55) / 2,
		PAD_Z,
		DECK,
		{
			Material = Enum.Material.DiamondPlate,
		}
	)
	disc(3.8, PAD_X, PAD_TOP + 0.01, PAD_Z, accent, Neon).Name = "Glow"
	disc(3.2, PAD_X, PAD_TOP + 0.02, PAD_Z, DECK, Enum.Material.SmoothPlastic)
	-- where the worker stands
	disc(2.6, 3.2, 0.09, PAD_Z, accent, Neon).Name = "Glow"
	disc(2.1, 3.2, 0.11, PAD_Z, DARK, Enum.Material.SmoothPlastic)

	-- parts bin, front left so the way to the worker's spot stays clear
	part("Bin", Vector3.new(2.2, 0.2, 1.8), -3.5, 0.2, 3.5, DARK)
	for _, sx in { -1, 1 } do
		part("BinSide", Vector3.new(0.2, 1.3, 1.8), -3.5 + sx, 0.75, 3.5, accent)
		part("BinSide", Vector3.new(1.8, 1.3, 0.2), -3.5, 0.75, 3.5 + sx * 0.8, accent)
	end
	local scraps = { YELLOW, Color3.fromRGB(85, 230, 110), Color3.fromRGB(255, 100, 235), Color3.fromRGB(75, 225, 225) }
	for i, color in scraps do
		decor("Scrap", Vector3.new(0.6, 0.6, 0.6), -4.2 + i * 0.3, 0.7 + (i % 2) * 0.35, 3.2 + (i % 3) * 0.3, color)
	end

	-- a work lamp reaching from the board over the pad
	decor("LampPost", Vector3.new(0.4, 2.2, 0.4), PAD_X, 7.1, -4.8, DARK)
	decor("LampArm", Vector3.new(0.4, 0.4, 3.8), PAD_X, 8, -3, DARK)
	decor("LampHood", Vector3.new(2, 0.6, 1.4), PAD_X, 7.8, -1, STEEL, Enum.Material.Metal)
	local lens = decor("LampLens", Vector3.new(1.6, 0.12, 1), PAD_X, 7.45, -1, LAMP, Neon)
	local point = Instance.new("PointLight")
	point.Range = 14
	point.Color = LAMP
	point.Shadows = false
	point.Parent = lens

	-- high enough that the worker's name tag, in front of it, never covers it (tests/run.luau looks)
	for _, sx in { -1, 1 } do
		decor("SignPost", Vector3.new(0.3, 4, 0.3), 2.2 + sx * 1.8, 8.2, -4.8, DARK)
	end
	local sign = decor("Sign", Vector3.new(5, 1.4, 0.3), 2.2, 10.7, -4.8, DARK)
	Build.label(sign, `WORKER {number}`, accent)

	-- loose parts stay in the station; the worker and players walk through
	for _, spec in { { 10, 0.5, 0, -5 }, { 10, 0.5, 0, 5 }, { 0.5, 10, -5, 0 }, { 0.5, 10, 5, 0 } } do
		part("DebrisFence", Vector3.new(spec[1], 4, spec[2]), spec[3], 2, spec[4], accent, {
			Transparency = 1,
			CanQuery = false,
			CollisionGroup = "Fence",
		})
	end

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
		standPosition = at(3.2, 0, PAD_Z),
		lookAt = at(PAD_X, PAD_TOP, PAD_Z),
		state = "idle" :: State,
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
		elseif d:IsA("PointLight") then
			d.Enabled = state ~= "locked"
			d.Brightness = if state == "working" then 2 else 0.6
		elseif d:IsA("TextLabel") then
			d.Text = if state == "locked" then "LOCKED" else `WORKER {number}`
			d.TextColor3 = if state == "locked" then OFF else accent
		end
	end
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

function Stations.setState(plot: { model: Model }, index: number, state: State)
	local room = rooms[plot.model]
	local station = room and room.list[index]
	if not room or not station or station.state == state then
		return
	end
	station.state = state
	paint(station, room.accent, index)
end

-- lights a station up while its worker is swinging
function Stations.setActive(plot: { model: Model }, index: number, on: boolean)
	local station = Stations.get(plot)[index]
	if station and station.state ~= "locked" then
		Stations.setState(plot, index, if on then "working" else "idle")
	end
end

function Stations.scaleFor(toy: any): number
	return Stations.ToySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3])
end

function Stations.reset(plot: { model: Model })
	for i, station in Stations.get(plot) do
		station.toy:ClearAllChildren()
		Stations.setState(plot, i, "idle")
	end
end

return Stations
