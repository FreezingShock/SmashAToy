-- The claw machine's screen: the clock, the grab button, the keys, the words that pop up, and full-screen
-- flashes. The picked toy is ClawCard, the chances are ClawOdds, the dice are in Drift. Layout keeps the middle of the screen clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local ClawCard = require(script.Parent.ClawCard)
local ClawOdds = require(script.Parent.ClawOdds)
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Ring = require(script.Parent.Ring)
local Settings = require(script.Parent.Settings)
local StatRow = require(script.Parent.StatRow)
local TapHand = require(script.Parent.TapHand)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawHud = {}

local page: Frame? = nil
local compact = false
local grab: Ui.Button? = nil
local writePrice: ((text: string, color: Color3) -> ())? = nil -- once a price is on it
local simple = false -- a first play: the card and the dice say one thing each
local aimLayer: Frame, clock: TextLabel, clockRing: Ring.Ring
local card: ClawCard.Card
local plates: ({ ClawOdds.Spot }, number) -> ()
local clockFull, clockSaid = 1, -1 -- the most seconds seen, and the number on it
local clockRim: (Color3) -> ()
local clockBox: Frame
local word: TextLabel, tip: Controls.Hint, flash: Frame
local finger: InputObject? = nil -- held down
local pointed: Vector2? = nil -- where on the page that is
local links: { RBXScriptConnection } = {}
local wordToken = 0
local scaler: UIScale

-- which keys pick a toy and grab it, bottom left; a phone needs none
local function keys()
	local root = Ui.clear({ Name = "Keys", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -20), Size = UDim2.fromOffset(296, 106), Parent = aimLayer })
	local plate = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = root }, C.pink)
	Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.pink:Lerp(C.ink, 0.6), C.window), Parent = plate })
	ClawOdds.tab(root, "Pick a toy", "claw", C.pink, false)
	-- one well for picking, one for each other key
	for _, spot in { { 9, 17, 126, 80 }, { 141, 17, 146, 38 }, { 141, 59, 146, 38 } } do
		Ui.box({ Name = "Well", Position = UDim2.fromOffset(spot[1], spot[2]), Size = UDim2.fromOffset(spot[3], spot[4]), BackgroundColor3 = C.well,
			BackgroundTransparency = 0.35, ZIndex = 2, Parent = root }, 0)
	end
	local Key = Enum.KeyCode
	Controls.watch(root, function(device)
		root.Visible = device ~= "touch"
		local old = root:FindFirstChild("Caps")
		if old then
			old:Destroy()
		end
		local caps = Ui.clear({ Name = "Caps", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = root })
		local function cap(text: string, kind: KeyCap.Kind?, x: number, y: number, color: Color3): KeyCap.KeyCap
			return KeyCap.new({ parent = caps, text = text, kind = kind, size = 34, position = UDim2.fromOffset(x, y), zIndex = 2, accent = color })
		end
		-- a cap in the middle of the left part of its well, and what it does beside it
		local function line(text: string, kind: KeyCap.Kind?, y: number, codes: { Enum.KeyCode }, color: Color3, does: string)
			local key = cap(text, kind, 180, y, color)
			key.root.AnchorPoint = Vector2.new(0.5, 0)
			key.bind(codes)
			local label = Ui.text({ Position = UDim2.fromOffset(217, y), Size = UDim2.fromOffset(68, 34), FontFace = Theme.Fonts.button, TextSize = 20, TextWrapped = false,
				TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Text = does, ZIndex = 2, Parent = caps })
			Theme.outline(label, nil, 0.14)
		end
		local pick, go = Theme.Faces.cyan[1], C.red
		if device == "pad" then
			local pad = cap("D-PAD", nil, 72, 40, pick)
			pad.root.AnchorPoint = Vector2.new(0.5, 0)
			pad.bind({ Key.DPadUp, Key.DPadDown, Key.DPadLeft, Key.DPadRight })
			line("A", "pad", 19, { Key.ButtonA }, go, "GRAB")
			line("B", "pad", 61, { Key.ButtonB }, C.soft, "BACK")
			return
		end
		cap("W", nil, 54, 19, pick).bind({ Key.W, Key.Up })
		for i, one in { { "A", Key.A, Key.Left }, { "S", Key.S, Key.Down }, { "D", Key.D, Key.Right } } :: { any } do
			cap(one[1], nil, 16 + (i - 1) * 38, 57, pick).bind({ one[2], one[3] })
		end
		line("CLICK", nil, 19, {}, C.gold, "A TOY")
		line("SPACE", nil, 61, { Key.Space }, go, "GRAB")
	end)
