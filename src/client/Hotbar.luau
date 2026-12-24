-- The bag meter under the coins, and the tool slots in a tray along the bottom. Where it goes and
-- how big it is comes from shared/HudLayout; the window behind the bag meter is Inventory.luau. It
-- only draws what Hud gives it.
-- The tray shows ten slots at a time. More tools than that make more pages, with an arrow at each
-- end. A gold plate under the slot in hand walks to the next one through every slot in between,
-- and a name tag on the tray's edge names the tool in hand. A slot's tooltip tells about its own.
--   keys     1 to 9 and 0 pick a slot on the page shown; Q and E (or - and =) turn the page
--   gamepad  L1 and R1 step through every tool; D-pad left and right turn the page
--   touch    tap a slot; swipe the tray or tap the arrows to turn the page
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Gloves = require(Shared:WaitForChild("Models"):WaitForChild("Gloves"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local WorkerJobs = require(Shared:WaitForChild("WorkerJobs"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Hotbar = {}

local KEYS = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" }
local PAGE = #KEYS
local SWIPE = 40 -- pixels a finger moves to turn the page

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

-- the parts of the current build
local group: Frame
local clip: Frame
local slots: { [string]: any } = {}
local pages: { Frame } = {}
local owned = "" -- the tools the tray was built for
local step, size, total, from = 0, 0, 0, 0
local page = 1
local turns, walks = 0, 0 -- newest page turn and newest walk win
local drawnTool = ""
local selector: Frame? = nil
local selected: { page: number, at: number }? = nil -- where the gold plate stands
local tag: any = {}
local arrows: { TextButton } = {}
local dots: { Frame } = {}
local padChips: { Frame } = {}
local turnCaps: { any } = {} -- the Q and E on the arrows
local bag: any = {}

local function mine(): { any }
	local list = {}
	local bare = nil
	for _, tool in Tools.List do
		if tool.bare then
			bare = tool
		elseif state and WorkerJobs.lent(state, tool.id) then
			continue -- a worker is swinging it
		elseif tool.cost == 0 or (state and state.tools[tool.id]) then
			table.insert(list, tool)
		end
	end
	-- the hammer is slot 1; the fists take slot 2 once the player has won a toy of their own
	if bare and state and state.won and next(state.won) then
		table.insert(list, 2, bare)
	end
	return list
end

-- picking the weapon already in hand puts it away, which leaves the fists
local function use(id: string)
	actions.use(if equipped and equipped.id == id then "fists" else id)
end

local function onPad(): boolean
	local ok, kind = pcall(function()
		return UserInputService:GetLastInputType()
	end)
	return ok and kind ~= nil and string.find(kind.Name, "Gamepad") ~= nil
end

-- the bag meter --------------------------------------------------------------

local function buildBag(parent: Frame)
	local phone = layout.kind == "phone"
	local corner = layout.corner
	local width, height = corner.width, corner.bag
	local button, body = Anim.tile({ Name = "BagMeter", AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -corner.right, 0, corner.top + corner.height + 8), Size = UDim2.fromOffset(width, height),
		Parent = parent }, { hover = 1.04, press = 0.96 })
	body.BackgroundColor3 = C.window
	body.BackgroundTransparency = 0
	Ui.round(9, body)
	local setRim = Ui.rim(body, C.blue)
	button.Activated:Connect(function()
		actions.openBag()
	end)
	Tooltip.attach(button, Tips.bag, { side = "left" })

	-- the picture on the left; beside it the count and what it is worth, over a thick bar with its share in it
	local art = if phone then 28 else 42
	local picture = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(art, art),
		Position = UDim2.new(0, art / 2 + 5, 0.5, 0), Parent = body })
	local left = art + 10
	local lineTop, line = if phone then 3 else 5, if phone then 19 else 26
	local count = Ui.text({ Name = "Count", Position = UDim2.fromOffset(left, lineTop),
		Size = UDim2.new(1, -left - 6, 0, line), FontFace = Theme.Fonts.value,
		TextSize = if phone then 15 else 21, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "", Parent = body })
	Theme.outline(count, nil, 0.14)
	local _, setWorth, worth = Amount.new(body, { size = if phone then 15 else 21, outline = 0.14,
		color = C.gold, align = Enum.HorizontalAlignment.Right,
		props = { Name = "Worth", Position = UDim2.fromOffset(left, lineTop), Size = UDim2.new(1, -left - 8, 0, line) } })
	setWorth("", "coins")

	local thick = if phone then 14 else 20
	local back = Ui.box({ Position = UDim2.new(0, left, 1, -thick - (if phone then 5 else 7)),
		Size = UDim2.new(1, -left - 8, 0, thick), BackgroundColor3 = C.well, Parent = body }, 4)
	Ui.border(back, 2)
	-- the white chip left behind when the bag empties
	local ghost = Ui.box({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.text, Parent = back }, 4)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), ZIndex = 2, Parent = back }, 4)
	local percent = Ui.text({ Name = "Percent", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value,
		TextSize = if phone then 13 else 18, ZIndex = 3, Text = "", Parent = back })
	Theme.outline(percent, nil, 0.18)

	bag = { body = body, setRim = setRim, picture = picture, art = art, count = count, worth = worth,
		fill = fill, ghost = ghost, percent = percent, share = nil, icon = "", full = false, punched = 0 }
