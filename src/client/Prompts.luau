-- The game's own proximity prompts, in three stages. Far away there is nothing. Coming closer, a
-- small beacon with the object's icon pops up. In reach, the beacon opens into a card with the
-- name, the action and the key (or a tap button). Walking away plays it all backwards.
-- What each object looks like is in Shared/PromptStyles.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GlowLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GlowLooks"))
local Rarity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rarity"))
local Styles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PromptStyles"))
local Anim = require(script.Parent.PromptAnim)
local Art = require(script.Parent.Art)
local GuideTrail = require(script.Parent.GuideTrail)
local Amount = require(script.Parent.Amount)
local Icons = require(script.Parent.Icons)
local Highlighter = require(script.Parent.Highlighter)
local NameTags = require(script.Parent.NameTags)
local KeyCap = require(script.Parent.KeyCap)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Pixel = require(script.Parent.Pixel)
local Ui = require(script.Parent.Ui)
local UiAnim = require(script.Parent.Anim)
local C = Theme.Colors

local Prompts = {}

local REPAINT = 0.1 -- seconds between looks at what a card says
local MAX_BEACONS = 4 -- the nearest ones only, so a wall of machines stays readable
local OPEN_TIME, CLOSE_TIME = 0.42, 0.24
local CARD_W, CARD_H = 330, 94
local FACE_W = CARD_W - 52 - 80
local PRICE_W = 80 -- a card that sells is this much wider, for the price on each button
local BUTTON_TRAVEL = 6 -- how far the action button sinks with its key
local SPARKS = 10
-- several prompts as rows of one card (PromptGroup): one column of buttons, one of keys
local ROW_Y, ROW_PITCH, ROW_FACE_W, ROW_KEY_X = 48, 44, FACE_W + 16, CARD_W - 33

-- one button and its key: a card has one for each prompt it stands for
type Row = {
	prompt: ProximityPrompt,
	face: GuiObject,
	faceGradient: UIGradient,
	lip: GuiObject,
	action: TextLabel,
	key: KeyCap.KeyCap,
	y: number,
	width: number,
	cost: GuiObject?, -- the price plate, on a row that sells (PromptPriced)
	setCost: ((string) -> ())?,
	costText: TextLabel?,
}

type View = {
	faceW: number, -- of a lone button
	prompt: ProximityPrompt,
	rows: { Row },
	style: any,
	gui: BillboardGui,
	card: Frame,
	cardScale: UIScale,
	hit: TextButton,
	title: TextLabel,
	height: number,
	paintRim: (Color3) -> (),
	setRarity: (spec: any) -> (),
	rarity: Frame,
	iconTile: Frame,
	icon: GuiObject?,
	iconName: string,
	holdFill: Frame,
	beacon: Frame,
	beaconScale: UIScale,
	beaconIcon: GuiObject?,
	sparks: { { part: Frame, dx: number, dy: number } },
	open: number, -- 0 to 1
	near: number, -- the beacon, 0 to 1
	pose: any,
	holding: number?, -- when the hold began
	punch: number, -- time of the last trigger
	age: number,
	painted: number, -- the age when the words and colors were last read
	input: string?, -- and the input its keys were drawn for
}

local tracked: { [ProximityPrompt]: boolean } = {}
local views: { [ProximityPrompt]: View } = {}
local hidden: { [string]: boolean } = {} -- reasons other screens gave for no prompts
local shown: { [ProximityPrompt]: string } = {} -- in reach, with the input type
-- every prompt Roblox is offering, styled or not, so no other control takes its key
local offered: { [ProximityPrompt]: boolean } = {}
local container: Instance
local calm: () -> boolean = function()
	return false
end
local onTrigger: (() -> ())? = nil

-- whose room is it in: "mine" (or the shared hall), "theirs", or "empty" (nobody has claimed it)
local function ownership(prompt: Instance): string
	local node: Instance? = prompt
	while node do
		local owner = node:GetAttribute("Owner")
		if owner ~= nil then
			return if owner == Players.LocalPlayer.UserId then "mine" else "theirs"
		elseif string.match(node.Name, "^Plot%d+$") then
			return "empty"
		end
		node = node.Parent
	end
	return "mine"
end

