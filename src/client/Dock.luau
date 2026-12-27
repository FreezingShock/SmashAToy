-- The menu tray on the left of the play screen: a button for each window (Windows.luau) and the way home.
-- A small arrow on its right edge slides it off the screen, and then waits at the screen's edge to bring it back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local HudParts = require(script.Parent.HudParts)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local Windows = require(script.Parent.Windows)

local Dock = {}

export type Dock = {
	root: GuiObject,
	badges: { [string]: (string?) -> () }, -- by the window it opens: what its badge says, nil for none
	arrive: () -> (), -- the buttons pop in
	show: (has: (opens: string?) -> boolean) -> (), -- which buttons are there; the tray fits them
	cover: (over: GuiObject?) -> (), -- what lies over the tray (the open chat): the buttons under it answer nothing
	fold: () -> (), -- away, or back
	folded: () -> boolean,
	reach: () -> number, -- how far in from the screen's left it reaches now
}

local folded = false -- outlives the tray, which is built again when the window changes

local CHEVRON = { 3, 2, 1, 0, 1, 2, 3 } -- where each row of the arrow starts

-- an arrow of blocks pointing left, with a dark edge
local function chevron(parent: Instance, unit: number): Frame
	local art = Ui.clear({ Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(unit * 5, unit * 7), ZIndex = 5, Parent = parent })
	for layer, color in { Theme.Colors.ink, Theme.Colors.text } do
		local out = if layer == 1 then 1 else 0
		for row, x in CHEVRON do
			Ui.box({ Position = UDim2.fromOffset((x - out) * unit, (row - 1 - out) * unit), Size = UDim2.fromOffset((2 + out * 2) * unit, (1 + out * 2) * unit),
				BackgroundColor3 = color, ZIndex = 4 + layer, Parent = art })
		end
	end
	return art
end

