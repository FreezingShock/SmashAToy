-- The claw machine's screen: the clock, the picked toy, the grab button, the words that pop up, and
-- full-screen flashes. The cards are in Drift. Layout keeps the middle of the screen clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local DiceKinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DiceKinds"))
local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Rarity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rarity"))
local Icons = require(script.Parent.Icons)
local Settings = require(script.Parent.Settings)
local Tag = require(script.Parent.Tag)
local TapHand = require(script.Parent.TapHand)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawHud = {}

local page: Frame? = nil
local compact = false
local grabWords: TextLabel? = nil
local kind: TextLabel? = nil -- the rarity over the prize's name
local aimLayer: Frame, clock: TextLabel, prize: Frame, prizeName: TextLabel, prizeWorth: TextLabel
local tags: Frame
local tagged = ""
local clockRim: (Color3) -> ()
local word: TextLabel, tip: TextLabel, flash: Frame
local finger: InputObject? = nil -- held down
local pointed: Vector2? = nil -- where on the page that is
local links: { RBXScriptConnection } = {}
local wordToken = 0
local scaler: UIScale

-- `rarity` and `color` name the shelf; onDrop is the button, onTap any press outside it and where. A `first`
-- play, a new player's very first, is one green button with a hand tapping it and nothing else to read.
function ClawHud.open(parent: Frame, small: boolean, scale: UIScale, rarity: string, color: Color3, onDrop: () -> (),
	onTap: (Vector2) -> (), first: boolean?)
	ClawHud.close()
	compact, scaler = small, scale
	local root = Ui.clear({ Name = "ClawHud", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	page = root

	-- catches presses anywhere
	local zone = Ui.make("TextButton", { Name = "Zone", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
		AutoButtonColor = false, Text = "", Parent = root })
	local function where(input: InputObject): Vector2
		-- input places leave out Roblox's top bar, as AbsolutePosition does
		return (Vector2.new(input.Position.X, input.Position.Y) - root.AbsolutePosition) / scaler.Scale
	end
	zone.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		finger, pointed = input, where(input)
		onTap(pointed :: Vector2)
	end)
	table.insert(links, UserInputService.InputChanged:Connect(function(input)
		if finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseMovement) then
			pointed = where(input)
		end
	end))
	table.insert(links, UserInputService.InputEnded:Connect(function(input)
		if finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseButton1) then
			finger, pointed = nil, nil
		end
	end))

	aimLayer = Ui.clear({ Name = "Aim", Size = UDim2.fromScale(1, 1), Parent = root })
	-- in the corner, since the claw hangs across the top middle: the machine's picture, then its prize
	local wide, high = if compact then 236 else 356, if compact then 66 else 102
	local under = HudLayout.underBar(scale.Scale) -- Roblox's buttons are in this corner
	prize = Ui.clear({ Name = "Prize", Position = if compact then UDim2.fromOffset(22, math.max(12, under)) else UDim2.fromOffset(36, math.max(24, under)),
		Size = UDim2.fromOffset(wide, high), Parent = aimLayer })
	tags = Ui.clear({ Name = "Tags", Position = UDim2.new(0, 0, 1, if compact then 12 else 16), Size = UDim2.new(1, 0, 0, if compact then 25 else 30),
		Parent = prize })
	tagged = ""
	local face = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = prize }, color)
	Ui.make("UIGradient", { Color = ColorSequence.new(color:Lerp(C.window, 0.45), C.window), Parent = face })
	local picture = Icons.new(`claw_{string.lower(rarity)}`, high, prize)
	picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, high * 0.36, 0.5, 0), 3
	local words = Ui.clear({ Position = UDim2.fromOffset(high * 0.86, 0), Size = UDim2.new(1, -high * 0.86 - 12, 1, 0), ZIndex = 2, Parent = prize })
	kind = Ui.text({ Position = UDim2.fromScale(0, 0.09), Size = UDim2.fromScale(1, 0.22), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = if compact then 11 else 16, TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.upper(rarity), Parent = words })
	prizeName = Ui.text({ Position = UDim2.fromScale(0, 0.31), Size = UDim2.fromScale(1, 0.36), TextScaled = true, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = words })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 18 else 28, Parent = prizeName })
	prizeWorth = Ui.text({ Position = UDim2.fromScale(0, 0.67), Size = UDim2.fromScale(1, 0.24), FontFace = Theme.Fonts.body,
		TextSize = if compact then 12 else 17, TextWrapped = false, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "", Parent = words })
	local clockBox
	clockBox, clockRim = Ui.card({ Name = "Clock", AnchorPoint = Vector2.new(1, 0),
		Position = if compact then UDim2.new(1, -16, 0, 14) else UDim2.new(1, -30, 0, 26),
		Size = if compact then UDim2.fromOffset(104, 50) else UDim2.fromOffset(164, 78), BackgroundColor3 = C.window, Parent = aimLayer }, C.gold)
	local timer = Icons.new("timer", if compact then 38 else 60, clockBox)
	timer.AnchorPoint, timer.Position, timer.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, if compact then 18 else 28, 0.5, 0), 3
	clock = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.64, 1), FontFace = Theme.Fonts.value,
		TextSize = if compact then 21 else 34, TextColor3 = C.gold, Text = "", ZIndex = 2, Parent = clockBox })

	local dropSize = if compact then UDim2.fromOffset(136, 78) else UDim2.fromOffset(220, 108)
	local grab = Ui.button({ parent = aimLayer, face = if first then "lime" else "red", text = "GRAB!", size = dropSize, anchor = Vector2.new(1, 1),
		position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -22 else -44),
		textSize = if compact then 28 else 42 }, onDrop)
	grabWords = grab.label
	if first then
		prize.Visible, clockBox.Visible = false, false
		local hand = TapHand.new(aimLayer, if compact then 4 else 6)
		-- beside the button's word, its whole hand on the screen
		hand.Position = UDim2.new(1, if compact then -148 else -254, 1, if compact then -72 else -116)
	end

	if not UserInputService.TouchEnabled and not first then
		local hint = Ui.card({ Name = "Keys", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 36, 1, -40),
			Size = UDim2.fromOffset(276, 84), BackgroundColor3 = C.window, Parent = aimLayer }, C.pink)
		for i, line in { { "CLICK", "a toy to grab it" }, { "WASD", "then SPACE" } } do
			local y = 9 + (i - 1) * 34
			local key = Ui.box({ Position = UDim2.fromOffset(14, y + 2), Size = UDim2.fromOffset(84, 28), BackgroundColor3 = C.cream,
				ZIndex = 2, Parent = hint }, 7)
			Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = 18, TextColor3 = C.ink, Text = line[1], Parent = key })
			Ui.text({ Name = if i == 1 then "First" else "Then", Position = UDim2.fromOffset(108, y), Size = UDim2.new(1, -120, 0, 32), FontFace = Theme.Fonts.body, TextSize = 19,
				TextXAlignment = Enum.TextXAlignment.Left, Text = line[2], ZIndex = 2, Parent = hint })
		end
	end

	word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(700, 110), FontFace = Theme.Fonts.hit, TextSize = if compact then 44 else 76, Text = "",
		Visible = false, ZIndex = 4, Parent = root })
	Theme.outline(word, nil, 0.1)
	tip = Ui.text({ Name = "Tip", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -14 else -30),
		Size = UDim2.fromOffset(640, 34), FontFace = Theme.Fonts.body, TextSize = if compact then 16 else 24, Text = "", ZIndex = 4, Parent = root })
	Theme.outline(tip, nil, 0.14)
	flash = Ui.cover({ Name = "Flash", BackgroundColor3 = C.text, BackgroundTransparency = 1,
		ZIndex = 9, Parent = root })
