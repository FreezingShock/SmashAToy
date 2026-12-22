-- The prize shelves, the settings, and the window pieces the shop and the book are built from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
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
				Text = `Parts worth about {Ui.number(tier.value)}  •  {collected}`, Parent = row })

			local nextUp = i == state.tier + 1
			local label, face, icon = "LOCKED", "grey", "lock" :: string?
			if unlocked then
				label = if tier.playCost == 0 then "PLAY FREE" else `PLAY {Ui.number(tier.playCost)}`
				face = if state.coins >= tier.playCost then "lime" else "grey"
				icon = if #label <= 8 then "play" else nil -- a long price needs the whole button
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
Panels.owns = owns

return Panels
