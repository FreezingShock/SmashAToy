-- The sell stand in the corner of every room: a little bank. A teller's counter where the parts
-- buyer stands, a vault door behind them, a marquee with a turning gold coin on top and money
-- piled all round. Everything is plain parts in the stand's own frame (front +Z, floor y = 0),
-- and MapLayout.items "sell" says where that frame stands and how big the stand is.
-- Blinking, turning and bobbing parts use the model specs' PartAnim, played by client/ClawIdle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartAnim = require(ReplicatedStorage.Shared.Models.PartAnim)
local Build = require(script.Parent.Build)
local Lights = require(script.Parent.Lights)
local PixelSign = require(script.Parent.PixelSign)

local SellStand = {}

-- where the parts buyer stands, and the step that lifts them over the counter
SellStand.BuyerSpot = Vector3.new(0, 0, -1)
SellStand.BuyerStep = 1.2
-- the hired cashier: where they step into the sell area (shared/InstantSell), beside the player's way in, and what they face
SellStand.CashierWait = Vector3.new(-3.6, 0, 8.6)
SellStand.CashierWork = Vector3.new(-3.6, 0, 6.5)

local DARK = Color3.fromRGB(34, 36, 52)
local GREEN = Color3.fromRGB(32, 128, 82)
local DEEP = Color3.fromRGB(20, 80, 56)
local LIME = Color3.fromRGB(120, 230, 140)
local BILL = Color3.fromRGB(96, 186, 112)
local PAPER = Color3.fromRGB(240, 232, 204)
local GOLD = Color3.fromRGB(255, 196, 50)
local BRASS = Color3.fromRGB(204, 146, 38)
local SHINE = Color3.fromRGB(255, 230, 130)
local STEEL = Color3.fromRGB(150, 162, 180)
local IRON = Color3.fromRGB(86, 94, 112)
local RED = Color3.fromRGB(190, 44, 70)
local SACK = Color3.fromRGB(196, 158, 100)

local METAL = { Material = Enum.Material.Metal }
local FOIL = { Material = Enum.Material.Foil }
local FACING = CFrame.Angles(0, math.rad(90), 0) -- turns a cylinder's axis to +Z
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- and to +Y

local DOLLAR = {
	"..X..",
	".XXXX",
	"X.X..",
	"X.X..",
	".XXX.",
	"..X.X",
	"..X.X",
	"XXXX.",
	"..X..",
}

type Kit = {
	frame: CFrame,
	model: Instance,
	-- a box `size` at `at` (stand frame: a Vector3, or a CFrame to turn it)
	box: (name: string, size: Vector3, at: any, color: Color3, extra: { [string]: any }?) -> Part,
	-- a flat round thing: `diameter` across and `thick`, axis up, or +Z when `facing`
	disc: (name: string, diameter: number, thick: number, at: Vector3, color: Color3, facing: boolean?, extra: { [string]: any }?) -> Part,
}

local function kit(model: Instance, frame: CFrame): Kit
	local function box(name: string, size: Vector3, at: any, color: Color3, extra: { [string]: any }?): Part
		local local_ = if typeof(at) == "Vector3" then CFrame.new(at) else at
		-- nothing here is walked on or aimed at, so only the big pieces block or cast shadows
		local props: { [string]: any } = {
			Name = name,
			Size = size,
			CFrame = frame * local_,
			Color = color,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		}
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(model, props)
	end
	local function disc(name, diameter, thick, at, color, facing, extra): Part
		local props = { Shape = Enum.PartType.Cylinder }
		for key, value in extra or {} do
			(props :: any)[key] = value
		end
		local turn = if facing then FACING else UPRIGHT
		return box(name, Vector3.new(thick, diameter, diameter), CFrame.new(at) * turn, color, props)
	end
	return { frame = frame, model = model, box = box, disc = disc }
end

-- a model spec's `anim` table (format in Shared/Models/Spec)
local function motion(kind: string, fields: { [string]: any }): { [string]: any }
	fields.kind = kind
	return fields
end

