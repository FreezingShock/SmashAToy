-- The big windows: the shop (tools and upgrades), the prize shelves and the settings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bags = require(Shared:WaitForChild("Bags"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local TraitOdds = require(script.Parent.TraitOdds)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Panels = {}

local UPGRADES = {
	{ id = "hammer", name = "Hammer", about = "Knocks off more voxels per swing", icon = "hammer", hue = "red",
		field = "damage", show = "%d power" },
	{ id = "claw", name = "Claw", about = "Wider timing windows", icon = "claw", hue = "pink",
		field = "perfectWindow", show = "%.3fs perfect" },
	{ id = "bag", name = "Next bag", about = "Carry more before selling", icon = "bag", hue = "orange",
		field = "capacity", show = "%d parts" },
	{ id = "buyer", name = "Buyer deal", about = "Every sale pays more", icon = "deal", hue = "violet",
		field = "multiplier", show = "x%.1f price" },
	-- not one of Economy.Upgrades: its values are the room sizes of MapLayout.json
	{ id = "room", name = "Bigger room", about = "Walls move out, more shelf space", icon = "expand", hue = "cyan",
		show = "%s studs", send = "expand" },
}

local function sizeText(level: number): string
	local width, depth = Rooms.size(level)
	return `{width} x {depth}`
end

local TOOL_HUES = {
	hammer = "red", nunchucks = "orange", bat = "cyan", saw = "violet",
	dynamite = "red", zapper = "yellow", rocket = "pink", nuke = "lime",
	drill = "lime", blaster = "cyan", anvil = "grey", chompers = "pink", disc = "yellow", blackhole = "violet",
}

local SETTING_ICONS = { sound = "sound", shake = "hammer", particles = "shiny", calm = "bell", shadows = "photo", glow = "skill", guide = "map" }

export type Actions = {
	send: (string, any?) -> (),
	equip: (string) -> (),
	held: () -> string,
	play: (number) -> (),
	close: () -> (),
	menu: () -> (), -- the title screen
	open: (string) -> (), -- switch to "shop" or "machine"
}

export type Panel = {
	name: string,
	root: Frame,
	draw: (state: any) -> (),
}

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function owns(state: any, tool: any): boolean
	return tool.cost == 0 or state.tools[tool.id] == true
end

-- how many things in the shop can be bought right now, for the side button's badge
function Panels.affordable(state: any): number
	local count = 0
	for _, tool in Tools.List do
		if not owns(state, tool) and state.coins >= tool.cost then
			count += 1
		end
	end
	for _, upgrade in state.upgrades do
		if upgrade.cost and state.coins >= upgrade.cost then
			count += 1
		end
	end
	for _, info in Workers.List do
		local level = state.workers[info.id] or 0
		local cost = Workers.cost(info.id, level)
		if cost and state.coins >= cost and (level > 0 or state.tier >= info.tier) then
			count += 1
		end
	end
	return count
end

local function frame(parent: Instance, compact: boolean, rim: Color3, title: string, signWidth: number?): (Frame, Frame)
	local window = Ui.window({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = if compact then UDim2.fromOffset(804, 350) else UDim2.fromOffset(1120, 620),
		Active = true,
		ZIndex = 10,
		Parent = parent,
	}, rim, if compact then 20 else 30)
	local pad = if compact then 16 else 28
	local header = Ui.clear({ Name = "Header", Position = UDim2.fromOffset(pad, if compact then 12 else 22),
		Size = UDim2.new(1, -pad * 2, 0, if compact then 44 else 60), Parent = window })
	local sign = Ui.text({ Size = UDim2.new(0, signWidth or (if compact then 130 else 230), 1, 0), FontFace = Theme.Fonts.sign,
		TextSize = if compact then 34 else 58, Text = title, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = header })
	Theme.neon(sign, rim)
	Anim.flicker(sign)
	if Art.ready("rays") then
		local edge, bottom = if compact then 8 else 12, if compact then 58 else 90
		Art.new("rays", { Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 0, bottom - edge),
			ScaleType = Enum.ScaleType.Crop, ImageColor3 = rim, ZIndex = 0, Parent = window })
	end
	return window, header
end

local function closeAndCoins(header: Frame, compact: boolean, close: () -> ()): TextLabel
	local size = if compact then 44 else 58
	Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, close)
	local wallet = Ui.clear({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -size - 18, 0, 4),
		Size = UDim2.fromOffset(200, size), Parent = header })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = wallet })
	local _, coins = Ui.coins(wallet, if compact then 18 else 28)
	return coins
