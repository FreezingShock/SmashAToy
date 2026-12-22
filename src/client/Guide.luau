-- The gold trail on the floor to the next thing to do, and the guide card's SHOW ME.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ClawGame = require(script.Parent.ClawGame)
local ClawUpgrade = require(script.Parent.ClawUpgrade)
local Panorama = require(script.Parent.Panorama)
local Settings = require(script.Parent.Settings)
local Talk = require(script.Parent.Talk)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer

local Guide = {}

local goal = Instance.new("Attachment")
goal.Parent = Workspace.Terrain
local beam = Instance.new("Beam")
beam.Color = ColorSequence.new(Ui.Colors.gold)
beam.Width0, beam.Width1 = 0.5, 0.5
beam.FaceCamera = true
beam.Transparency = NumberSequence.new(0.35)
beam.Segments = 1
beam.Attachment1 = goal
beam.Enabled = false
beam.Parent = Workspace.Terrain
local target: Vector3? = nil

-- the guide card's SHOW ME: the trail swells and the camera turns that way
local SHOW_SECONDS, TURN_SECONDS = 2.5, 0.5
local shownAt = -math.huge
local turnTo: Vector3? = nil

function Guide.show(spot: Vector3?)
	shownAt, turnTo = os.clock(), spot
end

local function stepShow()
	local age = os.clock() - shownAt
	local swell = if age < SHOW_SECONDS then 1.5 + math.sin(age * 10) else 0.5
	beam.Width0, beam.Width1 = swell, swell
	local camera = Workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if turnTo and root and age < TURN_SECONDS and camera.CameraType == Enum.CameraType.Custom then
		-- turn about the player, keeping the camera's distance and height
		local look = camera.CFrame.LookVector
		local to = turnTo - (root :: BasePart).Position
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude > 1 then
			local heading = flat.Unit * math.sqrt(1 - look.Y * look.Y)
			local wanted = look:Lerp(Vector3.new(heading.X, look.Y, heading.Z), 0.2).Unit
			local focus = camera.Focus.Position
			camera.CFrame = CFrame.lookAt(focus - wanted * (camera.CFrame.Position - focus).Magnitude, focus)
		end
	end
end

function Guide.setTarget(spot: Vector3?)
	target = spot
	if spot then
		goal.WorldPosition = spot
	end
end

function Guide.update()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local show = Settings.on("guide") and not Talk.isOpen() and not ClawGame.playing() and not ClawUpgrade.watching()
		and not Panorama.active() and target ~= nil and root ~= nil and (root.Position - target).Magnitude > 9
	beam.Enabled = show
	stepShow()
	if show then
		beam.Attachment0 = root:FindFirstChild("RootAttachment")
	end
end

return Guide
