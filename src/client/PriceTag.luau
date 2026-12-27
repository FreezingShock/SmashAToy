-- The card over a loose piece: a stepped plate rimmed in the toy's rarity, with the coins it sells for, the
-- bag space it takes and, on a pile, how many pieces are in it. The nearest few pieces wear the whole card,
-- the rest a small one with the coins only. Cards are kept and used again; client/Voxels.luau hands them out.
-- Everything is sized in shares of the billboard, so a card scales with distance without any code.
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local C = Theme.Colors
local WIDE, TALL = 2.1, 1.43 -- studs, about the room a piece keeps around itself (Config.Debris.TagRoom)
-- the card is laid out on this grid; `STEP` is the block cut from its corners
local W, H, STEP = 210, 143, 7
local TOP, SMALL_TOP = 33, 71 -- where the whole card and the small one start; the chip sits over the edge
local RED = Color3.fromRGB(255, 77, 94)
local FULL = Color3.fromRGB(70, 14, 30) -- behind the bag space when the bag is full
local EDGE = Color3.fromRGB(150, 156, 178) -- a piece nobody named a rarity for

local PriceTag = {}

type Plate = { root: Frame, flat: Frame, up: Frame, paint: (Color3) -> () }
export type Tag = {
	gui: BillboardGui, value: TextLabel, space: TextLabel,
	ink: Plate, rim: Plate, face: Plate, footer: Frame, shine: Frame,
	valueRow: Frame, spaceRow: Frame,
	chip: Plate, chipFace: Plate, stack: TextLabel, core: Plate,
	full: boolean?,
}

local spare: { Tag } = {}
local rate = 1 -- coins a raw coin of parts sells for now
local bagFull = false
local scale = 1 -- bigger on a phone

-- 0.5, 3, 12, 1,250, 12.5K, 3.2M, 88.9B
function PriceTag.short(n: number): string
	for _, step in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } } do
		local size = step[1] :: number
		if n >= size then
			return string.gsub(string.format("%.1f", n / size), "%.0$", "") .. step[2]
		end
	end
	if n >= 1e4 then
		return `{string.gsub(string.format("%.1f", n / 1e3), "%.0$", "")}K`
	elseif n < 9.95 then
		return (string.gsub(string.format("%.1f", n), "%.0$", ""))
	end
	return Ui.number(n)
end

-- returns true if it changed, so tags already up need new numbers
function PriceTag.setRate(now: number): boolean
	local changed = math.abs(now - rate) > 1e-6
	rate = now
	return changed
end

function PriceTag.setScale(now: number)
	scale = now
end

function PriceTag.rate(): number
	return rate
end

function PriceTag.setFull(now: boolean): boolean
	local changed = now ~= bagFull
	bagFull = now
	return changed
end

-- places `object` at x, y, w, h of the grid inside a parent that covers `inW` by `inH` of it
local function place(object: GuiObject, x: number, y: number, w: number, h: number, inW: number?, inH: number?)
	object.Position = UDim2.fromScale(x / (inW or W), y / (inH or H))
	object.Size = UDim2.fromScale(w / (inW or W), h / (inH or H))
end

local function block(parent: Instance, color: Color3, layer: number): Frame
	return Ui.box({ BackgroundColor3 = color, ZIndex = layer, Parent = parent }, 0)
end

-- a plate with its corners cut in one step: two crossed rectangles, laid out by `corners`
local function plate(parent: Instance, color: Color3, layer: number): Plate
	local root = Ui.clear({ ZIndex = layer, Parent = parent })
	local flat, up = block(root, color, layer), block(root, color, layer)
	local function paint(now: Color3)
		flat.BackgroundColor3, up.BackgroundColor3 = now, now
	end
	return { root = root, flat = flat, up = up, paint = paint }
end

local function words(parent: Instance, color: Color3, layer: number): TextLabel
	local label = Ui.text({ FontFace = Theme.Fonts.value, TextScaled = true, TextWrapped = false, TextColor3 = color,
		Text = "", ZIndex = layer, Parent = parent })
	local drop = label:FindFirstChild("Drop")
	if drop then
		drop:Destroy() -- that padding is in pixels, and this text is any size
	end
	Theme.outline(label, nil, 0.12)
	return label
