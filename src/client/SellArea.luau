-- The glowing sell area on the floor before your own counter and Rusty's cart: a green outline, a raised neon trim in
-- the stand's gold, and light rising from it. It is there only while stepping in sells by itself, and it is exactly
-- where it does (shared/InstantSell). On this player's screen only. "Reduce flashing" holds the light still.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InstantSell = require(Shared:WaitForChild("InstantSell"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))

local Anim = require(script.Parent.Anim)
local Settings = require(script.Parent.Settings)
local Unbuilt = require(script.Parent.Unbuilt)

local SellArea = {}

local NEAR = 150 -- studs from the camera
local STEP = 1 / 15 -- often enough for the running light
local GROW = 0.45 -- seconds to rise or sink
local FLASH = 0.7 -- seconds a sale lights it up
local TALL = 4.6 -- studs the light rises; clear of the counter's sign and the player's face

-- The stand's own gold and greens (server/SellStand). Studio shows neon about four times as bright, which turns a
-- light green aqua and then white, so the neon ones are dark here with little blue: TRIM should come out near (30, 250, 95).
local GOLD = Color3.fromRGB(255, 196, 50)
local FILL = Color3.fromRGB(30, 180, 60)
local CARPET = Color3.fromRGB(20, 80, 56)
local LINE = Color3.fromRGB(8, 100, 34)
local TRIM, CREST = Color3.fromRGB(10, 130, 45), Color3.fromRGB(70, 150, 45) -- the crest is lime, not white
local SHINE = Color3.fromRGB(35, 235, 75) -- the light that rises, and the lamp
local FILLED = 0.74 -- how see-through the floor of it is

-- from the outer edge in, in studs: gold, the neon trim, a gap, the thin outline
local RIM, NEON, GAP, THIN = 0.3, 0.36, 0.3, 0.14
local TILE = 1.1 -- about how long one piece of the trim is

type Light = { beam: Beam, tall: number, clear: number, top: Attachment, from: CFrame }
type Drawn = {
	model: Model, trim: { { part: BasePart, along: number } }, fill: BasePart, lights: { Light }, lamp: PointLight,
	at: CFrame?, shown: number, flash: number,
}

local on, plotName = false, ""
local drawn: { [string]: Drawn } = {} -- by the name of the stand's prompt part
local waited = 0

local function piece(model: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size, part.CFrame, part.Color, part.Material = size, at, color, material
	part.Parent = model
	return part
end

-- four boxes round a rectangle, `wide` and `deep` half its outer sides. They meet without overlapping.
local function ring(wide: number, deep: number, thick: number, box: (at: CFrame, long: number) -> ())
	box(CFrame.new(0, 0, deep - thick / 2), wide * 2)
	box(CFrame.new(wide - thick / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), deep * 2 - thick * 2)
	box(CFrame.new(0, 0, thick / 2 - deep) * CFrame.Angles(0, math.pi, 0), wide * 2)
	box(CFrame.new(thick / 2 - wide, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), deep * 2 - thick * 2)
end

local function build(name: string, area: InstantSell.Area): Drawn
	local model = Instance.new("Model")
	model.Name = "SellArea_" .. name
	local heart = piece(model, "Heart", Vector3.one * 0.2, CFrame.new(0, 0.3, 0), TRIM, Enum.Material.SmoothPlastic)
	heart.Transparency = 1
	model.PrimaryPart = heart
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Shadows = SHINE, 11, false
	lamp.Parent = heart

	-- every layer has a height of its own, over all the floors an Arcade can have, so nothing flickers
	local wide, deep = area.wide, area.deep
	ring(wide, deep, RIM, function(at, long)
		piece(model, "Rim", Vector3.new(long, 0.24, RIM), CFrame.new(0, 0.14, 0) * at, GOLD, Enum.Material.Metal)
	end)
	wide -= RIM
	deep -= RIM
	local trim: { { part: BasePart, along: number } }, lights: { Light } = {}, {}
	local round, gone = (wide + deep) * 4 - NEON * 4, 0
	local function light(at: CFrame, width: number, tall: number, clear: number, faces: boolean)
		local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
		-- a beam that does not face the camera is wide along its attachments' Y (client/Shots)
		local from = heart.CFrame:Inverse() * at * CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis)
		foot.CFrame, top.CFrame = from, from
		foot.Parent, top.Parent = heart, heart
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = foot, top
		beam.FaceCamera, beam.Segments = faces, 1
		beam.Width0, beam.Width1 = width, width
		-- hardly added to what is behind it: green added to a blue floor is white
		beam.LightEmission, beam.LightInfluence = 0.15, 0
		beam.Color = ColorSequence.new(SHINE)
		beam.Parent = heart
		table.insert(lights, { beam = beam, tall = tall, clear = clear, top = top, from = from })
	end
	ring(wide, deep, NEON, function(at, long)
		local count = math.max(1, math.round(long / TILE))
		local each = long / count
		for i = 1, count do
			local spot = at * CFrame.new((i - 0.5) * each - long / 2, 0, 0)
			local part = piece(model, "Trim", Vector3.new(each, 0.36, NEON), CFrame.new(0, 0.2, 0) * spot, TRIM, Enum.Material.Neon)
			table.insert(trim, { part = part, along = (gone + (i - 0.5) * each) / round })
			-- thin shafts of uneven height on every other piece, in front of the even curtain
			if i % 2 == 0 and i < count then
				light(CFrame.new(0, 0.38, 0) * spot, 0.42, TALL * (0.72 + 0.28 * math.sin(gone + i * 2.4)), 0.62, true)
			end
		end
		gone += long
		-- the four curtains meet at the corners, over the middle of the trim
		light(CFrame.new(0, 0.38, 0) * at, if long >= wide * 2 then long - NEON else long + NEON, TALL * 0.7, 0.6, false)
	end)
	wide -= NEON + GAP
	deep -= NEON + GAP
	ring(wide, deep, THIN, function(at, long)
		piece(model, "Outline", Vector3.new(long, 0.1, THIN), CFrame.new(0, 0.2, 0) * at, LINE, Enum.Material.Neon)
	end)
	local inner = GAP + THIN / 2 -- the floor runs from the trim in, under the outline
	local floor = Vector3.new((wide + inner - THIN / 2) * 2, 0, (deep + inner - THIN / 2) * 2)
	-- the stand's own carpet, so no tiles or lit lines of the room run through it, and a sheen that a sale lights up
	piece(model, "Carpet", floor + Vector3.new(0, 0.14, 0), CFrame.new(0, 0.08, 0), CARPET, Enum.Material.Fabric)
	local fill = piece(model, "Fill", floor + Vector3.new(0, 0.04, 0), CFrame.new(0, 0.18, 0), FILL, Enum.Material.Neon)
	return { model = model, trim = trim, fill = fill, lights = lights, lamp = lamp, at = nil, shown = 0, flash = 0 }
