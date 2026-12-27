-- The Toy Cannon's screen, drawn on the claw game's page (ClawHud), which also gives it presses, the line
-- of help, the hit words and the full-screen cover: the balls left, the wind, the clock and the power bar.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cannon = require(Shared:WaitForChild("Cannon"))
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local ClawHud = require(script.Parent.ClawHud)
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local CannonHud = {}

local live: any = nil

local function pick(phone: any, wide: any): any
	return if live.compact then phone else wide
end

-- where a corner card starts: under Roblox's own buttons at the top left
local function below(top: number): number
	return math.max(top, HudLayout.underBar(live.scale))
end

-- the corner card: the rarity and a ball for every shot, no wider than that, or it covers the back row's labels
local function drawBalls(rarity: string, color: Color3)
	local wide, high = pick(150, 232), pick(58, 92)
	local card = Ui.card({ Name = "Balls", Position = UDim2.fromOffset(pick(22, 36), below(pick(10, 24))),
		Size = UDim2.fromOffset(wide, high), BackgroundColor3 = C.text, Parent = live.layer }, color)
	Ui.make("UIGradient", { Color = ColorSequence.new(color:Lerp(C.window, 0.45), C.window), Parent = card })
	local icon = Icons.new("cannon", high * 0.8, live.layer)
	icon.AnchorPoint, icon.ZIndex = Vector2.new(0.5, 0.5), 3
	icon.Position = card.Position + UDim2.fromOffset(high * 0.48, high / 2)
	local side = Ui.clear({ Position = card.Position + UDim2.fromOffset(high * 0.98, 0), Size = UDim2.fromOffset(wide - high * 0.98 - 12, high), ZIndex = 2, Parent = live.layer })
	Ui.text({ Position = UDim2.fromScale(0, 0.1), Size = UDim2.fromScale(1, 0.28), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = pick(13, 20), TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(rarity), Parent = side })
	live.side, live.room = side, wide - high * 0.98 - 12
	CannonHud.balls(Economy.Cannon.balls)
end

-- a ball for every shot of the round: the dice can add some, and then all are drawn smaller to fit
function CannonHud.balls(count: number)
	if not live or count == #live.balls then
		return
	end
	local more = #live.balls > 0
	for _, ball in live.balls do
		ball:Destroy()
	end
	table.clear(live.balls)
	local step = math.min(pick(26, 42), (live.room - 3) / count)
	local size = math.floor(step * 0.77)
	for i = 1, count do
		local ball = Ui.box({ Name = "Ball" .. i, Position = UDim2.new(0, (i - 1) * step + 3, 0.68, -size / 2), Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = C.gold, Parent = live.side }, 999)
		Ui.border(ball, 3, C.edge)
		live.balls[i] = ball
	end
	if more then
		Anim.punch(live.balls[count], 1.6)
	end
end

-- this screen, for the dice to hide during a huge roll
function CannonHud.layer(): GuiObject?
	return live and live.layer
end

-- the wind, under the balls and clear of the back row: a word, and up to three arrows the way it blows
local function drawWind()
	local box, rim = Ui.card({ Name = "WindBox", Position = UDim2.fromOffset(pick(22, 36), pick(80, 134) + below(pick(10, 24)) - pick(10, 24)),
		Size = pick(UDim2.fromOffset(130, 46), UDim2.fromOffset(200, 74)), BackgroundColor3 = C.window, Parent = live.layer }, C.blue)
	live.windBox, live.windRim = box, rim
	live.windWord = Ui.text({ Position = UDim2.fromScale(0, 0.08), Size = UDim2.fromScale(1, 0.32), FontFace = Theme.Fonts.button, TextWrapped = false,
		TextSize = pick(11, 17), TextColor3 = C.cream, Text = "", ZIndex = 2, Parent = box })
	live.windArrows = Ui.text({ Position = UDim2.fromScale(0, 0.38), Size = UDim2.fromScale(1, 0.56), FontFace = Theme.Fonts.value, TextWrapped = false,
		TextSize = pick(20, 34), TextColor3 = C.blue, Text = "", ZIndex = 2, Parent = box })
end

-- the power bar at the side, with a mark where each row begins to be in reach
local function drawPower()
	local wide, high = pick(30, 46), pick(190, 360)
	local bar = Ui.card({ Name = "Power", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, pick(-52, -84), 0.56, 0),
		Size = UDim2.fromOffset(wide, high), BackgroundColor3 = C.well, Parent = live.layer }, C.orange)
	live.fill = Ui.box({ Name = "Fill", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -8, 0, 0), BackgroundColor3 = C.green, Parent = bar }, 5)
	live.fillHigh = high - 8
	for row in Economy.Cannon.rows do
		local at = Cannon.powerFor(Economy, row)
		local gold = not Economy.Cannon.rows[row].traits
		local y = UDim.new(1, -4 - at * live.fillHigh)
		Ui.make("Frame", { Name = "Mark" .. row, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(UDim.new(0.5, 0), y), Size = UDim2.new(1, pick(4, 8), 0, 3),
			BackgroundColor3 = if gold then C.gold else C.cream, BorderSizePixel = 0, ZIndex = 3, Parent = bar })
		local label = Ui.text({ Name = "Row" .. row, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(UDim.new(1, pick(7, 12)), y), Size = UDim2.fromOffset(pick(24, 40), pick(16, 24)),
			FontFace = Theme.Fonts.value, TextSize = pick(13, 20), TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if gold then C.gold else C.text, Text = tostring(row), ZIndex = 3, Parent = bar })
		Theme.outline(label, nil, 0.16)
	end
	live.word = Ui.text({ Name = "PowerWord", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, pick(-5, -8)), Size = UDim2.fromOffset(pick(90, 130), pick(18, 28)),
		FontFace = Theme.Fonts.button, TextSize = pick(14, 22), TextWrapped = false, TextColor3 = C.orange, Text = "POWER", ZIndex = 3, Parent = bar })
	Theme.outline(live.word, nil, 0.14)
	live.bar = bar
