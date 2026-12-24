-- The walk-in shops in the central hall. Every item a shop sells stands on its own pedestal
-- with its price, and a prompt that opens the buy screen on that item. What is for sale comes
-- from the data that owns it (Shared.Tools, Shared.Bags), so a new entry there gets the next
-- free stand without any change here.
--
-- A shop's own frame: the floor centre of its footprint, open front toward +Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BagModels = require(Shared.Models.BagModels)
local Fonts = require(Shared.Fonts)
local ToolModels = require(Shared.Models.ToolModels)
local Tools = require(Shared.Tools)
local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)
local Surfaces = require(script.Parent.Surfaces)

local Shops = {}

export type Offer = { prompt: ProximityPrompt, kind: string, item: string? }

type Item = { id: string, name: string, cost: number, parts: { any }?, bag: any? }

local DARK = Color3.fromRGB(34, 36, 52)
local STEEL = Color3.fromRGB(154, 167, 184)
local WOOD = Color3.fromRGB(150, 104, 70)
local WHITE = Color3.fromRGB(240, 240, 245)
local YELLOW = Color3.fromRGB(255, 232, 90)
local GOLD = Color3.fromRGB(255, 180, 40)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }

local STYLES = {
	tools = {
		kind = "tool",
		title = "TOOL SHOP",
		icon = "hammer",
		accent = Color3.fromRGB(255, 122, 61),
		tile = Color3.fromRGB(122, 78, 66),
		wall = Color3.fromRGB(70, 44, 66),
	},
	bags = {
		kind = "bag",
		title = "BAG SHOP",
		icon = "bag",
		accent = Color3.fromRGB(75, 225, 225),
		tile = Color3.fromRGB(56, 98, 118),
		wall = Color3.fromRGB(36, 58, 86),
	},
}

local WALL_HEIGHT = 4.5 -- the side walls are low, so the camera can see into the shop
local PEDESTAL = 2.6

-- where each stand is, in the order they fill, as { x, z, degrees } in a 34 x 20 shop.
-- The yaw turns a stand's front toward the middle of the floor.
local STANDS = {
	{ -14.5, 7, 90 }, { -14.5, 2.4, 90 }, { -14.5, -2.2, 90 }, { -14.5, -6.8, 90 },
	{ 14.5, 7, -90 }, { 14.5, 2.4, -90 }, { 14.5, -2.2, -90 }, { 14.5, -6.8, -90 },
	{ -10.8, -7.4, 0 }, { 10.8, -7.4, 0 },
	{ -6.5, 0.5, 0 }, { 6.5, 0.5, 0 }, { -6.5, 6, 0 }, { 6.5, 6, 0 },
	{ -7.1, -6.85, 0 }, { 7.1, -6.85, 0 }, -- beside the counter, only built when they are needed
}
Shops.capacity = #STANDS
local ALWAYS = 14 -- an empty one of these says there is more to come

local function toolItems(): { Item }
	local items = {}
	for _, tool in Tools.List do
		if tool.bare then
			continue -- hands are not for sale
		end
		table.insert(items, { id = tool.id, name = tool.name, cost = tool.cost, parts = ToolModels[tool.id] })
	end
	return items
end

-- the bag list belongs to the inventory code; without it the stands stay empty
local function bagItems(): { Item }
	local module = Shared:FindFirstChild("Bags")
	if not module then
		return {}
	end
	local data = require(module) :: any
	local items = {}
	for _, bag in data.List do
		if bag.cost <= 0 then
			continue -- everyone starts with it
		end
		table.insert(items, { id = bag.id, name = bag.name, cost = bag.cost, bag = bag })
	end
	return items
end

local function block(parent: Instance, frame: CFrame, name: string, size: Vector3, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
	local props: { [string]: any } = { Name = name, Size = size, CFrame = frame * CFrame.new(offset), Color = color }
	for key, value in extra or {} do
		props[key] = value
	end
	return Build.part(parent, props)
end

local function price(cost: number): string
	if cost <= 0 then
		return "FREE"
	end
	local text = tostring(math.floor(cost))
	local grouped = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (grouped:gsub("^,", "")) .. " coins"
end

-- a tool's own parts, enlarged, standing on the pedestal
local function displayTool(parent: Instance, frame: CFrame, parts: { any })
	local low, high = math.huge, -math.huge
	for _, spec in parts do
		local size, at = spec[1], spec[2]
		local half = math.max(size[2], if spec.rot then math.max(size[1], size[3]) else 0) / 2
		low = math.min(low, at[2] - half)
		high = math.max(high, at[2] + half)
	end
	local scale = math.min(1.25, 4.6 / (high - low))
	-- tools are long front to back in the hand; on a stand they are turned side on
	local stand = frame * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, PEDESTAL + 0.5 - low * scale, 0)
	for _, spec in parts do
		local part = Build.piece(parent, spec, stand, scale)
		part.Name = "Display"
		part.CastShadow = false
	end