end

local function scroller(props: { [string]: any }): ScrollingFrame
	local base = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}
	for key, value in props do
		(base :: any)[key] = value
	end
	local list = Ui.make("ScrollingFrame", base)
	-- room for the rings and glows that stick out of the cards
	Ui.make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 10), Parent = list })
	return list
end

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- for other windows, so they look like these
Panels.kit = { frame = frame, closeAndCoins = closeAndCoins, scroller = scroller, clear = clear }

-- shop ------------------------------------------------------------------------

function Panels.shop(parent: Instance, compact: boolean, actions: Actions): Panel
	local window, header = frame(parent, compact, C.pink, "SHOP")
	local coins = closeAndCoins(header, compact, actions.close)
	local tab, selected = "tools", { tools = "hammer", upgrades = "hammer", workers = "sweeper" }
	local last: any = nil
	local draw: (any) -> ()
	-- what was last on screen, so only new things animate
	local shownTab, shownDetail, shownTags = "", "", {}
	local arriving: { GuiObject } = {}

	local tabs = {}
	for i, entry in { { "tools", "TOOLS", "orange", "hammer" }, { "upgrades", "UPGRADES", "lime", "up" },
		{ "workers", "WORKERS", "cyan", "friends" } } do
		local width = if compact then 110 else 170
		local button = Ui.button({ parent = header, face = entry[3], text = entry[2], glow = false,
			icon = if compact then nil else entry[4],
			size = UDim2.fromOffset(width, if compact then 40 else 54),
			position = UDim2.fromOffset((if compact then 140 else 250) + (i - 1) * (width + 14), 2),
			textSize = if compact then 17 else 22 }, function()
			tab = entry[1]
			draw(last)
		end)
		tabs[entry[1]] = { button = button, face = entry[3] }
	end

	local pad = if compact then 16 else 28
	local top = if compact then 66 else 100
	local side = if compact then 214 else 290
	local grid = scroller({ Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(1, -pad * 2 - side - 4, 1, -top - pad + 16), Parent = window })
	local cell = if compact then Vector2.new(124, 125) else Vector2.new(172, 230)
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(if compact then 12 else 17, if compact then 12 else 18),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })

	local detail = Ui.box({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -pad, 0, top),
		Size = UDim2.new(0, side, 1, -top - pad), BackgroundColor3 = C.dark, Parent = window }, if compact then 14 else 20)
	Ui.border(detail, 3, C.blue)

	local function card(order: number, info: any, tag: string, tagColor: Color3, coin: boolean, on: boolean)
		local face = Theme.Faces[info.hue]
		local button, holder = Anim.tile({ Name = "Card_" .. info.id, LayoutOrder = order, Parent = grid },
			{ hover = 1.04, press = 0.95 })
		holder.BackgroundColor3 = C.card
		table.insert(arriving, holder)
		local key = tab .. info.id
		if shownTags[key] and shownTags[key] ~= tag then
			Anim.punch(holder, 1.1)
		end
		shownTags[key] = tag
		Ui.round(if compact then 12 else 18, holder)
		Ui.border(holder, if on then 4 else 3, if on then C.text else Color3.fromRGB(74, 67, 120))
		if on then
			Theme.glow(holder, face[1], 18, 0.2)
		end
		local art = if compact then 60 else 130
		local well = Ui.box({ Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, art),
			BackgroundColor3 = C.text, Parent = holder }, 10)
		Theme.gradient(well, { face[1], face[3] })
		local icon = Icons.new(info.icon, art - 4, well)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		Ui.text({ Position = UDim2.fromOffset(4, art + 8), Size = UDim2.new(1, -8, 0, if compact then 30 else 50),
			TextSize = if compact then 12 else 17, Text = info.name, Parent = holder })
		local line = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4),
			Size = UDim2.new(1, 0, 0, if compact then 16 else 24), Parent = holder })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4), Parent = line })
		if coin then
			Icons.new("coin", if compact then 16 else 24, line).LayoutOrder = 1
		end
		Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
			FontFace = Theme.Fonts.button, TextSize = if compact then 14 else 21, TextColor3 = tagColor, Text = tag,
			LayoutOrder = 2, Parent = line })
		button.Activated:Connect(function()
			selected[tab] = info.id
			draw(last)
		end)
	end

	-- `extra` adds a small second button above the main one
	local function describe(info: any, rows: { { string } }, label: string, face: string, sign: string?, act: () -> (),
		extra: { label: string, face: string, act: () -> () }?)
		local fresh = shownDetail ~= tab .. info.id
		shownDetail = tab .. info.id
		local lines: { GuiObject } = {}
		clear(detail)
		local art = if compact then 54 else 112
		local icon = Icons.new(info.icon, art, detail)
		icon.Position = if compact then UDim2.fromOffset(8, 8) else UDim2.new(0.5, -art / 2, 0, 10)
		local left = if compact then art + 14 else 10
		local y = if compact then 8 else art + 14
		Ui.text({ Position = UDim2.fromOffset(left, y), Size = UDim2.new(1, -left - 8, 0, if compact then 22 else 30),
			TextSize = if compact then 16 else 26, TextScaled = compact, TextColor3 = C.cream, Text = info.name,
			TextXAlignment = if compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, Parent = detail })
		Ui.text({ Position = UDim2.fromOffset(left, y + (if compact then 24 else 34)),
			Size = UDim2.new(1, -left - 8, 0, if compact then 32 else 44), FontFace = Theme.Fonts.body,
			TextSize = if compact then 12 else 16, TextColor3 = C.soft, Text = info.about,
			TextXAlignment = if compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, Parent = detail })
		local rowY = if compact then 70 else art + 96
		local rowHeight = if compact then 24 else 36
		for i, row in rows do
			local line = Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, rowY + (i - 1) * (rowHeight + 4) + rowHeight / 2),
				Size = UDim2.new(1, -20, 0, rowHeight), Parent = detail }, 9)
			table.insert(lines, line)
			Ui.text({ Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 16, TextColor3 = C.muted, Text = row[1],
				TextXAlignment = Enum.TextXAlignment.Left, Parent = line })
			Ui.text({ Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 16, Text = row[2], TextXAlignment = Enum.TextXAlignment.Right,
				Parent = line })
		end
		local height = if compact then 42 else 70
		local button: Ui.Button
		button = Ui.button({ parent = detail, face = face, text = label, icon = sign, size = UDim2.new(1, -24, 0, height),
			anchor = Vector2.new(0, 1), position = UDim2.new(0, 12, 1, -10),
			textSize = if compact then 20 else 32 }, function()
			if face == "grey" then
				Anim.shake(button.body)
			end
			act()
		end)
		if fresh then
			table.insert(lines, button.body)
			Anim.stagger(lines, { from = 0.8 })
			Anim.punch(icon, 0.7)
		end
		if extra then
			local small = if compact then 30 else 48
			Ui.button({ parent = detail, face = extra.face, text = extra.label, glow = false,
				size = UDim2.new(1, -24, 0, small), anchor = Vector2.new(0, 1),
				position = UDim2.new(0, 12, 1, -height - 18), textSize = if compact then 15 else 22 }, extra.act)
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		for name, entry in tabs do
			entry.button.setFace(if name == tab then entry.face else "grey")
		end
		local scroll = grid.CanvasPosition
		clear(grid)
		table.clear(arriving)
		if tab == "tools" then
			for i, tool in Tools.List do
				local info = { id = tool.id, name = tool.name, about = tool.about, icon = tool.id, hue = TOOL_HUES[tool.id] or "grey" }
				local mine = owns(state, tool)
				local tag = if not mine then Ui.number(tool.cost) elseif actions.held() == tool.id then "IN HAND" else "OWNED"
				card(i, info, tag, if mine then C.green elseif state.coins >= tool.cost then C.cream else C.red,
					not mine, selected.tools == tool.id)
				if selected.tools == tool.id then
					local label, face, icon, act = "", "grey", nil :: string?, function() end
					if mine then
						if actions.held() == tool.id then
							label, icon = "IN HAND", "check"
						else
							label, face, icon, act = "EQUIP", "cyan", tool.id, function()
								actions.equip(tool.id)
								draw(last)
							end
						end
					elseif state.coins >= tool.cost then
						label, face, icon, act = "BUY", "lime", "coin", function()
							actions.send("buyTool", tool.id)
						end
					else
						label, icon = "NEED " .. Ui.number(tool.cost - state.coins), "lock"
					end
					describe(info, {
						{ "Power", "x" .. tool.power },
						{ "Speed", tool.interval .. "s a hit" },
						{ "Recharge", if tool.cooldown > 0 then tool.cooldown .. "s" else "None" },
					}, label, face, icon, act)
				end
			end
		elseif tab == "workers" then
			for i, worker in Workers.List do
				local level = state.workers[worker.id] or 0
				local cost = Workers.cost(worker.id, level)
				local locked = level == 0 and state.tier < worker.tier
				local rarity = Economy.ToyTiers[worker.tier].rarity
				local info = { id = worker.id, name = `{worker.name} the {worker.job}`, about = worker.about,
					icon = worker.icon, hue = worker.hue }
				local tag = if locked then "LOCKED" elseif cost then Ui.number(cost) else "MAX"
				card(i, info, tag, if not cost then C.green
					elseif not locked and state.coins >= cost then C.cream else C.red,
					cost ~= nil and not locked, selected.workers == worker.id)
				if selected.workers == worker.id then
					local label, face, act = "MAXED", "grey", function() end
					if locked then
						label = `NEEDS {string.upper(rarity)}`
					elseif cost and state.coins >= cost then
						label, face, act = if level == 0 then "HIRE" else "LEVEL UP", "lime", function()
							actions.send("hire", worker.id)
						end
					elseif cost then
						label = "NEED " .. Ui.number(cost - state.coins)
					end
					local now = math.max(1, level)
					local rows = { { "Level", `{level} of {Workers.MaxLevel}` } }
					if worker.id == "sweeper" then
						table.insert(rows, { "Walks", `{worker.speed[now]} studs/s` })
						table.insert(rows, { "Reach", `{(worker.reach :: { number })[now]} studs` })
					else
						local pace = ({ cashier = "Waits", basher = "Swings every", stocker = "Restocks in" } :: any)[worker.id]
						table.insert(rows, { pace, `{worker.work[now]}s` })
						local pays = ({ cashier = "You keep", basher = "Parts worth", stocker = "Toy worth" } :: any)[worker.id]
						table.insert(rows, { pays, `{math.round((worker.rate :: { number })[now] * 100)}%` })
					end
					local rest = nil
					if level > 0 then
						local resting = state.resting[worker.id] == true
						rest = { label = if resting then "BACK TO WORK" else "TAKE A BREAK",
							face = if resting then "cyan" else "grey", act = function()
								actions.send("restWorker", worker.id)
							end }
					end
					describe(info, rows, label, face, if level == 0 then "friends" else "up", act, rest)
				end
			end
		else
			for i, info in UPGRADES do
				local upgrade = state.upgrades[info.id]
				local cost = upgrade.cost
				card(i, info, if cost then Ui.number(cost) else "MAX",
					if not cost then C.green elseif state.coins >= cost then C.cream else C.red,
					cost ~= nil, selected.upgrades == info.id)
				if selected.upgrades == info.id then
					local now, nextValue
					if info.id == "room" then
						now = sizeText(upgrade.level)
						nextValue = if upgrade.level < upgrade.max then sizeText(upgrade.level + 1) else nil
					else
						now = state.stats[info.id]
						nextValue = (Economy.Upgrades :: any)[info.id][info.field][upgrade.level + 2]
					end
					local label, face, icon, act = "MAXED", "grey", "trophy" :: string?, function() end
					if cost and state.coins >= cost then
						label, face, icon, act = "UPGRADE", "lime", "up", function()
							actions.send(info.send or "buy", info.id)
						end
					elseif cost then
						label, icon = "NEED " .. Ui.number(cost - state.coins), "lock"
					end
					local shownInfo = info
					local nextBag = if info.id == "bag" then Bags.List[upgrade.level + 2] else nil
					if nextBag then
						shownInfo = table.clone(info)
						shownInfo.name, shownInfo.about = nextBag.name, nextBag.about
					end
					describe(shownInfo, {
						{ "Level", `{upgrade.level} of {upgrade.max}` },
						{ "Now", string.format(info.show, now) },
						{ "Next", if nextValue then string.format(info.show, nextValue) else "Maxed" },
					}, label, face, icon, act)
				end
			end
		end
		grid.CanvasPosition = scroll
		if shownTab ~= tab then
			shownTab = tab
			Anim.stagger(arriving)
		end
	end

	return { name = "shop", root = window, draw = draw }