local function positionOf(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	if not parent then
		return nil
	elseif parent:IsA("BasePart") then
		return parent.Position
	elseif parent:IsA("Attachment") then
		return parent.WorldPosition
	elseif parent:IsA("Model") then
		return parent:GetPivot().Position
	end
	return nil
end

-- the neon color: the rarity's own when the object has one (PromptRarity), else the style's
local function rimOf(prompt: ProximityPrompt, style: any, faceName: string): Color3
	local info = Rarity.Info[prompt:GetAttribute("PromptRarity") or ""]
	if info then
		return Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3])
	end
	return style.rim or Theme.Faces[faceName][1]
end

-- what to show right now
local function looks(prompt: ProximityPrompt, style: any): (string, string, string)
	return style.face, style.icon, string.upper(prompt.ActionText)
end

local function keyName(prompt: ProximityPrompt, input: string): string
	if input == "Gamepad" then
		local name = string.gsub(prompt.GamepadKeyCode.Name, "^Button", "")
		return (string.gsub(name, "^DPad", "D-"))
	elseif input == "Touch" then
		return "TAP"
	end
	return prompt.KeyboardKeyCode.Name
end

-- the prompts that share a card with this one, top row first (just itself without a PromptGroup)
local function membersOf(prompt: ProximityPrompt): { ProximityPrompt }
	local group, parent = prompt:GetAttribute("PromptGroup"), prompt.Parent
	if not group or not parent then
		return { prompt }
	end
	local members = {}
	for _, other in parent:GetChildren() do
		if other:IsA("ProximityPrompt") and other:GetAttribute("PromptGroup") == group then
			table.insert(members, other)
		end
	end
	table.sort(members, function(a, b)
		return (a:GetAttribute("PromptRow") or 0) < (b:GetAttribute("PromptRow") or 0)
	end)
	return members
end

-- the one that names the card and gives it its look
local function leadOf(prompt: ProximityPrompt): ProximityPrompt
	for _, member in membersOf(prompt) do
		if member:GetAttribute("PromptCard") then
			return member
		end
	end
	return prompt
end

local function viewOf(prompt: ProximityPrompt): (View?, Row?)
	for _, view in views do
		for _, row in view.rows do
			if row.prompt == prompt then
				return view, row
			end
		end
	end
	return nil, nil
end

local function shownIn(view: View): string?
	for _, row in view.rows do
		if shown[row.prompt] then
			return shown[row.prompt]
		end
	end
	return nil
end

-- Roblox offers the nearest prompt for each key by itself, so between two things a card can win one of
-- its keys (F) and lose another (E) to its neighbor. Two cards would then both ask for E: the one that
-- lost a key closes, and its other keys rest until the key is free again.
local resting: { [ProximityPrompt]: ProximityPrompt } = {} -- a prompt put to rest, and the one that lost its key
local function lostKey(view: View): ProximityPrompt?
	if #view.rows < 2 then
		return nil
	end
	for _, row in view.rows do
		if row.prompt.Enabled and not shown[row.prompt] then
			for other in shown do
				if other.KeyboardKeyCode == row.prompt.KeyboardKeyCode and leadOf(other) ~= view.prompt then
					return row.prompt
				end
			end
		end
	end
	return nil
end

local function settleKeys()
	for _, view in views do
		local lost = lostKey(view)
		for _, row in if lost then view.rows else {} do
			if shown[row.prompt] then
				resting[row.prompt] = lost
				shown[row.prompt], offered[row.prompt] = nil, nil -- at once, so the other card is not judged by it
			end
		end
	end
	for prompt, lost in resting do
		local taken = false
		for other in shown do
			taken = taken or (other ~= lost and other.KeyboardKeyCode == lost.KeyboardKeyCode)
		end
		if not taken or not lost.Parent then
			resting[prompt] = nil
		end
		prompt.Enabled = not taken
	end
end

-- the overhead name of a character the card already names steps aside (PromptCovers: its model)
local function cover(prompt: ProximityPrompt, covered: boolean)
	-- the character may stand beside the prompt's model instead of inside it (Rusty at his cart)
	local name, node = prompt:GetAttribute("PromptCovers"), prompt.Parent
	local character = nil
	while name and node and node ~= Workspace and not character do
		character = node:FindFirstChild(name)
		node = node.Parent
	end
	local head = character and character:FindFirstChild("Head")
	local plate = head and head:FindFirstChild("NamePlate")
	if plate then
		NameTags.cover(plate :: BillboardGui, covered)
	end
end

local function newIcon(name: string, size: number, parent: Instance): GuiObject
	local icon = Icons.new(name, size, parent)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = 4
	return icon
end

