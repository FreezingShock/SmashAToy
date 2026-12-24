-- The button a player steps on to build a thing: a big round arcade button on a stepped plate, with a white
-- picture of what it builds on the cap, a neon rim and eight chasing bulbs. client/Builds moves it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildIcons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BuildIcons"))

local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local BuildButton = {}

local DARK, STEEL, INK = Theme.hex("241D47"), Theme.hex("9AA7B8"), Theme.hex("0E0B1F")
local WHITE = Theme.hex("F6FAFF")
-- the plate is a square with stepped corners, like every frame in the game
local PLATE = { { 5.2, 3.2 }, { 3.2, 5.2 }, { 4.6, 4.2 }, { 4.2, 4.6 } }
-- the cap's rings, wide and flat to narrow and high, which read as a dome
local CAP = { { 1.62, 0.44 }, { 1.54, 0.56 }, { 1.38, 0.66 }, { 1.14, 0.73 } }
local UP, DOWN = 0.5, 0.08 -- where the cap rests, and pressed in
BuildButton.High = 1.25 -- studs from the floor to the top of the cap

type Piece = { part: BasePart, home: CFrame, size: Vector3, cap: boolean? }
export type Button = {
	model: Model,
	-- `at`: on the floor. press 0 to 1, size 0 to 1, power dims a button that cannot be paid for
	pose: (at: CFrame, press: number, size: number) -> (),
	paint: (face: string, press: number, power: number, now: number) -> (),
	destroy: () -> (),
}

local function picture(kind: string, on: BasePart)
	local gui = Ui.make("SurfaceGui", { Name = "Picture", Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, LightInfluence = 0,
		CanvasSize = Vector2.new(168, 168), Brightness = 1.1, ClipsDescendants = false, Parent = on })
	gui:SetAttribute("Icon", kind)
	local cell, edge = 12, 6
	-- a dark edge all round keeps the white apart from the lit cap
	for layer, color in { INK, WHITE } do
		local grow = if layer == 1 then edge else 0
		for _, run in BuildIcons.runs(kind) do
			Ui.box({ Name = if layer == 1 then "Edge" else "Lit", Position = UDim2.fromOffset(cell * (run.x + 1) - grow, cell * (run.y + 1) - grow),
				Size = UDim2.fromOffset(cell * run.wide + grow * 2, cell + grow * 2), BackgroundColor3 = color, ZIndex = layer, Parent = gui }, 0)
		end
	end
end

function BuildButton.new(parent: Instance, kind: string): Button
	local model = Instance.new("Model")
	model.Name = "BuildButton"
	local pieces: { Piece } = {}
	local function add(name: string, size: Vector3, home: CFrame, color: Color3, material: Enum.Material, round: boolean?, cap: boolean?): BasePart
		local part = Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = name, true, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Color, part.Material, part.Size = color, material, size
		if round then
			part.Shape = Enum.PartType.Cylinder
			home *= CFrame.Angles(0, 0, math.pi / 2) -- lies on its side until turned up
		end
		part.CastShadow = false
		part.Parent = model
		table.insert(pieces, { part = part, home = home, size = size, cap = cap })
		return part
	end
	local plastic, neon, metal = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal
	local rims, caps, bulbs = {}, {}, {}
	for i, slab in PLATE do
		local lift = i * 0.004 -- level slabs that overlap would flicker
		add("Edge", Vector3.new(slab[1] + 0.5, 0.16, slab[2] + 0.5), CFrame.new(0, 0.08 + lift, 0), INK, plastic)
		table.insert(rims, add("Rim", Vector3.new(slab[1] + 0.24, 0.12, slab[2] + 0.24), CFrame.new(0, 0.2 + lift, 0), WHITE, neon))
		add("Plate", Vector3.new(slab[1], 0.3, slab[2]), CFrame.new(0, 0.31 + lift, 0), DARK, plastic)
	end
	add("Collar", Vector3.new(0.34, 4.24, 4.24), CFrame.new(0, 0.62, 0), STEEL, metal, true)
	add("Well", Vector3.new(0.3, 3.5, 3.5), CFrame.new(0, 0.66, 0), INK, plastic, true)
	for i, ring in CAP do
		local cap = add("Cap", Vector3.new(ring[2], ring[1] * 2, ring[1] * 2), CFrame.new(0, ring[2] / 2, 0), WHITE, plastic, true, true)
		cap.Reflectance = 0.04
		table.insert(caps, cap)
		if i == #CAP then
			local face = add("Face", Vector3.new(2.3, 0.05, 2.3), CFrame.new(0, ring[2] + 0.02, 0), WHITE, plastic, false, true)
			face.Transparency = 1
			picture(kind, face)
		end
	end
	for i = 0, 7 do
		local side = CFrame.Angles(0, math.floor(i / 2) * math.pi / 2, 0)
		table.insert(bulbs, add("Bulb", Vector3.new(0.26, 0.16, 0.26), side * CFrame.new(2.32, 0.54, if i % 2 == 0 then -0.95 else 0.95), WHITE, neon))
	end
	model.Parent = parent

	local lastSize, lastFace, lastPower, lastStep = -1, "", -1, -1
	local self = {} :: any
	self.model = model
	function self.pose(at: CFrame, press: number, size: number)
		local parts, frames = {}, {}
		local grew = math.abs(size - lastSize) > 0.004 or (size == 1 and lastSize ~= 1)
		lastSize = if grew then size else lastSize
		local sink = CFrame.new(0, UP - (UP - DOWN) * press, 0)
		for i, piece in pieces do
			if grew then
				piece.part.Size = piece.size * math.max(0.01, size)
			end
			local home = if piece.cap then sink * piece.home else piece.home
			parts[i], frames[i] = piece.part, at * (CFrame.new(home.Position * size) * home.Rotation)
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	function self.paint(face: string, press: number, power: number, now: number)
		local hot = math.floor(press * 4 + 0.5) / 4
		local step = math.floor(now * 6)
		if face == lastFace and hot == lastPower and step == lastStep then
			return
		end
		local colors = Theme.Faces[face]
		if face ~= lastFace or hot ~= lastPower then
			lastFace, lastPower = face, hot
			for _, rim in rims do
				rim.Color = colors[1]:Lerp(WHITE, hot * 0.4)
			end
			for i, cap in caps do
				cap.Color = colors[1]:Lerp(colors[3], 0.42 - i * 0.07):Lerp(colors[2], hot * 0.7)
				cap.Material = if hot > 0.5 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
		lastStep = step
		for i, bulb in bulbs do
			local on = power > 0.5 and (step + i) % 4 == 0 or hot > 0.5
			bulb.Color = if on then colors[2] else colors[3]:Lerp(INK, 0.35)
		end
	end
	function self.destroy()
		model:Destroy()
	end
	return self
end

return BuildButton