end

-- prize shelves ---------------------------------------------------------------

function Panels.prizes(parent: Instance, compact: boolean, actions: Actions): Panel
	local window, header = frame(parent, compact, C.blue, "PRIZES")
	local coins = closeAndCoins(header, compact, actions.close)
	local bonus = Ui.text({ Position = UDim2.fromOffset(if compact then 170 else 300, 0),
		Size = UDim2.new(0, if compact then 320 else 520, 1, 0), TextSize = if compact then 14 else 20,
		TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Parent = header })

	local pad = if compact then 16 else 28
	local top = if compact then 66 else 100
	local list = scroller({ Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(1, -pad * 2 + 16, 1, -top - pad + 16), Parent = window })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local arrived = false
	local function draw(state: any)
		if not state then
			return
		end
		local arriving: { GuiObject } = {}
		Ui.setCoins(coins, state.coins)
		bonus.Text = `Toy bonus +{math.round(state.toyBonus * 1000) / 10}% on every sale`
		local scroll = list.CanvasPosition
		clear(list)
		for i, tier in state.tiers do
			local info = Rarity.Info[tier.rarity]
			local color = if info then rgb(info.trim) else C.edge
			local unlocked = i <= state.tier
			-- the holder keeps its place in the list while the row inside pops
			local holder = Ui.clear({ Size = UDim2.new(1, -4, 0, if compact then 108 else 156), LayoutOrder = i, Parent = list })
			local row = Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1), Parent = holder }, 16)
			table.insert(arriving, row)
			Ui.border(row, 3, color)
			local plateHolder = Ui.clear({ Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 28), Parent = row })
			Ui.plate(plateHolder, if compact then 13 else 16)(tier.rarity, color)

			local names, won, newBonus = {}, 0, 0
			for _, toy in tier.toys do
				if toy.won > 0 then
					won += 1
					table.insert(names, `✓ {toy.name}`)
				else
					newBonus = toy.bonus
					table.insert(names, toy.name)
				end
			end
			local side = if compact then 160 else 230
			Ui.text({ Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -side - 24, 1, -70),
				FontFace = Theme.Fonts.body, TextSize = if compact then 14 else 19, TextColor3 = C.soft,
				TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
				TextTruncate = Enum.TextTruncate.AtEnd, Text = table.concat(names, "  •  "), Parent = row })
			local collected = `{won} of {#tier.toys} won`
			if won < #tier.toys then
				collected ..= `, new toys give +{math.round(newBonus * 1000) / 10}%`
			end
			Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -6), Size = UDim2.new(1, -side - 24, 0, 22),
				TextSize = if compact then 13 else 19, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
				Text = `Parts worth about {Ui.number(tier.value)} coins  •  {collected}`, Parent = row })

			local nextUp = i == state.tier + 1
			local label, face, icon = "LOCKED", "grey", "lock" :: string?
			if unlocked then
				label, face, icon = "PLAY", "lime", "play"
			elseif nextUp then
				label, icon = `UNLOCK {Ui.number(tier.unlockCost)}`, nil -- a long price needs the whole button
				face = if state.coins >= tier.unlockCost then "yellow" else "grey"
			end
			local button: Ui.Button
			button = Ui.button({ parent = row, face = face, text = label, icon = icon, glow = false,
				size = UDim2.fromOffset(side - 20, if compact then 44 else 62), anchor = Vector2.new(1, 0.5),
				position = UDim2.new(1, -14, 0.5, 0), textSize = if compact then 17 else 26 }, function()
				if unlocked then
					actions.play(i)
				elseif nextUp then
					actions.send("unlock", i)
				end
				if face == "grey" then
					Anim.shake(button.body)
				end
			end)
		end
		TraitOdds.row(list, compact, #state.tiers + 1)
		list.CanvasPosition = scroll
		if not arrived then
			arrived = true
			Anim.stagger(arriving, { from = 0.85 })
		end
	end

	return { name = "machine", root = window, draw = draw }
end

-- settings ----------------------------------------------------------------------

function Panels.settings(parent: Instance, compact: boolean, actions: Actions): Panel
	local violet = Theme.Faces.violet[1]
	local window, header = frame(parent, compact, violet, "SETTINGS", if compact then 200 else 350)
	local close = if compact then 44 else 58
	Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(close, close), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, actions.close)
	Ui.button({ parent = header, face = "violet", text = "TITLE SCREEN", glow = false,
		size = UDim2.fromOffset(if compact then 150 else 220, if compact then 40 else 54), anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -close - 18, 0, 2), textSize = if compact then 17 else 26 }, actions.menu)

	local pad = if compact then 16 else 28
	local top = if compact then 66 else 100
	local list = scroller({ Position = UDim2.fromOffset(pad - 8, top - 8),
		Size = UDim2.new(1, -pad * 2 + 16, 1, -top - pad + 16), Parent = window })
	Ui.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = list })

	local width, height, gap = if compact then 64 else 92, if compact then 40 else 46, if compact then 6 else 10
	local buttons: { [string]: { [number]: Ui.Button } } = {}
	local arriving: { GuiObject } = {}
	local function draw()
		for _, setting in Settings.List do
			for value, button in buttons[setting.id] do
				button.setFace(if Settings.get(setting.id) == value then "lime" else "grey")
			end
		end
	end

	for i, setting in Settings.List do
		local row = Ui.card({ Name = "Setting_" .. setting.id, Size = UDim2.new(1, -4, 0, height + 14),
			LayoutOrder = i, Parent = list }, C.edge)
		local left = 14
		local picture = SETTING_ICONS[setting.id]
		if picture and Icons.ready(picture) then
			local size = height - 2
			Icons.new(picture, size, row).Position = UDim2.new(0, 12, 0.5, -size / 2)
			left += size + 10
		end
		-- room on the right for this setting's buttons
		local used = #setting.choices * (width + gap)
		Ui.text({ Position = UDim2.fromOffset(left, 6), Size = UDim2.new(1, -used - left - 10, 0, if compact then 22 else 28),
			TextSize = if compact then 16 else 24, TextColor3 = C.cream, Text = setting.name,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = row })
		Ui.text({ Position = UDim2.fromOffset(left, if compact then 29 else 34), Size = UDim2.new(1, -used - left - 10, 0, if compact then 18 else 22),
			FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 16, TextColor3 = C.soft, Text = setting.about,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
			Parent = row })
		buttons[setting.id] = {}
		for j, choice in setting.choices do
			local button = Ui.button({ parent = row, face = "grey", text = choice.label, glow = false,
				size = UDim2.fromOffset(width, height), anchor = Vector2.new(0, 0.5),
				position = UDim2.new(1, -used + (j - 1) * (width + gap) - 4, 0.5, 0),
				textSize = if compact then 17 else 22 }, function()
				Settings.set(setting.id, choice.value)
				draw()
				-- turning glow or flashing rebuilds the screen, taking this button with it
				local chosen = buttons[setting.id][choice.value]
				if chosen.body.Parent then
					Anim.punch(chosen.body, 1.15)
				end
			end)
			button.root.Name = `Choice_{setting.id}_{choice.label}`
			buttons[setting.id][choice.value] = button
			table.insert(arriving, button.body)
		end
	end
	Anim.stagger(arriving, { from = 0.6 })

	return { name = "settings", root = window, draw = draw }
end

-- the window pieces other screens are built from
Panels.frame = frame
Panels.closeAndCoins = closeAndCoins
Panels.scroller = scroller
Panels.clear = clear

return Panels