local function build(prompt: ProximityPrompt): View
	local style = Styles.resolve(prompt)
	local faceName, iconName = looks(prompt, style)
	local rimColor = rimOf(prompt, style, faceName)
	local members = membersOf(prompt)
	local grouped = #members > 1
	local height = if grouped then ROW_Y + #members * ROW_PITCH + 6 else CARD_H
	local extra = 0
	for _, member in members do
		if member:GetAttribute("PromptPriced") then
			extra = PRICE_W
		end
	end
	local cardW = CARD_W + extra

	-- it lives in PlayerGui: buttons take input there and icons draw reliably
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Name = "Prompt",
		Adornee = prompt.Parent,
		Size = UDim2.fromOffset(440, 260),
		StudsOffsetWorldSpace = Vector3.new(0, style.beaconLift, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Active = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	local card = Ui.clear({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(cardW, height),
		Visible = false,
		Parent = gui,
	})
	local cardScale: UIScale = Ui.make("UIScale", { Parent = card })

	-- the little pointer under the card, three blocks getting narrower
	local tail = {}
	for i, width in { 28, 18, 8 } do
		local y = (i - 1) * 5
		Ui.box({
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, y),
			Size = UDim2.fromOffset(width + 8, 8),
			BackgroundColor3 = C.ink,
			Parent = card,
		})
		tail[i] = Ui.box({
			Name = "Tail",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, y),
			Size = UDim2.fromOffset(width, 5),
			BackgroundColor3 = rimColor,
			ZIndex = 2,
			Parent = card,
		})
	end

	-- the pixel border every card in the game wears
	local window = Ui.box(
		{ Name = "Window", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ZIndex = 2, Parent = card },
		9
	)
	local paintWindow = Ui.rim(window, rimColor)
	Theme.glow(window, rimColor, 24, 0.35)

	-- the whole card is the tap target on phones and can be clicked with a mouse
	local hit: TextButton = Ui.make("TextButton", {
		Name = "Hit",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 9,
		Parent = card,
	})

	local iconTile = Ui.box({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(8, height / 2),
		Size = UDim2.fromOffset(70, 70),
		BackgroundColor3 = C.card,
		Rotation = -6,
		ZIndex = 3,
		Parent = card,
	}, 9)
	local paintTile = Ui.rim(iconTile, rimColor)
	Theme.glow(iconTile, rimColor, 16, 0.4)

	-- the rarity on its own pixel plate, then the name
	local heading = Ui.clear({
		Name = "Heading",
		Position = UDim2.fromOffset(52, 8),
		Size = UDim2.fromOffset(cardW - 60, 28),
		ZIndex = 4,
		Parent = card,
	})
	Ui.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 7),
		Parent = heading,
	})
	local rarityPlate, setRarity = Tag.new(heading, nil, 14, 26)
	rarityPlate.Name, rarityPlate.LayoutOrder = "Plate", 1
	rarityPlate.Visible = false
	local title = Ui.text({
		Name = "Title",
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 21,
		TextWrapped = false,
		LayoutOrder = 2,
		ZIndex = 4,
		Parent = heading,
	})
	Theme.outline(title, nil, 0.11)

	-- each action button stands on a lip, so it can sink when its key does
	local rows = {}
	local function addRow(member: ProximityPrompt, index: number): Row
		local y = ROW_Y + (index - 1) * ROW_PITCH
		local width = (if grouped then ROW_FACE_W else FACE_W) + extra
		local function slab(name: string, top: number): GuiObject
			local props = {
				Name = name,
				Position = UDim2.fromOffset(52, top),
				Size = UDim2.fromOffset(width, 30),
				ZIndex = 3,
				Parent = card,
			}
			if Art.ready("button") then
				local art = Art.new("button", props, 0.5)
				art.Name = name
				return art
			end
			props.BackgroundColor3 = C.text
			local box = Ui.box(props, 4)
			Ui.border(box, 3)
			return box
		end
		local suffix = if index == 1 then "" else tostring(index)
		local lip = slab("Lip" .. suffix, y + BUTTON_TRAVEL)
		local face = slab("Face" .. suffix, y)
		local action = Ui.text({
			Name = "Action" .. suffix,
			Position = UDim2.fromOffset(52, y + 2),
			Size = UDim2.fromOffset(width, 30),
			FontFace = Theme.Fonts.button,
			TextSize = 21,
			TextWrapped = false,
			ZIndex = 5,
			Parent = card,
		})
		Theme.outline(action, nil, 0.12)
		local actionX = 52
		if grouped and member:GetAttribute("PromptRowIcon") then
			actionX = 96 -- clear of the picture, with a margin at the far end for a long price
			action.Position = UDim2.fromOffset(actionX, y + 2)
			action.Size = UDim2.fromOffset(width - 52, 30)
			action.TextScaled = true
			Ui.make("UITextSizeConstraint", { MaxTextSize = 21, Parent = action })
		end
		local parts: { [GuiObject]: number } = { [face] = y, [action] = y + 2 }
		-- rows that share a card each wear a small picture, all on one line down the left
		local rowIcon = grouped and member:GetAttribute("PromptRowIcon")
		local home: { [GuiObject]: number } = { [face] = 52, [action] = actionX }
		if rowIcon then
			local picture = Icons.new(rowIcon, 28, card)
			picture.Name = "RowIcon" .. suffix
			picture.Position = UDim2.fromOffset(62, y + 1)
			picture.ZIndex = 5
			parts[picture], home[picture] = y + 1, 62
		end

		-- the price on its own dark plate at the button's far end, coin first
		local cost: GuiObject?, setCost, costText = nil, nil, nil
		if member:GetAttribute("PromptPriced") then
			local plate = Ui.box({ Name = "Cost" .. suffix, Position = UDim2.fromOffset(52 + width - PRICE_W - 4, y + 3),
				Size = UDim2.fromOffset(PRICE_W, 24), BackgroundColor3 = C.well, ZIndex = 5, Parent = card }, 5)
			local amount, set, value = Amount.new(plate, { unit = "coins", size = 19, icon = 20, align = Enum.HorizontalAlignment.Center })
			amount.ZIndex, value.ZIndex = 6, 6
			cost, setCost, costText = plate, set, value
			parts[plate], home[plate] = y + 3, 52 + width - PRICE_W - 4
			action.TextScaled = true
			if not action:FindFirstChildOfClass("UITextSizeConstraint") then
				Ui.make("UITextSizeConstraint", { MaxTextSize = 21, Parent = action })
			end
		end

		local function sink(down: boolean)
			local travel = if down then BUTTON_TRAVEL else 0
			for label, top in parts do
				local goal = { Position = UDim2.fromOffset(home[label], top + travel) }
				if UiAnim.reduced() then
					label.Position = goal.Position
				else
					local easing = if down then Enum.EasingStyle.Quad else Enum.EasingStyle.Back
					UiAnim.tween(label, if down then UiAnim.Time.press else UiAnim.Time.release, goal, easing)
				end
			end
		end
		local key = KeyCap.new({
			parent = card,
			text = "E",
			size = if grouped then 36 else 56,
			position = if grouped then UDim2.fromOffset(ROW_KEY_X + extra, y + 17) else UDim2.fromOffset(cardW - 40, 62),
			anchor = Vector2.new(0.5, 0.5),
			zIndex = 4,
			onDown = sink,
		})
		key.root.Name = "KeyCap" .. suffix
		return {
			prompt = member,
			face = face,
			faceGradient = Theme.gradient(face, { C.text, C.text }),
			lip = lip,
			action = action,
			key = key,
			y = y,
			width = width,
			cost = cost,
			setCost = setCost,
			costText = costText,
		}
	end
	for index, member in members do
		rows[index] = addRow(member, index)
	end

	local holdFill = Ui.box({
		Name = "Hold",
		Position = UDim2.new(0, 52, 1, -6),
		Size = UDim2.fromOffset(0, 4),
		BackgroundColor3 = C.neon,
		ZIndex = 6,
		Parent = card,
	}, 2)

	local sparks = {}
	local colors = { Theme.Colors.pink, Theme.Colors.gold, Theme.Colors.blue, Theme.Colors.green, rimColor }
	for i = 1, SPARKS do
		local angle = i / SPARKS * math.pi * 2
		local part = Ui.box({
			Name = "Spark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = colors[i % #colors + 1],
			Visible = false,
			ZIndex = 8,
			Parent = card,
		}, 2)
		sparks[i] = { part = part, dx = math.cos(angle), dy = math.sin(angle) }
	end

	local beacon = Ui.box({
		Name = "Beacon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(46, 46),
		BackgroundColor3 = C.window,
		Visible = false,
		Parent = gui,
	}, 9)
	local paintBeacon = Ui.rim(beacon, rimColor)
	Theme.glow(beacon, rimColor, 16, 0.35)
	local beaconScale: UIScale = Ui.make("UIScale", { Parent = beacon })

	local function paintRim(color: Color3)
		paintWindow(color)
		paintTile(color)
		paintBeacon(color)
		for _, part in tail do
			part.BackgroundColor3 = color
		end
	end

	gui.Parent = container

	local view: View = {
		prompt = prompt,
		style = style,
		gui = gui,
		card = card,
		cardScale = cardScale,
		hit = hit,
		title = title,
		rows = rows,
		height = height,
		paintRim = paintRim,
		setRarity = setRarity,
		rarity = rarityPlate,
		iconTile = iconTile,
		icon = newIcon(iconName, 62, iconTile),
		iconName = iconName,
		holdFill = holdFill,
		beacon = beacon,
		beaconScale = beaconScale,
		beaconIcon = newIcon(iconName, 36, beacon),
		sparks = sparks,
		open = 0,
		near = 0,
		pose = Anim.enter(style.enter, 0),
		holding = nil,
		punch = -10,
		painted = -math.huge,
		faceW = FACE_W + extra,
		age = 0,
	}

	local function pointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	local function tappable(button: TextButton, row: Row)
		button.InputBegan:Connect(function(input)
			if pointer(input) and shown[row.prompt] and row.prompt.ClickablePrompt then
				row.key.press("pointer")
				row.prompt:InputHoldBegin()
			end
		end)
		button.InputEnded:Connect(function(input)
			if pointer(input) then
				row.key.release("pointer")
				row.prompt:InputHoldEnd()
			end
		end)
	end
	if grouped then
		for i, row in rows do
			tappable(Ui.make("TextButton", {
				Name = "Tap" .. i,
				Position = UDim2.fromOffset(44, row.y - 5),
				Size = UDim2.fromOffset(cardW - 44, ROW_PITCH),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 10,
				Parent = card,
			}), row)
		end
	else
		tappable(hit, rows[1])
	end

	views[prompt] = view
	return view