end

local heldVoxels, heldValue = 0, 0 -- parts already the bag's but still flying to it

local function drawBag()
	if not state or not bag.count then
		return
	end
	local voxels = math.max(0, state.bagVoxels - heldVoxels)
	local share = math.clamp(voxels / state.capacity, 0, 1)
	local full = voxels >= state.capacity
	local name = Icons.bag(state.bag)
	if name ~= bag.icon then
		bag.icon = name
		for _, child in bag.picture:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		Icons.new(name, bag.art, bag.picture)
	end
	bag.count.Text = `{math.floor(voxels + 1e-6)}/{state.capacity}`
	bag.count.TextColor3 = if full then C.red else C.text
	bag.worth.Text = Ui.number(math.floor(math.max(0, state.bagValue - heldValue * (state.sellRate or 1)) + 1e-6))
	local color = if full then C.red elseif share >= 0.8 then C.gold else C.blue
	bag.fill.BackgroundColor3 = color
	bag.fill.Visible = share > 0
	bag.setRim(color)

	bag.percent.Text = if full then "FULL" else `{math.floor(share * 100 + 1e-6)}%`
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

-- Holds back parts that are still in the air, so the meter ticks up as they land. `now` redraws at
-- once; without it the server's next state does, which already counts them.
function Hotbar.hold(voxels: number, value: number, now: boolean?)
	heldVoxels, heldValue = voxels, value
	if now then
		drawBag()
	end
end

-- the meter takes a hit from something that slid into it
function Hotbar.bump()
	if bag.body then
		Anim.punch(bag.body, 1.07)
	end
end

-- the tool slots ---------------------------------------------------------------

local function find(id: string?): any
	for _, tool in mine() do
		if tool.id == id then
			return tool
		end
	end
	return nil
end

