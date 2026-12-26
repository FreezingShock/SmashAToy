-- A counter of plays, a row under the claw tickets: Toy Drop's capsules (Capsules) and the Toy Cannon's fuses
-- (Fuses). It can have dots for how far the next one is, and a new one flies there from where it was made.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local CountRow = require(script.Parent.CountRow)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Tickets = require(script.Parent.Tickets)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local PlayCounter = {}

export type Kind = {
	name: string, -- of the frame
	icon: string,
	title: string,
	face: string, -- of Theme.Faces
	color: Color3, -- of its lit dots
	tip: () -> any,
	dots: number, -- how many make the next one; 0 for no dots
	place: number, -- 1 is right under the tickets
	read: (any) -> (number, number, boolean), -- from the state: how many, dots lit, whether it shows
}

local RISE, FLIGHT = 0.25, 0.55 -- seconds

function PlayCounter.new(kind: Kind)
	local self = {}
	local layout: HudLayout.Layout? = nil
	local layer: Instance? = nil
	local box: GuiObject? = nil
	local count: TextLabel? = nil
	local dots: { Frame } = {}
	local total, toys = 0, 0
	local flying = 0
	local shown = false

	local function paint()
		if count then
			count.Text = `x{math.max(0, total - flying)}`
		end
		for i, dot in dots do
			dot.BackgroundColor3 = if i <= toys then kind.color else C.well
		end
	end

	-- a new one for a new screen build
	function self.make(_: Instance, newLayout: HudLayout.Layout, over: Instance, open: () -> ())
		local beside = Tickets.frame()
		if not beside then
			return
		end
		layout, layer, flying = newLayout, over, 0
		local spot, phone = newLayout.ticket, newLayout.compact
		local one = CountRow.new(beside, kind.name, kind.title, kind.icon, (Theme.Faces :: any)[kind.face], spot.width, spot.height, open)
		local frame = one.root
		frame.Visible = shown
		frame.Position = UDim2.fromOffset(0, (spot.height + spot.gap) * kind.place)
		box = frame
		count = one.count
		dots = {}
		local dot, gap, every = if phone then 6 else 10, if phone then 3 else 5, kind.dots
		local from = -(every * dot + (every - 1) * gap) / 2
		for i = 1, every do
			dots[i] = Ui.box({ Name = "Smashed" .. i, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(dot, dot),
				Position = UDim2.new(0.5, from + (i - 1) * (dot + gap), 0.5, 0), ZIndex = 4, Parent = one.side }, 999)
		end
		Tooltip.attach(frame, kind.tip, { side = "left" })
		paint()
	end

	function self.setState(state: any)
		total, toys, shown = kind.read(state)
		if box then
			box.Visible = shown
		end
		paint()
	end

	-- the server made one, at `position`
	function self.won(data: any)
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
		local icon = Icons.new(kind.icon, if at.compact then 38 else 60, over)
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

	return self
end

return PlayCounter
