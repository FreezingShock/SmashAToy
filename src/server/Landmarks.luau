-- The hall's two stalls, the Fizz Bar and the Toy Showcase. They are scenery: nothing here
-- sells or opens. Positions come from MapLayout.hallItems; the lamps on them are in Showcase,
-- and everything else that decorates the hall is in Decor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.MapLayout)
local Build = require(script.Parent.Build)
local ToyView = require(script.Parent.ToyView)

local Landmarks = {}

local DARK = Color3.fromRGB(34, 36, 52)
local STEEL = Color3.fromRGB(154, 167, 184)
local WOOD = Color3.fromRGB(150, 104, 70)
local PLINTH = Color3.fromRGB(92, 66, 150)
local WHITE = Color3.fromRGB(240, 240, 245)
local CANDY = {
	Color3.fromRGB(255, 85, 85),
	Color3.fromRGB(85, 140, 255),
	Color3.fromRGB(85, 230, 110),
	Color3.fromRGB(255, 100, 235),
	Color3.fromRGB(75, 225, 225),
	Color3.fromRGB(255, 232, 90),
}
local PINK, AQUA, GREEN = CANDY[4], CANDY[5], CANDY[3]
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local GLASS = { Material = Enum.Material.Glass, Transparency = 0.5, CastShadow = false }
local BALL = { Shape = Enum.PartType.Ball, CastShadow = false }

local SHOWN_TOYS = { "cupcake_pug", "boba_axolotl", "geode_dragon" }

type Spec = any

local function frameOf(spec: Spec): CFrame
	return CFrame.new(spec.x, 0, spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function block(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
	local props: { [string]: any } = { Name = name, Size = size, CFrame = frame * CFrame.new(offset), Color = color }
	for key, value in extra or {} do
		props[key] = value
	end
	return Build.part(parent, props)
end

-- an upright cylinder `across` wide and `tall` high, its centre at `offset`
local function drum(parent: Instance, frame: CFrame, name: string, across: number, tall: number, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
	local part = block(parent, frame, name, Vector3.new(tall, across, across), offset, color, extra)
	part.Shape = Enum.PartType.Cylinder
	part.CFrame = frame * CFrame.new(offset) * CFrame.Angles(0, 0, math.pi / 2)
	return part
end

-- a flat pad with a neon rim under a landmark
local function base(parent: Instance, frame: CFrame, width: number, depth: number, color: Color3)
	block(parent, frame, "Base", Vector3.new(width, 0.3, depth), Vector3.new(0, 0.15, 0), DARK)
	for _, s in { -1, 1 } do
		block(parent, frame, "Rim", Vector3.new(width, 0.12, 0.3), Vector3.new(0, 0.32, s * (depth / 2 - 0.15)), color, NEON)
		block(parent, frame, "Rim", Vector3.new(0.3, 0.12, depth - 0.6), Vector3.new(s * (width / 2 - 0.15), 0.32, 0), color, NEON)
	end
end

-- a name board on two posts, readable from the front
local function marquee(parent: Instance, frame: CFrame, text: string, color: Color3, width: number, height: number, back: number)
	for _, s in { -1, 1 } do
		block(parent, frame, "SignPost", Vector3.new(0.4, height, 0.4), Vector3.new(s * (width / 2 - 0.4), height / 2, back), STEEL, { Material = Enum.Material.Metal })
	end
	local board = block(parent, frame, "Marquee", Vector3.new(width, 2.6, 0.4), Vector3.new(0, height + 1, back), DARK)
	Build.label(board, text, color)
	block(parent, frame, "MarqueeGlow", Vector3.new(width + 0.4, 0.2, 0.5), Vector3.new(0, height + 2.4, back), color, NEON)
	block(parent, frame, "MarqueeGlow", Vector3.new(width + 0.4, 0.2, 0.5), Vector3.new(0, height - 0.4, back), color, NEON)
end

local function fizzBar(parent: Instance, spec: Spec)
	local frame = frameOf(spec)
	local w, d = spec.w, spec.d
	base(parent, frame, w, d, AQUA)
	block(parent, frame, "Counter", Vector3.new(w - 4, 3, 2), Vector3.new(0, 1.8, 1), WOOD, { Material = Enum.Material.WoodPlanks })
	block(parent, frame, "CounterTop", Vector3.new(w - 3.4, 0.3, 2.6), Vector3.new(0, 3.45, 1), WHITE)
	block(parent, frame, "CounterGlow", Vector3.new(w - 4, 0.25, 0.2), Vector3.new(0, 1.4, 2.1), PINK, NEON)
	-- four tanks of fizz, each with its bubbles
	for i = 1, 4 do
		local x = (i - 2.5) * 3.6
		drum(parent, frame, "TankFoot", 2.8, 0.6, Vector3.new(x, 0.6, -3), STEEL)
		drum(parent, frame, "Fizz", 2.3, 4.6, Vector3.new(x, 3.2, -3), CANDY[i], { Material = Enum.Material.Neon, Transparency = 0.25, CastShadow = false })
		drum(parent, frame, "Tank", 2.7, 5.6, Vector3.new(x, 3.7, -3), WHITE, GLASS)
		drum(parent, frame, "TankCap", 2.9, 0.5, Vector3.new(x, 6.75, -3), STEEL)
		for j = 1, 3 do
			block(parent, frame, "Bubble", Vector3.one * (0.3 + j * 0.1), Vector3.new(x + (j - 2) * 0.5, 5.4 + j * 0.25, -3), WHITE, BALL)
		end
		block(parent, frame, "Cup", Vector3.new(0.7, 1, 0.7), Vector3.new(x, 4.1, 1), CANDY[i])
		block(parent, frame, "Straw", Vector3.new(0.12, 0.9, 0.12), Vector3.new(x + 0.2, 4.95, 1), WHITE)
		drum(parent, frame, "StoolLeg", 0.4, 1.6, Vector3.new(x, 1.1, 4), STEEL)
		drum(parent, frame, "StoolSeat", 1.8, 0.4, Vector3.new(x, 2.1, 4), PINK)
	end
	marquee(parent, frame, "FIZZ BAR", AQUA, w - 6, 8.5, -5)
end

local function toyShowcase(parent: Instance, spec: Spec)
	local frame = frameOf(spec)
	base(parent, frame, spec.w, spec.d, GREEN)
	for i, id in SHOWN_TOYS do
		local x = (i - 2) * 6.4
		local high = if i == 2 then 2.6 else 1.6
		block(parent, frame, "Podium", Vector3.new(5.4, high, 5.4), Vector3.new(x, high / 2, 0), PLINTH, { Material = Enum.Material.Marble })
		block(parent, frame, "PodiumGlow", Vector3.new(5.8, 0.25, 5.8), Vector3.new(x, high, 0), GREEN, NEON)
		local toy = require(Shared.Toys[id]) :: any
		local scale = 6 / math.max(toy.grid[1], toy.grid[2], toy.grid[3])
		-- toys face -Z in their data
		ToyView.new(parent, toy, frame * CFrame.new(x, high + 0.15, 0) * CFrame.Angles(0, math.pi, 0), scale, false)
	end
	marquee(parent, frame, "TOY SHOWCASE", GREEN, spec.w - 4, 10, -4.6)
end

local SHOWS: { [string]: (Instance, Spec) -> () } = {
	fizz = fizzBar,
	toys = toyShowcase,
}

function Landmarks.build(hall: Instance)
	for _, spec: any in Layout.hallItems do
		local show = SHOWS[spec.show or ""]
		if show then
			show(folder(hall, spec.id), spec)
		end
	end
end

return Landmarks