end

function ClawHud.close()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	finger, pointed = nil, nil
	if page then
		page:Destroy()
		page = nil
	end
end

-- the page other claw scenes may draw on, whether it is the phone layout, and its scale
function ClawHud.page(): (Frame?, boolean, number)
	return page, compact, if page then scaler.Scale else 1
end

-- where on the page the finger or mouse button is held (the Toy Cannon aims with it)
function ClawHud.pointer(): Vector2?
	return pointed
end

function ClawHud.setAiming(on: boolean)
	aimLayer.Visible = on
	if on then
		tip.Text = ""
	end
end

function ClawHud.aim(secondsLeft: number, name: string?, worth: number?, odds: string?, trait: string?, size: string?, rarity: string?, note: string?)
	local left = math.max(0, math.ceil(secondsLeft))
	clock.Text = tostring(left)
	local tone = if left <= 5 then C.red else C.gold
	if clock.TextColor3 ~= tone then
		clock.TextColor3 = tone
		clockRim(tone)
	end
	-- the lit toy's own rarity, which need not be the machine's
	if kind and rarity then
		kind.Text = string.upper(rarity)
		local trim = Rarity.Info[rarity].trim
		kind.TextColor3 = Color3.fromRGB(trim[1], trim[2], trim[3]):Lerp(C.text, 0.6)
	end
	prizeName.Text = name or "Pick a toy"
	prizeName.TextColor3 = if name then C.text else C.muted
	local more = (if note then `  •  {note}` else "")
	prizeWorth.Text = if worth then `Worth {Ui.number(worth)}{more}` else "You start right over it"
	-- the labels of the picked toy, below its card
	local roll = `{trait or ""}|{size or ""}|{rarity or ""}|{odds or ""}`
	if roll ~= tagged then
		tagged = roll
		tags:ClearAllChildren()
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = tags })
		local specs = { if rarity then Tag.rarity(rarity) else false, Tag.size(size) or false, Tag.trait(trait) or false }
		for i, spec in specs :: { any } do
			if spec then
				spec.value = if rarity and i == 1 then odds else nil -- the rarity's label says the chance of this very toy
				Tag.new(tags, spec, if compact then 11 else 16).LayoutOrder = i
			end
		end
	end
