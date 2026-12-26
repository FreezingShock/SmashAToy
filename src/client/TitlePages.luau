-- The title screen's own page: HOW TO PLAY (the loop and the controls), a window like the others,
-- so it shuts back to the title. PROGRESS is client/RoadWindow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Goals = require(Shared:WaitForChild("Goals"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local TitlePages = {}

local function frame(parent: Instance, compact: boolean, actions: Panels.Actions, face: string, title: string, wide: number): Frame
	local window, header = Panels.kit.frame(parent, compact, Theme.Faces[face][1], title, wide)
	local size = if compact then 50 else 58
	local shut = Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, actions.close)
	Controls.badge(shut, "back", { press = actions.close, corner = "bottomLeft", scale = 0.85 })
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
	win = { text = "ODDS", opens = "machine" },
	smash = { text = "TOOLS", opens = "items", tab = "tools" },
	sell = { text = "BAGS", opens = "items", tab = "bags" },
	upgrade = { text = "UPGRADES", opens = "upgrades" },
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
	-- a keyboard on a big screen gets every shortcut under the steps, not just the five
	local keys = holding() == "keys" and not compact
	local window = frame(parent, compact, actions, "cyan", "HOW TO PLAY", if compact then 290 else 470)
	local page = body(window, compact)
	local gap = if compact then 8 else 14
	local strip = if compact then 52 elseif keys then 96 else 80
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
	if keys then
		row:Destroy()
		local grid = Ui.clear({ Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 1, -16), ZIndex = 2, Parent = bar })
		Ui.make("UIGridLayout", { CellSize = UDim2.new(1 / 9, 0, 0.5, 0), CellPadding = UDim2.new(), SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = grid })
		for i, pair in Controls.Shortcuts do
			local cell = Ui.clear({ Name = "Key_" .. i, LayoutOrder = i, ZIndex = 2, Parent = grid })
			local cap = KeyCap.new({ parent = cell, text = pair[1], size = 34, anchor = Vector2.new(0, 0.5), position = UDim2.fromScale(0, 0.5),
				zIndex = 2, accent = Theme.Faces.violet[3], plain = true })
			local taken = cap.root.Size.X.Offset + 4
			words(cell, { Position = UDim2.fromOffset(taken, 0), Size = UDim2.new(1, -taken, 1, 0), FontFace = Theme.Fonts.button,
				TextSize = 16, Text = pair[2], TextWrapped = false, ZIndex = 2 })
		end
	end
	for i, pair in if keys then {} else CONTROLS[holding()] do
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

return TitlePages