end

local function drop(prompt: ProximityPrompt)
	local view = views[prompt]
	if view then
		cover(prompt, false)
		view.gui:Destroy()
		views[prompt] = nil
	end
end

-- two prompts on one object (talk and quick sell) stack instead of covering each other
local function stackIndex(prompt: ProximityPrompt): number
	local index = 0
	for other in shown do
		local group = prompt:GetAttribute("PromptGroup")
		local sameCard = group ~= nil and other:GetAttribute("PromptGroup") == group
		if other ~= prompt and not sameCard and other.Parent == prompt.Parent and other.Name > prompt.Name then
			index += 1
		end
	end
	return index
end

local function step(view: View, dt: number, wantOpen: boolean, wantNear: boolean)
	local prompt, style = view.prompt, view.style
	view.age += dt
	local before = view.open
	view.open = math.clamp(view.open + if wantOpen then dt / OPEN_TIME else -dt / CLOSE_TIME, 0, 1)
	view.near = math.clamp(view.near + if wantNear then dt / 0.35 else -dt / 0.22, 0, 1)

	view.card.Visible = view.open > 0
	-- A rarity machine can be reskinned while its prompt is on screen. Looking a few times a second is
	-- enough for that, and every frame cost more than the rest of the card together.
	local input = shownIn(view) or "Keyboard"
	local repaint = before <= 0 or input ~= view.input or view.age - view.painted >= REPAINT
	if repaint then
		view.painted, view.input = view.age, input
		view.paintRim(rimOf(prompt, style, (looks(prompt, style))))
	end
	if view.open > 0 and repaint then
		local faceName, iconName, actionText = looks(prompt, style)
		if iconName ~= view.iconName then
			if view.icon then
				view.icon:Destroy()
			end
			if view.beaconIcon then
				view.beaconIcon:Destroy()
			end
			view.icon, view.beaconIcon = newIcon(iconName, 62, view.iconTile), newIcon(iconName, 36, view.beacon)
			view.iconName = iconName
		end
		local rim = rimOf(prompt, style, faceName)
		-- a plate beside the name: the machine's rarity in front of it, or a custom label behind it
		local rarity, label = prompt:GetAttribute("PromptRarity"), prompt:GetAttribute("PromptLabel")
		if rarity then
			local spec = if Rarity.Info[rarity] then Tag.rarity(rarity) else { text = rarity }
			spec.color = rim
			view.setRarity(spec)
		elseif label then
			view.setRarity(Tag.job(label))
		end
		view.rarity.LayoutOrder = if rarity then 1 else 3
		view.rarity.Visible = rarity ~= nil or label ~= nil
		view.title.Text = prompt.ObjectText
		for _, row in view.rows do
			local rowFace = faceName
			local rowText = actionText
			if #view.rows > 1 then
				local rowStyle = Styles.resolve(row.prompt)
				local _
				rowFace, _, rowText = looks(row.prompt, rowStyle)
			end
			local faces = Theme.Faces[rowFace]
			row.faceGradient.Color = ColorSequence.new(faces[2], faces[1])
			if row.lip:IsA("ImageLabel") then
				row.lip.ImageColor3 = faces[3]
			else
				row.lip.BackgroundColor3 = faces[3]
			end
			row.action.Text = rowText
			if row.cost and row.setCost and row.costText then
				local price = row.prompt:GetAttribute("PromptPrice")
				row.cost.Visible = price ~= nil
				if price then
					row.setCost(price)
					row.costText.TextColor3 = if row.prompt:GetAttribute("PromptAfford") ~= false then C.green else C.red
				end
				-- the words have the rest of the button
				local from = row.action.Position.X.Offset
				row.action.Size = UDim2.fromOffset(52 + row.width - from - (if price then PRICE_W + 8 else 0), 30)
			end
			row.key.set(
				keyName(row.prompt, input),
				if input == "Gamepad" then "pad" elseif input == "Touch" then "touch" else "key",
				if #view.rows > 1 then Theme.Faces[rowFace][1] else rim
			)
		end
	end

	if view.open > 0 then
		local target
		if wantOpen then
			target = Anim.enter(style.enter, view.open)
			if view.open >= 1 then
				target = Anim.idle(style.idle, view.age)
			end
		else
			target = Anim.exit(style.enter, view.open)
		end
		local reducedMotion = UiAnim.reduced()
		if reducedMotion then
			target = { x = 0, y = 0, rot = 0, scale = view.open }
		end
		-- turning back half way through an animation glides instead of jumping
		local follow = if before <= 0 then 1 else math.min(1, dt * 22)
		local pose = view.pose
		for _, field in { "x", "y", "scale", "rot" } do
			pose[field] += (target[field] - pose[field]) * follow
		end

		local sincePunch = view.age - view.punch
		local punch = if sincePunch < 0.3 then math.sin(sincePunch / 0.3 * math.pi) else 0
		view.card.Position = UDim2.new(0.5, pose.x + 14, 0.5, pose.y - 100 * stackIndex(prompt))
		view.card.Rotation = pose.rot
		view.cardScale.Scale = pose.scale * (1 - 0.12 * punch) * (if view.holding then 0.95 else 1)
		view.iconTile.Rotation = -6 + math.sin(view.age * 3) * 5 + 360 * math.min(1, sincePunch / 0.3)

		-- a burst when it opens, and another when you use it
		local burst = math.min(if wantOpen then (view.open * OPEN_TIME) / 0.4 else 1, 1)
		if sincePunch < 0.4 then
			burst = sincePunch / 0.4
		end
		for _, spark in view.sparks do
			spark.part.Visible = burst < 1 and not UiAnim.reduced() and not calm()
			spark.part.Position = UDim2.new(0.5, spark.dx * (60 + 110 * burst), 0.5, spark.dy * (20 + 70 * burst))
			spark.part.Size = UDim2.fromOffset(12 * (1 - burst), 12 * (1 - burst))
			spark.part.Rotation = burst * 180
		end

		local held = if view.holding and prompt.HoldDuration > 0
			then math.clamp((os.clock() - view.holding) / prompt.HoldDuration, 0, 1)
			else 0
		view.holdFill.Size = UDim2.fromOffset(view.faceW * held, 4)
	end

	cover(prompt, view.open > 0)

	-- the beacon can sit lower than the card, clear of what the object shows off
	local raised = math.min(1, view.open * 2.5)
	local height = style.beaconLift + (style.lift - style.beaconLift) * raised
	view.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)

	-- the beacon shrinks into the card as it opens
	local beacon = view.near * (1 - math.min(1, view.open * 2.5))
	view.beacon.Visible = beacon > 0
	view.beaconScale.Scale = Anim.enter("pop", beacon).scale * (1 + 0.06 * math.sin(view.age * 4))
	view.beacon.Position = UDim2.new(0.5, 0, 0.5, math.sin(view.age * 2.4) * 5 + 30 * (1 - beacon))