function Dock.new(parent: Frame, layout: HudLayout.Layout, compact: boolean, press: (opens: string?) -> ()): Dock
	local dock = layout.dock
	-- the tray and its arrow slide as one, so folded away the arrow ends up at the screen's edge
	local root = Ui.clear({ Name = "Side", Size = UDim2.fromOffset(dock.width, dock.height), AnchorPoint = Vector2.new(0, if compact then 0 else 0.5),
		Position = if compact then UDim2.fromOffset(dock.left, dock.top) else UDim2.new(0, dock.left, 0.5, 0), Parent = parent })
	local slider = Ui.clear({ Name = "Slider", Size = UDim2.fromScale(1, 1), Parent = root })
	local tray = HudParts.tray(slider, { Name = "Tray", Size = UDim2.fromScale(1, 1) })
	local size, gap, pad = dock.button, dock.gap, dock.pad
	local nav = Ui.clear({ Name = "Grid", Position = UDim2.fromOffset(pad, pad),
		Size = UDim2.new(1, -pad * 2, 1, -pad * 2), Parent = tray })
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(size, size), CellPadding = UDim2.fromOffset(gap, gap),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = nav })
	local badges: { [string]: (string?) -> () } = {}
	local buttons: { { root: GuiObject, opens: string? } } = {}
	local waiting: { [string]: boolean } = {} -- the windows with a red number
	local signal: () -> ()
	for i, info in Windows.Buttons do
		local button, badge = Ui.sideButton({ parent = nav, face = info.face, size = size, icon = info.icon, text = info.text,
			order = i }, function()
			press(info.opens)
		end)
		table.insert(buttons, { root = button.root, opens = info.opens })
		-- its letter in the corner the red number leaves free; inside the tile, or it covers the red number of the button beside it
		Controls.badge(button, { key = info.key, pad = info.pad, codes = { (Enum.KeyCode :: any)[info.key] } },
			{ scale = 0.8, inset = Vector2.new(16, 14) })
		Tooltip.attach(button.root, function()
			return if (button.root :: any).Interactable == false then nil else Tips.menu(info)
		end)
		local opens = info.opens
		if opens then
			badges[opens] = function(value: string?)
				badge(value)
				waiting[opens] = if value then true else nil
				signal()
			end
		end
	end

	local bodies: { GuiObject } = {}
	for _, child in nav:GetChildren() do
		local body = child:FindFirstChild("Body")
		if body then
			table.insert(bodies, body :: GuiObject)
		end
	end

	local columns = math.max(1, math.floor((dock.width - pad * 2 + gap) / (size + gap)))
	local height = dock.height
	local drawn = false

	-- the arrow: a small tab on the tray's edge, with a thumb's room round it on touch screens
	local wide, tall = if compact then 24 else 30, if compact then 46 else 60
	local handle, tab = Anim.tile({ Name = "MenuArrow", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(wide, tall),
		ZIndex = 3, Parent = slider }, { hover = 1.12, press = 0.88 })
	local reach = if layout.kind == "desktop" then 0 else math.ceil(HudLayout.Touch / layout.factor)
	handle.Size = UDim2.fromOffset(math.max(wide, reach), math.max(tall, reach))
	tab.Size = UDim2.fromOffset(wide, tall)
	tab.AnchorPoint, tab.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	tab.BackgroundTransparency = 1
	local face = Theme.Faces.violet
	BookParts.panel({ Name = "Tab", Size = UDim2.fromScale(1, 1), Parent = tab }, face[2], face[1], 3, 2)
	local pivot = Ui.clear({ Name = "Pivot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -1), Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = tab })
	local arrow = chevron(pivot, if compact then 2 else 3)
	local alert = Ui.badge(tab, if compact then 16 else 20, UDim2.fromScale(0.85, 0.04))

	-- folded, the arrow answers for the red numbers that went with the tray
	signal = function()
		local any = false
		for _, button in buttons do
			any = any or (button.opens ~= nil and waiting[button.opens] and button.root.Visible)
		end
		alert(if folded and any then "!" else nil)
	end

	local away = UDim2.fromOffset(-dock.left - dock.width + 4, 0)
	local turn = 0
	local function place(moving: boolean)
		turn += 1
		local mine = turn
		local goal, angle = if folded then away else UDim2.new(), if folded then 180 else 0
		signal()
		if folded then
			Anim.breathe(arrow, 1.25, 1.4)
		else
			Anim.stop(arrow)
			tray.Visible = true
		end
		if not moving or Anim.reduced() then
			slider.Position, pivot.Rotation, tray.Visible = goal, angle, not folded
			return
		end
		Anim.tween(pivot, Anim.Time.popup, { Rotation = angle }, Enum.EasingStyle.Back)
		if folded then
			Anim.tween(slider, 0.28, { Position = goal }, Enum.EasingStyle.Quart)
			task.delay(0.28, function()
				if mine == turn then
					tray.Visible = false -- nothing out there to hover, select or draw
				end
			end)
		else
			Anim.tween(slider, Anim.Time.popup, { Position = goal }, Enum.EasingStyle.Back)
			Anim.stagger(bodies, { from = 0.5 })
		end
	end
	local function fold()
		folded = not folded
		Tooltip.hide()
		place(true)
	end
	handle.Activated:Connect(function()
		Ui.onPress()
		fold()
	end)
	Tooltip.attach(handle, function()
		return if (handle :: any).Interactable == false then nil else Tips.menuArrow(folded)
	end)
	place(false)

	local lid: GuiObject? = nil
	local listening: RBXScriptConnection? = nil
	local function cover()
		local over = lid
		-- both hang from the top left of the same screen, in the same units
		local bottom = if over then over.Position.Y.Offset + over.Size.Y.Offset else 0
		local top = if compact then dock.top else (layout.screen.h - height) / 2
		local place = 0
		for _, button in buttons do
			if button.root.Visible then
				local row = math.floor(place / columns)
				place += 1;
				(button.root :: any).Interactable = top + pad + row * (size + gap) >= bottom
			end
		end
		(handle :: any).Interactable = top + (height - tall) / 2 >= bottom
	end

	return {
		root = root,
		cover = function(over: GuiObject?)
			lid = over
			if listening then
				listening:Disconnect()
			end
			listening = if over then over:GetPropertyChangedSignal("Size"):Connect(cover) else nil
			cover()
		end,
		fold = fold,
		folded = function()
			return folded
		end,
		reach = function()
			return if folded then wide else dock.left + dock.width + wide
		end,
		badges = badges,
		show = function(has: (string?) -> boolean)
			local count = 0
			for _, button in buttons do
				local there = has(button.opens)
				if there and not button.root.Visible and drawn and not folded then
					Anim.punch(button.root, 1.25)
				end
				button.root.Visible = there
				count += if there then 1 else 0
			end
			drawn = true
			local rows = math.ceil(count / columns)
			height = math.min(dock.height, rows * (size + gap) - gap + pad * 2)
			root.Size = UDim2.fromOffset(dock.width, height)
			signal()
			cover()
		end,
		arrive = function()
			if not folded then
				Anim.stagger(bodies, { from = 0.4 })
			end
		end,
	}
end

return Dock
