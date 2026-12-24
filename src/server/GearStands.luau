-- The furniture in every Arcade that the gear upgrades stand on, all on the door wall: a Workbench for
-- the claw, the magnet, the Core cracker and Frenzy left of the door, a rack for the bag right of it,
-- and a money counter by the bank. MapLayout.items of kind "gear" say where, and which gear each one holds.
-- The gear itself is built and turned on each client (client/GearStands) from what is written here
-- on each stand: Id, Level, and At, the middle of the table top it stands on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fonts = require(Shared.Fonts)
local GearInfo = require(Shared.GearInfo)
local Layout = require(Shared.MapLayout)
local Tiers = require(Shared.Tiers)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)

local GearStands = {}

GearStands.Tag = "GearStand"

export type Prompts = { [string]: { one: ProximityPrompt, all: ProximityPrompt } }

local TOP = 2.6 -- how high every table is
local SPACING = 5 -- studs between neighbours on one table

local DARK = Color3.fromRGB(34, 36, 52)
local PANEL = Color3.fromRGB(52, 48, 82)
local STEEL = Color3.fromRGB(150, 162, 180)
local WOOD = Color3.fromRGB(150, 104, 70)
local PALE = Color3.fromRGB(196, 150, 104)
local GREEN = Color3.fromRGB(32, 128, 82)
local GOLD = Color3.fromRGB(255, 196, 50)
local RED = Color3.fromRGB(214, 62, 78)
local BLUE = Color3.fromRGB(70, 130, 220)

type Block = (name: string, size: Vector3, at: Vector3 | CFrame, color: Color3, material: string?, extra: { [string]: any }?) -> Part
type Spec = { w: number, d: number }

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- furniture, front +Z --------------------------------------------------------------------------------

local function legs(block: Block, spec: Spec, tall: number)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			block("Leg", v(0.45, tall, 0.45), v(x * (spec.w / 2 - 0.45), tall / 2, z * (spec.d / 2 - 0.45)), STEEL, "Metal")
		end
	end
end

local function strip(block: Block, spec: Spec, accent: Color3)
	block("Glow", v(spec.w - 0.3, 0.12, 0.1), v(0, TOP - 0.52, spec.d / 2 + 0.02), accent, "Neon", { CanCollide = false })
end

local furniture: { [string]: (Block, Spec, Color3) -> () } = {}

local function hangingBag(block: Block, x: number, y: number, z: number, color: Color3)
	block("Strap", v(0.14, 0.9, 0.14), v(x, y + 1.35, z - 0.1), DARK, "Fabric", { CanCollide = false })
	block("Sack", v(1.5, 1.8, 0.8), v(x, y, z), color, "Fabric", { CanCollide = false })
	block("Flap", v(1.56, 0.6, 0.86), v(x, y + 0.66, z), color:Lerp(Color3.new(), 0.3), "Fabric", { CanCollide = false })
	block("Buckle", v(0.3, 0.3, 0.1), v(x, y + 0.45, z + 0.46), GOLD, "Foil", { CanCollide = false })
end

-- a rack for bags: a bench with shoes under it, and spare bags hung on the rail
furniture["gear-bag"] = function(block, spec, accent)
	legs(block, spec, TOP - 0.4)
	block("Top", v(spec.w, 0.4, spec.d), v(0, TOP - 0.2, 0), WOOD, "WoodPlanks")
	block("Shelf", v(spec.w - 0.5, 0.2, spec.d - 0.6), v(0, 0.7, 0), WOOD, "WoodPlanks")
	strip(block, spec, accent)
	-- shoes under it
	for i, x in { -1.5, -0.8, 0.9, 1.6 } do
		local color = if i <= 2 then RED else BLUE
		block("Shoe", v(0.5, 0.35, 1.2), v(x, 0.98, 0.5), color)
		block("Shoe", v(0.46, 0.32, 0.5), v(x, 1.3, 0.13), color)
	end
	local back = -spec.d / 2 + 0.2
	for _, x in { -1, 1 } do
		block("Post", v(0.35, 6.4, 0.35), v(x * (spec.w / 2 - 0.2), TOP + 3.2, back), STEEL, "Metal")
	end
	block("Rail", v(spec.w, 0.8, 0.3), v(0, TOP + 6.1, back), WOOD, "WoodPlanks")
	for i, x in { -spec.w / 2 + 1.3, spec.w / 2 - 1.3 } do
		block("Hook", v(0.22, 0.22, 0.8), v(x, TOP + 6, back + 0.5), GOLD, "Metal", { CanCollide = false })
		hangingBag(block, x, TOP + 3.8, back + 0.75, if i == 1 then RED else BLUE)
	end
end

