-- The UPGRADES window: everything paid with coins. Each section lists its entries, which are drawn
-- as cards with one described on the right. To add a section, add it to Upgrades.Sections.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bags = require(Shared:WaitForChild("Bags"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Rich = require(script.Parent.Rich)
local SectionWindow = require(script.Parent.SectionWindow)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Upgrades = {}

export type Entry = {
	id: string,
	name: string,
	about: string,
	icon: string,
	hue: string, -- a face in Theme
	tag: string, -- the price, or "OWNED"
	tagColor: Color3,
	coin: boolean, -- draw a coin before the tag
	rows: { { string } }, -- name and value pairs in the description
	label: string, -- the big button
	face: string,
	sign: string?, -- the big button's icon
	act: () -> (),
	extra: { label: string, face: string, act: () -> () }?, -- a small second button
}
export type Section = {
	id: string,
	label: string,
	face: string,
	icon: string,
	list: (state: any, actions: Panels.Actions, redraw: () -> ()) -> { Entry },
}

local GEAR = {
	{ id = "hammer", name = "Hammer", about = "Knocks off more voxels per swing", icon = "hammer", hue = "red",
		field = "damage", show = "%d power" },
	{ id = "claw", name = "Claw", about = "Easier perfect grabs, less drift", icon = "claw", hue = "pink",
		field = "perfectWindow", show = "%.3fs perfect" },
	{ id = "bag", name = "Next bag", about = "Carry more before selling", icon = "bag", hue = "orange",
		field = "capacity", show = "%d parts" },
	{ id = "buyer", name = "Buyer deal", about = "Every sale pays more", icon = "deal", hue = "violet",
		field = "sellMultiplier", show = "x%.1f price" },
	-- not one of Economy.Upgrades: its values are the room sizes of MapLayout.json
	{ id = "room", name = "Bigger room", about = "Walls move out, more shelf space", icon = "expand", hue = "cyan",
		show = "%s studs", send = "expand" },
}

local TOOL_HUES = {
	hammer = "red", nunchucks = "orange", bat = "cyan", saw = "violet",
	dynamite = "red", zapper = "yellow", rocket = "pink", nuke = "lime",
	drill = "lime", blaster = "cyan", anvil = "grey", chompers = "pink", disc = "yellow", blackhole = "violet",
}

local function nothing() end

local function toolEntries(state: any, actions: Panels.Actions, redraw: () -> ()): { Entry }
	local out = {}
	for _, tool in Tools.List do
		local mine = Panels.owns(state, tool)
		local inHand = actions.held() == tool.id
		local can = state.coins >= tool.cost
		local label, face, sign, act = "NEED " .. Ui.number(tool.cost - state.coins), "grey", "lock", nothing
		if mine and inHand then
			label, sign = "IN HAND", "check"
		elseif mine then
			label, face, sign, act = "EQUIP", "cyan", tool.id, function()
				actions.equip(tool.id)
				redraw()
			end
		elseif can then
			label, face, sign, act = "BUY", "lime", "coin", function()
				actions.send("buyTool", tool.id)
			end
		end
		table.insert(out, {
			id = tool.id, name = tool.name, about = tool.about, icon = tool.id, hue = TOOL_HUES[tool.id] or "grey",
			tag = if not mine then Ui.number(tool.cost) elseif inHand then "IN HAND" else "OWNED",
			tagColor = if mine then C.green elseif can then C.cream else C.red,
			coin = not mine,
			rows = {
				{ "Power", "x" .. tool.power },
				{ "Speed", tool.interval .. "s a hit" },
				{ "Recharge", if tool.cooldown > 0 then tool.cooldown .. "s" else "None" },
			},
			label = label, face = face, sign = sign, act = act,
		})
	end
	return out
end

local function roomSize(level: number): string
	local width, depth = Rooms.size(level)
	return `{width} x {depth}`
end

local function gearEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	for _, info in GEAR do
		local upgrade = state.upgrades[info.id]
		local cost = upgrade.cost
		local can = cost ~= nil and state.coins >= cost
		local now, nextValue
		if info.id == "room" then
			now = roomSize(upgrade.level)
			nextValue = if upgrade.level < upgrade.max then roomSize(upgrade.level + 1) else nil
		else
			now = state.stats[info.id]
			nextValue = (Economy.Upgrades :: any)[info.id][info.field][upgrade.level + 2]
		end
		local label, face, sign, act = "MAXED", "grey", "trophy", nothing
		if can then
			label, face, sign, act = "UPGRADE", "lime", "up", function()
				actions.send(info.send or "buy", info.id)
			end
		elseif cost then
			label, sign = "NEED " .. Ui.number(cost - state.coins), "lock"
		end
		-- the bag upgrade is really the next bag, so it goes by that bag's name
		local bag = if info.id == "bag" then Bags.List[upgrade.level + 2] else nil
		table.insert(out, {
			id = info.id, name = if bag then bag.name else info.name, about = if bag then bag.about else info.about,
			icon = if bag then Icons.bag(upgrade.level + 2) else info.icon, hue = info.hue,
			tag = if cost then Ui.number(cost) else "MAX",
			tagColor = if not cost then C.green elseif can then C.cream else C.red,
			coin = cost ~= nil,
			rows = {
				{ "Level", `{upgrade.level} of {upgrade.max}` },
				{ "Now", string.format(info.show, now) },
				{ "Next", if nextValue then string.format(info.show, nextValue) else "Maxed" },
			},
			label = label, face = face, sign = sign, act = act,
		})
	end
	return out
end

local PACE = { cashier = "Waits", basher = "Swings every", stocker = "Restocks in" }
local PAYS = { cashier = "You keep", basher = "Parts worth", stocker = "Toy worth" }

local function workerEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	for _, worker in Workers.List do
		local level = state.workers[worker.id] or 0
		local cost = Workers.cost(worker.id, level)
		local locked = level == 0 and state.tier < worker.tier
		local can = cost ~= nil and not locked and state.coins >= cost
		local label, face, sign, act = "MAXED", "grey", "trophy", nothing
		if locked then
			label, sign = `NEEDS {string.upper(Economy.ToyTiers[worker.tier].rarity)}`, "lock"
		elseif can then
			label, face, sign, act = "HIRE", "lime", "friends", function()
				actions.send("hire", worker.id)
			end
			if level > 0 then
				label, sign = "LEVEL UP", "up"
			end
		elseif cost then
			label, sign = "NEED " .. Ui.number(cost - state.coins), "lock"
		end
		local now = math.max(1, level)
		local rows = { { "Level", `{level} of {Workers.MaxLevel}` } }
		if worker.reach then
			table.insert(rows, { "Walks", `{worker.speed[now]} studs/s` })
			table.insert(rows, { "Reach", `{worker.reach[now]} studs` })
		else
			table.insert(rows, { (PACE :: any)[worker.id], `{worker.work[now]}s` })
			table.insert(rows, { (PAYS :: any)[worker.id], `{math.round((worker.rate :: { number })[now] * 100)}%` })
		end
		local resting = state.resting[worker.id] == true
		table.insert(out, {
			id = worker.id, name = `{worker.name} the {worker.job}`, about = worker.about, icon = worker.icon, hue = worker.hue,
			tag = if locked then "LOCKED" elseif cost then Ui.number(cost) else "MAX",
			tagColor = if not cost then C.green elseif can then C.cream else C.red,
			coin = cost ~= nil and not locked,
			rows = rows, label = label, face = face, sign = sign, act = act,
			extra = if level > 0
				then { label = if resting then "BACK TO WORK" else "TAKE A BREAK", face = if resting then "cyan" else "grey",
					act = function()
						actions.send("restWorker", worker.id)
					end }
				else nil,
		})
	end
	return out
end

Upgrades.Sections = {
	{ id = "tools", label = "TOOLS", face = "orange", icon = "hammer", list = toolEntries },
	{ id = "gear", label = "GEAR", face = "lime", icon = "up", list = gearEntries },
	{ id = "workers", label = "WORKERS", face = "cyan", icon = "friends", list = workerEntries },
} :: { Section }

-- the cards ------------------------------------------------------------------------

local function card(entry: Entry, order: number, on: boolean, compact: boolean, parent: Instance, pick: () -> ())
	local face = Theme.Faces[entry.hue]
	local holder = Ui.make("TextButton", { Name = "Card_" .. entry.id, BackgroundColor3 = C.card, Text = "",
		AutoButtonColor = true, LayoutOrder = order, Parent = parent })
	Ui.round(9, holder)
	Ui.rim(holder, if on then C.text else face[1]:Lerp(C.card, 0.35))
	if on then
		Theme.glow(holder, face[1], 18, 0.2)
	end
	local art = if compact then 60 else 130
	local well = Ui.box({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, art), BackgroundColor3 = C.text, Parent = holder }, 4)
	Theme.gradient(well, { face[1], face[3] })
	local icon = Icons.new(entry.icon, art - 4, well)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	Ui.text({ Position = UDim2.fromOffset(4, art + 8), Size = UDim2.new(1, -8, 0, if compact then 30 else 50),
		TextSize = if compact then 13 else 18, TextColor3 = Rich.tone(entry.hue), Text = entry.name, Parent = holder })
	local line = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4),
		Size = UDim2.new(1, 0, 0, if compact then 16 else 24), Parent = holder })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 4), Parent = line })
	if entry.coin then
		Icons.new("coin", if compact then 16 else 24, line).LayoutOrder = 1
	end
	Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 21, TextColor3 = entry.tagColor, Text = entry.tag,
		LayoutOrder = 2, Parent = line })
	holder.Activated:Connect(pick)
