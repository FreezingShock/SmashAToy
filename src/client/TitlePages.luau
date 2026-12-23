-- The title screen's own pages: HOW TO PLAY (the loop and the controls) and PROGRESS (what the
-- player has so far). Each is a window like the others, so it shuts back to the title.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Goals = require(Shared:WaitForChild("Goals"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local TitlePages = {}

local function frame(parent: Instance, compact: boolean, actions: Panels.Actions, face: string, title: string, wide: number): Frame
	local window, header = Panels.kit.frame(parent, compact, Theme.Faces[face][1], title, wide)
	local size = if compact then 44 else 58
	local shut = Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, actions.close)
	shut.root.Name = "Close"
	return window
end

local function body(window: Frame, compact: boolean): Frame
	local pad, top = if compact then 16 else 28, if compact then 64 else 100
	return Ui.clear({ Name = "Page", Position = UDim2.fromOffset(pad, top), Size = UDim2.new(1, -pad * 2, 1, -top - pad),
		Parent = window })
end

local function words(parent: Instance, props: { [string]: any }): TextLabel
	local base = { TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Parent = parent }
	for key, value in props do
		(base :: any)[key] = value
	end
	return Ui.text(base)
end

-- how to play ------------------------------------------------------------------------

-- where each step of the loop (Goals.Steps) is worked from
local WAY = {
	win = { text = "PRIZES", opens = "machine" },
	smash = { text = "TOOLS", opens = "items", tab = "tools" },
	grab = { text = "BAGS", opens = "items", tab = "bags" },
	sell = { text = "UPGRADES", opens = "upgrades" },
}

local CONTROLS = {
	keys = { { "WASD", "Walk" }, { "SHIFT", "Sprint" }, { "CLICK", "Swing" }, { "1-0", "Weapons" }, { "B", "Items" } },
	pad = { { "STICK", "Walk" }, { "L3", "Sprint" }, { "R2", "Swing" }, { "LB RB", "Weapons" }, { "Y", "Items" } },
	touch = { { "STICK", "Walk" }, { "BAR", "Sprint" }, { "TAP", "Swing" }, { "SLOTS", "Weapons" }, { "BAG", "Items" } },
}

local function holding(): string
	local ok, kind = pcall(function()
		return UserInputService:GetLastInputType().Name
	end)
	if ok and string.find(kind, "Gamepad") then
		return "pad"
	end
	return if UserInputService.TouchEnabled then "touch" else "keys"
end

function TitlePages.howto(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local window = frame(parent, compact, actions, "cyan", "HOW TO PLAY", if compact then 290 else 470)
	local page = body(window, compact)
	local gap = if compact then 8 else 14
	local strip = if compact then 52 else 80
	local cards: { GuiObject } = {}
	for i, step in Goals.Steps do
		local color = Theme.Faces[step.face][1]
		local card = Ui.card({ Name = "Step_" .. step.id, Position = UDim2.new((i - 1) / 4, if i > 1 then gap / 4 * (i - 1) else 0, 0, 0),
			Size = UDim2.new(1 / 4, -gap * 3 / 4, 1, -strip - gap), Parent = page }, color)
		local art = if compact then 52 else 112
		local icon = Icons.new(step.icon, art, card)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, if compact then 6 else 18)
		local name = words(card, { Name = "Name", Position = UDim2.fromOffset(0, if compact then 60 else 140),
			Size = UDim2.new(1, 0, 0, if compact then 24 else 38), FontFace = Theme.Fonts.heading, TextSize = if compact then 17 else 29,
			Text = `{i}. {step.name}`, TextXAlignment = Enum.TextXAlignment.Center })
		Theme.neon(name, color)
		words(card, { Name = "Tip", Position = UDim2.fromOffset(if compact then 8 else 16, if compact then 86 else 188),
			Size = UDim2.new(1, if compact then -16 else -32, 0, if compact then 72 else 130), FontFace = Theme.Fonts.body,
			TextSize = if compact then 12 else 19, TextColor3 = C.soft, Text = step.tip,
			TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top })
		local way = WAY[step.id]
		local button = Ui.button({ parent = card, face = step.face, text = way.text, glow = false,
			anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, if compact then -8 else -16),
			size = UDim2.new(1, if compact then -16 else -40, 0, if compact then 34 else 52), textSize = if compact then 16 else 26 }, function()
			actions.open(way.opens, if way.tab then { tab = way.tab } else nil)
		end)
		button.root.Name = "Go_" .. step.id
		table.insert(cards, card)
	end
	local bar = Ui.card({ Name = "Controls", Position = UDim2.new(0, 0, 1, -strip), Size = UDim2.new(1, 0, 0, strip), Parent = page }, C.edge)
	local row = Ui.clear({ Size = UDim2.fromScale(1, 1), Parent = bar })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 14 else 34), Parent = row })
	for i, pair in CONTROLS[holding()] do
		local item = Ui.clear({ Name = "Key_" .. i, LayoutOrder = i, Size = UDim2.fromOffset(if compact then 130 else 180, if compact then 34 else 48),
			Parent = row })
		local cap = if compact then 56 else 74
		local key = Ui.box({ Size = UDim2.new(0, cap, 1, -6), Position = UDim2.fromOffset(0, 3), BackgroundColor3 = C.well, Parent = item }, 6)
		Ui.border(key, 2, C.gold)
		Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 15 else 22, TextColor3 = C.gold,
			Text = pair[1], TextWrapped = false, Parent = key })
		words(item, { Position = UDim2.fromOffset(cap + 8, 0), Size = UDim2.new(1, -cap - 8, 1, 0), FontFace = Theme.Fonts.button,
			TextSize = if compact then 15 else 24, Text = pair[2], TextWrapped = false })
	end
	Anim.stagger(cards, { from = 0.7 })
	return { name = "howto", root = window, draw = function() end }