end

-- a picture and its number, centred together. The number's box is as wide as what is written in it.
local function row(parent: Instance, icon: string, color: Color3): (Frame, TextLabel)
	local line = Ui.clear({ ZIndex = 5, Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0.025, 0), Parent = line })
	-- Fit keeps the art square whatever the box: a constraint did, but not everywhere the card is drawn
	local picture = Icons.new(icon, 40, line)
	picture.Name, picture.Size, picture.LayoutOrder, picture.ZIndex = "Picture", UDim2.fromScale(0.25, 0.96), 1, 5
	if picture:IsA("ImageLabel") then
		picture.ScaleType = Enum.ScaleType.Fit
	end
	local label = words(line, color, 5)
	label.LayoutOrder = 2
	return line, label
end

-- writes a row's number; `tall` is the row's height on the grid
local function write(label: TextLabel, text: string, tall: number)
	label.Text = text
	label.Size = UDim2.fromScale(math.min(0.68, #text * tall * 0.5 / 188), 1.3)
	local picture = (label.Parent :: Instance):FindFirstChild("Picture") :: GuiObject
	picture.Size = UDim2.fromScale(tall / 188, 0.96) -- about square, so no room is left beside it
end

local function corners(part: Plate, x: number, y: number, w: number, h: number, inW: number?, inH: number?)
	place(part.root, x, y, w, h, inW, inH)
	place(part.flat, 0, STEP, w, h - STEP * 2, w, h)
	place(part.up, STEP, 0, w - STEP * 2, h, w, h)
end

-- a small colored plate with an ink edge, for the pile's count and the Core's name
local function badge(parent: Instance, color: Color3, w: number, h: number): (Plate, Plate)
	local back = plate(parent, C.ink, 6)
	local front = plate(back.root, color, 7)
	corners(front, 4, 4, w - 8, h - 8, w, h)
	return back, front
end

local function build(): Tag
	local gui = Ui.make("BillboardGui", { Name = "PriceTag", LightInfluence = 0, Active = false, ClipsDescendants = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		MaxDistance = Config.Debris.LabelRange + 12, Size = UDim2.fromScale(WIDE, TALL), ResetOnSpawn = false }) :: BillboardGui
	-- the number's row is made first, so it is the first text on the card
	local valueRow, value = row(gui, "coin", C.gold)
	valueRow.Name, value.Name = "Coins", "Number"
	local ink = plate(gui, C.ink, 1)
	local rim = plate(gui, EDGE, 2)
	local face = plate(gui, C.window, 3)
	local shine = block(gui, C.edge, 4)
	local footer = block(gui, C.well, 4)
	local spaceRow, space = row(gui, "bag", C.text)
	spaceRow.Name, space.Name = "Space", "Number"

	local chip, chipFace = badge(gui, EDGE, 80, 46)
	chip.root.Name, rim.root.Name = "Stack", "Rim"
	local stack = words(chip.root, C.text, 8)
	stack.Name = "Number"
	place(stack, 4, -4, 72, 56, 80, 46)

	local core = badge(gui, C.gold, 96, 38)
	core.root.Name = "Core"
	local word = words(core.root, C.ink, 8)
	word.FontFace = Theme.Fonts.button
	word.Text = "CORE"
	local stroke = word:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke:Destroy()
	end
	place(word, 6, 4, 84, 30, 96, 38)
	return { gui = gui, value = value, space = space, ink = ink, rim = rim, face = face, footer = footer, shine = shine,
		valueRow = valueRow, spaceRow = spaceRow, chip = chip, chipFace = chipFace, stack = stack, core = core, full = nil }
end

type Priced = { voxels: number, value: number, size: Vector3, count: number?, core: boolean?, rarity: string? }

-- Roblox draws the nearer of two tags on top, so a Core's hangs this many studs closer to the camera
local FRONT = 2.5
local ROOM = 1.1 -- how much more than its own size a Core's tag keeps free

local function lift(piece: Priced): Vector3
	return Vector3.new(0, piece.size.Y / 2 + TALL * scale / 2 + 0.05, 0)
end

-- where a tag is on the screen, as slopes from the middle of the view, and half its size; nil behind it
local function onScreen(view: CFrame, piece: Priced, at: Vector3): (number?, number, number)
	local seen = view:PointToObjectSpace(at + lift(piece))
	local deep = -seen.Z - (if piece.core then FRONT else 0)
	if deep < 0.5 then
		return nil, 0, 0
	end
	return seen.X / deep, seen.Y / deep, 0.5 / deep
end

-- would the tag of `piece` touch the tag of `core`, as the camera sees them?
function PriceTag.touches(view: CFrame, piece: Priced, at: Vector3, core: Priced, coreAt: Vector3): boolean
	local x, y, half = onScreen(view, piece, at)
	local cx, cy, coreHalf = onScreen(view, core, coreAt)
	if not x or not cx then
		return false
	end
	local reach = half + coreHalf * ROOM
	return math.abs(x - cx) < WIDE * scale * reach and math.abs(y - cy) < TALL * scale * reach
end

-- where everything sits, for the whole card or the small one
local function arrange(tag: Tag, full: boolean)
	local top = if full then TOP else SMALL_TOP
	local x, w = if full then 0 else 14, if full then W else W - 28
	local h = H - top
	corners(tag.ink, x, top, w, h)
	corners(tag.rim, x + 4, top + 4, w - 8, h - 8)
	corners(tag.face, x + 11, top + 11, w - 22, h - 22)
	place(tag.shine, x + 18, top + 11, w - 36, 5)
	tag.footer.Visible, tag.spaceRow.Visible = full, full
	if full then
		place(tag.footer, 11, 87, W - 22, 38)
		place(tag.valueRow, 11, 43, W - 22, 44)
		place(tag.spaceRow, 11, 88, W - 22, 36)
	else
		place(tag.valueRow, x + 11, top + 12, w - 22, h - 24)
	end
	corners(tag.chip, W - 78, top - 32, 80, 46)
	corners(tag.core, 12, top - 29, 96, 38)
end

function PriceTag.set(tag: Tag, piece: Priced)
	local info = piece.rarity and Rarity.Info[piece.rarity]
	local color = if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else EDGE
	local stuck = bagFull and not piece.core -- a Core goes in however full the bag is
	if piece.core then
		color = C.gold
	end
	tag.rim.paint(if stuck then RED else color)
	tag.chipFace.paint(color:Lerp(C.ink, 0.25))
	tag.footer.BackgroundColor3 = if stuck then FULL else C.well
	write(tag.value, PriceTag.short(piece.value * rate), 44)
	write(tag.space, PriceTag.short(piece.voxels), 42)
	tag.space.TextColor3 = if stuck then RED else C.text
	local count = piece.count or 1
	tag.chip.root.Visible = count > 1
	tag.stack.Text = `x{count}`
	tag.core.root.Visible = piece.core == true
end

function PriceTag.take(parent: Instance, part: BasePart, piece: Priced): Tag
	local tag = table.remove(spare) or build()
	PriceTag.set(tag, piece)
	PriceTag.detail(tag, false)
	tag.gui.Adornee = part
	tag.gui.StudsOffsetWorldSpace = lift(piece)
	tag.gui.StudsOffset = Vector3.new(0, 0, if piece.core then FRONT else 0)
	tag.gui.Enabled = true
	if tag.gui.Parent ~= parent then
		tag.gui.Parent = parent
	end
	if Anim.reduced() then
		tag.gui.Size = UDim2.fromScale(WIDE * scale, TALL * scale)
	else
		tag.gui.Size = UDim2.fromScale(WIDE * scale * 0.3, TALL * scale * 0.3)
		Anim.tween(tag.gui, 0.24, { Size = UDim2.fromScale(WIDE * scale, TALL * scale) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	return tag
end

-- the whole card, or only the coins on a smaller one
function PriceTag.detail(tag: Tag, full: boolean)
	if tag.full == full then
		return
	end
	tag.full = full
	arrange(tag, full)
end

function PriceTag.free(tag: Tag)
	tag.gui.Enabled = false
	tag.gui.Adornee = nil
	table.insert(spare, tag)
end

return PriceTag