local function move(k: Kit, part: BasePart, anim: any)
	PartAnim.write(part, anim, k.frame:ToObjectSpace(part.CFrame))
end

local SOLID = { CanCollide = true, CanQuery = true, CastShadow = true }
local function solid(extra: { [string]: any }?): { [string]: any }
	local props = table.clone(SOLID) :: { [string]: any }
	for key, value in extra or {} do
		props[key] = value
	end
	return props
end

-- a block "$" drawn in the XY plane of `at`, `cell` studs a square; each run is one part
local function dollar(k: Kit, at: CFrame, cell: number, depth: number, color: Color3, anim: any?)
	for row, line in DOLLAR do
		local from = 1
		while true do
			local a, b = string.find(line, "X+", from)
			if not a or not b then
				break
			end
			local x = ((a + b) / 2 - 3) * cell
			local y = (5 - row) * cell
			local part = k.box("Dollar", Vector3.new((b - a + 1) * cell, cell, depth), at * CFrame.new(x, y, 0), color)
			if anim then
				move(k, part, anim)
			end
			from = b + 1
		end
	end
end

-- a stack of banded bill bundles, `count` high, its bottom at `at`
local function bills(k: Kit, at: Vector3, count: number, turn: number?)
	for i = 1, count do
		local y = at.Y + (i - 1) * 0.5 + 0.25
		local skew = (turn or 0) + ((i % 3) - 1) * 7
		local frame = CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.rad(skew), 0)
		k.box("Bills", Vector3.new(1.6, 0.46, 0.9), frame, if i % 2 == 0 then BILL else GREEN)
		k.box("Band", Vector3.new(0.4, 0.5, 0.94), frame, PAPER)
	end
end

local function coins(k: Kit, at: Vector3, count: number)
	for i = 1, count do
		local lean = ((i % 3) - 1) * 0.08
		k.disc("Coins", 0.8, 0.22, at + Vector3.new(lean, (i - 1) * 0.24 + 0.12, 0), if i % 2 == 0 then GOLD else BRASS, false, METAL)
	end
end

-- gold bars in a pyramid, `base` bars wide
local function bars(k: Kit, at: Vector3, base: number)
	for layer = 0, base - 1 do
		local n = base - layer
		for i = 1, n do
			local x = (i - (n + 1) / 2) * 1.05
			local y = at.Y + layer * 0.55 + 0.27
			k.box("GoldBar", Vector3.new(0.95, 0.52, 1.7), Vector3.new(at.X + x, y, at.Z), if (i + layer) % 2 == 0 then GOLD else SHINE, FOIL)
		end
	end
end

local function bag(k: Kit, at: Vector3, size: number)
	k.box("MoneyBag", Vector3.new(size, size, size), at + Vector3.new(0, size * 0.46, 0), SACK, { Shape = Enum.PartType.Ball })
	k.disc("BagTie", size * 0.4, size * 0.16, at + Vector3.new(0, size * 0.96, 0), RED)
	k.box("BagTop", Vector3.new(size * 0.46, size * 0.22, size * 0.46), at + Vector3.new(0, size * 1.12, 0), SACK)
	dollar(k, CFrame.new(at + Vector3.new(0, size * 0.46, size * 0.5)), size * 0.065, 0.1, DEEP)
end

local function platform(k: Kit)
	k.box("Carpet", Vector3.new(19.6, 0.1, 11.6), Vector3.new(0, 0.07, 0), GOLD, METAL)
	k.box("Carpet", Vector3.new(18.8, 0.12, 10.8), Vector3.new(0, 0.09, 0), DEEP, { Material = Enum.Material.Fabric })
	-- the gold coin set into the floor where you stand to sell
	k.disc("FloorCoin", 2.6, 0.06, Vector3.new(0, 0.17, 5), BRASS, false, METAL)
	dollar(k, CFrame.new(0, 0.2, 5) * CFrame.Angles(math.rad(-90), 0, 0), 0.22, 0.04, SHINE)
end