end

-- the bag as it is worn (BagView) and enlarged, its bar to the customer. Its smallest pieces cannot be seen from the aisle.
local function displayBag(parent: Instance, frame: CFrame, bag: any)
	local specs = BagModels.get(bag.id)
	local low, high, wide = math.huge, -math.huge, 0
	for _, spec in specs do
		local half = (if spec.rot then math.max(spec[1][1], spec[1][2], spec[1][3]) else spec[1][2]) / 2
		low, high = math.min(low, spec[2][2] - half), math.max(high, spec[2][2] + half)
		wide = math.max(wide, math.abs(spec[2][1]) + spec[1][1] / 2)
	end
	local scale = math.min(4.4 / (high - low), 2 / wide)
	local stand = frame * CFrame.new(0, PEDESTAL + 0.35 - low * scale, 0) * CFrame.Angles(0, math.pi, 0)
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
	local point = block(parent, frame, name .. "Point", Vector3.new(0.6, 0.6, 0.6), offset, DARK, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	-- the last two arguments are the prompt style and its options
	local made = (Build.prompt :: any)(point, name, action, object, style, extra)
	made.MaxActivationDistance = reach
	return made, point
end

local function buildStand(shop: Instance, frame: CFrame, style: any, item: Item?): Offer?
	local stand = Build.model(shop, if item then "Stand_" .. item.id else "Stand_empty")
	block(stand, frame, "Pedestal", Vector3.new(3, PEDESTAL, 3), Vector3.new(0, PEDESTAL / 2, 0), DARK)
	block(stand, frame, "PedestalTop", Vector3.new(3.3, 0.3, 3.3), Vector3.new(0, PEDESTAL + 0.15, 0), if item then style.accent else STEEL, {
		Material = if item then Enum.Material.Neon else Enum.Material.SmoothPlastic,
		CastShadow = false,
	})
	if not item then
		PixelSign.new(stand, { name = "SoonMark", at = frame * CFrame.new(0, PEDESTAL + 1.6, 0), size = Vector3.new(1.8, 1.8, 0.2), title = "?", rim = STEEL,
			step = 0.15, back = "words" })
		return nil
	end

	if item.parts then
		displayTool(stand, frame, item.parts)
	else
		displayBag(stand, frame, item.bag)
	end
	PixelSign.new(stand, { name = "NameTag", at = frame * CFrame.new(0, 1.85, 1.58), size = Vector3.new(3.1, 0.9, 0.15), title = string.upper(item.name),
		font = Fonts.name, rim = style.accent, step = 0.1, small = true })
	PixelSign.new(stand, { name = "PriceTag", at = frame * CFrame.new(0, 0.85, 1.58), size = Vector3.new(2.8, 0.8, 0.15), title = price(item.cost),
		font = Fonts.value, color = YELLOW, icon = if item.cost > 0 then "coin" else nil, rim = GOLD, step = 0.1, small = true })

	local made, point = prompt(stand, frame, "ShopItem", Vector3.new(0, 2.4, 2), "Look", item.name, 6, "shopItem", if item.bag then { PromptIcon = "bag" } else nil)
	point:SetAttribute("ShopKind", style.kind)
	point:SetAttribute("ShopItem", item.id)
	return { prompt = made, kind = style.kind, item = item.id }
end

local function buildShell(shop: Instance, frame: CFrame, style: any, spec: any)
	local w, d, h = spec.w, spec.d, spec.h
	local function part(name, size, offset, color, extra)
		return block(shop, frame, name, size, offset, color, extra)
	end

	part("ShopFloor", Vector3.new(w, 0.12, d), Vector3.new(0, 0.06, 0), style.tile, { Material = Enum.Material.CeramicTiles })
	-- a runner from the entrance up to the counter
	part("Runner", Vector3.new(5, 0.03, 13), Vector3.new(0, 0.15, 3.4), style.accent, { Material = Enum.Material.Carpet, CanCollide = false, CanQuery = false, CastShadow = false })

	part("BackWall", Vector3.new(w, h, 0.8), Vector3.new(0, h / 2, -d / 2 + 0.4), style.wall)
	part("BackGlow", Vector3.new(w - 2, 0.4, 0.2), Vector3.new(0, h - 1.2, -d / 2 + 0.9), style.accent, NEON)
	for _, sx in { -1, 1 } do
		part("LowWall", Vector3.new(0.8, WALL_HEIGHT, d - 0.8), Vector3.new(sx * (w / 2 - 0.4), WALL_HEIGHT / 2, 0.4), style.wall)
		part("LowWallCap", Vector3.new(1, 0.3, d - 0.8), Vector3.new(sx * (w / 2 - 0.4), WALL_HEIGHT + 0.15, 0.4), style.accent, NEON)
		for _, z in { d / 2 - 0.5, 0 } do
			part("Post", Vector3.new(1, h, 1), Vector3.new(sx * (w / 2 - 0.5), h / 2, z), DARK)
		end
	end

	-- brick, rails and pilasters on the back wall, and brick both sides of the low walls
	Surfaces.lining(shop, frame * CFrame.new(0, 0, -d / 2 + 0.8), w - 1.6, h - 1.5, style.wall, style.accent, { -6, 6 })
	for _, sx in { -1, 1 } do
		local inside = frame * CFrame.new(sx * (w / 2 - 0.8), 0, 0.4) * CFrame.Angles(0, -sx * math.pi / 2, 0)
		local outside = frame * CFrame.new(sx * w / 2, 0, 0.4) * CFrame.Angles(0, sx * math.pi / 2, 0)
		-- inside, the layers stop at the back wall's: that end is local -X on the right wall
		Surfaces.lining(shop, inside, d - 0.8, WALL_HEIGHT, style.wall, style.accent, {}, sx > 0, sx < 0)
		Surfaces.lining(shop, outside, d - 0.8, WALL_HEIGHT, style.wall, style.accent, {})
	end
	-- beams under the roof
	for _, z in { -d / 4, d / 4 } do
		part("ShopBeam", Vector3.new(w - 1, 0.7, 0.9), Vector3.new(0, h - 0.35, z), DARK, { Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, CastShadow = false })
	end
	for _, x in { -w / 2 + 1.5, 0, w / 2 - 1.5 } do
		part("ShopBeam", Vector3.new(0.9, 0.6, d - 1), Vector3.new(x, h - 0.3, 0), DARK, { Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, CastShadow = false })
	end

	-- the roof stops at the back wall, where the other shop's begins
	part("Roof", Vector3.new(w + 1, 0.8, d + 0.5), Vector3.new(0, h + 0.4, 0.25), style.accent)
	part("RoofTrim", Vector3.new(w + 1.4, 0.4, d + 0.7), Vector3.new(0, h + 1, 0.35), DARK)
	-- striped valance across the open front, above head and camera height
	for i = 0, 15 do
		part("Awning", Vector3.new(w / 16, 1.1, 0.3), Vector3.new((i - 7.5) * w / 16, h - 0.55, d / 2 + 0.45), if i % 2 == 0 then style.accent else WHITE, {
			CanCollide = false,
			CastShadow = false,
		})
	end
	PixelSign.new(shop, { name = "ShopSign", at = frame * CFrame.new(0, h - 3, d / 2 - 0.3), size = Vector3.new(20, 3.2, 0.5), title = style.title, icon = style.icon,
		rim = style.accent, step = 0.25, back = "words" })

	for _, x in { -w / 4, w / 4 } do
		local lamp = part("ShopLamp", Vector3.new(5, 0.3, 3), Vector3.new(x, h - 0.15, 0), Color3.fromRGB(255, 244, 220), {
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
		})
		local light = Instance.new("PointLight")
		light.Range = 26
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
	PixelSign.new(shop, { name = "SideSign", at = frame * CFrame.new(sx * (spec.w / 2 + 0.1), spec.h - 2, 0) * CFrame.Angles(0, sx * math.pi / 2, 0),
		size = Vector3.new(14, 2.8, 0.4), title = style.title, icon = style.icon, rim = style.accent, back = "words" })
end

local function buildCounter(shop: Instance, frame: CFrame, style: any, stock: string): Offer
	local function part(name, size, offset, color, extra)
		return block(shop, frame, name, size, offset, color, extra)
	end
	part("Counter", Vector3.new(10, 3.2, 2), Vector3.new(0, 1.6, -4), WOOD, { Material = Enum.Material.WoodPlanks })
	part("CounterTop", Vector3.new(10.6, 0.35, 2.5), Vector3.new(0, 3.35, -4), DARK)
	part("CounterGlow", Vector3.new(10, 0.25, 0.15), Vector3.new(0, 2.8, -2.95), style.accent, NEON)
	part("Till", Vector3.new(1.4, 0.9, 1.1), Vector3.new(3.6, 4, -4), STEEL, { Material = Enum.Material.Metal })

	-- where a shopkeeper stands: on the floor behind the counter, facing the customer
	local keeper = Build.part(shop, {
		Name = "KeeperSpot",
		Size = Vector3.new(1, 0.1, 1),
		CFrame = frame * CFrame.new(0, 0.1, -6.8) * CFrame.Angles(0, math.pi, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	keeper:SetAttribute("Shop", stock)

	local name = if stock == "tools" then "ToolShop" else "BagShop"
	local made = prompt(shop, frame, name, Vector3.new(0, 3, -2.2), "Browse", if stock == "tools" then "Tool shop" else "Bag shop", 7,
		"toolShop", if stock == "tools" then nil else { PromptIcon = "bag", PromptFace = "cyan" })
	return { prompt = made, kind = style.kind, item = nil }
end

-- the big model of what the shop sells, high on the back wall
local function buildEmblem(shop: Instance, frame: CFrame, style: any, stock: string, spec: any)
	local at = frame * CFrame.new(0, 8.2, -spec.d / 2 + 1.6)
	local function part(name, size, offset, color, extra)
		local props = { CanCollide = false, CanQuery = false, CastShadow = false }
		for key, value in extra or {} do
			(props :: any)[key] = value
		end
		return block(shop, at, name, size, offset, color, props)
	end
	part("EmblemRing", Vector3.new(9, 8, 0.3), Vector3.new(0, 1.5, -0.6), DARK)
	for _, y in { -2.6, 5.6 } do
		part("EmblemGlow", Vector3.new(9.4, 0.3, 0.4), Vector3.new(0, y, -0.6), style.accent, NEON)
	end
	if stock == "tools" then
		part("Emblem", Vector3.new(1.1, 5.4, 0.6), Vector3.new(0, 0.9, 0), WOOD)
		part("Emblem", Vector3.new(5, 2.4, 1), Vector3.new(0, 4, 0), STEEL, { Material = Enum.Material.Metal })
		for _, x in { -2.8, 2.8 } do
			part("Emblem", Vector3.new(0.7, 2.7, 1.2), Vector3.new(x, 4, 0), YELLOW)
		end
	else
		part("Emblem", Vector3.new(4.6, 4.2, 1), Vector3.new(0, 1, 0), style.accent)
		part("Emblem", Vector3.new(3.8, 0.8, 0.9), Vector3.new(0, 3.5, 0), style.accent)
		part("Emblem", Vector3.new(3.2, 1.9, 0.4), Vector3.new(0, 0.2, 0.7), WHITE)
		part("Emblem", Vector3.new(0.8, 0.8, 0.3), Vector3.new(0, 1.7, 0.6), YELLOW)
		for _, x in { -1, 1 } do
			part("Emblem", Vector3.new(0.5, 1.2, 0.5), Vector3.new(x, 4.4, 0), DARK)
		end
		part("Emblem", Vector3.new(2.5, 0.5, 0.5), Vector3.new(0, 5, 0), DARK)
	end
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
	buildEmblem(shop, frame, style, spec.stock, spec)

	local offers = { buildCounter(shop, frame, style, spec.stock) }
	local items = if spec.stock == "tools" then toolItems() else bagItems()
	if #items > #STANDS then
		warn(`[Shops] {spec.id} has {#items} items and {#STANDS} stands; the rest are only on the buy screen`)
	end
	for i, stand in STANDS do
		if i > math.max(ALWAYS, #items) then
			break
		end
		local at = frame * CFrame.new(stand[1], 0, stand[2]) * CFrame.Angles(0, math.rad(stand[3]), 0)
		local offer = buildStand(shop, at, style, items[i])
		if offer then
			table.insert(offers, offer)
		end
	end
	return shop, offers
end

return Shops
