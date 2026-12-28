-- The settings window, and the window pieces that the shop, the prizes, the book and the bag are built from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArcadeStages = require(Shared:WaitForChild("ArcadeStages"))
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Builds = require(Shared:WaitForChild("Builds"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Panels = {}

local SETTING_ICONS = { sound = "sound", music = "music", shake = "hammer", cinema = "rocket", particles = "shiny", calm = "bell", shadows = "photo", glow = "skill", guide = "map", mood = "rainbow", coop = "friends" }

export type Actions = {
	send: (string, any?) -> (),
	equip: (string) -> (),
	held: () -> string,
	play: (number) -> (),
	roll: (play: string, go: () -> ()) -> (), -- the other machines' PLAY and RIDE (Hud)
	close: () -> (),
	menu: () -> (), -- the title screen
	open: (name: string, focus: { tab: string, item: string? }?) -> (), -- a name and focus from Windows.luau
	warn: (string, { [string]: any }?) -> (), -- a pop-up saying why a press did nothing; what it carries: Notices.luau
}

export type Panel = {
	name: string,
	root: Frame,
	draw: (state: any) -> (),
	notices: Vector2?, -- where pop-ups go while it is open, from its middle; the bottom of the screen without it
	quiet: boolean?, -- no news while it is open: only answers to a press (Notices' `no`) show
}

local function owns(state: any, tool: any): boolean
	return tool.cost == 0 or state.tools[tool.id] == true
end

-- How many things in UPGRADES can be bought right now, for the side button's badge, and how many in
-- each section. Weapon levels count as one, for the best weapon: fourteen cheap levels are not news.
function Panels.affordable(state: any): (number, { [string]: number })
	local counts = { tools = 0, gear = 0, arcade = 0, dice = 0, keepers = 0, workers = 0 }
	for _, tool in Tools.List do
		if not owns(state, tool) and state.coins >= tool.cost then
			counts.tools += 1
		end
	end
	local level = Economy.Weapon.cost[Rules.bestLevel(state) + 1]
	if level and state.coins >= level then
		counts.tools += 1
	end
	for _, upgrade in state.upgrades do
		if upgrade.cost and state.coins >= upgrade.cost then
			counts.gear += 1
		end
	end
	for _, part in ArcadeStages.List do
		local cost = ArcadeStages.price(part.id, ArcadeStages.of(state, part.id))
		if cost and state.coins >= cost and ArcadeStages.open(state, part.id) then
			counts.arcade += 1
		end
	end
	for _, what in { "kind", "slot" } do
		local cost = Rules.diceCost(state, Economy, what)
		if cost and state.coins >= cost and Builds.has(state, "claw") then
			counts.dice += 1
		end
	end
	for id, cost in Economy.Keepers.cost do
		if not state.keepers[id] and state.coins >= cost then
			counts.keepers += 1
		end
	end
	for _, entry in Workers.crew(state) do
		local cost = Workers.cost(entry.worker.kind, entry.worker.level)
		if cost and state.coins >= cost then
			counts.workers += 1
		end
	end
	return counts.tools + counts.gear + counts.arcade + counts.dice + counts.keepers + counts.workers, counts
end

-- a phone's window sits a little low, under Roblox's buttons
local function dip(compact: boolean): number
	local view = Workspace.CurrentCamera.ViewportSize
	return if compact then HudLayout.windowDip(HudLayout.get(view.X, view.Y, true), 350) else 0
end

local function frame(parent: Instance, compact: boolean, rim: Color3, title: string, signWidth: number?): (Frame, Frame)
	local window = Ui.window({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, dip(compact)),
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
		local edge, bottom = if compact then 5 else 8, if compact then 58 else 90 -- tucked under the frame
		Art.new("rays", { Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 0, bottom - edge),
			ScaleType = Enum.ScaleType.Crop, ImageColor3 = rim, ZIndex = 0, Parent = window })
	end
	return window, header
end

local function closeAndCoins(header: Frame, compact: boolean, close: () -> ()): (TextLabel, Frame)
	local size = if compact then 50 else 58 -- a thumb's width, even on the smallest phones
	local shut = Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(size, size), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, close)
	Controls.badge(shut, "back", { press = close, corner = "bottomLeft", scale = 0.85 })
	local wallet = Ui.clear({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -size - 18, 0, 4),
		Size = UDim2.fromOffset(200, size), Parent = header })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = wallet })
	local pill, coins = Ui.coins(wallet, if compact then 18 else 28)
	coins:SetAttribute("Short", true)
	Tooltip.attach(pill, Tips.coins, { side = "bottom", tap = true })
	return coins, wallet