end

-- progress ----------------------------------------------------------------------------

function TitlePages.progress(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local window = frame(parent, compact, actions, "lime", "PROGRESS", if compact then 220 else 380)
	local page = body(window, compact)
	local gap = if compact then 6 else 10

	-- left: one line each for what the player has
	local STATS = {
		{ id = "coins", name = "Coins", icon = "coins" },
		{ id = "tools", name = "Weapons owned", icon = "hammer" },
		{ id = "machine", name = "Claw machine", icon = "claw" },
		{ id = "workers", name = "Worker levels", icon = "friends" },
		{ id = "grabs", name = "Claw plays", icon = "ticket" },
	}
	local values: { [string]: TextLabel } = {}
	local arriving: { GuiObject } = {}
	for i, stat in STATS do
		local card = Ui.card({ Name = "Stat_" .. stat.id, Position = UDim2.new(0, 0, (i - 1) / #STATS, if i > 1 then gap / 2 else 0),
			Size = UDim2.new(0.46, -gap, 1 / #STATS, -gap), Parent = page }, C.edge)
		local art = if compact then 34 else 58
		local icon = Icons.new(stat.icon, art, card)
		icon.AnchorPoint, icon.Position = Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, 0)
		words(card, { Position = UDim2.fromOffset(art + 20, 0), Size = UDim2.new(0.55, -art, 1, 0), TextSize = if compact then 14 else 23,
			Text = stat.name })
		values[stat.id] = words(card, { Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0),
			Size = UDim2.new(0.4, 0, 1, 0), FontFace = Theme.Fonts.value, TextSize = if compact then 18 else 30, TextColor3 = C.gold,
			TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = "-" })
		table.insert(arriving, card)
	end

	-- right: the toys, rarity by rarity
	local box = Ui.card({ Name = "Toys", Position = UDim2.new(0.46, gap, 0, 0), Size = UDim2.new(0.54, -gap, 1, 0), Parent = page },
		Theme.Faces.violet[1])
	local total = words(box, { Name = "Total", Position = UDim2.fromOffset(14, if compact then 4 else 10),
		Size = UDim2.new(1, -28, 0, if compact then 20 else 34), FontFace = Theme.Fonts.heading, TextSize = if compact then 15 else 26,
		Text = "TOYS FOUND" })
	local top = if compact then 28 else 54
	local foot = if compact then 44 else 72
	local rows = Ui.clear({ Position = UDim2.fromOffset(14, top), Size = UDim2.new(1, -28, 1, -top - foot), Parent = box })
	local bars: { [number]: { set: (number, string?) -> (), count: TextLabel } } = {}
	local count = #Economy.ToyTiers
	for i, tier in Economy.ToyTiers do
		local row = Ui.clear({ Name = "Rarity_" .. tier.rarity, Position = UDim2.fromScale(0, (i - 1) / count),
			Size = UDim2.fromScale(1, 1 / count), Parent = rows })
		local tag = Tag.new(row, Tag.rarity(tier.rarity), if compact then 10 else 17, if compact then 20 else 34)
		tag.AnchorPoint, tag.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
		local _, set = Ui.bar(row, UDim2.new(0.31, 0, 0.5, if compact then -5 else -9), UDim2.new(0.52, 0, 0, if compact then 10 else 18), "lime")
		local found = words(row, { Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.15, 1), FontFace = Theme.Fonts.value, TextSize = if compact then 14 else 23,
			TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = "0/0" })
		bars[i] = { set = set, count = found }
	end
	local open = Ui.button({ parent = box, face = "violet", text = "OPEN THE BOOK", glow = false, anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, if compact then -7 else -12), size = UDim2.new(1, -40, 0, if compact then 32 else 50),
		textSize = if compact then 17 else 26 }, function()
		actions.open("book")
	end)
	open.root.Name = "OpenBook"
	Anim.stagger(arriving, { from = 0.7 })

	local function draw(s: any)
		if not s then
			return
		end
		values.coins.Text = Ui.number(s.coins)
		local owned = 0
		for _, tool in Tools.List do
			owned += if Panels.owns(s, tool) then 1 else 0
		end
		values.tools.Text = `{owned}/{#Tools.List}`
		values.machine.Text = Economy.ToyTiers[s.tier].rarity
		local levels = 0
		for _, info in Workers.List do
			levels += s.workers[info.id] or 0
		end
		values.workers.Text = tostring(levels)
		values.grabs.Text = tostring(s.grabs or 0)
		local found, all = 0, 0
		for i, tier in s.tiers do
			local here = 0
			for _, toy in tier.toys do
				here += if toy.won > 0 then 1 else 0
			end
			found += here
			all += #tier.toys
			if bars[i] then
				bars[i].set(here / math.max(1, #tier.toys))
				bars[i].count.Text = `{here}/{#tier.toys}`
			end
		end
		total.Text = `TOYS FOUND  {found}/{all}`
	end

	return { name = "progress", root = window, draw = draw }
end

return TitlePages