end

-- onDrop is the button, onTap any press outside it and where. A `first`
-- play, a new player's very first, has a green button with a hand tapping it, and no clock or keys to read.
function ClawHud.open(parent: Frame, small: boolean, scale: UIScale, onDrop: () -> (),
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
	-- at the left, since the claw hangs across the top middle; Roblox's buttons are in that corner
	local under = HudLayout.underBar(scale.Scale)
	-- a rare toy's card wears a crest, which stands over its top edge by up to 60 (38 on a phone)
	card = ClawCard.new(aimLayer, compact, if compact then UDim2.fromOffset(20, math.max(40, under - 4)) else UDim2.fromOffset(26, math.max(66, under)), first)
	simple = first == true

	local wide, high = if compact then 92 else 150, if compact then 48 else 66
	local edge = if compact then 16 else 22
	clockBox, clockRim = Ui.card({ Name = "Clock", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge, 0, if compact then 10 else 18),
		Size = UDim2.fromOffset(wide, high), BackgroundColor3 = C.window, Parent = aimLayer }, C.gold)
	-- the time left is a ring of blocks round the clock, which empties
	clockRing = Ring.new(clockBox, if compact then 28 else 42, C.gold)
	local round = clockRing.root
	round.AnchorPoint, round.Position, round.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, high * 0.5 + 2, 0.5, 0), 2
	local timer = Icons.new("timer", if compact then 17 else 26, round)
	timer.AnchorPoint, timer.Position, timer.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 4
	clock = Ui.text({ Position = UDim2.new(0, high * 0.92, 0, 0), Size = UDim2.new(1, -high * 0.92 - 10, 1, 0), FontFace = Theme.Fonts.value,
		TextSize = if compact then 22 else 34, TextColor3 = C.gold, Text = "", ZIndex = 2, Parent = clockBox })
	Theme.outline(clock, nil, 0.1)
	clockFull, clockSaid = 1, -1

	local dropSize = if compact then UDim2.fromOffset(150, 78) else UDim2.fromOffset(268, 104)
	local button = Ui.button({ parent = aimLayer, face = if first then "lime" else "red", text = "GRAB!", size = dropSize, anchor = Vector2.new(1, 1),
		position = UDim2.new(1, if compact then -20 else -32, 1, if compact then -20 else -30),
		textSize = if compact then 26 else 42 }, onDrop)
	grab, writePrice = button, nil
	if first then
		clockBox.Visible = false
		-- on the button, beside its word: whatever covers the button covers the hand
		local hand = TapHand.new(button.root, if compact then 4 else 6)
		hand.Position = UDim2.fromScale(0.04, 0.28)
	else
		Controls.badge(button, "action", { size = if compact then 34 else 38 }) -- the claw listens for it by itself
		keys()
	end

	word = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(700, 110), FontFace = Theme.Fonts.hit, TextSize = if compact then 44 else 76, Text = "",
		Visible = false, ZIndex = 4, Parent = root })
	Theme.outline(word, nil, 0.1)
	tip = Controls.hint(root, { compact = compact })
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

-- a first play's hand on the "continue" panel under the reveal's card (client/ContinuePanel)
function ClawHud.nudge()
	local panel = if page then page.Parent:FindFirstChild("Continue", true) :: GuiObject? else nil
	if panel then
		local hand = TapHand.new(panel, if compact then 4 else 6)
		hand.Position, hand.ZIndex = UDim2.new(0.5, if compact then 60 else 110, 1, -22), 8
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
		tip.set(nil)
	end
