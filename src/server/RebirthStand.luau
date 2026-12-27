-- The rebirth gate beside the smash pad: a star turning in an arch of night sky, how far this run is
-- on the sign over it, and in front the console whose prompt opens the way down to the rebirth area.
-- Its front (+Z) is turned to where players walk in (MapLayout.rebirthStand). It is part of the pad's
-- model, so it moves with it. The star is turned by client/Rebirth.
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
local VOXEL = 0.42

local says: { [any]: TextLabel } = {} -- by the pad's model

function RebirthStand.build(bay: Model, origin: CFrame): ProximityPrompt
	local spec = Layout.rebirthStand
	local frame = origin * CFrame.new(Layout.smashBay.x + spec.x, 0, Layout.smashBay.z + spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
	local stand = Build.model(bay, "RebirthStand")
	local function part(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
		return Build.part(stand, { Name = name, Size = size, CFrame = frame * at, Color = color, Material = material or Enum.Material.SmoothPlastic,
			CanCollide = solid == true, CanQuery = false, CastShadow = solid == true })
	end
	-- a neon strip that only shows, never stands in anyone's way
	local function glow(name: string, size: Vector3, at: CFrame, color: Color3): Part
		return part(name, size, at, color, Neon)
	end

	-- a round dais: two crossed slabs a step, lit underneath
	for _, step in { { 8, 6, 0.25, DEEP, VIOLET }, { 6.8, 4.8, 0.75, NIGHT, PINK } } do
		local w, d, y, color, lit = table.unpack(step)
		part("Dais", Vector3.new(w, 0.5, d - 1.4), CFrame.new(0, y, 0), color, nil, true)
		part("Dais", Vector3.new(w - 1.4, 0.48, d), CFrame.new(0, y - 0.01, 0), color, nil, true)
		glow("DaisGlow", Vector3.new(w - 1.5, 0.12, d + 0.08), CFrame.new(0, y - 0.1, 0), lit)
		glow("DaisGlow", Vector3.new(w + 0.08, 0.12, d - 1.5), CFrame.new(0, y - 0.11, 0), lit)
	end

	-- the arch: two pillars and stepped shoulders, its inner edge lit
	for _, x in { -1, 1 } do
		part("Pillar", Vector3.new(1.2, 6.2, 1.2), CFrame.new(x * 3.1, 4.1, -1.6), DEEP, nil, true)
		part("PillarFoot", Vector3.new(1.6, 0.7, 1.6), CFrame.new(x * 3.1, 1.35, -1.6), NIGHT, nil, true)
		part("Shoulder", Vector3.new(1.2, 0.9, 1.15), CFrame.new(x * 2.3, 7.65, -1.6), NIGHT)
		glow("ArchGlow", Vector3.new(0.18, 5.6, 0.18), CFrame.new(x * 2.45, 4.1, -0.95), if x < 0 then CYAN else PINK)
		glow("ArchGlow", Vector3.new(0.9, 0.18, 0.18), CFrame.new(x * 2.05, 7.1, -0.97), VIOLET)
		for _, y in { 2.6, 4.4, 6.2 } do
			glow("PillarStud", Vector3.new(0.4, 0.4, 0.14), CFrame.new(x * 3.1, y, -0.95), GOLD)
		end
	end
	part("Lintel", Vector3.new(4, 0.9, 1.1), CFrame.new(0, 8.3, -1.6), DEEP)

	-- the night inside it: a dark sheet, a swirl of light and a few far stars
	part("Night", Vector3.new(5, 6.4, 0.3), CFrame.new(0, 4.2, -1.9), DEEP)
	for i = 1, 26 do
		local turn, out = i * 0.62, 0.35 + i * 0.075
		local size = 0.34 - i * 0.007
		glow("Swirl", Vector3.new(size, size, 0.1), CFrame.new(math.cos(turn) * out, 4.6 + math.sin(turn) * out * 1.15, -1.68 + i * 0.001),
			VIOLET:Lerp(if i % 2 == 0 then CYAN else PINK, i / 26))
	end
	for i, spot in { { -2, 6.6 }, { 1.9, 6.9 }, { -1.7, 1.9 }, { 2.1, 2.6 }, { 0.4, 6.8 }, { -2.2, 3.7 }, { 1.2, 1.6 } } do
		glow("FarStar", Vector3.new(0.14, 0.14, 0.1), CFrame.new(spot[1], spot[2], -1.7), if i % 2 == 0 then GOLD else CYAN)
	end

	-- how far the run is, on top of the arch where it reads from across the room
	local sign = PixelSign.new(stand, { name = "Screen", at = frame * CFrame.new(0, 10.3, -1.2), size = Vector3.new(7.2, 3.2, 0.5),
		title = "REBIRTH", rim = VIOLET, color = GOLD, plate = GOLD, back = "panel", step = 0.2 })
	local label = sign.says :: TextLabel
	label.Text = "0%"
	says[bay] = label

	-- the console: a slanted desk with one big button, where the prompt is
	part("Desk", Vector3.new(1.8, 1.5, 1), CFrame.new(0, 1.75, 1.4), NIGHT, nil, true)
	part("DeskTop", Vector3.new(2.6, 0.3, 1.6), CFrame.new(0, 2.65, 1.45) * CFrame.Angles(math.rad(15), 0, 0), DEEP, nil, true)
	glow("DeskGlow", Vector3.new(2.7, 0.1, 1.7), CFrame.new(0, 2.5, 1.45) * CFrame.Angles(math.rad(15), 0, 0), CYAN)
	local button = part("Button", Vector3.new(0.3, 0.9, 0.9), CFrame.new(0, 2.92, 1.5) * CFrame.Angles(math.rad(15), 0, 0) * CFrame.Angles(0, 0, math.rad(90)), GOLD, Neon)
	button.Shape = Enum.PartType.Cylinder

	-- arrows on the floor leading up to it
	for n = 0, 2 do
		local z = 3.7 + n * 1.2
		for _, x in { -1, 1 } do
			glow("Chevron", Vector3.new(1.3, 0.08, 0.34), CFrame.new(x * 0.45, 0.06 + n * 0.002, z) * CFrame.Angles(0, math.rad(-x * 35), 0),
				VIOLET:Lerp(PINK, n / 2))
		end
	end

	-- the star hangs over it, turning
	local star = Build.model(stand, "Star")
	local heart = CFrame.new(0, 4.7, -0.6)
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
	light.Color, light.Range, light.Brightness, light.Shadows = VIOLET, 14, 1.2, false
	light.Parent = middle

	local point = part("PromptPoint", Vector3.one, CFrame.new(0, 3, 2), DEEP)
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
