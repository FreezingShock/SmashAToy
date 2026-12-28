-- The two walk-in shops in the central hall: WEAPONS and BACKPACKS. Every item stands in its own lit
-- bay on a plinth that says its price, in the order it gets better: down the left wall, across the back
-- dais, up the right wall. Specials stand on round stages in the middle, and by the door is the BUY MAX
-- station. What is for sale comes from the data that owns it (Shared.Tools, Shared.Bags), so a new
-- entry there gets a bay without any change here. The prompts are read and dressed per player by
-- client/ShopStands; what a press does is Features/Upgrades.shop.
--
-- A shop's own frame: the floor centre of its footprint, open front toward +Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BagModels = require(Shared.Models.BagModels)
local Bags = require(Shared.Bags)
local Fonts = require(Shared.Fonts)
local Rarity = require(Shared.Rarity)
local ShopBuy = require(Shared.ShopBuy)
local ToolModels = require(Shared.Models.ToolModels)
local Tools = require(Shared.Tools)
local Winter = require(Shared.Winter)
local Build = require(script.Parent.Build)
local Ceiling = require(script.Parent.Ceiling)
local PixelSign = require(script.Parent.PixelSign)
local ShopWinter = require(script.Parent.ShopWinter)
local Surfaces = require(script.Parent.Surfaces)
local Numbers = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Numbers"))

local Shops = {}

export type Offer = { prompt: ProximityPrompt, kind: string, item: string?, action: string? }

type Item = { id: string, name: string, cost: number, color: Color3, parts: { any }?, bag: any?, note: string? }

local DARK = Color3.fromRGB(34, 36, 52)
local STEEL = Color3.fromRGB(154, 167, 184)
local WHITE = Color3.fromRGB(240, 240, 245)
local GOLD = Color3.fromRGB(255, 196, 50)
local CREAM = Color3.fromRGB(255, 232, 90)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local METAL = { Material = Enum.Material.Metal, CastShadow = false }

local STYLES = {
	tools = {
		kind = "tool",
		title = "WEAPONS",
		icon = "hammer",
		accent = Color3.fromRGB(255, 122, 61),
		tile = Color3.fromRGB(128, 62, 62),
		check = Color3.fromRGB(158, 84, 66),
		wall = Color3.fromRGB(72, 36, 56),
		body = Color3.fromRGB(94, 50, 66),
		emblem = "rocket",
	},
	bags = {
		kind = "bag",
		title = "BACKPACKS",
		icon = "bag",
		accent = Color3.fromRGB(75, 225, 225),
		tile = Color3.fromRGB(40, 84, 112),
		check = Color3.fromRGB(58, 114, 138),
		wall = Color3.fromRGB(30, 52, 82),
		body = Color3.fromRGB(44, 74, 108),
		emblem = "galaxy",
	},
}

-- the walls: low at the sides so the camera sees in
local SIDE_HEIGHT = 4.5
-- where the back dais starts, and how tall it is
local DAIS_Z, DAIS_HEIGHT = -5, 0.8
local PLINTH = 2.4 -- the top of a bay's plinth, over the floor it stands on

-- stand places, as { x, z, degrees, y } in the 40 x 20 shop, in the order items fill them
local function left(z: number)
	return { -17.1, z, 90, 0 }
end
local function right(z: number)
	return { 17.1, z, -90, 0 }
end
local function back(x: number)
	return { x, -7.4, 0, DAIS_HEIGHT }
end
local SIDE_Z = { 7.4, 3.8, 0.2, -3.4, -7 }
local function perimeter(backX: { number }): { { number } }
	local places = {}
	for _, z in SIDE_Z do
		table.insert(places, left(z))
	end
	for _, x in backX do
		table.insert(places, back(x))
	end
	for i = #SIDE_Z, 1, -1 do
		table.insert(places, right(SIDE_Z[i]))
	end
	return places
end
local BACK_ROWS = { [4] = { -9, -3, 3, 9 }, [6] = { -11.5, -6.9, -2.3, 2.3, 6.9, 11.5 } }
-- round stages on the floor, for what is not on the price ladder
local ISLANDS = { { -9.4, 4.6 }, { 9.4, 4.6 }, { -9.4, -0.6 }, { 9.4, -0.6 } }

