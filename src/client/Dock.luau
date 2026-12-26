-- The menu tray on the left of the play screen: a button for each window (Windows.luau) and the way home.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local HudParts = require(script.Parent.HudParts)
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
	tuck: (under: boolean) -> (), -- slides down under the open chat, and back
}

function Dock.new(parent: Frame, layout: HudLayout.Layout, compact: boolean, press: (opens: string?) -> ()): Dock
	local dock = layout.dock
	local tray = HudParts.tray(parent, { Name = "Side", Size = UDim2.fromOffset(dock.width, dock.height),
		AnchorPoint = Vector2.new(0, if compact then 0 else 0.5),
		Position = if compact then UDim2.fromOffset(dock.left, dock.top) else UDim2.new(0, dock.left, 0.5, 0) })
	local size, gap, pad = dock.button, dock.gap, dock.pad
	local nav = Ui.clear({ Name = "Grid", Position = UDim2.fromOffset(pad, pad),
		Size = UDim2.new(1, -pad * 2, 1, -pad * 2), Parent = tray })
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(size, size), CellPadding = UDim2.fromOffset(gap, gap),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = nav })
	local badges: { [string]: (string?) -> () } = {}
	local buttons: { { root: GuiObject, opens: string? } } = {}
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
			return Tips.menu(info)
		end)
		if info.opens then
			badges[info.opens] = badge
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

	-- its place is measured to its middle, which is also what it shrinks around
	local rest = tray.Position
	local under = layout.chat.tuck
	return {
		root = tray,
		tuck = function(on: boolean)
			if not under then
				return
			end
			local scale = if on then under.scale else 1
			Anim.moveTo(tray, if on then UDim2.fromOffset(dock.left, math.floor(under.top + height * scale / 2)) else rest)
			Anim.tween(Anim.scale(tray), Anim.Time.open, { Scale = scale })
		end,
		badges = badges,
		show = function(has: (string?) -> boolean)
			local count = 0
			for _, button in buttons do
				local there = has(button.opens)
				if there and not button.root.Visible and drawn then
					Anim.punch(button.root, 1.25)
				end
				button.root.Visible = there
				count += if there then 1 else 0
			end
			drawn = true
			local rows = math.ceil(count / columns)
			height = math.min(dock.height, rows * (size + gap) - gap + pad * 2)
			tray.Size = UDim2.fromOffset(dock.width, height)
		end,
		arrive = function()
			Anim.stagger(bodies, { from = 0.4 })
		end,
	}
end

return Dock
