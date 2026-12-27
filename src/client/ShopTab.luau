-- The buttons down the side of the Robux shop, one per section: the section's picture in a lit bay with a stepped
-- edge, its name, and loose blocks at the far end. The one being read is bright, white-edged and points at the page.
local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local Icons = require(script.Parent.Icons)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ShopTab = {}

export type Tab = {
	light: (on: boolean) -> (), -- its section is the one being read
}

-- how far the bay, the face and the loose blocks are from the section's color toward its deep one (1) and ink (2)
local IDLE, HOVER, PICKED = { 0.45, 1.36, 1.1 }, { 0.15, 1.08, 0.75 }, { -0.25, 0.42, 0.1 }
-- the loose blocks, column by column from the far end: which rows are filled
local LOOSE = { { 1, 2, 4, 5, 6 }, { 1, 3, 6 }, { 2, 5 }, { 4 } }
local ROWS = 6

-- `delay` staggers the light that runs over the buttons, so it travels down the row
function ShopTab.new(props: { [string]: any }, compact: boolean, info: { label: string, face: string, icon: string }, shine: Shine.Group, delay: number,
	press: () -> ()): Tab
	local height = props.Size.Y.Offset
	local block, lip = 2, if compact then 5 else 9
	local edge = block * 2
	local color, pale, deep = table.unpack(Theme.Faces[info.face])
	local function shade(at: number): Color3
		return if at < 0 then color:Lerp(pale, -at) elseif at <= 1 then color:Lerp(deep, at) else deep:Lerp(C.ink, at - 1)
	end
	local picked, near = false, false
	local paint: () -> ()
	local picture: GuiObject? = nil
	local button, body = Anim.tile(props, { hover = 1.04, press = 0.95, sink = if compact then 2 else 4, onHover = function(on)
		near = on
		paint()
		if on and picture and not picked then
			Anim.wiggle(picture)
		end
	end })
	body.BackgroundTransparency = 1
	local panel = BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = body }, color, color, lip, block)
	local glow = Theme.glow(panel.root, color, 16, 1)

	local inner = height - edge * 2 - lip
	local bayWidth = math.floor(height * (if compact then 0.72 else 0.82))
	local bay = Ui.clear({ Name = "Bay", Position = UDim2.fromOffset(edge, edge), Size = UDim2.fromOffset(bayWidth, inner), Parent = panel.root })
	local pieces: { Frame }, loose: { Frame } = {}, {}
	local function piece(x: number, y: number, width: number, tall: number, into: { Frame }?)
		table.insert(into or pieces, Ui.box({ Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, tall), Parent = bay }))
	end
	-- the first rows follow the steps of the panel's corner
	piece(block * 2, 0, bayWidth - block * 2, block)
	piece(block, block, bayWidth - block, block)
	piece(0, block * 2, bayWidth, inner - block * 2)
	local function rowTop(row: number): number
		return math.floor((row - 1) * inner / ROWS + 0.5)
	end
	local step = math.floor(inner / ROWS + 0.5)
	for row = 1, ROWS - 1 do
		piece(bayWidth, rowTop(row), (ROWS - row) * block, rowTop(row + 1) - rowTop(row))
	end
	-- a phone's names need all of the width
	if not compact then
		local far = props.Size.X.Offset - edge * 2 - block
		for column, rows in LOOSE do
			for _, row in rows do
				piece(far - column * step, rowTop(row), step, rowTop(row + 1) - rowTop(row), loose)
			end
		end
	end

	local art = math.floor(height * (if compact then 0.8 else 0.86))
	local icon = Icons.new(info.icon, art, panel.root)
	icon.Name, icon.AnchorPoint, icon.ZIndex = "Icon", Vector2.new(0.5, 0.5), 4
	icon.Position = UDim2.fromOffset(edge + math.floor(bayWidth / 2), edge + math.floor(inner / 2) - 1)
	picture = icon

	local left = edge + bayWidth + (if compact then 5 else 10)
	local title = Ui.text({ Name = "Title", Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - 4, 1, -lip),
		FontFace = Theme.Fonts.button, TextSize = if compact then 16 else 26, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = info.label, ZIndex = 4, Parent = panel.root })
	Theme.outline(title, nil, 0.14)

	-- points at the page while picked: three steps out of the button's side, ink behind white
	local pointer = Ui.clear({ Name = "Pointer", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -block, 0.5, -math.floor(lip / 2)),
		Size = UDim2.fromOffset(block * 5, block * 10), Visible = false, Parent = panel.root })
	for i = 0, 3 do
		Ui.box({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, i * block, 0.5, 0), Size = UDim2.fromOffset(block * 2, block * (9 - i * 2)),
			BackgroundColor3 = C.ink, Parent = pointer })
	end
	for i = 0, 3 do
		Ui.box({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, i * block, 0.5, 0), Size = UDim2.fromOffset(block, block * (7 - i * 2)),
			BackgroundColor3 = C.text, ZIndex = 2, Parent = pointer })
	end
	shine.glint(panel.root, { every = 8, delay = delay, strength = 0.45, zIndex = 3 })

	paint = function()
		local at = if picked then PICKED elseif near then HOVER else IDLE
		panel.paint(if picked then C.text elseif near then color:Lerp(C.text, 0.45) else color, shade(at[2]))
		for _, part in pieces do
			part.BackgroundColor3 = shade(at[1])
		end
		for _, part in loose do
			part.BackgroundColor3 = shade(at[3])
		end
		title.TextColor3 = if picked or near then C.text else color:Lerp(C.text, 0.75)
		pointer.Visible = picked
		if glow then
			glow.Transparency = if picked then 0.25 elseif near then 0.6 else 1
		end
	end
	paint()
	button.Activated:Connect(function()
		Ui.onPress("tab")
		press()
	end)
	return {
		light = function(on)
			if on == picked then
				return
			end
			picked = on
			paint()
			if on then
				Anim.punch(icon, 1.2)
				Anim.sway(icon, 5, 2)
			else
				Anim.stop(icon)
			end
		end,
	}
end

return ShopTab
