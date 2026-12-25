--!strict
-- The first time past the title: a new player's toy drops onto the pad with a thud, and on a phone
-- the view is raised so that all of it shows under the health bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local Panorama = require(Client.Panorama)
local React = require(Client.React)
local TapHand = require(Client.TapHand)

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local FirstView = {}

local MOST = 9 -- studs, the furthest the view is raised
local GAP = 8 -- pixels kept between the health bar and the toy
local AWAY = 30 -- studs from the toy at which the view goes back to normal

local done = false

-- How far up the camera must move, without turning, for `point` to be drawn no higher than
-- `bottom` pixels from the top of a screen `height` pixels tall.
function FirstView.lift(camera: CFrame, fov: number, height: number, bottom: number, point: Vector3): number
	local slope = (height / 2 - bottom) / (height / 2) * math.tan(math.rad(fov) / 2)
	local p = camera:PointToObjectSpace(point)
	local up = camera:VectorToObjectSpace(Vector3.yAxis)
	local per = up.Y + slope * up.Z
	if per <= 0 then
		return 0
	end
	return math.clamp((p.Y + slope * p.Z) / per, 0, MOST)
end

-- the top corners of what can be seen of the toy
local function corners(toy: Instance): { Vector3 }
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in toy:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Bubble" and part.Transparency < 1 then
			low, high = low:Min(part.Position - part.Size / 2), high:Max(part.Position + part.Size / 2)
		end
	end
	local out = {}
	if high.Y > -math.huge then
		for _, x in { low.X, high.X } do
			for _, z in { low.Z, high.Z } do
				table.insert(out, Vector3.new(x, high.Y, z))
			end
		end
	end
	return out
end

local function raise(humanoid: Humanoid, studs: number)
	Fx.rest = Vector3.new(0, studs, 0) -- a shake ends here rather than at nothing
	TweenService:Create(humanoid, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CameraOffset = Fx.rest }):Play()
end

-- raises the view once Roblox's camera has settled, and puts it back when that toy is done with
local function frame(toy: Instance, top: { Vector3 })
	task.spawn(function()
		local camera = Workspace.CurrentCamera
		local started = os.clock()
		repeat
			RunService.RenderStepped:Wait()
		until os.clock() - started > 0.5 and camera.CameraType ~= Enum.CameraType.Scriptable
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local body = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not body then
			return
		end
		local bottom, studs = Hud.barBottom() + GAP, 0
		for _, point in top do
			studs = math.max(studs, FirstView.lift(camera.CFrame, camera.FieldOfView, camera.ViewportSize.Y, bottom, point))
		end
		if studs <= 0 then
			return
		end
		raise(humanoid, studs)
		while toy.Parent and Hud.firstRound() and ((body :: BasePart).Position - top[1]).Magnitude < AWAY do
			task.wait(0.2)
		end
		raise(humanoid, 0)
	end)
end

local LANDS = 1.2 -- seconds a toy is on the pad before the hand comes, so it has dropped in
local hand: Frame? = nil
local seen: Instance? = nil
local since = 0

-- A hand taps a new player's first toy until they hit it.
function FirstView.update()
	local toy = React.toy()
	if toy ~= seen then
		seen, since = toy, os.clock()
	end
	local show = toy ~= nil and os.clock() - since > LANDS and Hud.freshStart() and Hud.free() and not Hud.isPanelOpen()
		and not Panorama.active()
	if show then
		local root, compact, scaler = Hud.stage()
		if hand and hand.Parent ~= root then
			hand:Destroy()
			hand = nil
		end
		local at = hand or TapHand.new(root, if compact then 4 else 6)
		hand = at
		local top = corners(toy :: Instance)
		if #top > 0 then
			local middle = Vector3.zero
			for _, point in top do
				middle += point
			end
			middle /= #top
			local floor = (toy :: Instance):GetAttribute("Floor")
			local height = if floor then (middle.Y - floor.Position.Y) / 2 else 1
			local point = Workspace.CurrentCamera:WorldToScreenPoint(middle - Vector3.yAxis * height)
			local on = (Vector2.new(point.X, point.Y) - root.AbsolutePosition) / scaler.Scale
			at.Position = UDim2.fromOffset(on.X, on.Y)
		end
	elseif hand then
		hand:Destroy()
		hand = nil
	end
end

function FirstView.arrive()
	local toy = React.toy()
	if done or not toy then
		return
	end
	done = true
	local top = corners(toy) -- where it stands, before the drop moves it
	-- BeltQueue plays the drop; starting after the arm's carry, it falls straight away
	toy:SetAttribute("Arrive", Workspace:GetServerTimeNow() - Config.Conveyor.Carry)
	task.delay(Config.Conveyor.Fall + 0.1, function()
		Hud.banner({ kind = "smashIt", sub = "Click or tap your toy", seconds = 1.6 })
	end)
	local _, compact = Hud.stage()
	if compact and #top > 0 then
		frame(toy, top)
	end
end

return FirstView