end

function CannonHud.open(rarity: string, color: Color3, skip: () -> ())
	CannonHud.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	live = { compact = compact, scale = scale, balls = {} }
	live.layer = Ui.clear({ Name = "Cannon", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	drawBalls(rarity, color)
	drawWind()
	drawPower()

	local box, rim = Ui.card({ Name = "Clock", AnchorPoint = Vector2.new(1, 0), Position = pick(UDim2.new(1, -16, 0, 12), UDim2.new(1, -30, 0, 26)),
		Size = pick(UDim2.fromOffset(96, 46), UDim2.fromOffset(164, 78)), BackgroundColor3 = C.window, Parent = live.layer }, C.gold)
	local timer = Icons.new("timer", pick(34, 60), box)
	timer.AnchorPoint, timer.Position, timer.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, pick(18, 28), 0.5, 0), 3
	live.clock, live.clockRim, live.clockBox = Ui.text({ Position = UDim2.fromScale(0.34, 0), Size = UDim2.fromScale(0.64, 1), FontFace = Theme.Fonts.value,
		TextSize = pick(20, 34), TextColor3 = C.gold, Text = "", ZIndex = 2, Parent = box }), rim, box
	local skip = Ui.button({ parent = live.layer, face = "violet", text = "SKIP", size = pick(UDim2.fromOffset(96, 46), UDim2.fromOffset(150, 66)),
		anchor = Vector2.new(1, 0), position = pick(UDim2.new(1, -20, 0, 12), UDim2.new(1, -34, 0, 28)), textSize = pick(21, 32) }, skip)
	Controls.badge(skip, "skip", { corner = "bottomLeft" })
	live.skip = skip.root
	live.skip.Visible = false
end

-- shown for "dice", "aim", "fly" and "miss"; gone from "land" on, so nothing stands over the reveal
function CannonHud.phase(name: string)
	if not live then
		return
	end
	local aiming = name == "aim"
	live.clockBox.Visible, live.bar.Visible = aiming, aiming
	live.skip.Visible = name == "fly" or name == "dice"
	live.windBox.Visible = name ~= "dice" -- each ball has its own, shown when its turn comes
	live.layer.Visible = aiming or name == "dice" or name == "fly" or name == "miss"
	if aiming then
		ClawHud.tip(function(device)
			if device == "pad" then
				return { "Aim with the stick.", { "action", "hold to charge, let go to fire" } }
			elseif device == "touch" then
				return "Hold where you want to shoot. Let go to fire."
			end
			return { "Aim with the mouse.", { "action", "hold to charge, let go to fire" } }
		end)
	elseif name == "dice" then
		ClawHud.tip({ { "action", "skip to the first ball" } })
	elseif name == "fly" then
		ClawHud.tip(nil)
	end
end

-- shows which ball is next and its wind, from -1 (hard to the left) to 1
function CannonHud.ball(index: number, wind: number)
	if not live then
		return
	end
	for i, ball in live.balls do
		ball.BackgroundColor3 = if i >= index then C.gold else C.well
	end
	if live.balls[index] then
		Anim.punch(live.balls[index], 1.3)
	end
	local strength = math.ceil(math.abs(wind) * 3 - 1e-6)
	local color = if strength == 0 then C.green elseif strength == 3 then C.red else C.blue
	live.windWord.Text = if strength == 0 then "NO WIND" elseif strength == 1 then "LIGHT WIND" elseif strength == 2 then "WIND" else "STRONG WIND"
	live.windArrows.Text = if strength == 0 then "-" else string.rep(if wind < 0 then "<" else ">", strength)
	live.windArrows.TextColor3 = color
	live.windRim(color)
	Anim.punch(live.windBox, 1.12)
end

function CannonHud.clock(seconds: number)
	local left = math.max(0, math.ceil(seconds))
	if live and live.left ~= left then
		live.left = left
		if left > 0 and left <= 3 then
			Fx.play("clock_tick", 1 + 0.06 * (3 - left))
		end
		live.clock.Text = tostring(left)
		local tone = if left <= 4 then C.red else C.gold
		live.clock.TextColor3 = tone
		live.clockRim(tone)
	end
end

function CannonHud.power(power: number)
	if live then
		live.fill.Size = UDim2.new(1, -8, 0, power * live.fillHigh)
		live.fill.BackgroundColor3 = if power < 0.5 then C.green:Lerp(C.gold, power * 2) else C.gold:Lerp(C.red, power * 2 - 1)
	end
end

function CannonHud.floater(text: string, color: Color3, at: Vector3)
	if not live then
		return
	end
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(at)
	local x, y = seen.X / live.scale, seen.Y / live.scale
	-- on the page, so it stays when the rest of this screen goes
	local label = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(400, 60),
		FontFace = Theme.Fonts.hit, TextSize = pick(24, 42), TextWrapped = false, TextColor3 = color, Text = text, ZIndex = 9, Parent = live.layer.Parent })
	Theme.outline(label, nil, 0.12)
	Anim.tween(label, 0.24, { Position = UDim2.fromOffset(x, y - pick(24, 42)) }, Enum.EasingStyle.Back)
	task.delay(0.7, function()
		label:Destroy()
	end)
end

function CannonHud.close()
	if live then
		live.layer:Destroy()
		live = nil
	end
end

return CannonHud