-- a money counter in the bank's colors
furniture["gear-buyer"] = function(block, spec, accent)
	block("Foot", v(spec.w, 0.35, spec.d), v(0, 0.175, 0), DARK, "Metal")
	block("Body", v(spec.w - 0.5, TOP - 0.75, spec.d - 0.5), v(0, 0.35 + (TOP - 0.75) / 2, 0), GREEN, "WoodPlanks")
	block("Top", v(spec.w, 0.4, spec.d), v(0, TOP - 0.2, 0), GOLD, "Foil")
	strip(block, spec, accent)
	for _, x in { -1, 1 } do
		block("Trim", v(0.3, TOP - 0.95, 0.3), v(x * (spec.w / 2 - 0.32), 1.27, spec.d / 2 - 0.32), GOLD, "Foil")
	end
	-- a sack of money on the floor beside it would block the way, so the coins stay on the back corners
	for i, spot in { v(-2.4, 0, -2.1), v(2.4, 0, -2.1) } do
		for n = 1, i + 2 do
			block("Coin", v(0.16, 0.62, 0.62), CFrame.new(spot.X + 0.05 * (n % 2), TOP + 0.17 * n - 0.09, spot.Z) * CFrame.Angles(0, 0, math.rad(90)),
				GOLD, "Foil", { Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
	end
end

-- a workbench with a tool board behind it
furniture["gear-bench"] = function(block, spec, accent)
	legs(block, spec, TOP - 0.45)
	block("Top", v(spec.w, 0.45, spec.d), v(0, TOP - 0.225, 0), DARK, "Metal")
	strip(block, spec, accent)
	block("Shelf", v(spec.w - 0.5, 0.2, spec.d - 0.9), v(0, 0.75, 0), STEEL, "DiamondPlate")
	for i, x in { -6.4, -3.2, 3.4, 6.2 } do
		local size = 1 + 0.2 * (i % 2)
		block("Crate", v(1.8, size, 1.8), v(x, 0.85 + size / 2, 0.2), if i % 2 == 0 then WOOD else PALE, "WoodPlanks")
		block("CrateBand", v(1.86, 0.2, 1.86), v(x, 0.85 + size / 2, 0.2), DARK, "Metal")
	end
	for n = 0, 2 do
		block("Battery", v(0.5, 0.9, 0.5), v(-0.9 + 0.7 * n, 1.3, 0.3), ({ BLUE, GOLD, RED })[n + 1])
		block("BatteryCap", v(0.24, 0.14, 0.24), v(-0.9 + 0.7 * n, 1.82, 0.3), STEEL, "Metal")
	end
	-- the board, with tools hung between the stands
	local back = -spec.d / 2 + 0.2
	block("Board", v(spec.w, 6.2, 0.3), v(0, TOP + 3.3, back), PANEL)
	for _, y in { 0.2, 6.4 } do
		block("BoardEdge", v(spec.w + 0.3, 0.3, 0.45), v(0, TOP + y, back), STEEL, "Metal")
	end
	for _, x in { -1, 1 } do
		block("BoardEdge", v(0.3, 5.9, 0.45), v(x * spec.w / 2, TOP + 3.3, back), STEEL, "Metal")
	end
	block("BoardGlow", v(spec.w - 1, 0.14, 0.12), v(0, TOP + 5.9, back + 0.2), accent, "Neon", { CanCollide = false })
	local face = back + 0.3
	local function tool(name: string, size: Vector3, x: number, y: number, z: number, turn: number, color: Color3, material: string?)
		block(name, size, CFrame.new(x, TOP + y, face + z) * CFrame.Angles(0, 0, math.rad(turn)), color, material, { CanCollide = false })
	end
	-- a hammer
	tool("Tool", v(0.28, 2.4, 0.2), -5, 3.6, 0, 0, PALE, "Wood")
	tool("Tool", v(1.4, 0.6, 0.34), -5, 4.8, 0.05, 0, STEEL, "Metal")
	-- a wrench
	tool("Tool", v(0.34, 2.3, 0.2), 5, 3.6, 0, 12, STEEL, "Metal")
	tool("Tool", v(1, 0.36, 0.26), 4.72, 4.82, 0.05, 12, STEEL, "Metal")
	tool("Tool", v(0.32, 0.6, 0.26), 4.26, 5.1, 0.07, 12, STEEL, "Metal")
	tool("Tool", v(0.32, 0.6, 0.26), 4.98, 5.26, 0.07, 12, STEEL, "Metal")
	-- screwdrivers at both ends
	for i, x in { -spec.w / 2 + 0.8, spec.w / 2 - 0.8 } do
		tool("Tool", v(0.42, 1, 0.3), x, 4.7, 0.05, 0, if i == 1 then RED else BLUE)
		tool("Tool", v(0.16, 1.5, 0.16), x, 3.5, 0, 0, STEEL, "Metal")
	end
end

-- the stands ------------------------------------------------------------------------------------------

local function plateText(id: string, level: number): string
	local most = GearInfo.max(id)
	return `{string.upper(GearInfo.name(id, level))}  {if level >= most then "MAX" else `LV {level}`}`
end

-- Stands last as long as the server. Not weak: Roblox drops an Instance from a weak table once no
-- script holds it, even while it stands in the world.
local plates: { [Instance]: PixelSign.Sign } = {}

local function setLevel(stand: Instance, level: number)
	if stand:GetAttribute("Level") == level then
		return
	end
	local id = stand:GetAttribute("Id") :: string
	local glow = Color3.fromRGB(table.unpack(Tiers.get(GearInfo.tier(id, level)).glow))
	plates[stand].write(plateText(id, level))
	plates[stand].tint(glow)
	stand:SetAttribute("Level", level) -- last: clients look when it changes
end

local function newStand(parent: Instance, id: string, frame: CFrame, x: number, spec: Spec): { one: ProximityPrompt, all: ProximityPrompt }
	local stand = Build.model(parent, "Gear_" .. id)
	stand.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	plates[stand] = PixelSign.new(stand, { name = "Plate", at = frame * CFrame.new(x, 1.45, spec.d / 2 + 0.12), size = v(4.6, 0.9, 0.16), title = "", rim = DARK,
		font = Fonts.name, step = 0.1, small = true })
	local point = Build.part(stand, { Name = "PromptPoint", Size = Vector3.one, CFrame = frame * CFrame.new(x, TOP + 1, spec.d / 2),
		Transparency = 1, CanCollide = false, CanQuery = false })
	-- two rows of one card (docs/reference/prompts.md); the owner's client writes the prices on them
	local info = GearInfo.List[id]
	local function prompt(name: string, action: string, row: number, hold: number): ProximityPrompt
		local made = Build.prompt(point, name, action, info.name, "gear", { PromptIcon = info.icon, PromptGroup = "gear_" .. id, PromptRow = row, PromptRowIcon = "up", PromptPriced = true })
		made.HoldDuration = hold -- it spends coins, so a stray tap does nothing
		return made
	end
	local one = prompt("GearBuy", "Buy 1 level", 1, 0.3)
	one:SetAttribute("PromptCard", true)
	local all = prompt("GearBuyAll", "Buy all", 2, 0.5)
	all.KeyboardKeyCode, all.GamepadKeyCode = Enum.KeyCode.F, Enum.KeyCode.ButtonY
	stand:SetAttribute("Id", id)
	stand:SetAttribute("At", frame * CFrame.new(x, TOP, 0))
	setLevel(stand, 0)
	stand:AddTag(GearStands.Tag)
	return { one = one, all = all }
end

-- `place` says where a layout item stands in this room
function GearStands.build(room: Instance, place: (spec: any) -> CFrame, accent: Color3): Prompts
	local prompts: Prompts = {}
	local folder = Instance.new("Folder")
	folder.Name = "Gear"
	folder.Parent = room
	for _, spec: any in Layout.items do
		if spec.kind ~= "gear" then
			continue
		end
		local frame = place(spec)
		local model = Build.model(folder, spec.id)
		furniture[spec.id](function(name, size, at, color, material, extra)
			local props: { [string]: any } = { Name = name, Size = size, Color = color, Material = (Enum.Material :: any)[material or "SmoothPlastic"],
				CFrame = frame * (if typeof(at) == "CFrame" then at else CFrame.new(at :: Vector3)), CastShadow = math.max(size.X, size.Y, size.Z) >= 2 }
			for key, value in extra or {} do
				props[key] = value
			end
			return Build.part(model, props)
		end, spec, accent)
		for i, id in spec.gear do
			prompts[id] = newStand(model, id, frame, (i - (#spec.gear + 1) / 2) * SPACING, spec)
		end
	end
	return prompts
end

local function stands(room: Instance): { Instance }
	local out = {}
	for _, model in (room:FindFirstChild("Gear") :: Instance):GetChildren() do
		for _, stand in model:GetChildren() do
			if stand:GetAttribute("Id") then
				table.insert(out, stand)
			end
		end
	end
	return out
end

-- a wall moved: `shiftOf` says how far a layout item went
function GearStands.shift(room: Instance, shiftOf: (spec: any) -> CFrame)
	for _, spec: any in Layout.items do
		local model = if spec.kind == "gear" then (room:FindFirstChild("Gear") :: Instance):FindFirstChild(spec.id) :: Model? else nil
		if model then
			local shift = shiftOf(spec)
			model:PivotTo(shift * model:GetPivot())
			for _, stand in model:GetChildren() do
				local at = stand:GetAttribute("At")
				if at then
					stand:SetAttribute("At", shift * at)
				end
			end
		end
	end
end

-- shows how far the owner's gear is; nil when nobody lives here
function GearStands.refresh(room: Instance, levels: { [string]: number }?)
	for _, stand in stands(room) do
		setLevel(stand, if levels then levels[stand:GetAttribute("Id") :: string] or 0 else 0)
	end
end

return GearStands