end

-- the stand's prompt parts that are this player's to sell at
local function points(): { [string]: BasePart }
	local out = {}
	local factories = Workspace:FindFirstChild("Factories")
	local plot = factories and factories:FindFirstChild(plotName)
	for _, prompt in CollectionService:GetTagged(PromptStyles.Tag) do
		local point = prompt.Parent
		if prompt:GetAttribute("PromptStyle") == "sell" and point and point:IsA("BasePart") then
			if point.Name == "CartPoint" or (plot and point.Name == "SellPoint" and point:IsDescendantOf(plot) and Unbuilt.stands(plot, "sell")) then
				out[point.Name] = point
			end
		end
	end
	return out
end

function SellArea.setState(state: any)
	on = state.instant ~= nil and state.instant.on
	plotName = `Plot{state.plot}`
end

-- a sale lights up the area it was made in: `at` is the stand, as the server tells it, or a worker who sold
function SellArea.flash(at: Vector3?)
	for _, one in drawn do
		if at and one.at and ((one.at.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 10 then
			one.flash = 1
		end
	end
end

-- studs from a spot on the floor to the nearest area that is out, 0 in it, for what has to keep off it (GuideTrail)
function SellArea.gap(at: Vector3): number
	local least = math.huge
	for name, one in drawn do
		if one.at and one.shown > 0 then
			least = math.min(least, InstantSell.gap(one.at, InstantSell.Areas[name], at))
		end
	end
	return least
end

local function paint(one: Drawn, now: number)
	local calm = Settings.on("calm")
	local flash = if calm then 0 else one.flash
	for _, bit in one.trim do
		-- two soft crests that run round it
		local crest = if calm then 0 else math.max(0, math.cos((bit.along * 2 - now * 0.35) % 1 * math.pi * 2)) ^ 5
		local color = TRIM:Lerp(CREST, math.max(crest * 0.7, flash))
		if bit.part.Color ~= color then
			bit.part.Color = color
		end
	end
	one.fill.Transparency = 1 - (1 - FILLED) * one.shown * (1 + flash * 1.6)
	for i, light in one.lights do
		local breath = if calm then 0 else math.sin(now * 1.7 + i * 1.3) * 0.09
		light.top.CFrame = light.from * CFrame.new(light.tall * (1 + breath + flash * 0.5) * one.shown, 0, 0) -- its X is up
		local clear = math.clamp(1 - (1 - light.clear) * one.shown * (1 + breath + flash * 0.6), 0, 1)
		light.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, clear),
			NumberSequenceKeypoint.new(0.35, 1 - (1 - clear) * 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	one.lamp.Brightness = (0.5 + flash * 0.7) * one.shown
end

function SellArea.update(dt: number)
	waited += dt
	if waited < STEP then
		return
	end
	local passed = waited
	waited = 0
	local found = if on then points() else {}
	local camera = Workspace.CurrentCamera
	for name, area in InstantSell.Areas do
		local point, one = found[name], drawn[name]
		if point and not one then
			one = build(name, area)
			drawn[name] = one
		end
		if not one then
			continue
		end
		local place = if point then InstantSell.place(point.CFrame, area) else one.at
		if place and place ~= one.at then -- a bigger Arcade moves its stand
			one.at = place
			one.model:PivotTo(place * CFrame.new(0, 0.3, 0))
		end
		local goal = if point then 1 else 0
		if Anim.reduced() then
			one.shown = goal
		else
			one.shown = math.clamp(one.shown + (if goal == 1 then passed else -passed) / GROW, 0, 1)
		end
		one.flash = math.max(0, one.flash - passed / FLASH)
		local seen = one.shown > 0 and place ~= nil and (camera.CFrame.Position - place.Position).Magnitude < NEAR
		one.model.Parent = if seen then Workspace else nil
		if seen then
			paint(one, os.clock())
		end
	end
end

return SellArea
