-- How the pad toy moves and squeaks when smashed. Only this player's screen moves the
-- parts, so nothing is sent over the network and the server's toy stays put.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Reactions = require(Shared:WaitForChild("Reactions"))

local Fx = require(script.Parent.Fx)
local Settings = require(script.Parent.Settings)

local React = {}

local toy: Instance? = nil
local rest: { [BasePart]: CFrame } = {}
local hitAt, strength = -10, 0
local nextSqueak = 0

local function padToy(): Instance?
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		if plot:GetAttribute("Owner") == Players.LocalPlayer.UserId then
			local folder = plot:FindFirstChild("Toy")
			return folder and folder:FindFirstChildOfClass("Model")
		end
	end
	return nil
end

local function settle()
	for part, cframe in rest do
		if part.Parent then
			part.CFrame = cframe
		end
	end
	table.clear(rest)
end

-- `power` is the tool's screen shake, so bigger tools throw the toy around more
function React.hit(power: number)
	local now = os.clock()
	hitAt, strength = now, math.clamp(0.5 + power * 0.5, 0.5, 2)
	local current = padToy()
	if current and now >= nextSqueak then
		nextSqueak = now + Config.SqueakGap
		local left = current:GetAttribute("Left") or 1
		-- higher and higher as it gets scared
		Fx.play("ping", 1.9 + (1 - left) * 0.9 + math.random() * 0.25)
	end
end

function React.update()
	local current = padToy()
	if current ~= toy then
		toy = current
		table.clear(rest)
	end
	if not toy then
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
	if tilt == 0 and shiver == 0 then
		settle()
		return
	end
	local turn = floor * CFrame.Angles(math.rad(tilt * 0.4), math.rad(shiver), math.rad(tilt)) * floor:Inverse()
	for _, part in toy:GetDescendants() do
		if part:IsA("BasePart") then
			local home = rest[part]
			if not home then
				home = part.CFrame
				rest[part] = home
			end
			part.CFrame = turn * home
		end
	end
end

return React
