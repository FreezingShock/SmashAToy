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
local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))
local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Styles = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PromptStyles"))
local Anim = require(script.Parent.PromptAnim)
local Art = require(script.Parent.Art)
local CardKit = require(script.Parent.CardKit)
local GuideTrail = require(script.Parent.GuideTrail)
local Amount = require(script.Parent.Amount)
local Icons = require(script.Parent.Icons)
local Highlighter = require(script.Parent.Highlighter)
local NameTags = require(script.Parent.NameTags)
local KeyCap = require(script.Parent.KeyCap)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Pixel = require(script.Parent.Pixel)
local PromptBody = require(script.Parent.PromptBody)
local Ui = require(script.Parent.Ui)
local UiAnim = require(script.Parent.Anim)
local C = Theme.Colors

local Prompts = {}

local REPAINT = 0.1 -- seconds between looks at what a card says
local MAX_BEACONS = 4 -- the nearest ones only, so a wall of machines stays readable
local CARD_W = 328
local MARGIN = 22 -- the same on both sides, so the name, the price and the buttons stand in the middle
local KEY, GAP = 44, 8 -- the keycap right of its button
local FACE_H = 38
local PRICE_W = 96 -- a card with a price on its buttons is wider
local PRICE_MAX = 112 -- how far a plate grows for a long price
local BAND = 66 -- a shop card (PromptShop) has a big price this tall between the name and the buttons
local HEADER = 40 -- the name's band across the top of the card
local TITLE_H = 30 -- the row of the name and its plate, in the middle of the band
local ART, SHOP_ART = 80, 92 -- the picture's starburst tile, hanging off the card's left edge
local ART_REACH = 0.57 -- of its size: how far the tilted, wobbling tile gets from its middle
local PHONE_HEIGHT, PHONE_SIZE = 500, 0.82 -- a screen lower than this gets the card this much smaller
-- what a press at a machine spends, by the card's style, for the count on its button (PromptHave)
local SPENDS = { claw = "ticket", capsule = "capsule", fuse = "fuse" }
local ROBUX_SIZE = 26 -- the Robux sign fills its font box, so it is set smaller than the figures beside it
-- the card folded shut, as a sign (PromptSign): only its header, small from afar
local SIGN_H, SIGN_ART = 50, 0.6 -- and how big its picture is then
local SIGN_BODY = 12 -- pixels of the card under the header before the header's lower rail shows
local SIGN_SLIDE = 30 -- pixels it opens while the header goes from the whole sign to a card's own
local SIGN_ROOM = 52 -- wider by this, so its words stay big beside the plate
local SIGN_NEAR, SIGN_SPARE = 24, 2 -- studs within which the sign's plate shows
local SIGN_REF, SIGN_LEAST = 26, 0.5 -- full size this near the camera, and never smaller than this
local UNFOLD, WIDEN = 0.32, 0.22 -- seconds
local LETTER = 0.55 -- how wide a title's letter is, of its size
local BUTTON_TRAVEL = 6 -- how far the action button sinks with its key
-- several prompts as rows of one card (PromptGroup): one column of buttons, one of keys
local ROW_Y, ROW_PITCH = 48, 50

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
	amount: GuiObject?, -- the coin and number on the price plate
	have: GuiObject?, -- or how many of a thing are left, when there is no price
	haveText: TextLabel?,
}

type View = {
	faceW: number, -- of a lone button
	prompt: ProximityPrompt,
	rows: { Row },
	style: any,
	gui: BillboardGui,
	card: Frame,
	body: PromptBody.Body, -- how it moves
	hit: TextButton,
	title: TextLabel,
	art: CardKit.Art,
	band: CardKit.Band,
	heading: GuiObject, -- the row of the name and its plate
	artX: number, -- where the picture's middle is on the open card
	iconSize: number,
	height: number,
	full: number, -- the card with every row
	paintRim: (Color3) -> (),
	setRarity: (spec: any) -> (),
	rarity: Frame,
	iconTile: Frame,
	icon: GuiObject?,
	iconName: string,
	holdFill: Frame,
	big: ((ProximityPrompt) -> ())?, -- writes a shop card's big price
	beacon: Frame,
	beaconScale: UIScale,
	beaconIcon: GuiObject?,
	near: number, -- the beacon, 0 to 1
	holding: number?, -- when the hold began
	painted: number, -- the age when the words and colors were last read
	input: string?, -- and the input its keys were drawn for
	size: number, -- the card's on this screen
	wide: number, -- the open card
	sign: Sign?,
}