end

-- what a value in the description is about; money and the rest is gold
local VALUE: { [string]: Color3 } = {
	Power = Rich.tone("orange"), Speed = C.blue, Recharge = Rich.tone("pink"), Level = Rich.tone("violet"),
	Now = C.text, Next = C.green, Walks = C.blue, Reach = C.green, Waits = C.blue, ["Swings every"] = C.blue, ["Restocks in"] = C.blue,
}

local function describe(entry: Entry, compact: boolean, detail: Frame)
	local art = if compact then 54 else 112
	local icon = Icons.new(entry.icon, art, detail)
	icon.Position = if compact then UDim2.fromOffset(8, 8) else UDim2.new(0.5, -art / 2, 0, 10)
	local left = if compact then art + 14 else 10
	local y = if compact then 8 else art + 14
	local align = if compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	Ui.text({ Position = UDim2.fromOffset(left, y), Size = UDim2.new(1, -left - 8, 0, if compact then 22 else 30),
		TextSize = if compact then 16 else 26, TextScaled = compact, TextColor3 = Rich.tone(entry.hue), Text = entry.name,
		TextXAlignment = align, Parent = detail })
	Ui.text({ Position = UDim2.fromOffset(left, y + (if compact then 24 else 34)),
		Size = UDim2.new(1, -left - 8, 0, if compact then 32 else 44), FontFace = Theme.Fonts.body,
		TextSize = if compact then 12 else 16, TextColor3 = C.soft, RichText = true, Text = Rich.marks(entry.about, C.green), TextXAlignment = align, Parent = detail })
	local rowY = if compact then 70 else art + 96
	local rowHeight = if compact then 24 else 36
	for i, row in entry.rows do
		local line = Ui.box({ Position = UDim2.fromOffset(10, rowY + (i - 1) * (rowHeight + 4)),
			Size = UDim2.new(1, -20, 0, rowHeight), Parent = detail }, 9)
		for column = 1, 2 do
			Ui.text({ Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 16, TextColor3 = if column == 1 then C.muted else VALUE[row[1]] or C.gold, Text = row[column],
				TextXAlignment = if column == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right, Parent = line })
		end
	end
	local height = if compact then 42 else 70
	Ui.button({ parent = detail, face = entry.face, text = entry.label, icon = entry.sign, size = UDim2.new(1, -24, 0, height),
		anchor = Vector2.new(0, 1), position = UDim2.new(0, 12, 1, -10), textSize = if compact then 20 else 32 }, entry.act)
	local extra = entry.extra
	if extra then
		Ui.button({ parent = detail, face = extra.face, text = extra.label, glow = false,
			size = UDim2.new(1, -24, 0, if compact then 30 else 48), anchor = Vector2.new(0, 1),
			position = UDim2.new(0, 12, 1, -height - 18), textSize = if compact then 15 else 22 }, extra.act)
	end
