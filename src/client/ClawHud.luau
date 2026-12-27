-- The claw machine's screen: the clock, the grab button, the keys, the words that pop up, and full-screen
-- flashes. The picked toy is ClawCard, the chances are ClawOdds, the dice are in Drift. Layout keeps the middle of the screen clear.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local HudLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("HudLayout"))
local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local ClawPick = require(script.Parent.ClawPick)
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)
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
local aimLayer: Frame, clock: TextLabel, clockRing: Ring.Ring
local clockFull, clockSaid = 1, -1 -- the most seconds seen, and the number on it
local clockRim: (Color3) -> ()
local clockBox: Frame
local word: TextLabel, tip: Controls.Hint, flash: Frame
local finger: InputObject? = nil -- held down
local pointed: Vector2? = nil -- where on the page that is
local links: { RBXScriptConnection } = {}
local wordToken = 0
local scaler: UIScale

-- onDrop is the button, onTap any press outside it and where. A `first`
-- play, a new player's very first, has a green button with a hand tapping it, and no clock or keys to read.
function ClawHud.open(
	parent: Frame,
	small: boolean,
	scale: UIScale,
	onDrop: () -> (),
	onTap: (Vector2) -> (),
	first: boolean?,
	onDrag: ((Vector2) -> ())?
)
	ClawHud.close()
	compact, scaler = small, scale
	local root = Ui.clear({ Name = "ClawHud", Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	page = root

	local stick = ClawPick.stick(root)
	local down: Vector2?, dragged = nil, false
	-- catches presses anywhere
	local zone = Ui.make(
		"TextButton",
		{
			Name = "Zone",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			Parent = root,
		}
	)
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
		if onDrag and kind == Enum.UserInputType.Touch then
			-- a thumb may drag, like the one that walks: it is a tap only once it lifts where it went down
			down, dragged = pointed, false
		else
			onTap(pointed :: Vector2)
		end
	end)
	table.insert(
		links,
		UserInputService.InputChanged:Connect(function(input)
			if finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseMovement) then
				pointed = where(input)
				if down and onDrag then
					local reach = if small then 34 else 46
					local pull = ((pointed :: Vector2) - down) / reach
					if pull.Magnitude > 0.35 or dragged then
						dragged = true
						pull = if pull.Magnitude > 1 then pull.Unit else pull
						stick(down, pull)
						onDrag(pull)
					end
				end
			end
		end)
	)
	table.insert(
		links,
		UserInputService.InputEnded:Connect(function(input)
			if finger and (input == finger or input.UserInputType == Enum.UserInputType.MouseButton1) then
				local at = down
				finger, pointed, down = nil, nil, nil
				if at and onDrag then
					stick(nil)
					onDrag(Vector2.zero)
					if not dragged then
						onTap(at)
					end
				end
			end
		end)
	)

	aimLayer = Ui.clear({ Name = "Aim", Size = UDim2.fromScale(1, 1), Parent = root })
	local wide, high = if compact then 92 else 150, if compact then 48 else 66
	local edge = if compact then 16 else 22
	clockBox, clockRim = Ui.card(
		{
			Name = "Clock",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -edge, 0, if compact then 10 else 18),
			Size = UDim2.fromOffset(wide, high),
			BackgroundColor3 = C.window,
			Parent = aimLayer,
		},
		C.gold
	)
	-- the time left is a ring of blocks round the clock, which empties
	clockRing = Ring.new(clockBox, if compact then 28 else 42, C.gold)
	local round = clockRing.root
	round.AnchorPoint, round.Position, round.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, high * 0.5 + 2, 0.5, 0), 2
	local timer = Icons.new("timer", if compact then 17 else 26, round)
	timer.AnchorPoint, timer.Position, timer.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 4
	clock = Ui.text({
		Position = UDim2.new(0, high * 0.92, 0, 0),
		Size = UDim2.new(1, -high * 0.92 - 10, 1, 0),
		FontFace = Theme.Fonts.value,
		TextSize = if compact then 22 else 34,
		TextColor3 = C.gold,
		Text = "",
		ZIndex = 2,
		Parent = clockBox,
	})
	Theme.outline(clock, nil, 0.1)
	clockFull, clockSaid = 1, -1

	local dropSize = if compact then UDim2.fromOffset(150, 78) else UDim2.fromOffset(268, 104)
	local button = Ui.button(
		{
			parent = aimLayer,
			face = if first then "lime" else "red",
			text = "GRAB!",
			size = dropSize,
			anchor = Vector2.new(1, 1),
			position = UDim2.new(1, if compact then -20 else -32, 1, if compact then -20 else -30),
			textSize = if compact then 26 else 42,
		},
		onDrop
	)
	grab, writePrice = button, nil
	if first then
		clockBox.Visible = false
		-- on the button, beside its word: whatever covers the button covers the hand
		local hand = TapHand.new(button.root, if compact then 4 else 6)
		hand.Position = UDim2.fromScale(0.04, 0.28)
	else
		Controls.badge(button, "action", { size = if compact then 34 else 38 }) -- the claw listens for it by itself
	end

	word = Ui.text({
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(700, 110),
		FontFace = Theme.Fonts.hit,
		TextSize = if compact then 44 else 76,
		Text = "",
		Visible = false,
		ZIndex = 4,
		Parent = root,
	})
	Theme.outline(word, nil, 0.1)
	tip = Controls.hint(root, { compact = compact })
	flash =
		Ui.cover({ Name = "Flash", BackgroundColor3 = C.text, BackgroundTransparency = 1, ZIndex = 9, Parent = root })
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