end

function ClawHud.aim(secondsLeft: number, info: ClawCard.Info, keep: number?)
	local left = math.max(0, math.ceil(secondsLeft))
	clockFull = math.max(clockFull, secondsLeft)
	clockRing.set(secondsLeft / clockFull, if secondsLeft <= 5 then C.red else C.gold)
	if left ~= clockSaid then
		clockSaid = left
		clock.Text = tostring(left)
		local tone = if left <= 5 then C.red else C.gold
		if clock.TextColor3 ~= tone then
			clock.TextColor3 = tone
			clockRim(tone)
		end
		if left > 0 and left <= 3 and clockBox.Visible then
			Fx.play("clock_tick", 1 + 0.06 * (3 - left))
		end
		if left <= 5 then
			Anim.punch(clock, 1.25)
		end
	end
	if card.root.Visible then
		card.set(info, keep)
	end
end

-- the plate of help along the bottom (Controls.hint): words, or keys and what they do
function ClawHud.tip(parts: any)
	tip.set(parts)
end

-- hides the line of help while a scene has the screen
function ClawHud.quiet(on: boolean)
	tip.root.Visible = not on
end

-- While picking: what the player's dice can show, and what their stars can do (ClawOdds). Drawn once.
function ClawHud.dice(lines: { any }, rolls: { any }, dice: any, specials: any)
	if not aimLayer or aimLayer:FindFirstChild("Dice") then
		return
	end
	local at = if compact then UDim2.new(1, -16, 0, 64) else UDim2.new(1, -22, 0, 92)
	if simple then
		ClawOdds.bonus(aimLayer, compact, at, dice)
	else
		ClawOdds.dice(aimLayer, compact, at, lines, rolls, dice)
	end
	if specials then
		ClawOdds.stars(aimLayer, compact, specials)
	end
end

-- A paid play: under GRAB what it takes, with its picture ("{coin} 1,000"), and BACK, which leaves without paying.
function ClawHud.price(price: string?)
	if not aimLayer or not grab then
		return
	end
	if price and not writePrice then
		grab.label.Text, grab.label.Size = "GRAB", UDim2.fromScale(1, 0.52)
		-- the price lies in a dark slot, like the coin slot it goes into
		StatRow.frame({ Name = "Slot", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.36), Parent = grab.body },
			C.gold, if compact then 1 else 2)
		writePrice = StatRow.flow(grab.body, { Name = "Price", Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.36), ZIndex = 2 },
			if compact then 17 else 25, Theme.Fonts.button, Enum.HorizontalAlignment.Center, 0.14)
	end
	if price and writePrice then
		writePrice(price, C.cream)
	end
end

function ClawHud.back(onBack: () -> ())
	if aimLayer and not aimLayer:FindFirstChild("Back") then
		-- beside the clock, far from GRAB
		local button = Ui.button({ parent = aimLayer, face = "violet", text = "BACK", size = if compact then UDim2.fromOffset(66, 42) else UDim2.fromOffset(122, 58),
			anchor = Vector2.new(1, 0), position = if compact then UDim2.new(1, -114, 0, 12) else UDim2.new(1, -184, 0, 21),
			textSize = if compact then 17 else 26 }, onBack)
		Controls.badge(button, "back", { press = onBack })
		button.root.Name = "Back"
	end
end

-- The chance of ending on each toy if the lit one is grabbed: a plate over every toy, adding up to 100%.
function ClawHud.landing(spots: { ClawOdds.Spot }?)
	if not aimLayer then
		return
	end
	local layer = aimLayer:FindFirstChild("Landing")
	if not layer then
		layer = Ui.clear({ Name = "Landing", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = aimLayer })
		plates = ClawOdds.plates(layer, compact)
	end
	layer.Visible = spots ~= nil
	if spots then
		plates(spots, scaler.Scale)
	end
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
