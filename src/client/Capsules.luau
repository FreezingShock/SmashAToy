-- The capsule counter, left of the claw tickets: how many drops of Toy Drop the player has, and a dot
-- for every toy smashed toward the next one. A new capsule flies there from the toy that made it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Tickets = require(script.Parent.Tickets)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Capsules = {}

local RISE, FLIGHT = 0.25, 0.55 -- seconds

local layout: HudLayout.Layout? = nil
local layer: Instance? = nil
local box: Frame? = nil
local count: TextLabel? = nil
local dots: { Frame } = {}
local total, toys = 0, 0
local flying = 0

local function paint()
	if count then
		count.Text = `x{math.max(0, total - flying)}`
	end
	for i, dot in dots do
		dot.BackgroundColor3 = if i <= toys then C.pink else C.well
	end
end

-- a new one for a new screen build
function Capsules.make(_: Instance, newLayout: HudLayout.Layout, over: Instance)
	local beside = Tickets.frame()
	if not beside then
		return
	end
	layout, layer, flying = newLayout, over, 0
	local spot, high, phone = newLayout.capsule, newLayout.ticket.height, newLayout.compact
	local frame = Ui.box({ Name = "Capsules", Position = UDim2.fromOffset(-spot.gap - spot.width, 0), Size = UDim2.fromOffset(spot.width, high),
		BackgroundColor3 = C.window, Parent = beside }, 9)
	Ui.rim(frame, C.pink)
	box = frame
	local art = high - 8
	Icons.new("capsule", art, frame).Position = UDim2.fromOffset(5, 4)
	local number = Ui.text({ Name = "Count", Position = UDim2.fromOffset(art + 10, 0), Size = UDim2.new(1, -art - (if phone then 20 else 28), 1, 0),
		FontFace = Theme.Fonts.value, TextSize = if phone then 16 else 24, TextColor3 = C.text, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	Theme.outline(number, nil, 0.14)
	count = number
	dots = {}
	local dot, every = if phone then 5 else 8, Economy.Drop.every
	local gap = (high - 8 - every * dot) / every
	for i = 1, every do
		dots[i] = Ui.box({ Name = "Smashed" .. i, AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(dot, dot),
			Position = UDim2.new(1, if phone then -6 else -10, 1, -4 - gap / 2 - (i - 1) * (dot + gap)), Parent = frame }, 999)
	end
	Tooltip.attach(frame, Tips.capsule, { side = "left", tap = true })
	paint()
end

function Capsules.setState(state: any)
	total, toys = state.capsules or 0, state.capsuleToys or 0
	paint()
end

-- the server made a capsule out of the toy that was at `position`
function Capsules.won(data: any)
	local at, over, goal = layout, layer, box
	local camera = Workspace.CurrentCamera
	if not at or not over or not goal or not camera then
		return
	end
	local seen = camera:WorldToViewportPoint(data.position)
	local from = Vector2.new(seen.X, seen.Y) / at.factor
	if seen.Z <= 0 then
		from = Vector2.new(at.screen.w / 2, at.screen.h / 2)
	end
	local icon = Icons.new("capsule", if at.compact then 38 else 60, over)
	icon.AnchorPoint, icon.ZIndex, icon.Position = Vector2.new(0.5, 0.5), 40, UDim2.fromOffset(from.X, from.Y)
	flying += 1
	paint()
	Anim.open(icon)
	Fx.play("coin_total", 1.2)
	Anim.tween(icon, RISE, { Position = UDim2.fromOffset(from.X, from.Y - (if at.compact then 40 else 70)) }, Enum.EasingStyle.Back)
	task.delay(RISE + 0.1, function()
		local to = (goal.AbsolutePosition + goal.AbsoluteSize / 2) / at.factor
		Anim.tween(icon, FLIGHT, { Position = UDim2.fromOffset(to.X, to.Y) }, Enum.EasingStyle.Quad)
		task.wait(FLIGHT)
		icon:Destroy()
		flying = math.max(0, flying - 1)
		paint()
		Anim.punch(goal, 1.3)
		Fx.play("coin_tick", 1.3)
	end)
end

return Capsules
