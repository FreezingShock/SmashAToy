-- How the pad toy moves and squeaks when smashed. Only this player's screen moves the
-- parts, so nothing is sent over the network and the server's toy stays put.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Reactions = require(Shared:WaitForChild("Reactions"))

local Coop = require(script.Parent.Coop)
local Fx = require(script.Parent.Fx)
local Settings = require(script.Parent.Settings)

local React = {}

local SQUEAK_AFTER = 0.08

local toy: Instance? = nil
local rest: { [BasePart]: CFrame } = {}
local places: { CFrame } = {}
-- the toy's parts, listed once and again only when one comes or goes: a big toy is hundreds of them
local parts: { BasePart } = {}
local listed, links = false, {} :: { RBXScriptConnection }
local hitAt, strength = -10, 0
local nextSqueak = 0

local push, pushAt = Vector3.zero, -10

-- the toy on that player's smash pad; if none is given, the one this player smashes: their own, or
-- in an Arcade they are helping in, its owner's
function React.toy(owner: Player?): Instance?
	local id = if owner then owner.UserId else Coop.owner()
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		if plot:GetAttribute("Owner") == id then
			local folder = plot:FindFirstChild("Toy")
			return folder and folder:FindFirstChildOfClass("Model")
		end
	end
	return nil
end

-- the toy that stands nearest to a point, within that many studs: on a pad or in a worker's zone,
-- whoever's it is
function React.near(point: Vector3, reach: number): Instance?
	local best: Instance?, nearest = nil, reach
	local function look(folder: Instance?)
		local model = folder and folder:FindFirstChildOfClass("Model")
		local floor = model and model:GetAttribute("Floor")
		local distance = if floor then (floor.Position - point).Magnitude else math.huge
		if distance < nearest then
			best, nearest = model, distance
		end
	end
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		look(plot:FindFirstChild("Toy"))
		local stations = plot:FindFirstChild("Stations")
		for _, station in if stations then stations:GetChildren() else {} do
			look(station:FindFirstChild("StationToy"))
		end
	end
	return best
end

local function settle()
	for part, cframe in rest do
		if part.Parent then
			part.CFrame = cframe
		end
	end
	table.clear(rest)
end

local function watch(model: Instance?)
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	table.clear(parts)
	listed = false
	if model then
		local function changed()
			listed = false
		end
		table.insert(links, model.DescendantAdded:Connect(changed))
		table.insert(links, model.DescendantRemoving:Connect(changed))
	end
end

-- `power` is the tool's screen shake, so bigger tools throw the toy around more; `shove` is how
-- far, in studs, and which way the blow knocks it
function React.hit(power: number, shove: Vector3?)
	local now = os.clock()
	hitAt, strength = now, math.clamp(0.5 + power * 0.5, 0.5, 2)
	if shove then
		push, pushAt = shove, now
	end
	local current = React.toy()
	if current and now >= nextSqueak then
		nextSqueak = now + Config.SqueakGap
		local left = current:GetAttribute("Left") or 1
		-- higher and higher as it gets scared
		-- a beat after the blow, so the thud is heard first
		task.delay(SQUEAK_AFTER, Fx.play, "squeak", 1 + (1 - left) * 0.47 + math.random() * 0.13)
	end
end

-- where a part of the pad toy sits when it is not wobbling
function React.home(part: BasePart): CFrame
	return rest[part] or part.CFrame
end

-- true while client/BeltQueue is still bringing the toy to the pad
function React.rising(model: Instance?): boolean
	return model ~= nil and model:GetAttribute("Arrive") ~= nil
end

function React.update()
	local current = React.toy()
	if current ~= toy then
		settle() -- one walked away from is left standing straight
		toy = current
		watch(current)
	end
	if not toy or React.rising(toy) then
		-- a place saved now would be up in the air, on a toy not yet full size
		table.clear(rest)
		return
	end
	local floor = toy:GetAttribute("Floor")
	if not floor then
		return
	end
	local scale = Settings.get("shake")
	local t = os.clock() - hitAt
	local tilt = if t < Config.WobbleTime
		then math.sin(t * 28) * (1 - t / Config.WobbleTime) * Config.WobbleDegrees * strength
		else 0
	local shiver = 0
	if (toy:GetAttribute("Left") or 1) <= Reactions.Panic then
		shiver = math.sin(os.clock() * 46) * Config.ShiverDegrees
	end
	tilt, shiver = tilt * scale, shiver * scale
	-- knocked away at once, then springs back
	local knock = math.clamp(1 - (os.clock() - pushAt) / Config.Attack.Jolt, 0, 1)
	local shift = push * (knock * knock * scale)
	if tilt == 0 and shiver == 0 and shift.Magnitude < 1e-3 then
		settle()
		return
	end
	local turn = CFrame.new(shift) * floor * CFrame.Angles(math.rad(tilt * 0.4), math.rad(shiver), math.rad(tilt)) * floor:Inverse()
	-- a big toy is hundreds of parts and this is every frame of a wobble, so they move in one call
	if not listed then
		listed = true
		table.clear(parts)
		for _, part in toy:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
	end
	table.clear(places)
	for i, part in parts do
		local home = rest[part]
		if not home then
			home = part.CFrame
			rest[part] = home
		end
		places[i] = turn * home
	end
	Workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

return React