end

-- Where pop-ups go while a window with buttons along its foot is open (`Panel.notices`): on a phone the bottom
-- of the screen is where those buttons are, so they fit in the header, `x` from its middle. Elsewhere there is room.
local function notices(compact: boolean, x: number): Vector2?
	return if compact then Vector2.new(x, 33 - 175) else nil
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
Panels.kit = { dip = dip, notices = notices, frame = frame, closeAndCoins = closeAndCoins, scroller = scroller, clear = clear }

-- settings ----------------------------------------------------------------------

-- extra rows under the settings, added by Studio-only tools (SoundLab)
Panels.extras = {} :: { { id: string, text: string, button: string, press: () -> () } }

function Panels.settings(parent: Instance, compact: boolean, actions: Actions, focus: { tab: string }?): Panel
	local violet = Theme.Faces.violet[1]
	local window, header = frame(parent, compact, violet, "SETTINGS", if compact then 200 else 350)
	local close = if compact then 50 else 58
	local shut = Ui.button({ parent = header, face = "red", text = "X", size = UDim2.fromOffset(close, close), anchor = Vector2.new(1, 0),
		position = UDim2.fromScale(1, 0), textSize = if compact then 24 else 32 }, actions.close)
	Controls.badge(shut, "back", { press = actions.close, corner = "bottomLeft", scale = 0.85 })
	-- opened from the title screen, this is the way back to it
	local back = focus ~= nil and focus.tab == "title"
	Ui.button({ parent = header, face = "violet", text = if back then "BACK" else "TITLE SCREEN", glow = false,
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
			local button = Ui.button({ parent = row, face = "grey", text = choice.label, glow = false, sound = "switch",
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
	for i, extra in Panels.extras do
		local row = Ui.card({ Name = "Setting_" .. extra.id, Size = UDim2.new(1, -4, 0, height + 14),
			LayoutOrder = #Settings.List + i, Parent = list }, C.edge)
		local wide = 2 * width + gap
		Ui.text({ Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -wide - 28, 1, 0), TextSize = if compact then 16 else 24,
			TextColor3 = C.cream, Text = extra.text, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = row })
		local button = Ui.button({ parent = row, face = "cyan", text = extra.button, glow = false,
			size = UDim2.fromOffset(wide, height), anchor = Vector2.new(0, 0.5), position = UDim2.new(1, -wide - 4, 0.5, 0),
			textSize = if compact then 17 else 22 }, function()
			actions.close()
			extra.press()
		end)
		button.root.Name = "Extra_" .. extra.id
		table.insert(arriving, button.body)
	end
	Anim.stagger(arriving, { from = 0.6 })

	return { name = "settings", root = window, draw = draw }
end

-- The coins change many times a second while a worker earns them, and every change draws the open
-- window. Building a button again in between loses the press on it, so ask this first: it says
-- whether a part of the window shows anything new. Leave out of `...` what is updated in place.
function Panels.changes(): (part: string, ...any) -> boolean
	local shown: { [string]: string } = {}
	return function(part, ...)
		local words = {}
		for i = 1, select("#", ...) do
			words[i] = tostring((select(i, ...)))
		end
		local now = table.concat(words, "|")
		if shown[part] == now then
			return false
		end
		shown[part] = now
		return true
	end
end

-- the window pieces other screens are built from
Panels.frame = frame
Panels.closeAndCoins = closeAndCoins
Panels.scroller = scroller
Panels.clear = clear
Panels.owns = owns

return Panels