local function counter(k: Kit)
	-- unseen and solid: the teller's booth, so nobody walks or jumps in behind the counter. It stops
	-- short of the Sell prompt in front, and ignores raycasts, so prompts see through it.
	k.box("Booth", Vector3.new(16.6, 10, 8), Vector3.new(0, 5, -0.6), DARK, { Transparency = 1, CanCollide = true })
	k.box("Counter", Vector3.new(13.6, 3.1, 2.6), Vector3.new(0, 1.75, 2.4), GREEN, solid())
	k.box("CounterBase", Vector3.new(14, 0.5, 3), Vector3.new(0, 0.4, 2.4), BRASS, solid(METAL))
	k.box("CounterTop", Vector3.new(14.4, 0.4, 3.4), Vector3.new(0, 3.5, 2.4), GOLD, solid(FOIL))
	k.box("CounterGlow", Vector3.new(13.6, 0.14, 0.14), Vector3.new(0, 3.18, 3.72), LIME, { Material = Enum.Material.Neon })
	for _, x in { -4.7, 4.7 } do
		k.box("Panel", Vector3.new(3.4, 2, 0.16), Vector3.new(x, 1.75, 3.76), BRASS, METAL)
		k.box("Panel", Vector3.new(3, 1.6, 0.16), Vector3.new(x, 1.75, 3.82), DEEP)
		dollar(k, CFrame.new(x, 1.75, 3.93), 0.15, 0.08, GOLD)
	end
	k.disc("Medallion", 2.9, 0.3, Vector3.new(0, 1.85, 3.8), BRASS, true, METAL)
	k.disc("Medallion", 2.35, 0.34, Vector3.new(0, 1.85, 3.84), GOLD, true, FOIL)
	dollar(k, CFrame.new(0, 1.85, 4.06), 0.2, 0.1, DEEP)

	local top = 3.7
	-- a till, its drawer open
	k.box("Till", Vector3.new(2.2, 0.9, 1.6), Vector3.new(-4.4, top + 0.45, 2.2), RED)
	k.box("TillKeys", Vector3.new(1.8, 0.2, 0.9), CFrame.new(-4.4, top + 1, 2.4) * CFrame.Angles(math.rad(20), 0, 0), PAPER)
	k.box("TillHead", Vector3.new(1.6, 0.8, 0.5), Vector3.new(-4.4, top + 1.35, 1.7), BRASS, METAL)
	k.box("TillDrawer", Vector3.new(2, 0.3, 0.7), Vector3.new(-4.4, top + 0.2, 3.3), BILL)
	-- scales weighing the parts
	k.box("ScaleFoot", Vector3.new(1.4, 0.2, 0.8), Vector3.new(4.4, top + 0.1, 2.4), BRASS, METAL)
	k.box("ScalePost", Vector3.new(0.2, 1.5, 0.2), Vector3.new(4.4, top + 0.9, 2.4), BRASS, METAL)
	k.box("ScaleArm", Vector3.new(2.6, 0.16, 0.16), Vector3.new(4.4, top + 1.6, 2.4), GOLD, METAL)
	for _, x in { 3.2, 5.6 } do
		k.disc("ScalePan", 1.1, 0.12, Vector3.new(x, top + 0.95, 2.4), GOLD, false, METAL)
		k.box("ScaleChain", Vector3.new(0.08, 0.66, 0.08), Vector3.new(x, top + 1.3, 2.4), STEEL, METAL)
	end
	coins(k, Vector3.new(3.2, top + 1, 2.4), 2)
	coins(k, Vector3.new(-6.3, top, 2.9), 5)
	coins(k, Vector3.new(-2.8, top, 3), 3)
	coins(k, Vector3.new(6.3, top, 2), 7)
	bills(k, Vector3.new(2.6, top, 1.6), 2, 12)
	-- teller's brass bars, only at the ends so the buyer and the talk camera see clean through
	for _, sx in { -1, 1 } do
		for _, x in { 5.4, 6.1, 6.8 } do
			k.box("TellerBar", Vector3.new(0.14, 3.6, 0.14), Vector3.new(sx * x, 5.5, 1), BRASS, METAL)
		end
		k.box("TellerRail", Vector3.new(1.9, 0.24, 0.3), Vector3.new(sx * 6.1, 7.35, 1), GOLD, METAL)
	end