end

-- Lets another screen (a conversation, a cutscene) put every prompt away. Each caller uses its
-- own key, so closing one screen does not bring prompts back under another.
-- true while a prompt in reach answers to `key`
function Prompts.holds(key: Enum.KeyCode): boolean
	for prompt in offered do
		if prompt.KeyboardKeyCode == key then
			return true
		end
	end
	return false
end

-- true while another screen has put every prompt away
function Prompts.quiet(): boolean
	return next(hidden) ~= nil
end

-- true on the player's own things: not another player's room, nor an empty one
function Prompts.mine(prompt: ProximityPrompt): boolean
	return ownership(prompt) == "mine"
end

-- true while a machine's upgrade card is in reach: it has the gamepad's Y
function Prompts.upgrading(): boolean
	for prompt in offered do
		if prompt:GetAttribute("UpgradeCard") then
			return true
		end
	end
	return false
end

function Prompts.setHidden(key: string, hide: boolean)
	hidden[key] = hide or nil
end

-- what a prompt belongs to: the model its point sits in, unless that is a whole room or the hall
local function thingOf(prompt: ProximityPrompt): Instance?
	local model = prompt:FindFirstAncestorOfClass("Model")
	if not model or model.Name == "Hall" or string.match(model.Name, "^Plot%d+$") then
		return nil
	end
	return model
