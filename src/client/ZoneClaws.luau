-- The claws over the workers' smash zones: the same claw as the ceiling line's (client/LineClaw), smaller,
-- moved by shared/ZoneLift. While one brings a toy, the toy's parts are carried along on this screen only;
-- on the server the toy stands on the pad from the start and nobody hits it until the claw is done.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ZoneLift = require(Shared:WaitForChild("ZoneLift"))

local LineClaw = require(script.Parent.LineClaw)
local Particles = require(script.Parent.Particles)

local ZoneClaws = {}

local SCALE = 0.75 -- of the line's claw
local UNDER = CFrame.new(0, -400, 0) -- where a toy still down in the pit waits

type Home = { rel: CFrame, size: Vector3 }
type Zone = { claw: LineClaw.Claw, folder: Folder, at: CFrame?, toy: Instance?, homes: { [BasePart]: Home }, resting: boolean, landed: boolean }

local zones: { [Instance]: Zone } = {}

-- the middle of a zone on the floor, from its pad, which stands still inside it
local function frameOf(station: Instance): CFrame?
	local pad = station:FindFirstChild("StationPad") :: BasePart?
	local at = pad and pad.CFrame * CFrame.new(-ZoneLift.Pad.X, 0, -ZoneLift.Pad.Z)
	return at and at + Vector3.new(0, (pad :: BasePart).Size.Y / 2 - ZoneLift.Pad.Y, 0)
end

local function remove(station: Instance)
	zones[station].folder:Destroy()
	zones[station] = nil
end

local function carry(zone: Zone, toy: Instance, floor: CFrame, frame: CFrame, moment: ZoneLift.Moment)
	local at = CFrame.new((frame * CFrame.new(moment.x, moment.floor, ZoneLift.Pad.Z)).Position) * floor.Rotation
	for _, part in toy:GetDescendants() do
		if part:IsA("BasePart") then
			local home = zone.homes[part]
			if not home then
				home = { rel = floor:ToObjectSpace(part.CFrame), size = part.Size }
				zone.homes[part] = home
			end
			part.Size = home.size * moment.scale
			part.CFrame = if moment.seen then at * (CFrame.new(home.rel.Position * moment.scale) * home.rel.Rotation) else floor * UNDER * home.rel
		end
	end
end

local function settle(zone: Zone, floor: CFrame)
	for part, home in zone.homes do
		if part.Parent then
			part.Size, part.CFrame = home.size, floor * home.rel
		end
	end
	table.clear(zone.homes)
end

local function step(station: Instance, now: number, eye: Vector3)
	local frame = frameOf(station)
	local zone: Zone? = zones[station]
	if not frame or (frame.Position - eye).Magnitude > Config.Workers.See then
		if zone then
			local toy = zone.toy
			if toy and toy.Parent and next(zone.homes) then
				settle(zone, toy:GetAttribute("Floor"))
			end
			remove(station)
		end
		return
	end
	if not zone then
		local folder = Instance.new("Folder")
		folder.Name = "ZoneClaw"
		folder.Parent = Workspace
		zone = { claw = LineClaw.new(folder, SCALE), folder = folder, homes = {}, resting = false, landed = true }
		zones[station] = zone :: Zone
	end
	local one = zone :: Zone
	local holder = station:FindFirstChild("StationToy")
	local toy = holder and holder:FindFirstChildOfClass("Model")
	if toy ~= one.toy then
		one.toy, one.resting, one.landed = toy, false, false
		table.clear(one.homes)
	end
	local lift = toy and toy:GetAttribute("Lift")
	local floor = toy and toy:GetAttribute("Floor")
	local tall = toy and toy:GetAttribute("Tall") or 0
	local t = if lift then now - lift else -1
	local done = t < 0 or t >= ZoneLift.Seconds
	if done and one.resting and one.at == frame then
		return
	end
	local moment = ZoneLift.at(t, tall)
	if toy and floor then
		if done then
			settle(one, floor)
		else
			carry(one, toy, floor, frame, moment)
		end
		if not one.landed and moment.x == ZoneLift.Pad.X and moment.floor <= ZoneLift.Pad.Y + 0.01 then
			one.landed = true
			if not done then
				Particles.play("poof", (floor :: CFrame).Position, { scale = 0.8 })
			end
		end
	end
	LineClaw.pose(one.claw, frame * CFrame.new(moment.x, ZoneLift.Rail, ZoneLift.Pad.Z), frame.Y + moment.head, moment.open)
	one.resting, one.at = done, frame
end

function ZoneClaws.update()
	local now = Workspace:GetServerTimeNow()
	local eye = Workspace.CurrentCamera.CFrame.Position
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		local stations = plot:FindFirstChild("Stations")
		for _, station in if stations then stations:GetChildren() else {} do
			step(station, now, eye)
		end
	end
	for station in zones do
		if not station:IsDescendantOf(Workspace) then
			remove(station)
		end
	end
end

return ZoneClaws