end

function ClawHud.tip(text: string)
	tip.Text = text
end

-- hides the line of help while a scene has the screen
function ClawHud.quiet(on: boolean)
	tip.Visible = not on
end

-- While picking: what the player's dice can show. `lines` are Odds.cards, for one die; `rolls` are Odds.rolls,
-- the rare ones for the whole play; `kinds` says which dice they are ("3 Lucky Oak"). A phone sums the rare up.
function ClawHud.dice(lines: { any }, rolls: { any }, kinds: string)
	if not aimLayer or aimLayer:FindFirstChild("Dice") then
		return
	end
	local list: { { text: string, percent: number, color: Color3?, icon: string? } } = {}
	local shares = { bad = 0, rare = 0 }
	for _, line in lines do
		local roll = DiceKinds.roll(line.id) :: DiceKinds.Roll
		if roll.group == "bad" or roll.group == "rare" then
			shares[roll.group] += line.percent
		else
			table.insert(list, { text = roll.name, percent = line.percent, icon = roll.icon })
		end
	end
	table.insert(list, 1, { text = "Bad roll", percent = shares.bad, icon = "drift_left", color = C.red })
	if compact then
		table.insert(list, { text = "Rare roll", percent = shares.rare, icon = "luck", color = C.gold })
	else
		table.insert(list, { text = "RARE ROLLS A PLAY", percent = 0, color = C.gold })
		for _, line in rolls do
			local roll = DiceKinds.roll(line.id) :: DiceKinds.Roll
			local ink = Color3.fromRGB(roll.color[1], roll.color[2], roll.color[3])
			table.insert(list, { text = roll.name, percent = line.percent, icon = roll.icon, color = ink:Lerp(C.text, 0.55) })
		end
	end
	local row, wide = if compact then 17 else 23, if compact then 150 else 262
	local panel = Ui.card({ Name = "Dice", AnchorPoint = Vector2.new(1, 0),
		Position = if compact then UDim2.new(1, -16, 0, 74) else UDim2.new(1, -30, 0, 116),
		Size = UDim2.fromOffset(wide, row * (#list + 1) + 14), BackgroundColor3 = C.window, Parent = aimLayer }, C.violet)
	local function words(text: string, y: number, size: number, color: Color3, x: number, align: Enum.TextXAlignment)
		Ui.text({ Position = UDim2.fromOffset(x, y), Size = UDim2.new(1, -x - 10, 0, row), FontFace = Theme.Fonts.button, TextSize = size,
			TextColor3 = color, TextXAlignment = align, TextWrapped = false, Text = text, ZIndex = 2, Parent = panel })
	end
	words(string.upper(kinds), 6, if compact then 12 else 19, C.cream, 12, Enum.TextXAlignment.Left)
	for i, entry in list do
		local y = 6 + row * i
		local size = if compact then 11 else 16
		if not entry.icon then
			words(entry.text, y, size, entry.color :: Color3, 12, Enum.TextXAlignment.Left)
			continue
		end
		local icon = Icons.new(entry.icon, row - 2, panel)
		icon.Position, icon.ZIndex = UDim2.fromOffset(10, y + 1), 2
		words(entry.text, y, size, entry.color or C.text, row + 14, Enum.TextXAlignment.Left)
		-- two figures, however small it is
		local percent = entry.percent
		local places = if percent >= 1 then 1 else math.clamp(1 - math.floor(math.log10(math.max(percent, 1e-12))), 1, 9)
		words(string.format(`%.{places}f`, percent) .. "%", y, size, C.cream, row + 14, Enum.TextXAlignment.Right)
	end
end

-- A paid play: the price on GRAB!, and BACK, which leaves without paying.
function ClawHud.price(price: string?)
	if not aimLayer or not grabWords then
		return
	end
	grabWords.Text = if price then `GRAB {price}` else "GRAB!"
	local hint = price and aimLayer:FindFirstChild("Keys")
	local first = hint and hint:FindFirstChild("First")
	if first then
		first.Text = "a toy to see its odds"
	end
end

function ClawHud.back(onBack: () -> ())
	if aimLayer and not aimLayer:FindFirstChild("Back") then
		local button = Ui.button({ parent = aimLayer, face = "violet", text = "BACK", size = if compact then UDim2.fromOffset(92, 44) else UDim2.fromOffset(150, 66),
			anchor = Vector2.new(1, 1), position = UDim2.new(1, if compact then -26 else -44, 1, if compact then -108 else -166),
			textSize = if compact then 20 else 30 }, onBack)
		button.root.Name = "Back"
	end
end

-- The chance of ending on each toy if the lit one is grabbed: a tag over every toy, adding up to 100%, and a
-- line for what else the cards can do. `tags` are { at = place on the page in pixels, chance, picked }.
function ClawHud.landing(tags: { { at: Vector2, chance: number, picked: boolean } }?, extra: string?)
	if not aimLayer then
		return
	end
	local layer = aimLayer:FindFirstChild("Landing")
	if not layer then
		layer = Ui.clear({ Name = "Landing", Size = UDim2.fromScale(1, 1), Parent = aimLayer })
	end
	layer.Visible = tags ~= nil
	-- on a phone the name card draws in while the chances show, to stand clear of them
	if compact and prize then
		local shrink = prize:FindFirstChild("Shrink") or Ui.make("UIScale", { Name = "Shrink", Parent = prize })
		shrink.Scale = if tags then 0.78 else 1
	end
	if not tags then
		return
	end
	for i, entry in tags do
		local chip = layer:FindFirstChild("Chance" .. i)
		if not chip then
			chip = Ui.card({ Name = "Chance" .. i, AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = C.window, Parent = layer }, C.edge)
			Ui.text({ Name = "Text", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextWrapped = false, ZIndex = 2, Parent = chip })
		end
		local percent = entry.chance * 100
		local text = if percent >= 9.95 then `{math.floor(percent + 0.5)}%` elseif percent >= 0.05 then `{math.floor(percent * 10 + 0.5) / 10}%` else "<0.1%"
		local big = entry.picked
		chip.Size = if big then UDim2.fromOffset(if compact then 66 else 132, if compact then 20 else 38)
			else UDim2.fromOffset(if compact then 36 else 68, if compact then 14 else 26)
		chip.Text.Text = if big then `KEEP {text}` else text
		chip.Text.TextSize = if big then (if compact then 13 else 24) else (if compact then 10 else 17)
		chip.Text.TextColor3 = if big then C.green else C.cream
		chip.ZIndex = if big then 3 else 2
		local point = entry.at / scaler.Scale
		chip.Position = UDim2.fromOffset(point.X, point.Y)
	end
	local note = layer:FindFirstChild("Extra")
	if not note then
		note = Ui.text({ Name = "Extra", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -10 else -18),
			Size = UDim2.fromOffset(if compact then 420 else 760, if compact then 34 else 30), FontFace = Theme.Fonts.body,
			TextSize = if compact then 12 else 19, TextColor3 = C.cream, ZIndex = 4, Parent = layer })
		Theme.outline(note, nil, 0.14)
	end
	-- two lines on a phone, where one would run past the label and be lost
	note.Text = if compact then string.gsub(extra or "", "%. Twin", ".\nTwin") else extra or ""
end

-- a hit word that pops and fades
function ClawHud.pop(text: string, color: Color3, seconds: number?)
	word.Text, word.TextColor3, word.Visible = text, color, true
	word.Position = UDim2.fromScale(0.5, 0.26)
	TweenService:Create(word, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.2) }):Play()
	wordToken += 1
	local token, mine = wordToken, word
	task.delay(seconds or 0.7, function()
		if token == wordToken then
			mine.Visible = false
		end
	end)
end

-- covers the screen in a color; `amount` 1 is solid. Calm mode fades to dark instead of flashing.
function ClawHud.cover(color: Color3, amount: number)
	flash.BackgroundColor3 = if Settings.on("calm") then C.well else color
	flash.BackgroundTransparency = 1 - math.clamp(amount, 0, 1)
end

return ClawHud
