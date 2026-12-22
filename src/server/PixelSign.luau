-- A lit sign in the world with stepped (pixel) corners: a thick board in the sign's own color, and on
-- its front a bright rim, a title and, if asked, an icon and a plate that says one thing. The same
-- look as the game's windows, drawn from plain frames so nothing but the icon has to load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Fonts = require(Shared.Fonts)
local IconPicture = require(Shared.IconPicture)
local Build = require(script.Parent.Build)

local PixelSign = {}

local INK = Color3.fromRGB(16, 14, 30)
local CREAM = Color3.fromRGB(255, 246, 220)
local LARGEST = 96 -- pixels: Roblox draws no text above 100, so a bigger title means fewer pixels a stud
local SHARPEST = 100 -- pixels in a stud
local CORNER = { 2, 1 } -- steps missing from each row of a corner, outside in
local SMALL = { 1 } -- the same for a small plate
local ICON, GAP = 1.1, 0.25 -- an icon's size and the space after it, for the title's height
-- how wide one capital is for its height, to fit a title before it is drawn
local WIDTH = { [Fonts.heading] = 0.67, [Fonts.name] = 0.66, [Fonts.value] = 0.5 }

PixelSign.Night = { Color3.fromRGB(46, 40, 84), Color3.fromRGB(28, 24, 56) } -- the panel: behind the title, and below

export type Spec = {
	name: string,
	at: CFrame, -- the middle of the board, facing +Z
	size: Vector3,
	title: string,
	rim: Color3, -- the border, the edges and the back
	color: Color3?, -- of the title
	font: Font?,
	icon: string?,
	panel: { Color3 }?,
	step: number?, -- studs in one step of a corner
	small: boolean?, -- one step a corner instead of two
	plate: Color3?, -- a plate of this color under the title
	list: boolean?, -- the title on top, and lines of text under it
	back: string?, -- "words": the same again behind; "panel": a dark panel; left out: against a wall
}
export type Sign = {
	part: BasePart,
	says: TextLabel?, -- what the plate or the list says
	write: (text: string, color: Color3?) -> (), -- a new title
	tint: (color: Color3) -> (), -- a new color for the border, the edges and the back
}

local function frame(parent: Instance, position: UDim2, size: UDim2, color: Color3?, z: number): Frame
	local box = Instance.new("Frame")
	box.Position, box.Size = position, size
	box.BackgroundColor3 = color or INK
	box.BackgroundTransparency = if color then 0 else 1
	box.BorderSizePixel = 0
	box.ZIndex = z
	box.Parent = parent
	return box
end

-- a box `inset` pixels in from its parent's edges, its corners in steps of `block` pixels
local function stepped(parent: Instance, inset: number, block: number, corner: { number }, color: Color3, z: number): { Frame }
	local rows = {}
	for row = 1, #corner + 1 do
		local x, y = inset + (corner[row] or 0) * block, inset + (row - 1) * block
		table.insert(rows, frame(parent, UDim2.fromOffset(x, y), UDim2.new(1, -2 * x, 1, -2 * y), color, z))
	end
	return rows
end