-- the tag on the tray's edge: the tool in hand
local function drawTag()
	if not tag.root then
		return
	end
	local tool = equipped
	tag.root.Visible = tool ~= nil
	if not tool then
		tag.id = nil
		return
	end
	local left = (coolUntil[tool.id] or 0) - os.clock()
	local detail = if left > 0 then `{math.ceil(left)}s` elseif layout.kind == "phone" then "" elseif state then `Damage {Ui.number(Rules.shownDamage(Economy, state, tool))}` else ""
	-- the fists go by their gloves
	local name = if tool.bare and state then Gloves.name(Tiers.of(Rules.toolLevel(state, tool.id), #Economy.Weapon.cost)) else tool.name
	tag.name.Text = name
	tag.name.TextColor3 = if left > 0 then C.muted else C.cream
	tag.detail.Text = detail
	tag.detail.Visible = detail ~= ""
	tag.fist.Visible = string.match(detail, "^Damage") ~= nil
	if tag.id == tool.id then
		return
	end
	local first = tag.id == nil
	tag.id = tool.id

	-- it stands over its slot, without hanging off either end of the tray
	local slot = slots[tool.id]
	local x = 0
	if slot and slot.page == page then
		x = from + (slot.at - 1) * step + size / 2 - total / 2
	end
	local wide = (#name + #detail) * tag.text * 0.55 + layout.toolName.height * 2 + 8
	local most = math.max(0, (total - wide) / 2)
	local goal = UDim2.new(0.5, math.clamp(x, -most, most), 1, tag.bottom)
	if first or Anim.reduced() then
		tag.root.Position = goal
	else
		Anim.tween(tag.root, 0.16, { Position = goal }, Enum.EasingStyle.Quart)
	end
	Anim.punch(tag.root, 1.1)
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

local function paint(slot: any)
	slot.setRim(if slot.on then C.gold elseif slot.hover then C.cream else C.edge)
	slot.face.BackgroundColor3 = if slot.on then C.card else C.window
end

-- the tool in hand stands a little proud of the tray
local function lift(slot: any, on: boolean)
	slot.on = on
	paint(slot)
	local goal = UDim2.new(0.5, 0, 0.5, if on then -6 else 0)
	if Anim.reduced() then
		slot.face.Position = goal
	else
		Anim.tween(slot.face, 0.18, { Position = goal }, Enum.EasingStyle.Back)
	end
	if on then
		Anim.punch(slot.face, 1.2)
	end
end

local function plateAt(at: number): UDim2
	local bar = layout.bar
	return UDim2.fromOffset(6 + (at - 1) * step - 4, 16 + math.floor((bar.height - size) / 2) - 10)
end

local function updateArrows()
	for p, dot in dots do
		dot.BackgroundColor3 = if p == page then C.gold else C.edge
		dot.Size = UDim2.fromOffset(if p == page then 14 else 6, 6)
	end
end

-- slides page `to` in from the side `way` points at
local function turn(to: number, way: number)
	if to == page or not pages[to] then
		return
	end
	turns += 1
	local latest = turns
	local out, new = pages[page], pages[to]
	local far = new.Size.X.Offset
	page = to
	for p, frame in pages do
		if frame ~= out and frame ~= new then
			frame.Visible = false
		end
	end
	new.Visible = true
	if Anim.reduced() then
		out.Visible = false
		new.Position = UDim2.new()
	else
		new.Position = UDim2.fromOffset(way * far, 0)
		Anim.tween(new, 0.24, { Position = UDim2.new() }, Enum.EasingStyle.Quart)
		Anim.tween(out, 0.24, { Position = UDim2.fromOffset(-way * far, 0) }, Enum.EasingStyle.Quart)
		task.delay(0.25, function()
			if turns == latest then
				out.Visible = false
			end
		end)
	end
	-- a gamepad's selection only lands on the page in view
	for _, slot in slots do
		slot.button.Selectable = slot.page == page
	end
	tag.id = nil
	updateArrows()
	drawTag()
end

-- the next page round, from either end
local function shift(way: number)
	if #pages > 1 then
		turn((page - 1 + way) % #pages + 1, way)
	end
end

-- moves the gold plate to the tool in hand, through every slot on the way, and raises it there
local function drawHeld()
	local now = if equipped then equipped.id else ""
	if now == drawnTool then
		drawTag()
		return
	end
	local before = slots[drawnTool]
	drawnTool = now
	walks += 1
	local walk = walks
	for _, slot in slots do
		if slot.on then
			lift(slot, false)
		end
	end
	local target = slots[now]
	local plate = selector
	if not target or not plate then
		if plate then
			plate.Visible = false
		end
		selected = nil
		drawTag()
		return
	end

	-- where the walk starts: from the slot last stood on, or the edge the new page came in by
	local start = if selected then selected.at else target.at
	if target.page ~= page then
		local way = if not before or target.order > before.order then 1 else -1
		turn(target.page, way)
		start = if way > 0 then 1 else math.min(PAGE, #mine() - (page - 1) * PAGE)
	elseif selected and selected.page ~= page then
		start = target.at
	end
	selected = { page = target.page, at = target.at }
	plate.Parent = pages[target.page]
	plate.Visible = true
	drawTag()

	local far = math.abs(target.at - start)
	if Anim.reduced() or far == 0 then
		plate.Position = plateAt(target.at)
		lift(target, true)
		return
	end
	local way = if target.at > start then 1 else -1
	local pace = math.min(0.05, 0.3 / far)
	plate.Position = plateAt(start)
	for i = 1, far do
		local at = start + way * i
		task.delay((i - 1) * pace, function()
			if walks ~= walk then
				return
			end
			Anim.tween(plate, pace, { Position = plateAt(at) }, Enum.EasingStyle.Linear)
			if i == far then
				task.delay(pace, function()
					if walks == walk then
						lift(target, true)
					end
				end)
			else
				for _, slot in slots do
					if slot.page == page and slot.at == at then
						-- lit and bumped as the plate goes by
						Anim.punch(slot.face, 1.14)
						slot.setRim(C.gold)
						task.delay(pace * 2, paint, slot)
					end
				end
			end
		end)
	end
end

-- how big the slots are, for this many in view
local function measure(count: number, paged: boolean): (number, number, number, number)
	local bar = layout.bar
	local gap = if count > 8 then math.max(4, bar.gap - 2) else bar.gap
	local arrow = if not paged then 0 elseif layout.kind == "phone" then 22 else 28
	local room = bar.maxWidth - 12 - (if paged then (arrow + 4) * 2 else 0)
	local fit = math.floor((room - gap * (count - 1)) / count)
	-- a small phone draws them a little bigger, so a slot and its half of each gap make a thumb's width
	local slot = math.min(math.max(bar.slot, HudLayout.reach(layout) - gap), fit)
	return slot, gap, count * (slot + gap) - gap, arrow
end

-- a finger that travels sideways over the tray turns the page
local swipeFrom: number? = nil
local function swipes(button: GuiObject)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			swipeFrom = input.Position.X
		end
	end)
end

local function addSlot(tool: any, order: number, at: number, parent: Frame, on: number)
	local bar = layout.bar
	local button, body = Anim.tile({ Name = "Slot_" .. tool.id, Size = UDim2.fromOffset(size, size),
		Position = UDim2.fromOffset(6 + (at - 1) * step, 16 + math.floor((bar.height - size) / 2)), ZIndex = 2,
		Selectable = on == page, Parent = parent }, { hover = 1.12, press = 0.88, lift = 4, onHover = function(over)
			local slot = slots[tool.id]
			if not slot then
				return
			end
			slot.hover = over
			paint(slot)
			if over then
				Anim.sway(slot.icon, 9, 0.7)
			else
				Anim.stop(slot.icon)
			end
		end })
	-- sideways only as far as the next slot's own
	local reach = HudLayout.reach(layout)
	Ui.reach(button, body, math.min(reach, step), reach)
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
	local seconds = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value,
		TextSize = math.floor(size * 0.42), ZIndex = 4, Text = "", Parent = cool })
	Theme.outline(seconds, nil, 0.12)

	if layout.kind == "desktop" then
		-- a real keycap: it clicks down with the key
		local cap = KeyCap.new({ parent = face, text = tostring(at % 10), size = 19,
			position = UDim2.fromOffset(-4, -5), zIndex = 5, accent = Theme.Faces.violet[3] })
		cap.bind({ Enum.KeyCode[KEYS[at]] })
	end

	slots[tool.id] = { button = button, face = face, icon = icon, setRim = setRim, cool = cool, shade = shade,
		seconds = seconds, order = order, page = on, at = at, on = false, hover = false }
	swipes(button)
	button.Activated:Connect(function()
		use(tool.id)
	end)
	Tooltip.attach(button, function()
		return Tips.weapon(tool.id, if layout.kind == "desktop" then tostring(at % 10) else nil, equipped ~= nil and equipped.id == tool.id)
	end, { side = "top" })
end

local function build()
	if not holder then
		return
	end
	if group then
		group:Destroy()
	end
	table.clear(slots)
	table.clear(pages)
	table.clear(arrows)
	table.clear(dots)
	table.clear(padChips)
	table.clear(turnCaps)
	drawnTool, selected, tag.id = "", nil, nil
	walks += 1
	turns += 1

	local list = mine()
	local ids = {}
	for _, tool in list do
		table.insert(ids, tool.id)
	end
	owned = table.concat(ids, ",")

	local bar = layout.bar
	local count = math.clamp(#list, 1, PAGE)
	local many = math.max(1, math.ceil(#list / PAGE))
	local slot, gap, width, arrow = measure(count, many > 1)
	size, step = slot, slot + gap
	from = 6 + (if many > 1 then arrow + 4 else 0)
	total = from * 2 + width

	-- the page with the tool in hand
	page = math.clamp(page, 1, many)
	for i, tool in list do
		if equipped and equipped.id == tool.id then
			page = math.ceil(i / PAGE)
		end
	end

	group = Ui.box({ Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -bar.bottom),
		Size = UDim2.fromOffset(total, bar.height), BackgroundColor3 = C.window, BackgroundTransparency = 0.15,
		Active = true, Parent = holder }, 9)
	Ui.rim(group, C.edge)
	swipes(group)

	-- taller than the tray, so a raised slot and its rim are not cut off; pages slide inside it
	clip = Ui.clear({ Name = "Slots", ClipsDescendants = true, Position = UDim2.fromOffset(from - 6, -16),
		Size = UDim2.fromOffset(width + 12, bar.height + 22), ZIndex = 2, Parent = group })
	for p = 1, many do
		pages[p] = Ui.clear({ Name = "Page" .. p, Size = UDim2.fromOffset(width + 40, bar.height + 22), Visible = p == page,
			Parent = clip })
	end

	-- the gold plate under the tool in hand, a little bigger than its slot
	selector = Ui.box({ Name = "Selector", Size = UDim2.fromOffset(size + 8, size + 8), BackgroundColor3 = C.gold,
		Visible = false, ZIndex = 1, Parent = pages[page] }, 10)
	Theme.glow(selector :: Frame, C.gold, 12)

	for i, tool in list do
		local on = math.ceil(i / PAGE)
		addSlot(tool, i, (i - 1) % PAGE + 1, pages[on], on)
	end
	-- the empty places on the last page, so the tray keeps its width
	if many > 1 then
		for at = #list - (many - 1) * PAGE + 1, PAGE do
			Ui.box({ Name = "Empty", Position = UDim2.fromOffset(6 + (at - 1) * step,
				16 + math.floor((bar.height - size) / 2)), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.well,
				BackgroundTransparency = 0.4, ZIndex = 2, Parent = pages[many] }, 9)
		end
	end

	if many > 1 then
		for i, way in { -1, 1 } do
			local button = Ui.make("TextButton", { Name = if way < 0 then "Back" else "More",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, if way < 0 then 4 + arrow / 2 else total - 4 - arrow / 2, 0.5, 0),
				Size = UDim2.new(0, arrow, 1, -14), BackgroundColor3 = C.card, BorderSizePixel = 0, AutoButtonColor = false,
				FontFace = Theme.Fonts.button, TextSize = if layout.kind == "phone" then 22 else 28, TextColor3 = C.gold,
				Text = if way < 0 then "<" else ">", ZIndex = 3, Parent = group })
			Ui.round(5, button)
			Ui.rim(button, C.gold)
			Anim.button(button, nil, { hover = 1.14, press = 0.86 })
			button.Activated:Connect(function()
				shift(way)
			end)
			arrows[i] = button
			local reach = HudLayout.reach(layout)
			if reach > arrow then
				-- thin to look at: a thumb may also land outward of it, past the tray's edge
				local wider = Ui.make("TextButton", { Name = "Reach", BackgroundTransparency = 1, Text = "",
					AnchorPoint = Vector2.new(if way < 0 then 1 else 0, 0.5), Position = UDim2.fromScale(if way < 0 then 1 else 0, 0.5),
					Size = UDim2.fromOffset(reach, bar.height), ZIndex = 4, Parent = button })
				wider.Activated:Connect(function()
					shift(way)
				end)
			end
			-- not bound to its key: E belongs to a prompt while one is up, so it clicks when the page turns
			if layout.kind == "desktop" or UserInputService.KeyboardEnabled then
				turnCaps[i] = KeyCap.new({ parent = button, text = if way < 0 then "Q" else "E", size = 20,
					anchor = Vector2.new(0.5, 1), position = UDim2.new(0.5, 0, 1, 10), zIndex = 5,
					accent = Theme.Faces.violet[3] })
			end
		end
		-- which page this is, on the tray's lower edge
		local row = Ui.clear({ Name = "Dots", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -1),
			Size = UDim2.fromOffset(many * 20, 6), ZIndex = 4, Parent = group })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4),
			HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
		for p = 1, many do
			dots[p] = Ui.box({ Name = "Dot", LayoutOrder = p, Parent = row }, 3)
			Ui.border(dots[p], 1)
		end
		updateArrows()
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
	UserInputService.InputEnded:Connect(function(input)
		local start = swipeFrom
		if input.UserInputType == Enum.UserInputType.Touch and start then
			swipeFrom = nil
			local moved = input.Position.X - start
			if math.abs(moved) >= SWIPE and holder and (holder :: Frame).Parent then
				shift(if moved < 0 then 1 else -1)
			end
		end
	end)
end

-- makes the tray, name and hint inside `parent` for this HudLayout
function Hotbar.make(parent: Frame, given: any)
	layout = given
	holder = Ui.clear({ Name = "Bottom", Size = UDim2.fromScale(1, 1), Parent = parent })
	group = nil :: any
	bag, tag = {}, {}

	local phone = layout.kind == "phone"
	local made = holder :: Frame
	buildBag(made)

	-- the name tag: a plate of the tray's own kind, seated on its top edge
	local height = layout.toolName.height
	local text = if phone then 12 else 16
	local bottom = -(layout.bar.bottom + layout.bar.height + (if phone then 1 else 4))
	local plate, row = Ui.pill({ Name = "ToolName", AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, bottom), ZIndex = 5, Visible = false, Parent = made }, height, C.gold, C.window)
	local function words(order: number, color: Color3, font: Font): TextLabel
		return Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
			TextSize = text, TextColor3 = color, FontFace = font, LayoutOrder = order, Text = "", Parent = row })
	end
	-- the same room at both ends of the words
	local sides = UDim.new(0, math.floor(height / 2))
	local padding = row:FindFirstChildOfClass("UIPadding") :: UIPadding
	padding.PaddingLeft, padding.PaddingRight = sides, sides
	local fist = Ui.clear({ Name = "Fist", Size = UDim2.fromOffset(height - 4, height - 4), LayoutOrder = 2, Visible = false, Parent = row })
	Icons.new("power", height - 4, fist)
	tag = { root = plate, name = words(1, C.cream, Theme.Fonts.name), detail = words(3, C.gold, Theme.Fonts.name), fist = fist,
		bottom = bottom, text = text }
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
	drawTag()