end

local function vault(k: Kit)
	local y, z = 5.2, -5
	k.box("VaultWall", Vector3.new(11, 10.4, 0.8), Vector3.new(0, 5.2, z - 0.7), IRON, solid(METAL))
	k.box("VaultTrim", Vector3.new(11.6, 0.6, 1.1), Vector3.new(0, 10.6, z - 0.7), BRASS, METAL)
	k.disc("VaultFrame", 9, 0.5, Vector3.new(0, y, z - 0.2), BRASS, true, METAL)
	k.disc("VaultDoor", 8, 0.7, Vector3.new(0, y, z), STEEL, true, METAL)
	k.disc("VaultInner", 5.8, 0.8, Vector3.new(0, y, z + 0.05), IRON, true, METAL)
	for i = 0, 7 do
		local angle = math.rad(i * 45 + 22.5)
		k.box("Rivet", Vector3.new(0.45, 0.45, 0.3), Vector3.new(math.cos(angle) * 3.45, y + math.sin(angle) * 3.45, z + 0.45), GOLD, METAL)
	end
	-- the wheel, turning slowly
	local pivot = { 0, y, 0 }
	local turn = motion("roll", { at = pivot, speed = 14 })
	for _, degrees in { 0, 60, 120 } do
		local spoke = k.box("Wheel", Vector3.new(4.6, 0.32, 0.3), CFrame.new(0, y, z + 0.75) * CFrame.Angles(0, 0, math.rad(degrees)), GOLD, FOIL)
		move(k, spoke, turn)
		for _, side in { -1, 1 } do
			local a = math.rad(degrees)
			local knob = k.box("WheelKnob", Vector3.new(0.6, 0.6, 0.6), Vector3.new(math.cos(a) * 2.3 * side, y + math.sin(a) * 2.3 * side, z + 0.75), SHINE, { Shape = Enum.PartType.Ball })
			move(k, knob, turn)
		end
	end
	k.disc("WheelHub", 1.3, 0.6, Vector3.new(0, y, z + 0.85), BRASS, true, METAL)
	for _, side in { -1, 1 } do
		k.box("Hinge", Vector3.new(0.9, 1.1, 0.7), Vector3.new(side * 4.6, y + 1.8, z), IRON, METAL)
		k.box("Hinge", Vector3.new(0.9, 1.1, 0.7), Vector3.new(side * 4.6, y - 1.8, z), IRON, METAL)
	end
end

