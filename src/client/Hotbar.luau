-- The bottom of the HUD: the bag meter and the tool slots in one tray, the tool's name over it
-- and the hint over that. Where it goes and how big it is comes from shared/HudLayout; the
-- window behind the bag meter is Inventory.luau. It only draws what Hud gives it.
--   keys     1 to 9 and 0 pick the first ten tools
--   gamepad  L1 and R1 step through every tool
--   touch    tap a slot; swipe or use the arrows when there are more than fit
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Hotbar = {}

local KEYS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" }
local SMALLEST = { desktop = 44, tablet = 52, phone = 44 } -- a slot never shrinks past this; the row scrolls
local BAG_WIDTH = { desktop = 170, tablet = 184, phone = 118 }

export type Actions = {
	use: (string) -> (), -- put a tool in hand
	openBag: () -> (),
}

local actions: Actions
local layout: any
local holder: Frame? = nil

local state: any = nil
local equipped: any = nil
local coolUntil: { [string]: number } = {}
local coolTotal: { [string]: number } = {}
local hintText, hintShown = "", false

-- the parts of the current build
local group: Frame
local row: ScrollingFrame
local slots: { [string]: any } = {}
local owned = "" -- the tools the row was built for
local step, viewWidth, overflow = 0, 0, false
local drawnTool = ""
local nameChip: Frame, nameText: TextLabel
local hint: TextLabel
local arrows: { TextButton } = {}
local padChips: { Frame } = {}
local bag: any = {}

local function mine(): { any }
	local list = {}
	for _, tool in Tools.List do
		if tool.cost == 0 or (state and state.tools[tool.id]) then
			table.insert(list, tool)
		end
	end
	return list
end

local function use(id: string)
	actions.use(id)
end

local function onPad(): boolean
	local ok, kind = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	return ok and kind ~= nil and string.find(kind.Name, "Gamepad") ~= nil
end

-- the bag meter --------------------------------------------------------------

local function buildBag(parent: Frame, width: number, height: number)
	local phone = layout.kind == "phone"
	local button, body = Anim.tile({ Name = "BagMeter", Position = UDim2.fromOffset(6, 4),
		Size = UDim2.fromOffset(width, height - 8), Parent = parent }, { hover = 1.04, press = 0.96 })
	body.BackgroundColor3 = C.card
	body.BackgroundTransparency = 0
	Ui.round(9, body)
	local setRim = Ui.rim(body, C.blue)
	button.Activated:Connect(function()
		actions.openBag()
	end)

	local inner = height - 8
	local art = if phone then 26 else 38
	local picture = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(art, art),
		Position = UDim2.fromOffset(art / 2 + 6, (inner - 10) / 2), Parent = body })
	local left = art + 10
	local count = Ui.text({ Position = UDim2.fromOffset(left, if phone then 6 else 10),
		Size = UDim2.new(1, -left - 4, 0, if phone then 16 else 22), FontFace = Theme.Fonts.button,
		TextSize = if phone then 13 else 19, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "", Parent = body })
	Theme.outline(count, nil, 0.12)
	local coin = if phone then 13 else 20
	local worthTop = if phone then 23 else 34
	Icons.new("coin", coin, body).Position = UDim2.fromOffset(left, worthTop)
	local worth = Ui.text({ Position = UDim2.fromOffset(left + coin + 3, worthTop),
		Size = UDim2.new(1, -left - coin - 7, 0, coin), FontFace = Theme.Fonts.button,
		TextSize = if phone then 13 else 18, TextColor3 = C.gold, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = body })
	Theme.outline(worth, nil, 0.12)

	local thick = if phone then 5 else 8
	local back = Ui.box({ Position = UDim2.new(0, 9, 1, -thick - 7), Size = UDim2.new(1, -18, 0, thick),
		BackgroundColor3 = C.well, Parent = body }, 4)
	Ui.border(back, 2)
	-- the white chip left behind when the bag empties
	local ghost = Ui.box({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, Parent = back }, 4)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), ZIndex = 2, Parent = back }, 4)

	bag = { body = body, setRim = setRim, picture = picture, art = art, count = count, worth = worth,
		fill = fill, ghost = ghost, share = nil, icon = "", full = false, punched = 0 }
end