local function words(parent: Instance, name: string, font: Font, size: number, color: Color3, z: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = false
	label.Text = ""
	label.ZIndex = z
	label.Parent = parent
	if font == Fonts.value then
		local drop = Instance.new("UIPadding") -- Teko sits a little high (Theme.Value)
		drop.PaddingTop = UDim.new(0, math.round(size * 0.11))
		drop.Parent = label
	end
	return label
end

function PixelSign.new(parent: Instance, spec: Spec): Sign
	local size, step = spec.size, spec.step or 0.2
	local corner = if spec.small then SMALL else CORNER
	local font = spec.font or Fonts.heading
	local share = if spec.list then 0.24 elseif spec.plate then 0.5 else 1 -- of the height, for the title
	local boards: { BasePart }, rims: { Frame }, titles: { { TextLabel } } = {}, {}, {}
	local color = spec.color or CREAM

	-- the board is built in rows that touch and never overlap, so nothing flickers
	local function row(wide: number, tall: number, y: number)
		table.insert(boards, Build.part(parent, { Name = spec.name .. "Board", Size = Vector3.new(wide, tall, size.Z), CFrame = spec.at * CFrame.new(0, y, 0),
			Color = spec.rim, CanCollide = false, CanQuery = false, CastShadow = false }))
	end
	row(size.X, size.Y - 2 * #corner * step, 0)
	for i, missing in corner do
		for _, s in { -1, 1 } do
			row(size.X - 2 * missing * step, step, s * (size.Y / 2 - (i - 0.5) * step))
		end
	end

	-- how wide a text is for its height
	local function across(text: string): number
		return math.max(utf8.len(text) or #text, 1) * (WIDTH[font] or 0.7)
	end
	-- how tall the title can be, in studs, and how many pixels a stud then gets
	local function fit(text: string): number
		local icon = if spec.icon and IconPicture.ready(spec.icon) then ICON + GAP else 0
		return math.min((size.X - step * 5) / (across(text) + icon), (size.Y * share - step * 3.2) * (if font == Fonts.value then 1.4 elseif spec.plate then 1.02 elseif spec.list then 1.05 else 1.2))
	end
	local sharp = math.floor(math.min(SHARPEST, LARGEST / fit(spec.title)))
	local block = step * sharp

	local part = Build.part(parent, { Name = spec.name, Size = Vector3.new(size.X, size.Y, size.Z + 0.08), CFrame = spec.at, Transparency = 1,
		CanCollide = false, CanQuery = false, CastShadow = false })
	local says: TextLabel? = nil
	local function side(normal: Enum.NormalId, full: boolean)
		local gui = Instance.new("SurfaceGui")
		gui.Face = normal
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = sharp
		gui.LightInfluence = 0
		gui.Parent = part
		stepped(gui, 0, block, corner, INK, 0)
		for _, one in stepped(gui, block * 0.4, block, corner, spec.rim, 1) do
			table.insert(rims, one)
		end
		stepped(gui, block * 1.1, block, corner, INK, 2)
		-- the panel: lighter above, darker below
		local panel = spec.panel or PixelSign.Night
		stepped(gui, block * 1.6, block, corner, panel[2], 3)
		local upper = frame(gui, UDim2.new(), UDim2.fromScale(1, if share < 1 then share + 0.03 else 0.55), nil, 4)
		upper.ClipsDescendants = true
		stepped(frame(upper, UDim2.new(), UDim2.new(1, 0, 0, size.Y * sharp), nil, 4), block * 1.6, block, corner, panel[1], 4)
		if not full then
			return
		end

		local tall = math.floor(fit(spec.title) * sharp)
		local head = frame(gui, UDim2.fromOffset(0, if share < 1 then block * 1.6 else 0), UDim2.new(1, 0, share, if share < 1 then -block * 1.2 else 0), nil, 5)
		local picture = if spec.icon then IconPicture.new(spec.icon) else nil
		if picture then
			picture.Size, picture.AnchorPoint, picture.ZIndex = UDim2.fromOffset(tall * ICON, tall * ICON), Vector2.new(0, 0.5), 6
			-- the icon and the title are centered together
			picture.Position = UDim2.new(0.5, -math.round((across(spec.title) + ICON + GAP) * tall / 2), 0.5, 0)
			picture.Parent = head
		end
		local right = if picture then math.round((ICON + GAP) * tall / 2) else 0
		local shade = words(head, "Shade", font, tall, INK, 5)
		shade.Position = UDim2.fromOffset(right, math.max(1, math.round(tall * 0.03)))
		local title = words(head, "Title", font, tall, color, 6)
		title.Position = UDim2.fromOffset(right, -math.max(1, math.round(tall * 0.03)))
		table.insert(titles, { shade, title })

		if spec.plate then
			local wide, inner = math.min(4.2 * sharp, size.X * sharp - block * 5), block * 0.45
			local bar = frame(gui, UDim2.new(0.5, -wide / 2, 0.56, -block * 0.3), UDim2.new(0, wide, 0.44, -block * 1.9), nil, 6)
			stepped(bar, 0, inner, CORNER, INK, 7)
			stepped(bar, block * 0.3, inner, CORNER, spec.plate:Lerp(Color3.new(), 0.28), 8)
			local top = frame(bar, UDim2.new(), UDim2.new(1, 0, 1, -inner), nil, 9)
			stepped(top, block * 0.3, inner, CORNER, spec.plate, 9)
			says = says or words(top, "Says", Fonts.value, LARGEST, INK, 10)
		elseif spec.list then
			local under = frame(gui, UDim2.fromScale(0, share + 0.05), UDim2.new(1, 0, 0.95 - share, -block * 2), nil, 6)
			local lines = words(under, "Says", Fonts.name, 1.6 * sharp, CREAM, 7)
			lines.Position, lines.Size = UDim2.fromScale(0.08, 0), UDim2.fromScale(0.84, 1)
			lines.TextXAlignment = Enum.TextXAlignment.Left -- the hall's statue stands before the middle
			says = says or lines
		end
	end
	side(Enum.NormalId.Back, true)
	if spec.back then
		side(Enum.NormalId.Front, spec.back == "words")
	end

	local function write(text: string, new: Color3?)
		local tall = math.min(LARGEST, math.floor(fit(text) * sharp))
		for _, pair in titles do
			for _, label in pair do
				label.Text, label.TextSize = text, tall
			end
			pair[2].TextColor3 = new or pair[2].TextColor3
		end
	end
	write(spec.title)
	return {
		part = part,
		says = says,
		write = write,
		tint = function(new: Color3)
			for _, board in boards do
				board.Color = new
			end
			for _, rim in rims do
				rim.BackgroundColor3 = new
			end
		end,
	}
end

return PixelSign