function ClawHud.aim(secondsLeft: number)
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
end

-- the plate of help along the bottom (Controls.hint): words, or keys and what they do
function ClawHud.tip(parts: any)
	tip.set(parts)
end

-- hides the line of help while a scene has the screen
function ClawHud.quiet(on: boolean)
	tip.root.Visible = not on
end

-- A paid play: under GRAB what it takes, with its picture ("{coin} 1,000"), and BACK, which leaves without paying.
function ClawHud.price(price: string?)
	if not aimLayer or not grab then
		return
	end
	if price and not writePrice then
		grab.label.Text, grab.label.Size = "GRAB", UDim2.fromScale(1, 0.52)
		-- the price lies in a dark slot, like the coin slot it goes into
		StatRow.frame(
			{
				Name = "Slot",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.72, 0.36),
				Parent = grab.body,
			},
			C.gold,
			if compact then 1 else 2
		)
		writePrice = StatRow.flow(
			grab.body,
			{ Name = "Price", Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.36), ZIndex = 2 },
			if compact then 17 else 25,
			Theme.Fonts.button,
			Enum.HorizontalAlignment.Center,
			0.14
		)
	end
	if price and writePrice then
		writePrice(price, C.cream)
	end
end

function ClawHud.back(onBack: () -> ())
	if aimLayer and not aimLayer:FindFirstChild("Back") then
		-- beside the clock, far from GRAB
		local button = Ui.button(
			{
				parent = aimLayer,
				face = "violet",
				text = "BACK",
				size = if compact then UDim2.fromOffset(66, 42) else UDim2.fromOffset(122, 58),
				anchor = Vector2.new(1, 0),
				position = if compact then UDim2.new(1, -114, 0, 12) else UDim2.new(1, -184, 0, 21),
				textSize = if compact then 17 else 26,
			},
			onBack
		)
		Controls.badge(button, "back", { press = onBack })
		button.root.Name = "Back"
	end
end

-- a hit word that pops and fades
function ClawHud.pop(text: string, color: Color3, seconds: number?)
	word.Text, word.TextColor3, word.Visible = text, color, true
	word.Position = UDim2.fromScale(0.5, 0.26)
	TweenService:Create(word, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.2) })
		:Play()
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