local function drawBag()
	if not state or not bag.count then
		return
	end
	local share = math.clamp(state.bagVoxels / state.capacity, 0, 1)
	local full = state.bagVoxels >= state.capacity
	local name = `bag_{state.bag}`
	if not Icons.ready(name) then
		name = "bag"
	end
	if name ~= bag.icon then
		bag.icon = name
		for _, child in bag.picture:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		Icons.new(name, bag.art, bag.picture)
	end
	bag.count.Text = `{math.floor(state.bagVoxels + 1e-6)}/{state.capacity}`
	bag.count.TextColor3 = if full then C.red else C.text
	bag.worth.Text = Ui.number(math.floor(state.bagValue))
	local color = if full then C.red elseif share >= 0.8 then C.gold else C.blue
	bag.fill.BackgroundColor3 = color
	bag.fill.Visible = share > 0
	bag.setRim(color)

	local before = bag.share
	bag.share = share
	local size = UDim2.fromScale(share, 1)
	if before == nil or Anim.reduced() then
		bag.fill.Size, bag.ghost.Size = size, size
	elseif share < before then
		bag.fill.Size = size
		Anim.tween(bag.ghost, 0.6, { Size = size }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		Anim.punch(bag.body, 1.08)
	elseif share > before then
		Anim.tween(bag.fill, 0.2, { Size = size })
		bag.ghost.Size = size
		if os.clock() - bag.punched > 0.3 then
			bag.punched = os.clock()
			Anim.punch(bag.picture, 1.18)
		end
	end
	if full ~= bag.full then
		bag.full = full
		if full then
			Anim.breathe(bag.picture, 1.14)
		else
			Anim.stop(bag.picture)
		end
	end
end

-- the tool slots ---------------------------------------------------------------

local function drawName()
	if not nameChip then
		return
	end
	nameChip.Visible = equipped ~= nil
	if equipped then
		local left = (coolUntil[equipped.id] or 0) - os.clock()
		nameText.Text = if left > 0 then `{equipped.name}  •  {math.ceil(left)}s` else equipped.name
		nameText.TextColor3 = if left > 0 then C.muted else C.cream
	end
end

local function drawCooldowns()
	local now = os.clock()
	for id, slot in slots do
		local left = (coolUntil[id] or 0) - now
		if slot.cool.Visible and left <= 0 then
			Anim.punch(slot.face, 1.2) -- recharged
		end
		slot.cool.Visible = left > 0
		if left > 0 then
			slot.shade.Size = UDim2.fromScale(1, math.clamp(left / (coolTotal[id] or left), 0, 1))
			slot.seconds.Text = tostring(math.ceil(left))
		end
	end
end

local function scrollTo(x: number)
	local most = math.max(0, row.CanvasSize.X.Offset - viewWidth)
	row.CanvasPosition = Vector2.new(math.clamp(x, 0, most), 0)
end

local function drawHeld()
	local now = if equipped then equipped.id else ""
	for id, slot in slots do
		local on = id == now
		if on ~= slot.on then
			slot.on = on
			slot.setRim(if on then C.gold else C.edge)
			slot.face.BackgroundColor3 = if on then C.card else C.window
			-- the tool in hand stands a little proud of the tray
			local goal = UDim2.new(0.5, 0, 0.5, if on then -6 else 0)
			if Anim.reduced() then
				slot.face.Position = goal
			else
				Anim.tween(slot.face, 0.18, { Position = goal }, Enum.EasingStyle.Back)
			end
		end
	end
	if now ~= drawnTool then
		drawnTool = now
		local picked = slots[now]
		if picked then
			Anim.punch(picked.face, 1.2)
			Anim.punch(nameChip, 1.12)
			if overflow then
				scrollTo((picked.order - 0.5) * step - viewWidth / 2)
			end
		end
	end
	drawName()
end

-- how big the slots are and how wide the tray is, for this many tools
local function measure(count: number): (number, number, number, boolean)
	local bar = layout.bar
	local gap = if count > 8 then math.max(4, bar.gap - 2) else bar.gap
	local room = bar.maxWidth - BAG_WIDTH[layout.kind] - 6 - 12 - 6
	local fit = math.floor((room - gap * (count - 1)) / count)
	local size = math.min(bar.slot, math.max(SMALLEST[layout.kind], fit))
	local width = count * (size + gap) - gap
	if width <= room then
		return size, gap, width, false
	end
	return size, gap, room - 40, true -- 20 at each end for the arrows
end

local function build()
	if not holder then
		return
	end
	if group then
		group:Destroy()
	end
	table.clear(slots)
	table.clear(arrows)
	table.clear(padChips)
	drawnTool = ""

	local list = mine()
	local ids = {}
	for _, tool in list do
		table.insert(ids, tool.id)
	end
	owned = table.concat(ids, ",")

	local bar = layout.bar
	local size, gap, width, over = measure(math.max(1, #list))
	local bagWidth = BAG_WIDTH[layout.kind]
	local ends = if over then 20 else 0
	step, viewWidth, overflow = size + gap, width, over
	local total = 6 + bagWidth + 6 + ends * 2 + width + 6

	group = Ui.box({ Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -bar.bottom),
		Size = UDim2.fromOffset(total, bar.height), BackgroundColor3 = C.window, BackgroundTransparency = 0.15,
		Parent = holder }, 9)
	Ui.rim(group, C.edge)
	buildBag(group, bagWidth, bar.height)

	local from = 6 + bagWidth + 6 + ends
	-- taller than the tray, so a raised slot and its rim are not cut off
	row = Ui.make("ScrollingFrame", { Name = "Slots", Position = UDim2.fromOffset(from - 4, -12),
		Size = UDim2.fromOffset(width + 8, bar.height + 18), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 0, CanvasSize = UDim2.fromOffset(#list * step - gap + 8, 0),
		ScrollingDirection = Enum.ScrollingDirection.X, Parent = group })

	for i, tool in list do
		local button, body = Anim.tile({ Name = "Slot_" .. tool.id, Size = UDim2.fromOffset(size, size),
			Position = UDim2.fromOffset(4 + (i - 1) * step, 12 + math.floor((bar.height - size) / 2)),
			Parent = row }, { hover = 1.1, press = 0.9, lift = 3 })
		body.BackgroundTransparency = 1
		local face = Ui.box({ Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Parent = body }, 9)
		local setRim = Ui.rim(face, C.edge)
		local icon = Icons.new(tool.id, math.floor(size * 0.8), face)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.52)

		local cool = Ui.clear({ Name = "Cooldown", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3, Parent = face })
		local shade = Ui.box({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.dark, BackgroundTransparency = 0.3, Parent = cool }, 9)
		local seconds = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button,
			TextSize = math.floor(size * 0.42), ZIndex = 4, Text = "", Parent = cool })
		Theme.outline(seconds, nil, 0.12)

		if layout.kind == "desktop" and i <= #KEYS then
			local tag = Ui.box({ Name = "Key", Position = UDim2.fromOffset(-2, -2), Size = UDim2.fromOffset(15, 15),
				BackgroundColor3 = C.ink, ZIndex = 5, Parent = face }, 3)
			Ui.text({ Position = UDim2.fromOffset(0, 1), Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button,
				TextSize = 12, TextColor3 = C.soft, ZIndex = 6, Text = tostring(i % 10), Parent = tag })
		end

		slots[tool.id] = { face = face, setRim = setRim, cool = cool, shade = shade, seconds = seconds, order = i, on = false }
		button.Activated:Connect(function()
			use(tool.id)
		end)
	end

	if over then
		for i, way in { -1, 1 } do
			local arrow = Ui.make("TextButton", { Name = if way < 0 then "Back" else "More",
				Position = UDim2.fromOffset(if way < 0 then from - 22 else from + width + 2, 8),
				Size = UDim2.new(0, 20, 1, -16), BackgroundColor3 = C.card, BorderSizePixel = 0, AutoButtonColor = false,
				FontFace = Theme.Fonts.button, TextSize = 24, TextColor3 = C.gold,
				Text = if way < 0 then "<" else ">", Parent = group })
			Ui.round(5, arrow)
			Anim.button(arrow, nil, { hover = 1.12, press = 0.88 })
			arrow.Activated:Connect(function()
				scrollTo(row.CanvasPosition.X + way * math.max(step, viewWidth - step))
			end)
			arrows[i] = arrow
		end
	end

	-- which shoulder buttons step through the tools, shown once a gamepad is used
	for i, text in { "L1", "R1" } do
		local chip = Ui.box({ Name = "Pad" .. text, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, if i == 1 then from else from + width, 0, 0), Size = UDim2.fromOffset(30, 18),
			BackgroundColor3 = C.ink, Visible = false, ZIndex = 6, Parent = group }, 6)
		Ui.border(chip, 2, C.gold)
		Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = 13, ZIndex = 7, Text = text,
			Parent = chip })
		padChips[i] = chip
	end

	drawBag()
	drawHeld()
	drawCooldowns()
