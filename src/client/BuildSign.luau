-- The billboard over a build button (client/Builds), in three sizes of detail like the owner cards. From far
-- off it is only the name and the price, or what it waits for. Closer, what it is and its machine's rarity
-- come in. Right by it, the BUILD word, the saving bar and what VIP gives. The whole of it can be clicked
-- or tapped to buy. Green and FREE or a price when a step buys it, red while coins are missing, gold for
-- what only a VIP gets, grey while it waits for a better claw machine.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Store = require(Shared:WaitForChild("Store"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BuildSign = {}

local WIDE, PAD, TAIL = 324, 14, 22 -- the tail is how far the steps under the plate reach down
BuildSign.Wide = WIDE
-- studs from your character to the button: everything nearer than FULL, what it is and its rarity nearer
-- than OPEN, only the name and the price beyond. SPARE keeps a stage from blinking at its edge.
local FULL, OPEN, SPARE = 15, 34, 3
local MOVE = 0.28 -- seconds a sign takes to grow or shrink between two of them

-- the stage for a distance; `now` is the one it is in, which holds on a little past its edge. Other signs
-- in stages (client/WorkerSigns) pass their own `full` and `open` distances
function BuildSign.stageAt(distance: number, now: number, full: number?, open: number?): number
	if distance < (full or FULL) + (if now == 3 then SPARE else 0) then
		return 3
	end
	return if distance < (open or OPEN) + (if now >= 2 then SPARE else 0) then 2 else 1
end

local function percent(share: number): string
	return `+{math.round(share * 100)}%`
end

-- what a VIP has, read from the shop's own list so the two never differ
local function vipGives(): { { string } }
	local perk = (Store.get("vip") :: any).perk
	return { { "SALES", percent(perk.sell) }, { "HITS", percent(perk.power) }, { "ARCH", "FREE" } }
end

local function line(parent: Instance, name: string, said: string, y: number, tall: number, letters: number, color: Color3, font: Font): TextLabel
	local label = Ui.text({ Name = name, Position = UDim2.fromOffset(PAD, y), Size = UDim2.new(1, -PAD * 2, 0, tall), Text = said, TextColor3 = color,
		FontFace = font, TextSize = letters, TextScaled = true, TextWrapped = false, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if font == Theme.Fonts.value then Ui.valueSize(letters) else letters, Parent = label })
	Theme.outline(label, nil, 0.11)
	return label
end

-- the raised face with what to do on it, and the price on a dark plate. The last thing it returns turns the
-- word off, from afar: the price takes all of it then
local function face(card: Instance, color: string, word: string, price: number?, ink: Color3): (Frame, TextLabel?, ((worded: boolean) -> ())?)
	local wide, tall = WIDE - PAD * 2, 56
	local made = Ui.button({ parent = card, face = color, text = word, size = UDim2.fromOffset(wide, tall), position = UDim2.fromOffset(PAD, 0),
		textSize = 28, glow = false }, function() end)
	made.root.Name, made.root.Active, made.root.Interactable = "Face", false, false
	local root = made.root :: any
	if not price then
		return root, nil, nil
	end
	local cost = 150
	made.label.Position, made.label.Size = UDim2.fromOffset(8, 0), UDim2.new(1, -cost - 20, 1, -5)
	local plate = Tag.chip({ Name = "Cost", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.new(0, cost, 1, -19),
		ZIndex = 2, Parent = made.body }, C.well, { thin = true, edge = C.edge })
	local amount, _, value = Amount.new(plate, { unit = "coins", text = Ui.number(price), size = 27, icon = 30, color = ink,
		align = Enum.HorizontalAlignment.Center, outline = 0.1 })
	amount.ZIndex, value.ZIndex = 3, 3
	amount.AnchorPoint, amount.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local grown = Ui.make("UIScale", { Scale = 1, Parent = amount })
	return root, value, function(worded)
		made.label.Visible = worded
		plate.Size = if worded then UDim2.new(0, cost, 1, -19) else UDim2.new(1, -16, 1, -13)
		plate.Position = UDim2.new(1, -8, 0, if worded then 7 else 4)
		grown.Scale = if worded then 1 else 1.35
	end
end

export type Sign = {
	root: Frame, -- its size is the billboard's, the tail's tip in the middle of the lower edge
	height: number, -- of the stage it is in, once it has grown or shrunk to it
	stage: number,
	price: TextLabel?,
	save: ((view: Builds.View) -> ())?, -- moves the saving bar; only while coins are missing
	go: (stage: number, atOnce: boolean?) -> (),
	refuse: () -> (), -- clicked and it cannot be bought: it shakes its head
}

export type Options = {
	building: boolean?, -- it was just bought, and says so
	rarity: string?, -- of the machine it is, or of the one it waits for
	press: (() -> ())?, -- clicked or tapped
}

function BuildSign.draw(parent: Instance, thing: Builds.Build, view: Builds.View, options: Options?): Sign
	local asked: Options = options or {}
	local building = asked.building == true
	local tone = Theme.Faces[if building and not thing.vip then "lime" else view.face][1]
	local root = Ui.clear({ Name = "Sign", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Parent = parent }) -- its tail on the button
	local body = Ui.clear({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = root })
	local card = Ui.box({ Name = "Card", Size = UDim2.new(1, 0, 1, -TAIL), BackgroundColor3 = C.window, Parent = body }, 9)
	Ui.rim(card, tone)
	Theme.glow(card, tone, 22, 0.4)
	for i, wide in { 40, 26, 12 } do
		Ui.box({ Name = "Tail", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -TAIL + 1 + (i - 1) * 7), Size = UDim2.fromOffset(wide, 7),
			BackgroundColor3 = tone, Parent = body }, 0)
	end
	local title = line(card, "Title", string.upper(thing.name), 8, 44, 40, C.text, Theme.Fonts.heading)
	local most = title:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint

	-- what comes in closer: each piece has the stage it shows from
	local pieces: { { object: GuiObject, from: number, ticket: number } } = {}
	local function from(stage: number, object: GuiObject): GuiObject
		object.Visible = false
		table.insert(pieces, { object = object, from = stage, ticket = 0 })
		return object
	end
	from(2, line(card, "About", thing.about, 42, 26, 23, C.text, Theme.Fonts.button))
	local below = 72 -- where the face goes once the small lines are in
	if asked.rarity then
		local row = Ui.clear({ Name = "Rarity", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(WIDE / 2, below), Size = UDim2.new(1, -PAD * 2, 0, 34), Parent = card })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row })
		Tag.new(row, Tag.rarity(asked.rarity), 20, 34)
		from(2, row)
		below += 40
	end

	local word: ((worded: boolean) -> ())? = nil
	local button: Frame
	local extra = 0 -- what only the closest stage adds under the face
	local sign: Sign = { root = root, height = 0, stage = 0, go = function() end, refuse = function()
		Anim.shake(card)
	end }
	if building then
		button, sign.price = face(card, if thing.vip then "yellow" else "lime", "BUILDING", view.price, C.green)
	elseif view.state == "vip" then
		button = face(card, "yellow", "VIP ONLY", nil, C.text)
		local gives = vipGives()
		local gap = 8
		local wide = (WIDE - PAD * 2 - gap * (#gives - 1)) / #gives
		local row = Ui.clear({ Name = "Gives", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(WIDE / 2, below + 66), Size = UDim2.fromOffset(WIDE - PAD * 2, 52), Parent = card })
		for i, one in gives do
			local plate = Ui.box({ Name = "Gives" .. i, Position = UDim2.fromOffset((i - 1) * (wide + gap), 0), Size = UDim2.fromOffset(wide, 52),
				BackgroundColor3 = C.well, Parent = row }, 8)
			local name = Ui.text({ Name = "Name", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 18), Text = one[1], TextSize = 16, TextColor3 = C.soft,
				FontFace = Theme.Fonts.button, Parent = plate })
			Theme.outline(name, nil, 0.1)
			local value = Ui.text({ Name = "Value", Position = UDim2.fromOffset(0, 21), Size = UDim2.new(1, 0, 0, 28), Text = one[2], TextSize = 25, TextColor3 = C.gold,
				FontFace = Theme.Fonts.value, Parent = plate })
			Theme.outline(value, nil, 0.1)
		end
		from(3, row)
		extra = 62
	elseif view.state == "locked" then
		button = face(card, "grey", "NEEDS A BETTER CLAW", nil, C.text)
	else
		local short = view.state == "short"
		local free = view.state == "free"
		button, sign.price, word = face(card, view.face, if free then (if thing.vip then "FREE FOR VIP" else "FREE") elseif short then "NOT YET" else "BUILD",
			if free then nil else view.price, if short then C.red else C.green)
		if short then
			local row = Ui.clear({ Name = "ToGoRow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(WIDE / 2, below + 67), Size = UDim2.fromOffset(WIDE - PAD * 2 - 8, 22), Parent = card })
			local bar, set = Ui.bar(row, UDim2.new(), UDim2.fromScale(1, 1), "red")
			bar.Name = "Saving"
			local label = Ui.text({ Name = "ToGo", Size = UDim2.fromScale(1, 1), TextSize = 19, FontFace = Theme.Fonts.value, ZIndex = 5, Parent = bar })
			Theme.outline(label, nil, 0.15)
			sign.save = function(now)
				set(1 - now.missing / math.max(1, now.price))
				label.Text = `{Ui.number(now.missing)} {if now.missing == 1 then "COIN" else "COINS"} TO GO`
			end
			;(sign.save :: any)(view)
			from(3, row)
			extra = 33
		end
	end

	local press = Ui.make("TextButton", { Name = "Press", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Selectable = false, ZIndex = 20, Parent = root }) -- a gamepad steps on the button
	Anim.button(press, body, { hover = 1.04, press = 0.95 })
	if asked.press then
		press.Activated:Connect(asked.press)
	end

	-- grows to a stage, or shrinks back to it
	function sign.go(stage: number, atOnce: boolean?)
		local was = sign.stage
		if stage == was then
			return
		end
		sign.stage = stage
		local still = atOnce == true or was == 0 or Anim.reduced()
		local y = if stage == 1 then 58 else below
		local tall = y + 56 + (if stage == 3 then extra else 0) + 14 + TAIL
		local high = if stage == 1 then 44 else 32
		local function put(object: Instance, goal: { [string]: any }, style: Enum.EasingStyle)
			if still then
				for key, value in goal do
					(object :: any)[key] = value
				end
			else
				Anim.tween(object, MOVE, goal, style)
			end
		end
		sign.height = tall
		put(root, { Size = UDim2.fromOffset(WIDE, tall) }, Enum.EasingStyle.Back)
		put(button, { Position = UDim2.fromOffset(PAD, y) }, Enum.EasingStyle.Back)
		put(title, { Size = UDim2.new(1, -PAD * 2, 0, high) }, Enum.EasingStyle.Quad)
		most.MaxTextSize = if stage == 1 then 40 else 30
		if word then
			word(stage == 3 or building)
		end
		for i, one in pieces do
			local on = stage >= one.from
			if on == (was >= one.from) and was ~= 0 then
				continue
			end
			one.ticket += 1
			local ticket, scale = one.ticket, Anim.scale(one.object)
			if still then
				scale.Scale, one.object.Visible = 1, on
			elseif on then
				scale.Scale, one.object.Visible = 0.3, true
				Anim.tween(scale, MOVE + i * 0.06, { Scale = 1 }, Enum.EasingStyle.Back)
			else
				Anim.tween(scale, 0.16, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
				task.delay(0.16, function()
					if one.ticket == ticket then
						one.object.Visible = false
					end
				end)
			end
		end
	end
	return sign
end

return BuildSign
