-- The bag counter under the coins, on the same plate (CounterPlate.luau): the bag in the medallion,
-- the count over its room, what the parts would sell for, and a bar of ten blocks like the toy's
-- health bar. Blue while there is room, gold when nearly full, red and pulsing when full.
-- Hotbar.luau feeds it; the window it opens is Inventory.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BagPose = require(Shared:WaitForChild("Models"):WaitForChild("BagPose"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local CounterPlate = require(script.Parent.CounterPlate)
local Icons = require(script.Parent.Icons)
local PriceTag = require(script.Parent.PriceTag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BagMeter = {}

local BLOCKS = 10
local FACES = { room = Theme.Faces.cyan, near = Theme.Faces.yellow, full = Theme.Faces.red }

local bag: any = {}

-- `open` runs when it is pressed
function BagMeter.make(parent: Frame, layout: HudLayout.Layout, open: () -> ())
	local phone = layout.kind == "phone"
	local corner = layout.corner
	local width, height = corner.width, corner.bag
	local button, body = Anim.tile({ Name = "BagMeter", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -corner.right, 0, corner.top + corner.height + 8), Size = UDim2.fromOffset(width, height),
		Parent = parent }, { hover = 1.04, press = 0.96 })
	body.BackgroundTransparency = 1
	button.Activated:Connect(open)
	Tooltip.attach(button, Tips.bag, { side = "left" })

	local medal = if phone then 40 else 52
	local plate = CounterPlate.new(body, width, height, medal, FACES.room)
	local art = math.floor(medal * 0.8)
	local picture = Ui.clear({ Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(art, art), ZIndex = 4, Parent = plate.medal })

	-- the count and, right of it, what the parts would sell for. Each has its own share of the line
	-- (`split`), so large numbers shrink side by side and neither ever covers the other
	local left = plate.left + (if phone then 1 else 3)
	local right = if phone then 8 else 12
	local top, line = if phone then 4 else 6, if phone then 19 else 27
	local size = if phone then 15 else 23
	local count = Ui.text({ Name = "Count", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(width - left - right, line),
		FontFace = Theme.Fonts.value, TextSize = size, TextScaled = true, TextWrapped = false, RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = plate.body })
	Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(size), Parent = count })
	Theme.outline(count, nil, 0.14)
	local row, setWorth, worth = Amount.new(plate.body, { size = if phone then 14 else 21, outline = 0.14,
		color = C.gold, align = Enum.HorizontalAlignment.Right,
		props = { Name = "Worth", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(width - right, top),
			Size = UDim2.fromOffset(0, line) } })
	setWorth("", "coins")
	worth.AutomaticSize = Enum.AutomaticSize.None
	worth.TextScaled = true
	Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(if phone then 14 else 21), Parent = worth })

	-- ten blocks, with the share written over them
	local thick = if phone then 13 else 19
	local back = Ui.box({ Name = "Well", Position = UDim2.new(0, left, 1, -thick - (if phone then 7 else 9)),
		Size = UDim2.new(1, -left - right, 0, thick), BackgroundColor3 = C.well, Parent = plate.body }, 0)
	Ui.border(back, 2, C.ink)
	-- the white chip left behind when the bag empties
	local ghost = Ui.box({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, Parent = back }, 0)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, ZIndex = 2, Parent = back }, 0)
	local fillColor = Theme.gradient(fill, { C.text, C.text })
	for i = 1, BLOCKS - 1 do
		Ui.box({ Name = "Mark", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(i / BLOCKS, 0),
			Size = UDim2.new(0, 2, 1, 0), BackgroundColor3 = C.ink, BackgroundTransparency = 0.45, ZIndex = 3, Parent = back }, 0)
	end
	local percent = Ui.text({ Name = "Percent", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value,
		TextSize = if phone then 13 else 17, ZIndex = 4, Text = "", Parent = back })
	Theme.outline(percent, nil, 0.18)

	bag = { button = button, body = body, plate = plate, picture = picture, art = art, count = count, row = row, worth = worth,
		room = width - left - right, icon_ = math.floor((if phone then 14 else 21) * 1.3), gap = math.floor((if phone then 14 else 21) / 5), char = 0.45 * Ui.valueSize(if phone then 14 else 21),
		fill = fill, fillColor = fillColor, ghost = ghost, percent = percent, share = nil, icon = "", face = nil,
		full = false, punched = 0 }
end