-- a price band's color, cheap to dear
local BANDS = { "common", "uncommon", "rare", "epic", "legendary", "mythic", "divine" }
local function band(i: number, count: number): Color3
	local info = Rarity.Info[string.upper(string.sub(BANDS[math.clamp(math.ceil(i / count * #BANDS), 1, #BANDS)], 1, 1)) .. string.sub(BANDS[math.clamp(math.ceil(i / count * #BANDS), 1, #BANDS)], 2)]
	local trim = if info then info.trim else { 255, 180, 40 }
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function block(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
	local props: { [string]: any } = { Name = name, Size = size, CFrame = frame * CFrame.new(offset), Color = color }
	for key, value in extra or {} do
		props[key] = value
	end
	return Build.part(parent, props)
end

local function ghost(extra: { [string]: any }?): { [string]: any }
	local props: { [string]: any } = { CanCollide = false, CanQuery = false, CastShadow = false }
	for key, value in extra or {} do
		props[key] = value
	end
	return props
end

-- a tool's own parts, sized to the space over a plinth and standing on `foot`
local function displayTool(parent: Instance, foot: CFrame, parts: { any }, tall: number, wide: number)
	local low, high, across = math.huge, -math.huge, 0
	for _, spec in parts do
		local size, at = spec[1], spec[2]
		local reach = math.max(size[1], size[2], size[3])
		local half = (if spec.rot then reach else size[2]) / 2
		low, high = math.min(low, at[2] - half), math.max(high, at[2] + half)
		-- tools are long front to back in the hand; on a stand they are turned side on
		across = math.max(across, math.abs(at[3]) + (if spec.rot then reach else size[3]) / 2)
	end
	local scale = math.min(tall / (high - low), wide / (across * 2))
	local stand = foot * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, -low * scale, 0)
	for _, spec in parts do
		local part = Build.piece(parent, spec, stand, scale)
		part.Name = "Display"
		part.CastShadow = false
	end
end

-- the bag as it is worn (BagView), enlarged, its bar to the customer. Its smallest pieces cannot be seen from the aisle.
local function displayBag(parent: Instance, foot: CFrame, id: string, tall: number, wide: number)
	local specs = BagModels.get(id)
	local low, high, across = math.huge, -math.huge, 0
	for _, spec in specs do
		local half = (if spec.rot then math.max(spec[1][1], spec[1][2], spec[1][3]) else spec[1][2]) / 2
		low, high = math.min(low, spec[2][2] - half), math.max(high, spec[2][2] + half)
		across = math.max(across, math.abs(spec[2][1]) + spec[1][1] / 2)
	end
	local scale = math.min(tall / (high - low), wide / (across * 2))
	local stand = foot * CFrame.new(0, -low * scale, 0) * CFrame.Angles(0, math.pi, 0)
	for _, spec in specs do
		if math.max(spec[1][1], spec[1][2], spec[1][3]) * scale < 0.22 then
			continue
		end
		local part = Build.piece(parent, spec, stand, scale)
		part.Name = "Display"
		part.CastShadow = false
	end
end

local function prompt(parent: Instance, frame: CFrame, name: string, offset: Vector3, action: string, object: string, reach: number, style: string?, extra: { [string]: any }?): (ProximityPrompt, Part)
	local point = block(parent, frame, name .. "Point", Vector3.new(0.6, 0.6, 0.6), offset, DARK, ghost({ Transparency = 1 }))
	-- the last two arguments are the prompt style and its options
	local made = (Build.prompt :: any)(point, name, action, object, style, extra)
	made.MaxActivationDistance = reach
	return made, point
end

-- the card an item's two prompts share: BUY on E, MAX on F. client/ShopStands fills in the words.
-- A pass or Plus bag has no coin price, so no MAX row.
local function itemPrompts(stand: Instance, frame: CFrame, style: any, item: Item, at: Vector3): { Offer }
	local point = block(stand, frame, "ShopItemPoint", Vector3.new(0.6, 0.6, 0.6), at, DARK, ghost({ Transparency = 1 }))
	point:SetAttribute("ShopKind", style.kind)
	point:SetAttribute("ShopItem", item.id)
	local offers = {}
	for row, spec in { { "ShopBuy", "BUY", Enum.KeyCode.E, Enum.KeyCode.ButtonX }, { "ShopMax", "BUY MAX", Enum.KeyCode.F, Enum.KeyCode.ButtonY } } do
		if row == 2 and item.bag and item.bag.from then
			break
		end
		local made = (Build.prompt :: any)(point, spec[1], spec[2], item.name, "shopItem", {
			PromptGroup = "shop", PromptRow = row, PromptCard = if row == 1 then true else nil,
			PromptShop = true, PromptPriced = if row == 2 then true else nil,
			PromptIcon = if style.kind == "bag" then "bag" else item.id, PromptRim = item.color,
		})
		made.MaxActivationDistance = 6
		made.KeyboardKeyCode, made.GamepadKeyCode = spec[3], spec[4]
		table.insert(offers, { prompt = made, kind = style.kind, item = item.id, action = if row == 1 then "buy" else "max" })
	end
	return offers
end

-- the price board on a plinth's front, and the name plate over the item
local function signs(stand: Instance, frame: CFrame, item: Item, nameY: number, frontZ: number)
	PixelSign.new(stand, { name = "PriceTag", at = frame * CFrame.new(0, 1.3, frontZ), size = Vector3.new(3.2, 1.4, 0.14),
		title = if item.note then item.note elseif item.cost <= 0 then "FREE" else if item.cost >= 1e5 then Numbers.short(item.cost, true) else Build.commas(item.cost), -- long prices short: 1.2M
		font = Fonts.value, color = if item.note then GOLD else CREAM, icon = if item.cost > 0 and not item.note then "coin" else nil,
		rim = GOLD, step = 0.12, small = true })
	PixelSign.new(stand, { name = "NameTag", at = frame * CFrame.new(0, nameY, -1.2), size = Vector3.new(2.8, 0.85, 0.15),
		title = string.upper(item.name), font = Fonts.name, rim = item.color, step = 0.1, small = true })
end

-- a lit bay: plinth, price board, a glowing backing panel, the item, its name over it
local function buildBay(shop: Instance, frame: CFrame, style: any, item: Item): { Offer }
	local stand = Build.model(shop, "Stand_" .. item.id)
	local function part(name, size, offset, color, extra)
		return block(stand, frame, name, size, offset, color, extra)
	end
	part("PlinthFoot", Vector3.new(3.4, 0.4, 3), Vector3.new(0, 0.2, 0), DARK)
	part("Plinth", Vector3.new(3, PLINTH - 0.7, 2.6), Vector3.new(0, 0.4 + (PLINTH - 0.7) / 2, 0), style.body, METAL)
	part("PlinthBand", Vector3.new(3.1, 0.16, 2.7), Vector3.new(0, PLINTH - 0.38, 0), item.color, NEON)
	part("PedestalTop", Vector3.new(3.3, 0.3, 2.9), Vector3.new(0, PLINTH - 0.15, 0), STEEL, METAL)
	part("Turntable", Vector3.new(2.2, 0.14, 2), Vector3.new(0, PLINTH + 0.07, 0), item.color, NEON)
	-- the bay behind the item, with a stepped pixel arch in the price band's color
	-- as wide as the bays are apart, so a row of them is one backdrop with nothing of the wall showing between
	part("BayBack", Vector3.new(3.6, 4.4, 0.25), Vector3.new(0, PLINTH + 2.2, -1.5), style.wall, ghost())
	part("BayGlow", Vector3.new(2.2, 3.3, 0.06), Vector3.new(0, PLINTH + 1.9, -1.34), item.color, ghost({ Material = Enum.Material.Neon, Transparency = 0.78 }))
	for _, sx in { -1, 1 } do
		part("BayPost", Vector3.new(0.18, 4.4, 0.34), Vector3.new(sx * 1.36, PLINTH + 2.2, -1.5), item.color, ghost(NEON))
	end
	part("BayStep", Vector3.new(2.9, 0.2, 0.34), Vector3.new(0, PLINTH + 4.5, -1.5), item.color, ghost(NEON))
	part("BayStep", Vector3.new(2.1, 0.2, 0.34), Vector3.new(0, PLINTH + 4.72, -1.5), item.color, ghost(NEON))

	local foot = frame * CFrame.new(0, PLINTH + 0.3, 0.05)
	if item.parts then
		displayTool(stand, foot, item.parts, 3.1, 3.1)
	else
		displayBag(stand, foot, (item.bag :: any).id, 2.9, 2.6)
	end
	signs(stand, frame, item, PLINTH + 3.95, 1.4)
	return itemPrompts(stand, frame, style, item, Vector3.new(0, 2.6, 2))
end

-- a round stage in the middle of the floor, for gloves and the bags that do not have a coin price
local function buildIsland(shop: Instance, frame: CFrame, style: any, item: Item): { Offer }
	local stand = Build.model(shop, "Stand_" .. item.id)
	local function disc(name, across, tall, y, color, extra)
		local props = { Shape = Enum.PartType.Cylinder, CFrame = frame * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2), Size = Vector3.new(tall, across, across), Color = color, Name = name }
		for key, value in extra or {} do
			(props :: any)[key] = value
		end
		Build.part(stand, props)
	end
	disc("StageFoot", 4, 0.3, 0.15, DARK)
	disc("StageGlow", 3.8, 0.16, 0.38, item.color, NEON)
	disc("Stage", 3.2, 1.1, 1.01, style.body, METAL)
	disc("StageCap", 3.4, 0.2, 1.66, STEEL, METAL)
	disc("StageTop", 2.6, 0.12, 1.82, item.color, NEON)
	local foot = frame * CFrame.new(0, 1.95, 0)
	if item.parts then
		displayTool(stand, foot, item.parts, 2.6, 2.8)
	else
		displayBag(stand, foot, (item.bag :: any).id, 2.6, 2.4)
	end
	PixelSign.new(stand, { name = "PriceTag", at = frame * CFrame.new(0, 0.92, 1.75), size = Vector3.new(2.6, 0.9, 0.14),
		title = item.note or "FREE", font = Fonts.value, color = GOLD, rim = GOLD, step = 0.1, small = true })
	PixelSign.new(stand, { name = "NameTag", at = frame * CFrame.new(0, 5.1, 0), size = Vector3.new(3.4, 0.85, 0.15),
		title = string.upper(item.name), font = Fonts.name, rim = item.color, step = 0.1, small = true, back = "words" })
	return itemPrompts(stand, frame, style, item, Vector3.new(0, 2.6, 1.9))
end

local function toolItems(): ({ Item }, { Item })
	local coin = ShopBuy.weapons()
	local bays = {}
	for i, tool in coin do
		table.insert(bays, { id = tool.id, name = tool.name, cost = tool.cost, color = band(i, #coin), parts = ToolModels[tool.id] })
	end
	local gloves = Tools.get("fists") :: any
	return bays, { { id = "fists", name = "Gloves", cost = 0, color = GOLD, parts = ToolModels.dressed(gloves.id, 3), note = "UPGRADES" } }
end

local FROM = { vip = "VIP PASS", member = "ROBLOX PLUS", pass = "GAME PASS" }

local function bagItems(): ({ Item }, { Item })
	local bays, islands = {}, {}
	local coin = {}
	for _, bag in Bags.List do
		if bag.cost > 0 then
			table.insert(coin, bag)
		else
			table.insert(islands, { id = bag.id, name = bag.name, cost = 0, color = STEEL, bag = bag, note = "STARTER" })
		end
	end
	for i, bag in coin do
		table.insert(bays, { id = bag.id, name = bag.name, cost = bag.cost, color = band(i, #coin), bag = bag })
	end
	for _, bag in Bags.Special do
		local color = Color3.fromRGB(bag.trim[1], bag.trim[2], bag.trim[3])
		table.insert(islands, { id = bag.id, name = bag.name, cost = 0, color = color, bag = bag, note = FROM[bag.from :: string] })
	end
	return bays, islands
end

local function buildShell(shop: Instance, frame: CFrame, style: any, spec: any)
	local w, d, h = spec.w, spec.d, spec.h
	local function part(name, size, offset, color, extra)
		return block(shop, frame, name, size, offset, color, extra)
	end

	part("ShopFloor", Vector3.new(w, 0.12, d), Vector3.new(0, 0.06, 0), style.tile, { Material = Enum.Material.CeramicTiles })
	for i = 0, 9 do
		for j = 0, 4 do
			if (i + j) % 2 == 0 then
				part("FloorCheck", Vector3.new(w / 10, 0.02, d / 5), Vector3.new((i - 4.5) * w / 10, 0.13, (j - 2) * d / 5), style.check,
					ghost({ Material = Enum.Material.CeramicTiles }))
			end
		end
	end
	-- the runner from the door to the counter, gold at its edges
	part("Runner", Vector3.new(6, 0.04, 10.2), Vector3.new(0, 0.17, 4.9), style.accent, ghost({ Material = Enum.Material.Carpet }))
	for _, sx in { -1, 1 } do
		part("RunnerEdge", Vector3.new(0.3, 0.06, 10.2), Vector3.new(sx * 3.15, 0.18, 4.9), GOLD, ghost(NEON))
	end

	-- the back dais, stepped up so the back row shows over the counter
	part("Dais", Vector3.new(30, DAIS_HEIGHT, d / 2 + DAIS_Z - 0.8), Vector3.new(0, DAIS_HEIGHT / 2, (-d / 2 + 0.8 + DAIS_Z) / 2), style.body)
	part("DaisLip", Vector3.new(30.2, 0.2, 0.25), Vector3.new(0, DAIS_HEIGHT - 0.1, DAIS_Z + 0.06), GOLD, ghost(NEON))

	part("BackWall", Vector3.new(w, h, 0.8), Vector3.new(0, h / 2, -d / 2 + 0.4), style.wall)
	part("BackGlow", Vector3.new(w - 2, 0.4, 0.2), Vector3.new(0, h - 1.2, -d / 2 + 0.9), style.accent, NEON)
	for _, sx in { -1, 1 } do
		part("LowWall", Vector3.new(0.8, SIDE_HEIGHT, d - 0.8), Vector3.new(sx * (w / 2 - 0.4), SIDE_HEIGHT / 2, 0.4), style.wall)
		part("LowWallCap", Vector3.new(1, 0.3, d - 0.8), Vector3.new(sx * (w / 2 - 0.4), SIDE_HEIGHT + 0.15, 0.4), style.accent, NEON)
		-- chunky stepped columns at the front corners, a thin post at the back
		local x = sx * (w / 2 - 0.7)
		part("Post", Vector3.new(1.4, h, 1.4), Vector3.new(x, h / 2, d / 2 - 0.7), DARK)
		for _, y in { 0.5, 5, h - 0.5 } do
			part("PostBand", Vector3.new(1.8, 1, 1.8), Vector3.new(x, y, d / 2 - 0.7), style.accent)
		end
		part("PostGlow", Vector3.new(0.3, h - 7, 0.14), Vector3.new(x, (h + 4.5) / 2, d / 2 + 0.07), GOLD, ghost(NEON))
		part("Post", Vector3.new(1, h, 1), Vector3.new(sx * (w / 2 - 0.5), h / 2, -0.5), DARK)
	end

	-- brick, rails and pilasters on the back wall, and brick outside the low walls. Inside them there is
	-- none: the stands are right up against those, and a rail would run through every one.
	Surfaces.lining(shop, frame * CFrame.new(0, 0, -d / 2 + 0.8), w - 1.6, h - 1.5, style.wall, style.accent, { -14, 14 })
	for _, sx in { -1, 1 } do
		local outside = frame * CFrame.new(sx * w / 2, 0, 0.4) * CFrame.Angles(0, sx * math.pi / 2, 0)
		Surfaces.lining(shop, outside, d - 0.8, SIDE_HEIGHT, style.wall, style.accent, {})
	end

	-- beams under the roof
	for _, z in { -d / 4, d / 4 } do
		part("ShopBeam", Vector3.new(w - 1, 0.7, 0.9), Vector3.new(0, h - 0.35, z), DARK, ghost({ Material = Enum.Material.Metal }))
	end
	for _, x in { -w / 2 + 2, 0, w / 2 - 2 } do
		part("ShopBeam", Vector3.new(0.9, 0.6, d - 1), Vector3.new(x, h - 0.3, 0), DARK, ghost({ Material = Enum.Material.Metal }))
	end

	-- the roof stops at the back wall, where the other shop's begins
	part("Roof", Vector3.new(w + 1, 0.8, d + 0.5), Vector3.new(0, h + 0.4, 0.25), style.accent)
	part("RoofTrim", Vector3.new(w + 1.4, 0.4, d + 0.7), Vector3.new(0, h + 1, 0.35), DARK)

	-- the front: a striped valance with scalloped tips, and the name board above head height
	for i = 0, 19 do
		local color = if i % 2 == 0 then style.accent else WHITE
		local x = (i - 9.5) * w / 20
		part("Awning", Vector3.new(w / 20, 1.1, 0.3), Vector3.new(x, h - 0.55, d / 2 + 0.45), color, ghost())
		part("AwningTip", Vector3.new(w / 40, 0.4, 0.3), Vector3.new(x, h - 1.3, d / 2 + 0.45), color, ghost())
	end
	-- the name board stands on the roof's front edge, so it never hides the shop from the walk in
	PixelSign.new(shop, { name = "ShopSign", at = frame * CFrame.new(0, h + 3.1, d / 2 - 0.2), size = Vector3.new(22, 3.6, 0.5), title = style.title, icon = style.icon,
		rim = style.accent, step = 0.3, back = "words" })
	for _, x in { -9, 9 } do
		part("SignFoot", Vector3.new(1.4, 0.14, 1), Vector3.new(x, h + 1.27, d / 2 - 0.2), GOLD, ghost(METAL))
	end

	for _, x in { -w / 4, w / 4 } do
		local lamp = part("ShopLamp", Vector3.new(5, 0.3, 3), Vector3.new(x, h - 0.75, 0), Color3.fromRGB(255, 244, 220), {
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
		local light = Instance.new("PointLight")
		light.Range = 30
		light.Brightness = 0.8
		light.Color = lamp.Color
		light.Shadows = false
		light.Parent = lamp
	end
end

-- a second name board on whichever side looks back at the spawn point
local function buildSideSign(shop: Instance, frame: CFrame, style: any, spec: any)
	local toSpawn = frame:PointToObjectSpace(Vector3.zero)
	local sx = if toSpawn.X >= 0 then 1 else -1
	PixelSign.new(shop, { name = "SideSign", at = frame * CFrame.new(sx * (spec.w / 2 + 0.1), spec.h - 2.4, 0) * CFrame.Angles(0, sx * math.pi / 2, 0),
		size = Vector3.new(14, 2.8, 0.4), title = style.title, icon = style.icon, rim = style.accent, back = "words" })
end

-- the giant model on the name board: the shop's best thing, seen from across the hall
local function buildEmblem(shop: Instance, frame: CFrame, style: any, spec: any)
	local foot = frame * CFrame.new(0, spec.h + 4.9, spec.d / 2 - 0.2)
	local model = Build.model(shop, "Emblem")
	if style.kind == "tool" then
		displayTool(model, foot, ToolModels[style.emblem], 3.2, 9)
	else
		displayBag(model, foot, style.emblem, 3.4, 6)
	end
end

local function buildCounter(shop: Instance, frame: CFrame, style: any, stock: string): Offer
	local function part(name, size, offset, color, extra)
		return block(shop, frame, name, size, offset, color, extra)
	end
	part("Counter", Vector3.new(9, 3, 1.8), Vector3.new(0, 1.5, -1.6), style.body, METAL)
	part("CounterFront", Vector3.new(8.2, 1.6, 0.15), Vector3.new(0, 1.6, -0.63), DARK)
	part("CounterStar", Vector3.new(1.2, 1.2, 0.1), Vector3.new(0, 1.6, -0.51), GOLD, NEON)
	part("CounterTop", Vector3.new(9.6, 0.35, 2.3), Vector3.new(0, 3.175, -1.6), STEEL, METAL)
	part("CounterGlow", Vector3.new(9, 0.2, 0.15), Vector3.new(0, 2.6, -0.63), style.accent, NEON)
	part("Till", Vector3.new(1.4, 0.9, 1.1), Vector3.new(3.4, 3.8, -1.6), DARK, METAL)
	part("TillScreen", Vector3.new(1, 0.5, 0.08), Vector3.new(3.4, 3.95, -1.0), Color3.fromRGB(120, 255, 170), NEON)
	part("CoinStack", Vector3.new(0.6, 0.45, 0.6), Vector3.new(-3.6, 3.575, -1.5), GOLD, METAL)
	part("CoinStack", Vector3.new(0.6, 0.8, 0.6), Vector3.new(-2.9, 3.75, -1.6), GOLD, METAL)

	-- where a shopkeeper stands: behind the counter, facing the customer
	local keeper = Build.part(shop, {
		Name = "KeeperSpot",
		Size = Vector3.new(1, 0.1, 1),
		CFrame = frame * CFrame.new(0, 0.1, -3.9) * CFrame.Angles(0, math.pi, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	keeper:SetAttribute("Shop", stock)

	local name = if stock == "tools" then "ToolShop" else "BagShop"
	local made = prompt(shop, frame, name, Vector3.new(0, 3, 0), "Browse", if stock == "tools" then "Weapon shop" else "Backpack shop", 6,
		"toolShop", if stock == "tools" then nil else { PromptIcon = "bag", PromptFace = "cyan" })
	return { prompt = made, kind = style.kind, item = nil }
end

-- the glowing BUY MAX station by the door
local function buildMax(shop: Instance, frame: CFrame, style: any): Offer
	local station = Build.model(shop, "MaxStation")
	local at = frame * CFrame.new(5, 0, 7.6)
	local function part(name, size, offset, color, extra)
		return block(station, at, name, size, offset, color, extra)
	end
	part("MaxFoot", Vector3.new(2.8, 0.3, 2.2), Vector3.new(0, 0.15, 0), DARK)
	part("MaxGlow", Vector3.new(2.6, 0.14, 2), Vector3.new(0, 0.37, 0), GOLD, NEON)
	part("MaxPost", Vector3.new(1.2, 2.2, 0.9), Vector3.new(0, 1.54, 0), style.body, METAL)
	part("MaxDesk", Vector3.new(2.6, 0.3, 1.6), Vector3.new(0, 2.79, 0), STEEL, METAL)
	-- a pile of coins on top
	for i, spot in { { -0.7, 0.35 }, { 0, 0.55 }, { 0.7, 0.3 } } do
		part("MaxCoins", Vector3.new(0.6, spot[2], 0.6), Vector3.new(spot[1], 2.94 + spot[2] / 2, -0.35 + 0.05 * i), GOLD, METAL)
	end
	PixelSign.new(station, { name = "MaxSign", at = at * CFrame.new(0, 4.6, 0), size = Vector3.new(3.8, 1.3, 0.2), title = "BUY MAX", icon = "coin",
		rim = GOLD, color = CREAM, step = 0.14, back = "words", small = true })
	local made = prompt(station, at, "ShopMaxAll", Vector3.new(0, 2.8, 1.1), "BUY MAX", if style.kind == "tool" then "All weapons" else "All backpacks", 5, "shopItem",
		{ PromptShop = true, PromptIcon = "coin", PromptFace = "yellow" })
	local point = made.Parent :: BasePart
	point:SetAttribute("ShopKind", style.kind)
	return { prompt = made, kind = style.kind, item = nil, action = "max" }
end

-- builds the shop described by a MapLayout.json item whose `stock` is "tools" or "bags".
-- `frame` is its floor centre. Returns the shop's folder and every prompt in it.
function Shops.build(hall: Instance, spec: any, frame: CFrame): (Folder, { Offer })
	local style = assert((STYLES :: any)[spec.stock], `unknown shop stock {spec.stock}`)
	local shop = Instance.new("Folder")
	shop.Name = spec.id
	shop.Parent = hall

	buildShell(shop, frame, style, spec)
	buildSideSign(shop, frame, style, spec)
	buildEmblem(shop, frame, style, spec)

	local offers = { buildCounter(shop, frame, style, spec.stock), buildMax(shop, frame, style) }
	local bays, islands
	if spec.stock == "tools" then
		bays, islands = toolItems()
	else
		bays, islands = bagItems()
	end
	local places = perimeter(if #bays - 2 * #SIDE_Z > 4 then BACK_ROWS[6] else BACK_ROWS[4])
	if #bays > #places or #islands > #ISLANDS then
		warn(`[Shops] {spec.id} has more items than places; the rest are only on the buy screen`)
	end
	for i, item in bays do
		local place = places[i]
		if not place then
			break
		end
		local at = frame * CFrame.new(place[1], place[4], place[2]) * CFrame.Angles(0, math.rad(place[3]), 0)
		table.move(buildBay(shop, at, style, item), 1, 2, #offers + 1, offers)
	end
	for i, item in islands do
		local place = ISLANDS[i]
		if not place then
			break
		end
		table.move(buildIsland(shop, frame * CFrame.new(place[1], 0, place[2]), style, item), 1, 2, #offers + 1, offers)
	end
	if Winter.enabled then
		ShopWinter.build(shop, frame, spec)
	end
	-- the roof and all on and under it, up to the top of the emblem
	Ceiling.low(shop, frame * CFrame.new(0, spec.h + 3, 0.2), Vector3.new(spec.w + 2, 10, spec.d + 1.4), 16)
	return shop, offers
end

return Shops
