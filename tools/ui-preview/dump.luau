-- lune run tools/ui-preview/dump <out.json> [plain]     (from the game folder)
-- Builds the real client screens on the test engine and writes them down for render.mjs.
-- "plain" leaves the frame art out, as before its images are uploaded.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local out, plain = process.args[1], process.args[2] == "plain"
local _, client, shared = Mock.loadProject(".")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
Mock.localPlayer = player
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end

local images = {}
local sheets = load("IconIds")
for i, id in sheets do
	if id == 0 and not plain then
		id = 800000 + i -- drawn, but not uploaded yet
		sheets[i] = id
	end
	images[`rbxassetid://{id}`] = `art/icons/sheets/icons_{i}.png`
end
for i, id in load("StoreIds").sheets do
	images[`rbxassetid://{id}`] = `art/shop/sheets/deals_{i}.png`
end
for i, id in load("CardIds") do
	images[`rbxassetid://{id}`] = `art/traits/sheets/cards_{i}.png`
end
if shared:FindFirstChild("ArtIds") then
	local ids = load("ArtIds")
	local next = 900000
	for name in ids do
		next += 1
		ids[name] = if plain then 0 else next
		images[`rbxassetid://{next}`] = `art/ui/out/{name}.png`
	end
end

-- a player some way into the game
local Economy, Rules, Tools = load("Economy"), load("Rules"), load("Tools")
local data = Rules.newData()
data.coins, data.tier = 4250, 3
data.upgrades = { hammer = 3, claw = 2, bag = 2, buyer = 1 }
data.workers = { sweeper = 2 }
data.tools = { nunchucks = true, bat = true, saw = true }
local toys, tiers = {}, {}
for _, module in shared:FindFirstChild("Toys"):GetChildren() do
	table.insert(toys, Mock.require(module))
end
table.sort(toys, function(a, b)
	return a.name < b.name
end)
local count = 0
for i, info in Economy.ToyTiers do
	local list = {}
	for _, toy in toys do
		if toy.rarity == info.rarity then
			count += 1
			local won = if (i <= 2 and count % 3 ~= 0) or (i == 3 and count % 4 == 1) then 1 + count % 2 else 0
			data.won[toy.id] = if won > 0 then won else nil
			table.insert(list, { id = toy.id, name = toy.name, won = won, bonus = Economy.ToyBonus[toy.rarity] })
		end
	end
	tiers[i] = { rarity = info.rarity, value = info.value, unlockCost = info.unlockCost, playCost = info.playCost, toys = list }