end

-- every frame: cooldowns and the gamepad badges
function Hotbar.update()
	if not group then
		return
	end
	drawCooldowns()
	drawTag()
	local pad = onPad()
	for _, chip in padChips do
		chip.Visible = pad
	end
	for _, cap in turnCaps do
		cap.root.Visible = not pad
	end
end

-- number keys, page keys and the gamepad; true when the key did something
function Hotbar.key(key: Enum.KeyCode): boolean
	local list = mine()
	local number = table.find(KEYS, key.Name)
	if number then
		local tool = list[(page - 1) * PAGE + number]
		if tool then
			use(tool.id)
			return true
		end
		return false
	end
	local turning = if key.Name == "E" or key.Name == "Equals" or key.Name == "DPadRight" then 1
		elseif key.Name == "Q" or key.Name == "Minus" or key.Name == "DPadLeft" then -1
		else 0
	if turning ~= 0 then
		shift(turning)
		local cap = turnCaps[if turning < 0 then 1 else 2]
		if cap then
			cap.tap()
		end
		return #pages > 1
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

-- the bag meter stays away until there is something in it (shared/Stages)
function Hotbar.showBag(on: boolean)
	local button = bag.body and bag.body.Parent
	if button then
		if on and not button.Visible then
			Anim.slide(button, Vector2.new(320, 0))
		end
		button.Visible = on
	end
end

function Hotbar.arrive()
	if bag.body then
		Anim.slide(bag.body.Parent, Vector2.new(320, 0))
	end
	if group then
		Anim.slide(group, Vector2.new(0, 110))
	end
end

return Hotbar