end

-- the thing you can use right now wears an outline: dark to light in its rarity, or in its card's color
local function outline(quiet: boolean)
	local best: View?, nearest = nil, math.huge
	local eye = Workspace.CurrentCamera.CFrame.Position
	for prompt in shown do
		local view, at = views[prompt], positionOf(prompt)
		if view and at and not quiet and (at - eye).Magnitude < nearest then
			best, nearest = view, (at - eye).Magnitude
		end
	end
	local model = best and thingOf(best.prompt)
	if not best or not model then
		Highlighter.set("prompt", nil)
		return
	end
	local colors = Highlighter.rarity(model) or GlowLooks.of(rimOf(best.prompt, best.style, best.style.face))
	Highlighter.set("prompt", { model = model, colors = colors, priority = Highlighter.Priority.prompt, strength = 0.85 })
end

-- Beacons and cards draw over the world so they can always be read, which leaves it to this to keep a
-- beacon from showing through a wall or the goal trail's big arrow. A card is what the player is using, so it stays.
local WALL = 20 -- studs along its longest side; anything smaller is furniture
local LOOK = 0.3 -- seconds between looks
local walled: { [ProximityPrompt]: { at: number, hidden: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function behindWall(prompt: ProximityPrompt, position: Vector3): boolean
	local seen = walled[prompt]
	if seen and os.clock() - seen.at < LOOK then
		return seen.hidden
	end
	local skip: { Instance } = { Players.LocalPlayer.Character :: any }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local eye, blocked = Workspace.CurrentCamera.CFrame.Position, false
	for _ = 1, 6 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(eye, position - eye, params)
		if not hit then
			break
		end
		local size = hit.Instance.Size
		if math.max(size.X, size.Y, size.Z) >= WALL and hit.Instance.Transparency < 0.5 then
			blocked = true
			break
		end
		table.insert(skip, hit.Instance)
	end
	walled[prompt] = { at = os.clock(), hidden = blocked }
	return blocked
end

-- how near you have to be for a prompt's beacon, read again now and then
local NOTICE_KEEP = 0.5
local notices: { [ProximityPrompt]: { at: number, notice: number } } = setmetatable({}, { __mode = "k" }) :: any
local function noticeOf(prompt: ProximityPrompt): number
	local known = notices[prompt]
	if not known or os.clock() - known.at >= NOTICE_KEEP then
		local view = views[leadOf(prompt)]
		known = { at = os.clock(), notice = if view then view.style.notice else Styles.resolve(prompt).notice }
		notices[prompt] = known
	end
	return known.notice
end

-- called every frame. `quiet` is true while a window or the claw game has the screen
function Prompts.update(dt: number, quiet: boolean)
	quiet = quiet or next(hidden) ~= nil
	ProximityPromptService.Enabled = not quiet
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	local nearby = {}
	if root and not quiet then
		for prompt in tracked do
			if shown[prompt] or not prompt.Enabled or (offered[prompt] and prompt:GetAttribute("UpgradeCard")) then
				continue
			end
			local position = positionOf(prompt)
			if not position then
				continue
			end
			-- most prompts are across the hall, so the distance is asked first and the rest only up close
			local distance = ((root :: BasePart).Position - position).Magnitude
			local notice = noticeOf(prompt)
			-- a little slack on the way out, so the beacon does not flicker at the edge
			if distance <= notice + 2 and ownership(prompt) == "mine" and (distance <= notice or views[leadOf(prompt)]) then
				table.insert(nearby, { prompt = prompt, distance = distance, at = position })
			end
		end
		table.sort(nearby, function(a, b)
			return a.distance < b.distance
		end)
	end
	-- one beacon per object, however many prompts it has, and none on an object already open
	local taken, count = {}, 0
	for prompt in shown do
		if prompt.Parent then
			taken[prompt.Parent] = true
		end
	end
	local wantNear = {}
	for _, entry in nearby do
		local prompt = entry.prompt
		if count < MAX_BEACONS and prompt.Parent and not taken[prompt.Parent] and not GuideTrail.covers(entry.at) and not behindWall(prompt, entry.at) then
			taken[prompt.Parent] = true
			count += 1
			local lead = leadOf(prompt)
			wantNear[lead] = true
			if not views[lead] then
				build(lead)
			end
		end
	end

	settleKeys()
	for prompt, view in views do
		-- a row that streamed in after its card was built: build it again with both
		if view.age - view.painted >= REPAINT and #view.rows ~= #membersOf(prompt) then
			drop(prompt)
			if shownIn(view) then
				build(leadOf(view.rows[1].prompt))
			end
			continue
		end
		local wantOpen = shownIn(view) ~= nil and not quiet
		step(view, dt, wantOpen, wantNear[prompt] == true)
		if not wantOpen and not wantNear[prompt] and view.open <= 0 and view.near <= 0 then
			drop(prompt)
		end
	end
	outline(quiet)
end

function Prompts.init(triggered: (() -> ())?)
	onTrigger = triggered
	container = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- the settings screen's "calm" switch turns the confetti off
	local settings = script.Parent:FindFirstChild("Settings")
	if settings then
		local Settings = require(settings) :: any
		calm = function()
			return Settings.on("calm")
		end
	end

	local function add(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			tracked[prompt] = true
		end
	end
	local function remove(prompt: any)
		tracked[prompt], resting[prompt] = nil, nil
		shown[prompt], offered[prompt] = nil, nil
		local view = viewOf(prompt)
		if view then
			drop(view.prompt)
		end
	end
	CollectionService:GetInstanceAddedSignal(Styles.Tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Styles.Tag):Connect(remove)
	for _, prompt in CollectionService:GetTagged(Styles.Tag) do
		add(prompt)
	end

	-- the cap goes down with the real key. Not the "processed" flag: the prompt itself may claim it.
	UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		for prompt in shown do
			local _, row = viewOf(prompt)
			if row and (input.KeyCode == prompt.KeyboardKeyCode or input.KeyCode == prompt.GamepadKeyCode) then
				row.key.press("key")
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		-- every card, so one that left while the key was held is let go too
		for _, view in views do
			for _, row in view.rows do
				if input.KeyCode == row.prompt.KeyboardKeyCode or input.KeyCode == row.prompt.GamepadKeyCode then
					row.key.release("key")
				end
			end
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		-- another player's room offers you nothing
		local whose = ownership(prompt)
		if whose == "theirs" then
			prompt.Enabled = false
		end
		if whose ~= "mine" then
			return
		end
		offered[prompt] = true
		if prompt:GetAttribute("UpgradeCard") then
			return -- UpgradeCard draws these
		end
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		tracked[prompt] = true
		shown[prompt] = if inputType then inputType.Name else "Keyboard"
		if not views[leadOf(prompt)] then
			build(leadOf(prompt))
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		shown[prompt], offered[prompt] = nil, nil
		local view, row = viewOf(prompt)
		if view and row then
			view.holding = nil
			row.key.release("hold")
			row.key.release("pointer")
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
		local view, row = viewOf(prompt)
		if view and row then
			view.holding = os.clock()
			if #view.rows > 1 then
				view.holdFill.Position = UDim2.fromOffset(52, row.y + 31)
			end
			row.key.press("hold")
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
		local view, row = viewOf(prompt)
		if view and row then
			view.holding = nil
			row.key.release("hold")
		end
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local view, row = viewOf(prompt)
		if view and row then
			view.punch = view.age
			view.holding = nil
			row.key.tap()
			if onTrigger then
				onTrigger()
			end
		end
	end)
end

return Prompts