-- columns of stacked coins holding up the marquee, the awning and the coin on top
local function marquee(k: Kit)
	for _, sx in { -1, 1 } do
		local x = sx * 9
		k.box("ColumnFoot", Vector3.new(1.9, 1.2, 1.9), Vector3.new(x, 0.6, -3.2), BRASS, solid(METAL))
		k.disc("Column", 1.3, 14.4, Vector3.new(x, 8.4, -3.2), GREEN, false, solid())
		for _, y in { 2, 4.2, 6.4, 8.6, 10.8 } do
			k.disc("ColumnCoin", 1.65, 0.34, Vector3.new(x, y, -3.2), GOLD, false, FOIL)
		end
		k.box("ColumnCap", Vector3.new(2, 0.8, 2), Vector3.new(x, 16, -3.2), GOLD, FOIL)
		local lamp = k.box("ColumnLamp", Vector3.new(1.3, 1.3, 1.3), Vector3.new(x, 17, -3.2), SHINE, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
		move(k, lamp, motion("blink", { speed = 0.6, phase = if sx > 0 then 0.5 else 0 }))
	end

	PixelSign.new(k.model, { name = "SellSign", at = k.frame * CFrame.new(0, 13.6, -2.8), size = Vector3.new(15.6, 3, 0.5), title = "SELL PARTS", icon = "coin", rim = GOLD })
	k.box("SignBack", Vector3.new(16.6, 4, 0.4), Vector3.new(0, 13.6, -3.2), DEEP, { CastShadow = true })
	-- chasing bulbs all round the sign
	local bulbs = {}
	for x = -7.5, 7.5, 1.5 do
		table.insert(bulbs, Vector3.new(x, 15.35, -2.9))
	end
	table.insert(bulbs, Vector3.new(8.1, 14.3, -2.9))
	table.insert(bulbs, Vector3.new(8.1, 12.9, -2.9))
	for x = 7.5, -7.5, -1.5 do
		table.insert(bulbs, Vector3.new(x, 11.85, -2.9))
	end
	table.insert(bulbs, Vector3.new(-8.1, 12.9, -2.9))
	table.insert(bulbs, Vector3.new(-8.1, 14.3, -2.9))
	for i, at in bulbs do
		local bulb = k.box("Bulb", Vector3.new(0.45, 0.45, 0.45), at, SHINE, { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
		move(k, bulb, motion("blink", { speed = 1.2, phase = (i % 4) / 4 }))
	end

	PixelSign.new(k.model, { name = "BankSign", at = k.frame * CFrame.new(0, 16.1, -3), size = Vector3.new(10, 1.5, 0.6), title = "SMASH BANK", rim = GOLD,
		panel = { GREEN, DEEP }, step = 0.12, back = "panel" })
	k.box("Beam", Vector3.new(18, 0.4, 0.8), Vector3.new(0, 15.6, -3.2), GOLD, FOIL)

	-- striped awning over the counter
	for i = 1, 11 do
		local x = (i - 6) * 1.56
		local color = if i % 2 == 1 then GREEN else PAPER
		k.box("Awning", Vector3.new(1.56, 0.22, 3), CFrame.new(x, 10.6, -1.5) * CFrame.Angles(math.rad(18), 0, 0), color)
		k.box("Scallop", Vector3.new(1.56, 0.6, 0.18), Vector3.new(x, 9.85, -0.1), color)
	end
	k.box("AwningBar", Vector3.new(17.6, 0.24, 0.24), Vector3.new(0, 11.1, -3), BRASS, METAL)

	-- the big coin, turning on top
	local y, z = 19.3, -3.2
	local spin = motion("spin", { at = { 0, 0, z }, speed = 55 })
	k.box("CoinStand", Vector3.new(1.6, 0.6, 0.8), Vector3.new(0, 17, z), BRASS, METAL)
	move(k, k.disc("BigCoinRim", 4.9, 0.5, Vector3.new(0, y, z), BRASS, true, METAL), spin)
	move(k, k.disc("BigCoin", 4.3, 0.66, Vector3.new(0, y, z), GOLD, true, FOIL), spin)
	for _, turn in { 0, math.pi } do -- a "$" that reads right from both sides
		local face = CFrame.new(0, y, z) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, 0.42)
		dollar(k, face, 0.36, 0.18, DEEP, spin)
	end
end

-- the money: a gold-bar pyramid, a tower of cash, bags, a heap in the corner and floating notes
local function riches(k: Kit)
	bars(k, Vector3.new(8.3, 0.15, 1.4), 3)
	bars(k, Vector3.new(8.3, 0.15, -0.6), 2)
	bills(k, Vector3.new(-8, 0.15, 1.8), 7)
	bills(k, Vector3.new(-9, 0.15, 0.4), 4, 20)
	bills(k, Vector3.new(-7.6, 0.15, 0), 5, -15)
	bag(k, Vector3.new(-7.9, 0.15, 3.9), 1.7)
	bag(k, Vector3.new(8.4, 0.15, 3.8), 1.4)
	bag(k, Vector3.new(-6.8, 0.15, -3.4), 2.6)
	bag(k, Vector3.new(6.8, 0.15, -3.4), 2.2)
	coins(k, Vector3.new(7, 0.15, -1.4), 6)
	coins(k, Vector3.new(-7, 0.15, -1.6), 9)
	-- towers of giant coins either side of the vault
	for _, sx in { -1, 1 } do
		for i, spec in { { 7.2, -6, 11 }, { 6, -7.9, 14 } } do
			for n = 1, spec[3] do
				local lean = ((n * 7 + i) % 3 - 1) * 0.1
				local at = Vector3.new(sx * spec[1] + lean, (n - 1) * 0.85 + 0.42, spec[2])
				k.disc("TowerCoin", 2.3, 0.78, at, if n % 2 == 0 then GOLD else BRASS, false, METAL)
			end
		end
	end
	-- notes drifting over the piles
	for i, at in {
		Vector3.new(-8.2, 6.4, 1.2),
		Vector3.new(8.2, 5, 0.8),
		Vector3.new(-7, 9.4, -1.6),
		Vector3.new(7.2, 8.6, -2),
		Vector3.new(-5.4, 12, -6),
		Vector3.new(5.6, 12.6, -6),
	} do
		local frame = CFrame.new(at) * CFrame.Angles(math.rad(18), math.rad(i * 47), math.rad((i % 3 - 1) * 22))
		local anim = motion("bob", { speed = 1.5, lift = 0.45, phase = i / 6 })
		move(k, k.box("Note", Vector3.new(1.5, 0.08, 0.8), frame, BILL), anim)
		move(k, k.box("NoteSeal", Vector3.new(0.45, 0.1, 0.45), frame, PAPER), anim)
	end
	-- velvet rope either side of the way in
	for _, sx in { -1, 1 } do
		for _, x in { 3.4, 7.4 } do
			k.disc("RopeFoot", 0.9, 0.16, Vector3.new(sx * x, 0.23, 5.3), BRASS, false, METAL)
			k.box("RopePost", Vector3.new(0.24, 2.2, 0.24), Vector3.new(sx * x, 1.35, 5.3), GOLD, FOIL)
			k.box("RopeKnob", Vector3.new(0.5, 0.5, 0.5), Vector3.new(sx * x, 2.6, 5.3), SHINE, { Shape = Enum.PartType.Ball })
		end
		k.box("Rope", Vector3.new(3.8, 0.24, 0.24), Vector3.new(sx * 5.4, 2.15, 5.3), RED, { Material = Enum.Material.Fabric })
	end
end

local function glow(k: Kit, at: Vector3, color: Color3)
	local holder = k.box("Glow", Vector3.new(0.4, 0.4, 0.4), at, color, { Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 13
	light.Brightness = 1.4 * Lights.LAMPS
	light.Shadows = false
	light:AddTag("MoodLight")
	light.Parent = holder
end

-- Builds the stand at `frame` and returns it (one model, so it moves as one when the room grows;
-- move its "Origin" attribute with it) with the Sell prompt in front of the counter.
function SellStand.build(parent: Instance, frame: CFrame): (Model, ProximityPrompt)
	local model = Build.model(parent, "Sell")
	model:SetAttribute("Origin", frame)
	local k = kit(model, frame)
	platform(k)
	counter(k)
	vault(k)
	marquee(k)
	riches(k)
	glow(k, Vector3.new(0, 8, 2), SHINE)
	glow(k, Vector3.new(0, 4, -7.5), GOLD)

	local point = k.box("SellPoint", Vector3.new(1, 1, 1), Vector3.new(0, 3, 5), DARK, { Transparency = 1 })
	return model, Build.prompt(point, "Sell", "Sell bag", "Parts buyer", "sell")
end

-- what a bigger factory adds: two more hoards at the front corners of the carpet
function SellStand.extra(parent: Instance, frame: CFrame)
	local k = kit(parent, frame)
	bars(k, Vector3.new(-9, 0.15, 4.6), 2)
	coins(k, Vector3.new(9.4, 0.15, 2.8), 12)
	coins(k, Vector3.new(9.4, 0.15, 4), 8)
	bills(k, Vector3.new(8.8, 0.15, 5.2), 3, -25)
end

return SellStand