-- how far a sign has come: `wide` 1 with room for its plate, `open` 1 as the whole card. The scale grows its picture.
type Sign = { wide: number, open: number, near: boolean, scale: UIScale, drawn: string }

local tracked: { [ProximityPrompt]: boolean } = {}
local views: { [ProximityPrompt]: View } = {}
local hidden: { [string]: boolean } = {} -- reasons other screens gave for no prompts
local shown: { [ProximityPrompt]: string } = {} -- in reach, with the input type
-- every prompt Roblox is offering, styled or not, so no other control takes its key
local offered: { [ProximityPrompt]: boolean } = {}
local container: Instance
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
-- `input`: how Roblox was offering it, until it says that it stopped
local resting: { [ProximityPrompt]: { lost: ProximityPrompt, input: string? } } = {} -- a prompt put to rest, and the one that lost its key
local function lostKey(view: View): ProximityPrompt?
	if #view.rows < 2 then
		return nil
	end
	for _, row in view.rows do
		if row.prompt.Enabled and not shown[row.prompt] then
			for other in offered do -- an upgrade card's prompt too, which is never in `shown`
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
				resting[row.prompt] = { lost = lost :: ProximityPrompt, input = shown[row.prompt] }
				shown[row.prompt], offered[row.prompt] = nil, nil -- at once, so the other card is not judged by it
			end
		end
	end
	for prompt, rest in resting do
		local lost = rest.lost
		local taken = false
		for other in offered do
			taken = taken or (other ~= lost and other.KeyboardKeyCode == lost.KeyboardKeyCode)
		end
		if not taken or not lost.Parent then
			resting[prompt] = nil
			-- a rest too short for Roblox to notice brings no PromptShown after it, and the card stayed away
			if rest.input then
				shown[prompt], offered[prompt] = rest.input, true
			end
		end
		prompt.Enabled = not taken and prompt:GetAttribute("PromptGone") ~= true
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
	local shop = prompt:GetAttribute("PromptShop") == true
	local band = if shop then BAND else 0
	local height = ROW_Y + (if grouped then #members * ROW_PITCH + 6 else FACE_H + 14) + band
	local extra = if shop then 48 else 0
	for _, member in members do
		if member:GetAttribute("PromptPriced") or member:GetAttribute("PromptHave") ~= nil then
			extra = math.max(extra, if shop then 48 else 46)
		end
	end
	if prompt:GetAttribute("PromptSign") then
		extra = math.max(extra, SIGN_ROOM)
	end
	local cardW = CARD_W + extra

	-- it lives in PlayerGui: buttons take input there and icons draw reliably
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Name = "Prompt",
		Adornee = prompt.Parent,
		Size = UDim2.fromOffset(620, 620), -- room to move a card up on a phone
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

	local tail = PromptBody.tail(card, rimColor)

	-- the pixel border every card in the game wears
	local window = Ui.box(
		{ Name = "Window", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, ZIndex = 2, Parent = card },
		9
	)
	window.BackgroundColor3 = CardKit.body(rimColor)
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

	local artSize = if shop then SHOP_ART else ART
	local art = CardKit.art(card, 0, 0, artSize, artSize)
	-- hung far enough out to stay off the words and buttons
	art.root.AnchorPoint = Vector2.new(0.5, 0.5)
	art.root.Position = UDim2.fromOffset(math.floor(MARGIN - 4 - ART_REACH * artSize), height / 2)
	art.root.Rotation = -6
	art.paint(CardKit.faces(rimColor))
	Theme.glow(art.root, rimColor, 8, 0.5)
	art.well.Size = UDim2.fromScale(1, 1)
	local iconTile = art.well
	local header = CardKit.band(window, HEADER)
	header.paint(rimColor)

	-- the rarity on its own pixel plate, then the name
	local heading = Ui.clear({
		Name = "Heading",
		Position = UDim2.fromOffset(MARGIN, HEADER / 2 - TITLE_H / 2),
		Size = UDim2.new(1, -MARGIN * 2, 0, TITLE_H), -- as wide as the card, which a sign changes
		ZIndex = 5,
		Parent = card,
	})
	Ui.make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 7),
		Parent = heading,
	})
	local rarityPlate, setRarity = Tag.new(heading, nil, 14, 26)
	rarityPlate.Name, rarityPlate.LayoutOrder = "Plate", 1
	rarityPlate.Visible = false
	-- the SHOP's title, moved from the header's own label into the row with the plate
	local title = header.label
	title.TextScaled, title.AutomaticSize = false, Enum.AutomaticSize.X
	title.Size, title.TextSize, title.LayoutOrder, title.ZIndex = UDim2.fromOffset(0, 28), 26, 2, 5
	title.Parent = heading

	-- each action button stands on a lip, so it can sink when its key does
	local rows = {}
	local function addRow(member: ProximityPrompt, index: number): Row
		local y = ROW_Y + band + (index - 1) * ROW_PITCH
		local left, width = MARGIN, cardW - MARGIN * 2 - KEY - GAP
		local function slab(name: string, top: number): GuiObject
			local props = {
				Name = name,
				Position = UDim2.fromOffset(left, top),
				Size = UDim2.fromOffset(width, FACE_H),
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
			Position = UDim2.fromOffset(left + 8, y + 2),
			Size = UDim2.fromOffset(width - 16, FACE_H - 2),
			FontFace = Theme.Fonts.button,
			TextSize = 24,
			TextWrapped = false,
			ZIndex = 5,
			Parent = card,
		})
		Theme.outline(action, nil, 0.12)
		local actionX = left + 8
		if grouped and member:GetAttribute("PromptRowIcon") then
			actionX = left + 42 -- as much on each side, so the words stay in the button's middle
			action.Position = UDim2.fromOffset(actionX, y + 2)
			action.Size = UDim2.fromOffset(width - 84, FACE_H - 2)
			action.TextScaled = true
			Ui.make("UITextSizeConstraint", { MaxTextSize = 24, Parent = action })
		end
		local parts: { [GuiObject]: number } = { [face] = y, [action] = y + 2 }
		-- rows that share a card each wear a small picture, all on one line down the left
		local rowIcon = grouped and member:GetAttribute("PromptRowIcon")
		local home: { [GuiObject]: number } = { [face] = left, [action] = actionX }
		if rowIcon then
			local picture = Icons.new(rowIcon, 30, card)
			picture.Name = "RowIcon" .. suffix
			picture.Position = UDim2.fromOffset(left + 8, y + 4)
			picture.ZIndex = 5
			parts[picture], home[picture] = y + 4, left + 8
		end

		-- the price on its own dark plate at the button's far end, coin first
		local cost: GuiObject?, setCost, costText = nil, nil, nil
		local coinPart: GuiObject?, have: GuiObject?, haveText: TextLabel? = nil, nil, nil
		if member:GetAttribute("PromptPriced") or member:GetAttribute("PromptHave") ~= nil then
			local plate = Tag.price({ Name = "Cost" .. suffix, Position = UDim2.fromOffset(left + width - PRICE_W - 4, y + 5),
				Size = UDim2.fromOffset(PRICE_W, 28), ZIndex = 5, Parent = card })
			-- the number shrinks to stay on its plate, however many figures it has
			local amount = Ui.clear({ Name = "Amount", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = plate })
			local coin = Icons.new(Amount.Icons.coins, 22, amount)
			coin.Position, coin.ZIndex = UDim2.fromOffset(5, 3), 6
			local value = Ui.text({ Name = "Value", Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -33, 1, 0),
				FontFace = Theme.Fonts.value, TextSize = Ui.valueSize(22), TextColor3 = C.cream, TextWrapped = false, ZIndex = 6, Parent = amount })
			local function set(text: string)
				value.Text = text
			end
			cost, setCost, costText, coinPart = plate, set, value, amount
			local thing = member:GetAttribute("PromptHaveIcon") or SPENDS[member:GetAttribute("PromptStyle") or ""]
			if thing then
				local stock = Ui.clear({ Name = "Have", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = plate })
				local picture = Icons.new(thing, 24, stock)
				picture.Position, picture.ZIndex = UDim2.fromOffset(8, 2), 6
				have = stock
				haveText = Ui.text({ Name = "Count", Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0),
					FontFace = Theme.Fonts.value, TextSize = 24, TextWrapped = false, ZIndex = 6, Parent = stock })
			end
			parts[plate], home[plate] = y + 5, left + width - PRICE_W - 4
			action.TextScaled = true
			if not action:FindFirstChildOfClass("UITextSizeConstraint") then
				Ui.make("UITextSizeConstraint", { MaxTextSize = 24, Parent = action })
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
			size = KEY,
			position = UDim2.fromOffset(cardW - MARGIN - KEY / 2, y + FACE_H / 2 + 2),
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
			amount = coinPart,
			have = have,
			haveText = haveText,
		}
	end
	for index, member in members do
		rows[index] = addRow(member, index)
	end

	-- a shop card's price, big enough to read across the aisle, and what it means under it
	local big: ((ProximityPrompt) -> ())? = nil
	if shop then
		local well = Ui.clear({ Name = "BigPrice", Position = UDim2.fromOffset(MARGIN, 49), Size = UDim2.fromOffset(cardW - MARGIN * 2, BAND),
			ZIndex = 3, Parent = card })
		Tag.price({ Name = "Plate", Position = UDim2.fromOffset(8, -2), Size = UDim2.new(1, -16, 0, 36), ZIndex = 3, Parent = well })
		local amount, set, value = Amount.new(well, { unit = "coins", size = 38, icon = 36, align = Enum.HorizontalAlignment.Center,
			props = { Name = "Value", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 32), ZIndex = 4 } })
		value.ZIndex = 4
		Theme.outline(value, nil, 0.1)
		local note = Ui.text({ Name = "Note", Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 20),
			FontFace = Theme.Fonts.button, TextSize = 19, TextColor3 = C.text, TextWrapped = false, ZIndex = 4, Parent = well })
		Theme.outline(note, nil, 0.1)
		big = function(lead: ProximityPrompt)
			local price, status = lead:GetAttribute("ShopBig"), lead:GetAttribute("ShopStatus")
			local words = status or ""
			if lead:GetAttribute("ShopRobux") then
				words = string.gsub(words, Store.Robux, `<font size="{ROBUX_SIZE}">{Store.Robux}</font> `)
			end
			set(if price then Ui.priceText(price) else words, if price then "coins" else "")
			value.TextColor3 = if lead:GetAttribute("ShopRobux") then C.green elseif not price then C.neon elseif lead:GetAttribute("ShopAfford") ~= false then C.green else C.red
			note.Text = lead:GetAttribute("ShopNote") or ""
			amount.Visible = true
		end
	end

	local holdFill = Ui.box({
		Name = "Hold",
		Position = UDim2.new(0, MARGIN, 1, -6),
		Size = UDim2.fromOffset(0, 4),
		BackgroundColor3 = C.neon,
		ZIndex = 6,
		Parent = card,
	}, 2)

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
		window.BackgroundColor3 = CardKit.body(color)
		header.paint(color)
		art.paint(CardKit.faces(color))
		paintBeacon(color)
		for _, part in tail do
			part.BackgroundColor3 = color
		end
	end

	gui.Parent = container

	local body = PromptBody.new(card, rimColor)
	local camera = Workspace.CurrentCamera
	body.base = if camera and camera.ViewportSize.Y < PHONE_HEIGHT then PHONE_SIZE else 1

	local view: View = {
		prompt = prompt,
		style = style,
		gui = gui,
		card = card,
		body = body,
		hit = hit,
		title = title,
		art = art,
		band = header,
		heading = heading,
		artX = art.root.Position.X.Offset,
		iconSize = artSize - 14,
		rows = rows,
		height = height,
		full = height,
		paintRim = paintRim,
		setRarity = setRarity,
		rarity = rarityPlate,
		iconTile = iconTile,
		icon = newIcon(iconName, artSize - 14, iconTile),
		iconName = iconName,
		holdFill = holdFill,
		big = big,
		beacon = beacon,
		beaconScale = beaconScale,
		beaconIcon = newIcon(iconName, 36, beacon),
		near = 0,
		holding = nil,
		painted = -math.huge,
		faceW = cardW - MARGIN * 2 - KEY - GAP,
		size = body.base,
		wide = cardW,
		sign = if prompt:GetAttribute("PromptSign") then { wide = 0, open = 0, near = false, scale = Ui.make("UIScale", { Parent = art.root }), drawn = "" } else nil,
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
				Position = UDim2.fromOffset(0, row.y - 5),
				Size = UDim2.fromOffset(cardW, ROW_PITCH),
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

-- On a phone the guide card, the tool's name and the hotbar fill the bottom of the screen and draw over
-- a card in the world, so the card is moved up clear of them. `lift` is where it hangs, in studs.
local function clearOfHud(view: View, lift: number): number
	local camera, at = Workspace.CurrentCamera, positionOf(view.prompt)
	if not camera or not at or camera.ViewportSize.Y >= PHONE_HEIGHT then
		return 0
	end
	local point = camera:WorldToViewportPoint(at + Vector3.new(0, lift, 0))
	if point.Z <= 0 then
		return 0
	end
	local screen = camera.ViewportSize
	local layout = HudLayout.get(screen.X, screen.Y, UserInputService.TouchEnabled)
	local floor = screen.Y - (layout.hint.bottom + layout.hint.height + layout.hint.saving) * layout.factor
	local half = (view.card.Size.Y.Offset / 2 + 18) * view.body.base -- and the pointer under it
	local up = math.min(0, floor - (point.Y + half))
	return math.max(up, math.min(0, half + 4 - point.Y)) -- never off the top instead
end

-- shows the rows that fit above the card's lower edge, `tall` down; one with nothing to offer never
local function showRows(view: View, tall: number)
	for i, row in view.rows do
		local on = row.prompt:GetAttribute("PromptGone") ~= true and row.y + FACE_H + BUTTON_TRAVEL <= tall
		local suffix = if i == 1 then "" else tostring(i)
		for _, part in { row.face, row.lip, row.action, row.key.root } :: { GuiObject } do
			part.Visible = on
		end
		for _, name in { "Cost" .. suffix, "RowIcon" .. suffix, "Tap" .. i } do
			local part = view.card:FindFirstChild(name) :: GuiObject?
			if part and (not on or name ~= "Cost" .. suffix) then
				part.Visible = on
			end
		end
	end
end

-- the name and the plate beside it, in letters that fit `width`
local function writeTitle(view: View, words: string, width: number)
	view.title.Text = words
	-- a long name beside a plate gets smaller letters, so it stays on its band
	local room = width - MARGIN * 2 - 4 - (if view.rarity.Visible then view.rarity.Size.X.Offset + 7 else 0)
	view.title.TextSize = math.clamp(math.floor(room / (math.max(1, #words) * LETTER)), 14, 26)
end

local function glide(value: number, on: boolean, dt: number, seconds: number): number
	return if UiAnim.reduced() then (if on then 1 else 0) else math.clamp(value + (if on then dt else -dt) / seconds, 0, 1)
end

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

-- A sign is the card itself, folded up to its header: it widens for its plate, then its lower edge runs down
-- past the rows. So what is read from afar is what opens, and nothing is swapped for another card.
local function fold(view: View, sign: Sign, dt: number, wantOpen: boolean, away: number)
	local prompt = view.prompt
	sign.near = away <= SIGN_NEAR + (if sign.near then SIGN_SPARE else 0)
	local plate = prompt:GetAttribute("PromptSignTag")
	local stays = prompt:GetAttribute("PromptSignStays") == true
	sign.wide = glide(sign.wide, wantOpen or (sign.near and plate ~= nil), dt, WIDEN)
	sign.open = glide(sign.open, wantOpen, math.min(dt, 1 / 30), UNFOLD)

	-- its size on screen follows the distance until it opens
	local camera, at = Workspace.CurrentCamera, positionOf(prompt)
	local far = if camera and at then (camera.CFrame.Position - at).Magnitude else SIGN_REF
	local open = ease(sign.open)
	local seen = math.clamp(math.sqrt(SIGN_REF / math.max(1, far)), SIGN_LEAST, 1)
	view.body.base = view.size * (seen + (1 - seen) * open)

	local words = prompt:GetAttribute("PromptSign") or ""
	local key = `{words}|{plate}|{stays}|{sign.wide}|{sign.open}|{view.height}`
	if key == sign.drawn then
		return
	end
	sign.drawn = key
	local narrow = math.min(view.wide, #words * LETTER * 26 + MARGIN * 2 + 14)
	local width = math.floor(narrow + (view.wide - narrow) * ease(sign.wide))
	local tall = math.floor(SIGN_H + (view.height - SIGN_H) * open)
	view.card.Size = UDim2.fromOffset(width, tall)
	view.art.root.Position = UDim2.fromOffset(math.floor(-10 + (view.artX + 10) * open), math.floor(tall / 2))
	sign.scale.Scale = SIGN_ART + (1 - SIGN_ART) * open
	-- shut, the header is the whole sign with its words in the middle; the rail comes in once there is a card under it
	local header = math.round(SIGN_H + (HEADER - SIGN_H) * math.min(1, (tall - SIGN_H) / SIGN_SLIDE))
	local closed = tall < header + SIGN_BODY
	view.band.fit(if closed then tall else header, closed)
	view.heading.Position = UDim2.fromOffset(MARGIN, math.round((header - TITLE_H) / 2))
	showRows(view, tall)
	if stays or sign.open < 0.5 then
		if plate then
			view.setRarity({ text = plate, color = C.window })
		end
		view.rarity.LayoutOrder, view.rarity.Visible = 3, plate ~= nil and sign.wide > 0.6
		writeTitle(view, words, width)
	else
		view.painted = -math.huge -- the character's own name and label, this same frame
	end
end

-- `away` is how many studs the player is from it
local function step(view: View, dt: number, wantOpen: boolean, wantNear: boolean, away: number)
	local prompt, style = view.prompt, view.style
	local body, sign = view.body, view.sign
	local before = body.open
	local signs = prompt:GetAttribute("PromptSign") ~= nil -- what it said may end while it is up: then it leaves as any card
	if sign and (signs or wantOpen) then
		-- far off or gone it folds up first where it stands
		fold(view, sign, dt, wantOpen, away)
		if signs then
			wantOpen, wantNear = wantOpen or wantNear, false
		end
	end
	PromptBody.step(body, dt, wantOpen, 0, -100 * stackIndex(prompt) + clearOfHud(view, style.lift), view.holding ~= nil)
	view.near = math.clamp(view.near + if wantNear then dt / 0.35 else -dt / 0.22, 0, 1)

	-- A rarity machine can be reskinned while its prompt is on screen. Looking a few times a second is
	-- enough for that, and every frame cost more than the rest of the card together.
	local input = shownIn(view) or "Keyboard"
	local repaint = before <= 0 or input ~= view.input or view.body.age - view.painted >= REPAINT
	if repaint then
		view.painted, view.input = view.body.age, input
		if sign then
			style = Styles.resolve(prompt) -- its color says what the stand does now, which can change under it
			view.style = style
		end
		view.paintRim(rimOf(prompt, style, (looks(prompt, style))))
	end
	if view.body.open > 0 and repaint then
		local faceName, iconName, actionText = looks(prompt, style)
		if iconName ~= view.iconName then
			if view.icon then
				view.icon:Destroy()
			end
			if view.beaconIcon then
				view.beaconIcon:Destroy()
			end
			view.icon, view.beaconIcon = newIcon(iconName, view.iconSize, view.iconTile), newIcon(iconName, 36, view.beacon)
			view.iconName = iconName
		end
		local rim = rimOf(prompt, style, faceName)
		-- a plate beside the name: the machine's rarity in front of it, or a custom label behind it
		local rarity, label = prompt:GetAttribute("PromptRarity"), prompt:GetAttribute("PromptLabel")
		local signed = sign ~= nil and signs and (prompt:GetAttribute("PromptSignStays") == true or sign.open < 0.5)
		if signed then
			rarity = nil -- the sign's words and plate are up (fold)
		elseif rarity then
			local spec = if Rarity.Info[rarity] then Tag.rarity(rarity) else { text = rarity }
			spec.color = rim
			view.setRarity(spec)
		elseif label then
			view.setRarity(Tag.job(label))
		end
		if not signed then
			view.rarity.LayoutOrder = if rarity then 1 else 3
			view.rarity.Visible = rarity ~= nil or label ~= nil
			writeTitle(view, string.upper(prompt.ObjectText), view.card.Size.X.Offset)
		end
		if view.big then
			view.big(prompt)
		end
		for _, row in view.rows do
			local rowFace = faceName
			local rowText = actionText
			if #view.rows > 1 or view.big then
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
				local count = row.prompt:GetAttribute("PromptHave")
				local counted = price == nil and count ~= nil and row.have ~= nil
				if row.amount then
					row.amount.Visible = price ~= nil
				end
				if row.have and row.haveText then
					row.have.Visible = counted
					row.haveText.Text = if counted then Ui.number(count) else ""
					row.haveText.TextColor3 = if count == 0 then C.red else C.text
				end
				row.cost.Visible = price ~= nil or counted
				-- a long price gets a wider plate, taken from the words' side of the button
				local wide = if price then math.clamp(40 + #tostring(price) * 11, PRICE_W, PRICE_MAX) else PRICE_W
				row.cost.Size = UDim2.fromOffset(wide, row.cost.Size.Y.Offset)
				if price and row.costText then
					row.costText.TextSize = math.min(Ui.valueSize(22), math.floor((wide - 35) / (#tostring(price) * 0.4)))
				end
				row.cost.Position = UDim2.fromOffset(row.face.Position.X.Offset + row.width - wide - 4, row.cost.Position.Y.Offset)
				if price then
					row.setCost(price)
					row.costText.TextColor3 = if row.prompt:GetAttribute("PromptAfford") ~= false then C.green else C.red
				end
				-- the words have the rest of the button
				-- the words stay in the middle of what the plate leaves
				local face, from = row.face.Position.X.Offset, row.action.Position.X.Offset
				local taken = if price or counted then wide + 8 else from - face
				row.action.Size = UDim2.fromOffset(face + row.width - from - taken, FACE_H - 2)
			end
			row.key.set(
				keyName(row.prompt, input),
				if input == "Gamepad" then "pad" elseif input == "Touch" then "touch" else "key",
				if #view.rows > 1 then Theme.Faces[rowFace][1] else rim
			)
		end
		-- a row with nothing of its own to offer (PromptGone) leaves the card, which closes up
		local gone = 0
		for _, row in view.rows do
			gone += if row.prompt:GetAttribute("PromptGone") == true then 1 else 0
		end
		local tall = view.full - gone * ROW_PITCH
		if sign then
			view.height = tall -- fold sizes it
		else
			showRows(view, tall)
			if tall ~= view.height then
				view.height = tall
				view.card.Size = UDim2.fromOffset(view.card.Size.X.Offset, tall)
				view.art.root.Position = UDim2.fromOffset(view.artX, tall / 2)
			end
		end
	end

	if view.body.open > 0 then
		view.art.root.Rotation = -6 + math.sin(view.body.age * 3) * 3 + 360 * PromptBody.jump(body)
		view.art.spin(view.body.age)

		local held = if view.holding and prompt.HoldDuration > 0
			then math.clamp((os.clock() - view.holding) / prompt.HoldDuration, 0, 1)
			else 0
		view.holdFill.Size = UDim2.fromOffset(view.faceW * held, 4)
	end

	cover(prompt, view.body.open > 0)

	-- the beacon can sit lower than the card, clear of what the object shows off
	local raised = if sign then ease(sign.open) else math.min(1, view.body.open * 2.5)
	local height = style.beaconLift + (style.lift - style.beaconLift) * raised
	view.gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)

	-- the beacon shrinks into the card as it opens
	local beacon = view.near * (1 - math.min(1, view.body.open * 2.5))
	view.beacon.Visible = beacon > 0
	view.beaconScale.Scale = Anim.enter("pop", beacon).scale * (1 + 0.06 * math.sin(view.body.age * 4))
	view.beacon.Position = UDim2.new(0.5, 0, 0.5, math.sin(view.body.age * 2.4) * 5 + 30 * (1 - beacon))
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

-- true while some other prompt of the game's reaches `at`: a tag that follows a walking worker
-- (client/WorkerSigns) steps aside then, or it would take that prompt's key
function Prompts.reaching(at: Vector3): boolean
	for prompt in tracked do
		local position = prompt.Enabled and positionOf(prompt)
		if position and (position - at).Magnitude <= prompt.MaxActivationDistance + 1 and ownership(prompt) == "mine" then
			return true
		end
	end
	return false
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

-- the prompt whose upgrade card is up (UpgradeCard draws it), so its thing wears the outline too
local carded: ProximityPrompt? = nil
function Prompts.setCarded(prompt: ProximityPrompt?)
	carded = prompt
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
	local prompt = if best then best.prompt elseif quiet then nil else carded
	local model = prompt and thingOf(prompt)
	if not prompt or not model then
		Highlighter.set("prompt", nil)
		return
	end
	local style = if best then best.style else Styles.resolve(prompt)
	local colors = Highlighter.rarity(model) or GlowLooks.of(rimOf(prompt, style, style.face))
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
-- whether an open card lies over that piece of the screen, so what stands there can step aside for it
function Prompts.covers(from: Vector2, to: Vector2): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	for _, view in views do
		local at = positionOf(view.prompt)
		-- not a sign read from afar: the buttons would blink as the camera turns
		if at and view.card.Visible and view.body.open > 0.5 and (not view.sign or view.sign.open > 0.5) then
			local point = camera:WorldToViewportPoint(at + view.gui.StudsOffsetWorldSpace)
			local scale = view.card:FindFirstChildWhichIsA("UIScale")
			local half = Vector2.new(view.card.Size.X.Offset, view.card.Size.Y.Offset) / 2 * (if scale then scale.Scale else 1)
			local middle = Vector2.new(point.X + view.card.Position.X.Offset, point.Y + view.card.Position.Y.Offset)
			if point.Z > 0 and middle.X - half.X < to.X and middle.X + half.X > from.X and middle.Y - half.Y < to.Y and middle.Y + half.Y > from.Y then
				return true
			end
		end
	end
	return false
end

function Prompts.update(dt: number, quiet: boolean)
	quiet = quiet or next(hidden) ~= nil
	ProximityPromptService.Enabled = not quiet
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	local nearby = {}
	if root and not quiet then
		for prompt in tracked do
			-- no reach: what it belongs to is not built yet (Unbuilt), so it has no beacon either
			if shown[prompt] or not prompt.Enabled or prompt.MaxActivationDistance <= 0 or (offered[prompt] and prompt:GetAttribute("UpgradeCard")) then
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
	-- A nearer beacon draws over a farther card, and no billboard can be told to stay in front, so
	-- there are no beacons while any card is up (an upgrade card's prompt is offered too).
	local reading = false
	for prompt in offered do
		reading = reading or prompt:GetAttribute("OwnTag") ~= true
	end

	local wantNear, away = {}, {}
	for _, entry in nearby do
		local prompt = entry.prompt
		local sign = leadOf(prompt):GetAttribute("PromptSign") ~= nil -- one to a room, and beside the count
		if not reading and (sign or count < MAX_BEACONS) and prompt.Parent and not taken[prompt.Parent] and ((sign and GuideTrail.over(entry.at)) or not GuideTrail.covers(entry.at)) and not behindWall(prompt, entry.at) then
			taken[prompt.Parent] = true
			count += if sign then 0 else 1
			local lead = leadOf(prompt)
			wantNear[lead], away[lead] = true, entry.distance
			if not views[lead] then
				build(lead)
			end
		end
	end

	settleKeys()
	for prompt, view in views do
		-- a row that streamed in after its card was built: build it again with both
		-- and one that became a sign; one that no longer is stays until it has closed, so it doesn't blink in your face
		local signs = prompt:GetAttribute("PromptSign") ~= nil
		local ended = view.sign ~= nil and not signs and view.body.open <= 0
		if ended or (signs and not view.sign) or (view.body.age - view.painted >= REPAINT and #view.rows ~= #membersOf(prompt)) then
			drop(prompt)
			if shownIn(view) then
				build(leadOf(view.rows[1].prompt))
			end
			continue
		end
		local wantOpen = shownIn(view) ~= nil and not quiet
		step(view, dt, wantOpen, wantNear[prompt] == true, away[prompt] or 0)
		if not wantOpen and not wantNear[prompt] and view.body.open <= 0 and view.near <= 0 then
			drop(prompt)
		end
	end
	outline(quiet)
end

function Prompts.init(triggered: (() -> ())?)
	onTrigger = triggered
	container = Players.LocalPlayer:WaitForChild("PlayerGui")

	PromptBody.init()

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
		if prompt:GetAttribute("OwnTag") then
			-- it goes with the worker it is on, and Roblox does not always say that it has
			prompt.Destroying:Once(function()
				offered[prompt] = nil
			end)
		end
		if prompt:GetAttribute("UpgradeCard") or prompt:GetAttribute("OwnTag") then
			return -- UpgradeCard and WorkerSigns draw these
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
		if resting[prompt] then
			resting[prompt].input = nil
		end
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
				view.holdFill.Position = UDim2.fromOffset(row.face.Position.X.Offset, row.y + 31)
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
			PromptBody.punch(view.body)
			view.holding = nil
			row.key.tap()
			if onTrigger then
				onTrigger()
			end
		end
	end)
end

return Prompts