end

-- public ------------------------------------------------------------------------

function Hotbar.init(given: Actions)
	actions = given
end

-- makes the tray, name and hint inside `parent` for this HudLayout
function Hotbar.make(parent: Frame, given: any)
	layout = given
	holder = Ui.clear({ Name = "Bottom", Size = UDim2.fromScale(1, 1), Parent = parent })
	group, nameChip = nil :: any, nil :: any

	local phone = layout.kind == "phone"
	local made = holder :: Frame
	nameChip = Ui.box({ Name = "ToolName", AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -layout.toolName.bottom),
		Size = UDim2.fromOffset(0, layout.toolName.height), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.window, Visible = false, Parent = made }, 7)
	Ui.border(nameChip, 2, C.gold)
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = nameChip })
	nameText = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
		TextSize = if phone then 12 else 17, Text = "", Parent = nameChip })
	hint = Ui.text({ Name = "Hint", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -layout.hint.bottom),
		Size = UDim2.fromOffset(layout.hint.width, layout.hint.height), FontFace = Theme.Fonts.body,
		TextSize = if phone then 14 else 20, Text = hintText, Visible = hintShown, Parent = made })
	Theme.outline(hint, nil, 0.16)
	build()
end

-- the window changed shape
function Hotbar.fit(given: any)
	local same = layout and layout.kind == given.kind and layout.bar.maxWidth == given.bar.maxWidth
	layout = given
	if not same and holder and holder.Parent then
		local parent = holder.Parent :: Frame
		holder:Destroy()
		Hotbar.make(parent, given)
	end