local function short(n: number): string
	return PriceTag.short(math.floor(n + 1e-6))
end

-- thousands written "3.3K", for a line too full to say every digit
local function compact(n: number): string
	n = math.floor(n + 1e-6)
	if n >= 1000 and n < 1e4 then
		return `{string.gsub(string.format("%.1f", math.floor(n / 100) / 10), "%.0$", "")}K`
	end
	return short(n)
end

-- past this many characters on the line, the count goes compact
local LONG = 15

-- the line is shared by how many characters each side has, once the coin has its room. A short
-- worth takes only what it needs, and the count keeps the rest
local function split(countChars: number, worthChars: number)
	local free = bag.room - 4 - bag.icon_ - bag.gap
	local most = math.ceil(worthChars * bag.char)
	local said = math.min(most, math.floor(free * worthChars / (countChars + worthChars)))
	local side = said + bag.icon_ + bag.gap
	bag.count.Size = UDim2.fromOffset(bag.room - 4 - side, bag.count.Size.Y.Offset)
	bag.row.Size = UDim2.fromOffset(side, bag.row.Size.Y.Offset)
	bag.worth.Size = UDim2.new(0, said, 1, 0)
end

-- `heldVoxels` and `heldValue` are parts already the bag's but still flying to it
function BagMeter.draw(state: any, heldVoxels: number, heldValue: number)
	if not bag.count then
		return
	end
	local voxels = math.max(0, state.bagVoxels - heldVoxels)
	local share = if state.endless then BagPose.endless(voxels) else math.clamp(voxels / state.capacity, 0, 1)
	local full = voxels >= state.capacity
	local name = Icons.bag(state.bag)
	if name ~= bag.icon then
		bag.icon = name
		bag.picture:ClearAllChildren()
		Icons.new(name, bag.art, bag.picture)
	end
	local face = if full then FACES.full elseif share >= 0.8 and not state.endless then FACES.near else FACES.room
	if face ~= bag.face then
		bag.face = face
		bag.plate.recolor(face)
		bag.fillColor.Color = ColorSequence.new(face[2], face[1])
	end
	-- the last piece in can run past the bag's size; the counter stops at it
	local held = math.min(voxels, state.capacity)
	local worthSaid = short(math.max(0, state.bagValue - heldValue * (state.sellRate or 1)))
	local write = short
	local function length(): number
		return if state.endless then #write(voxels) else #write(held) + 1 + #write(state.capacity)
	end
	if length() + #worthSaid > LONG then
		write = compact
	end
	bag.count.Text = if state.endless then write(voxels) else `{write(held)}<font color="#C6BCF5">/{write(state.capacity)}</font>`
	bag.worth.Text = worthSaid
	split(length(), #worthSaid)
	bag.fill.Visible = share > 0

	bag.percent.Text = if full then "FULL!" elseif state.endless then "NO LIMIT" else `{math.floor(share * 100 + 1e-6)}%`
	local before = bag.share
	bag.share = share
	local size = UDim2.fromScale(share, 1)
	if before == nil or Anim.reduced() then
		bag.fill.Size, bag.ghost.Size = size, size
	elseif share < before then
		bag.fill.Size = size
		Anim.tween(bag.ghost, 0.6, { Size = size }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		Anim.punch(bag.body, 1.08)
		bag.plate.glint()
	elseif share > before then
		Anim.tween(bag.fill, 0.2, { Size = size })
		bag.ghost.Size = size
		if os.clock() - bag.punched > 0.3 then
			bag.punched = os.clock()
			Anim.punch(bag.picture, 1.22)
		end
	end
	if full ~= bag.full then
		bag.full = full
		if full then
			Anim.breathe(bag.picture, 1.14)
			Anim.punch(bag.body, 1.12)
			bag.plate.glint()
		else
			Anim.stop(bag.picture)
		end
	end
end

-- it takes a hit from something that slid into it
function BagMeter.bump()
	if bag.body then
		Anim.punch(bag.body, 1.07)
		bag.plate.glint()
	end
end

-- it stays away until there is something in it (shared/Stages)
function BagMeter.show(on: boolean)
	local button = bag.button
	if button and button.Parent then
		if on and not button.Visible then
			Anim.slide(button, Vector2.new(320, 0))
		end
		button.Visible = on
	end
end

function BagMeter.arrive()
	if bag.button and bag.button.Parent then
		Anim.slide(bag.button, Vector2.new(320, 0))
	end
end

return BagMeter