end

local chosen: { [string]: string } = {} -- the described entry of each section, kept while the window is closed

-- fills `body` with a section's cards and the description of the chosen one
local function fill(section: Section, body: Frame, state: any, compact: boolean, actions: Panels.Actions, redraw: () -> ())
	local side = if compact then 200 else 290
	local old = body:FindFirstChild("Cards") :: ScrollingFrame?
	local scroll = if old then old.CanvasPosition else nil
	Panels.clear(body)
	local grid = Panels.scroller({ Name = "Cards", Size = UDim2.new(1, -side - 4, 1, 0), Parent = body })
	Ui.make("UIGridLayout", { CellSize = if compact then UDim2.fromOffset(124, 125) else UDim2.fromOffset(172, 230),
		CellPadding = UDim2.fromOffset(if compact then 12 else 17, if compact then 12 else 18),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local detail = Ui.card({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.new(0, side, 1, -16), BackgroundColor3 = C.dark, Parent = body }, C.blue)
	local entries = section.list(state, actions, redraw)
	local pick = chosen[section.id] or entries[1].id
	for i, entry in entries do
		card(entry, i, entry.id == pick, compact, grid, function()
			chosen[section.id] = entry.id
			redraw()
		end)
		if entry.id == pick then
			describe(entry, compact, detail)
		end
	end
	if scroll then
		grid.CanvasPosition = scroll
	end
end

-- how many of these the player can pay for now
local function affordable(entries: { Entry }): number
	local count = 0
	for _, entry in entries do
		if entry.coin and entry.face == "lime" then
			count += 1
		end
	end
	return count
end

-- `start` is the section to open on, and `item` the card to describe in it
function Upgrades.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?, item: string?): Panels.Panel
	local tab = start or Upgrades.Sections[1].id
	if item then
		chosen[tab] = item
	end
	local last: any = nil
	local draw: (any) -> ()
	local window = SectionWindow.new(parent, compact, { title = "UPGRADES", color = C.gold, signWidth = if compact then 220 else 380,
		sections = Upgrades.Sections, close = actions.close,
		pick = function(id)
			tab = id
			draw(last)
		end })
	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(window.coins, state.coins)
		window.choose(tab)
		local function redraw()
			draw(last)
		end
		for _, section in Upgrades.Sections do
			window.badge(section.id, affordable(section.list(state, actions, redraw)))
			if section.id == tab then
				fill(section, window.body, state, compact, actions, redraw)
			end
		end
	end
	return { name = "upgrades", root = window.root, draw = draw }
end

return Upgrades