end

function Hotbar.setState(s: any)
	state = s
	if not holder then
		return
	end
	local ids = {}
	for _, tool in mine() do
		table.insert(ids, tool.id)
	end
	if table.concat(ids, ",") ~= owned then
		build()
	else
		drawBag()
	end
end

function Hotbar.setTool(tool: any)
	equipped = tool
	drawHeld()
end

function Hotbar.setCooldown(id: string, seconds: number)
	coolUntil[id] = os.clock() + seconds
	coolTotal[id] = seconds
	drawCooldowns()
	drawName()
end

function Hotbar.setHint(text: string, shown: boolean)
	if hint and shown and text ~= hintText and text ~= "" then
		Anim.slide(hint, Vector2.new(0, 16))
	end
	hintText, hintShown = text, shown
	if hint then
		hint.Text = text
		hint.Visible = shown
	end
end

-- every frame: cooldowns, the gamepad badges and which arrows lead anywhere
function Hotbar.update()
	if not group then
		return
	end
	drawCooldowns()
	drawName()
	local pad = onPad()
	for _, chip in padChips do
		chip.Visible = pad
	end
	if #arrows == 2 then
		local x = row.CanvasPosition.X
		arrows[1].TextTransparency = if x > 1 then 0 else 0.7
		arrows[2].TextTransparency = if x < row.CanvasSize.X.Offset - viewWidth - 9 then 0 else 0.7
	end
end

-- number keys and shoulder buttons; true when the key picked a tool
function Hotbar.key(key: Enum.KeyCode): boolean
	local list = mine()
	local number = table.find(KEYS, key.Name)
	if number then
		if list[number] then
			use(list[number].id)
			return true
		end
		return false
	end
	local way = if key.Name == "ButtonR1" then 1 elseif key.Name == "ButtonL1" then -1 else 0
	if way == 0 or #list == 0 then
		return false
	end
	local at = if way > 0 then 0 else 1
	for i, tool in list do
		if equipped and equipped.id == tool.id then
			at = i
		end
	end
	use(list[(at - 1 + way) % #list + 1].id)
	return true
end

function Hotbar.arrive()
	if group then
		Anim.slide(group, Vector2.new(0, 110))
	end
end

return Hotbar
