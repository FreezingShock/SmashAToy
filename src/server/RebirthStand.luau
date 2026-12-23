-- The console beside the smash pad: how far this run is, and the prompt that opens the way down to
-- the rebirth area. It is part of the pad's model, so it moves with it. The star over it is turned by
-- client/Rebirth.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.MapLayout)
local Prestige = require(Shared.Prestige)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local RebirthStand = {}

local NIGHT, DEEP = Color3.fromRGB(26, 20, 48), Color3.fromRGB(14, 10, 30)
local VIOLET, PINK, CYAN, GOLD = Color3.fromRGB(150, 92, 255), Color3.fromRGB(255, 94, 214), Color3.fromRGB(84, 214, 255), Color3.fromRGB(255, 226, 138)
local Neon = Enum.Material.Neon

-- a five-pointed star in voxels, row by row from the top
local STAR = { "...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", ".#...#." }
local VOXEL = 0.36

local says: { [any]: TextLabel } = {} -- by the pad's model

function RebirthStand.build(bay: Model, origin: CFrame): ProximityPrompt
	local spec = Layout.rebirthStand
	local frame = origin * CFrame.new(Layout.smashBay.x + spec.x, 0, Layout.smashBay.z + spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
	local stand = Build.model(bay, "RebirthStand")
	local function part(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
		return Build.part(stand, { Name = name, Size = size, CFrame = frame * at, Color = color, Material = material or Enum.Material.SmoothPlastic,
			CanCollide = solid == true, CanQuery = false, CastShadow = solid == true })
	end
	-- a stepped plinth with a line of light under each step
	part("Foot", Vector3.new(6, 0.5, 4.6), CFrame.new(0, 0.25, 0), DEEP, nil, true)
	part("FootGlow", Vector3.new(5.5, 0.14, 4.1), CFrame.new(0, 0.57, 0), VIOLET, Neon)
	part("Step", Vector3.new(5, 0.5, 3.6), CFrame.new(0, 0.89, 0), NIGHT, nil, true)
	part("StepGlow", Vector3.new(4, 0.14, 2.6), CFrame.new(0, 1.21, 0), PINK, Neon)
	part("Column", Vector3.new(3, 2, 1.8), CFrame.new(0, 2.28, -0.2), DEEP, nil, true)
	for _, s in { -1, 1 } do
		part("ColumnGlow", Vector3.new(0.2, 1.8, 0.2), CFrame.new(s * 1.5, 2.2, 0.72), CYAN, Neon)
	end
	-- the screen leans back a little
	local sign = PixelSign.new(stand, { name = "Screen", at = frame * CFrame.new(0, 4.5, 0.1) * CFrame.Angles(math.rad(-10), 0, 0), size = Vector3.new(5.6, 2.8, 0.5),
		title = "REBIRTH", rim = VIOLET, color = GOLD, plate = GOLD, back = "panel", step = 0.18 })
	local label = sign.says :: TextLabel
	label.Text = "0%"
	says[bay] = label

	-- the star hangs over it, turning
	local star = Build.model(stand, "Star")
	local heart = CFrame.new(0, 7.9, 0)
	local middle: Part? = nil
	for row, line in STAR do
		for column = 1, #line do
			if string.sub(line, column, column) == "#" then
				local x, y = column - 4, 4 - row
				local cube = part("StarVoxel", Vector3.one * VOXEL, heart * CFrame.new(x * VOXEL, y * VOXEL, 0),
					GOLD:Lerp(PINK, math.clamp((3 - y) / 8, 0, 1)), Neon)
				cube.Parent = star
				if x == 0 and y == 0 then
					middle = cube
				end
			end
		end
	end
	star.PrimaryPart = middle
	star:SetAttribute("Origin", frame * heart)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = VIOLET, 12, 1.2, false
	light.Parent = middle

	local point = part("PromptPoint", Vector3.one, CFrame.new(0, 3, 1.6), DEEP)
	point.Transparency = 1
	return Build.prompt(point, "Rebirth", "Look", "Rebirth", "rebirth")
end

local function write(plot: any, text: string, ready: boolean)
	local label = says[plot.model:FindFirstChild("Bay")]
	if label and label.Text ~= text then
		label.Text = text
		plot.prompts.rebirth.ActionText = if ready then "Rebirth" else "Look"
	end
end

-- how far the run is; READY once it can end
function RebirthStand.show(plot: any, data: any)
	local ready = Prestige.ready(data)
	-- never 100% while the machine is still missing
	write(plot, if ready then "READY!" else `{math.min(99, math.floor(data.run / Prestige.goal(data.rebirths) * 100))}%`, ready)
end

-- for a room nobody lives in
function RebirthStand.reset(plot: any)
	write(plot, "0%", false)
end

return RebirthStand