end
local costs, stats = {}, {}
for key, level in data.upgrades do
	stats[key] = Rules.stat(data, Economy, key)
	costs[key] = { level = level, max = #Economy.Upgrades[key].cost, cost = Rules.nextCost(data, Economy, key) }
end
local function record(slot: number, id: string, left: number, trait: string?, size: string?)
	for _, toy in toys do
		if toy.id == id then
			return { slot = slot, id = id, name = toy.name, rarity = toy.rarity, mult = 1, trait = trait, size = size, left = left }
		end
	end
	error("no toy " .. id)
end
local byRarity = {}
for _, toy in toys do
	byRarity[toy.rarity] = byRarity[toy.rarity] or {}
	table.insert(byRarity[toy.rarity], toy.id)
end
local onPad = record(0, byRarity.Common[1], 0.6)
local state = {
	coins = data.coins, bagValue = 312, toyBonus = 0.12, bagVoxels = 410, capacity = stats.bag, tier = data.tier,
	upgrades = costs, stats = stats, tiers = tiers, bag = 3, bags = 3,
	stash = { record(1, byRarity.Rare[2], 1, "golden", nil), record(2, byRarity.Uncommon[3], 1, nil, "huge"),
		record(3, byRarity.Common[4], 0.35, nil, nil), record(4, byRarity.Rare[5], 1, "galaxy", "tiny") },
	stashMax = Rules.StashMax, tools = data.tools, settings = {}, won = data.won, seen = { claw = true }, claimed = {},
	grabs = 12, resting = data.resting,
	store = { passes = {}, purchases = {}, boosts = {}, restricted = false, testing = false, member = false }, workers = data.workers, toy = { id = onPad.id, name = onPad.name, rarity = "Common", left = 600, total = 1000 }, loose = 0, playing = false,
}

-- writing it down ----------------------------------------------------------------
local PROPS = { "Name", "Size", "Position", "AnchorPoint", "LayoutOrder", "ZIndex", "Visible", "Rotation", "ClipsDescendants",
	"BackgroundColor3", "BackgroundTransparency", "Text", "TextSize", "TextColor3", "TextTransparency", "TextXAlignment",
	"TextYAlignment", "TextWrapped", "TextScaled", "TextTruncate", "FontFace", "AutomaticSize", "Image", "ImageColor3",
	"ImageTransparency", "ImageRectOffset", "ImageRectSize", "ScaleType", "SliceCenter", "SliceScale", "TileSize",
	"CornerRadius", "Thickness", "Color", "ApplyStrokeMode", "StrokeSizingMode", "Transparency", "Enabled", "Mode",
	"BlurRadius", "Offset", "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight", "Padding", "FillDirection",
	"HorizontalAlignment", "VerticalAlignment", "CellSize", "CellPadding", "Scale", "CanvasPosition" }
local function plainValue(value: any): any
	local kind = typeof(value)
	if kind == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif kind == "UDim" then
		return { value.Scale, value.Offset }
	elseif kind == "Vector2" then
		return { value.X, value.Y }
	elseif kind == "Color3" then
		return { math.round(value.R * 255), math.round(value.G * 255), math.round(value.B * 255) }
	elseif kind == "Rect" then
		return { value.Min.X, value.Min.Y, value.Max.X, value.Max.Y }
	elseif kind == "EnumItem" then
		return value.Name
	elseif kind == "Font" then
		return value.Family
	elseif kind == "ColorSequence" then
		local stops = {}
		for _, key in value.Keypoints do
			table.insert(stops, { key.Time, plainValue(key.Value) })
		end
		return stops
	elseif kind == "NumberSequence" then
		local stops = {}
		for _, key in value.Keypoints do
			table.insert(stops, { key.Time, key.Value })
		end
		return stops
	end
	return value
end
local function write(object: any): any
	local props = rawget(object, "_props")
	local node: any = { class = object.ClassName, children = {} }
	for _, key in PROPS do
		if props[key] ~= nil then
			node[key] = plainValue(props[key])
		end
	end
	if object.ClassName == "ViewportFrame" then
		local camera = props.CurrentCamera
		if camera then
			node.camera = { camera.CFrame:GetComponents() }
			node.fov = camera.FieldOfView
		end
		node.parts = {}
		for _, d in object:GetDescendants() do
			if d:IsA("BasePart") then
				local c = d.Color
				table.insert(node.parts, { cf = { d.CFrame:GetComponents() }, size = { d.Size.X, d.Size.Y, d.Size.Z },
					color = { c.R * 255, c.G * 255, c.B * 255 }, t = d.Transparency })
			end
		end
		return node
	end
	for _, child in object:GetChildren() do
		table.insert(node.children, write(child))
	end
	return node
end

local nothing = function() end
local actions = { send = nothing, equip = nothing, held = function()
	return "hammer"
end, play = nothing, close = nothing, menu = nothing, open = nothing }
local Panels, Theme = screen("Panels"), screen("Theme")
local screens = {}
local function shoot(name: string, build: (any, boolean) -> any)
	for _, compact in { false, true } do
		local root = Mock.Instance.new("Frame")
		root.BackgroundTransparency = 1
		local panel = build(root, compact)
		if panel then
			panel.draw(state)
		end
		Mock.step(0.8)
		screens[name .. (if compact then "-phone" else "")] = write(root)
	end
end
shoot("prizes", function(root, compact)
	return Panels.prizes(root, compact, actions)
end)
shoot("settings", function(root, compact)
	return Panels.settings(root, compact, actions)
end)
shoot("book", function(root, compact)
	return screen("Book").panel(root, compact, actions)
end)
shoot("items", function(root, compact)
	return screen("Inventory").new(root, compact, actions)
end)
for _, section in { "deals", "tools" } do
	shoot("shop-" .. section, function(root, compact)
		return screen("Shop").panel(root, compact, actions, section)
	end)
end
shoot("bags", function(root, compact)
	screen("Inventory").show("bags")
	return screen("Inventory").new(root, compact, actions)
end)
shoot("parts", function(root, compact)
	screen("Inventory").show("parts")
	return screen("Inventory").new(root, compact, actions)
end)
shoot("menu", function(root, compact)
	local _, view = screen("Menu").build(root, compact, nothing)
	if view then
		view.fade.BackgroundTransparency = 1
		view.stop(5, 6, "SMASH PAD")
	end
end)
-- the HUD is one screen that builds itself, so it is made twice at the two sizes
do
	local Hud = screen("Hud")
	Mock.Instance.new("PlayerGui", player)
	data.tools = {}
	for _, tool in Tools.List do
		data.tools[tool.id] = true
	end
	state.tools = data.tools
	Hud.init(nothing, nothing)
	Hud.setTool(Tools.List[1])
	local gui = player:FindFirstChildOfClass("PlayerGui"):FindFirstChildOfClass("ScreenGui")
	Hud.setState(state)
	Mock.step(0.5)
	Hud.toast("Your progress is saved.", "good")
	Mock.step(0.8)
	screens["title-toast"] = write(gui:FindFirstChild("Root"))
	Hud.open("items")
	Hud.closePanel()
	Mock.step(4)
	Hud.toast("Set reward ready! Claim it in your BOOK.", "good")
	Hud.toast("Set reward ready! Claim it in your BOOK.", "good")
	Hud.toast("Your bag is full.", "warn")
	Mock.step(0.8)
	screens.hud = write(gui:FindFirstChild("Root"))
	Hud.banner("MINT!  You won Cauldron Cat  (x3.5)", require("@lune/roblox").Color3.fromRGB(255, 217, 46), 2)
	Mock.step(0.8)
	screens.banner = write(gui:FindFirstChild("Root"))
	Mock.step(4)
	-- the camera is a phone from here on
	local camera = Mock.workspace.CurrentCamera
	camera.ViewportSize = require("@lune/roblox").Vector2.new(844, 390)
	Hud.resize()
	Hud.setState(state)
	Hud.setTool(Tools.List[9])
	Mock.step(0.8)
	screens["hud-phone"] = write(gui:FindFirstChild("Root"))
end
assert(Theme)
fs.writeFile(out, serde.encode("json", { images = images, screens = screens }))
