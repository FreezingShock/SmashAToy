-- Under the bag count, top right: a chip for each kind of Core being carried, and the claw ticket
-- counter with the time to the next one. A ticket a Core drops flies from the player into it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Tickets = {}

local FLIGHT = 0.7 -- seconds
local LOST = 3 -- a ticket whose Core is never seen arriving flies from the middle of the screen

local layout: HudLayout.Layout? = nil
local layer: Instance? = nil
local box: Frame? = nil
local count: TextLabel? = nil
local clock: TextLabel? = nil
local picture: GuiObject? = nil
local row: Frame? = nil

local total, left, stamped = 0, 0, 0
local cores: { [string]: number } = {}
local drawn = "-" -- what the chips show
local waiting: { [number]: number } = {} -- loose piece id -> when its ticket was rolled
local flying: { { icon: GuiObject, from: Vector2, age: number } } = {}

local function held(): number
	local n = #flying
	for _ in waiting do
		n += 1
	end
	return n
end

local function paint()
	if count then
		count.Text = `x{math.max(0, total - held())}`
	end
end

local function carrying(): boolean
	return next(cores) ~= nil
end

local function top(): number
	local at = layout :: HudLayout.Layout
	return at.ticket.top + (if carrying() then at.cores.height + 4 else 0)
end

local function drawChips()
	local frame = row
	local at = layout
	if not frame or not at then
		return
	end
	local kinds = {}
	for i = #Rarity.Order, 1, -1 do -- the rarest first, on the left
		local name = Rarity.Order[i]
		if (cores[name] or 0) > 0 then
			table.insert(kinds, { name = name, n = cores[name] })
		end
	end
	local key = ""
	for _, kind in kinds do
		key ..= `{kind.name}{kind.n};`
	end
	if key == drawn then
		return
	end
	local grew = drawn ~= "-" and #key > 0
	drawn = key
	for _, child in frame:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	for i, kind in kinds do
		-- one kind has room to say what it is; several are told apart by color
		local text = if #kinds == 1 then `{kind.name} CORE x{kind.n}`
			elseif #kinds == 2 then `{kind.name} x{kind.n}`
			else `x{kind.n}`
		local spec = Tag.rarity(kind.name)
		spec.text, spec.icon, spec.pips, spec.sparkle = text, if #kinds <= 3 then "core" else nil, nil, false
		local chip = Tag.new(frame, spec, if at.compact then 9 else 12, at.cores.height)
		chip.Name = "Core" .. kind.name
		chip.LayoutOrder = i
		Tooltip.attach(chip, function()
			return Tips.core(kind.name)
		end, { side = "left", tap = true })
	end
	if grew then
		Anim.punch(frame, 1.15)
	end
	local ticket = box
	if ticket then
		ticket.Position = UDim2.new(1, -at.corner.right, 0, top())
	end
end

-- a new one for a new screen build
function Tickets.make(parent: Instance, newLayout: HudLayout.Layout, over: Instance)
	layout, layer = newLayout, over
	for _, one in flying do
		one.icon:Destroy()
	end
	table.clear(flying)
	drawn = "-"
	local corner, spot, phone = newLayout.corner, newLayout.ticket, newLayout.compact

	row = Ui.clear({ Name = "Cores", AnchorPoint = Vector2.new(1, 0), ZIndex = 4,
		Position = UDim2.new(1, -corner.right, 0, newLayout.cores.top),
		Size = UDim2.fromOffset(corner.width, newLayout.cores.height), Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), Parent = row })

	local frame = Ui.box({ Name = "Tickets", AnchorPoint = Vector2.new(1, 0), ZIndex = 4,
		Position = UDim2.new(1, -corner.right, 0, top()), Size = UDim2.fromOffset(spot.width, spot.height),
		BackgroundColor3 = C.window, Parent = parent }, 9)
	Ui.rim(frame, C.gold)
	box = frame
	local art = spot.height - 6
	local icon = Icons.new("ticket", art, frame)
	icon.Position = UDim2.fromOffset(4, 3)
	picture = icon
	local number = Ui.text({ Name = "Count", Position = UDim2.fromOffset(art + 8, 0), Size = UDim2.new(0.5, -art / 2, 1, 0),
		FontFace = Theme.Fonts.value, TextSize = if phone then 17 else 25, TextColor3 = C.gold, TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = frame })
	Theme.outline(number, nil, 0.14)
	count = number
	local time = Ui.text({ Name = "Next", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.new(0.4, 0, 1, 0), FontFace = Theme.Fonts.hint, TextSize = if phone then 10 else 14, TextColor3 = C.soft,
		TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Parent = frame })
	clock = time
	Tooltip.attach(frame, function()
		return Tips.ticket(left - (os.clock() - stamped))
	end, { side = "left", tap = true })
	paint()
	drawChips()
end

-- the counter itself; the capsules hang on its left (Capsules)
function Tickets.frame(): Frame?
	return box
end

function Tickets.setState(state: any)
	local before = total
	total, cores = state.tickets or 0, state.bagCores or {}
	left, stamped = state.ticketLeft or 0, os.clock()
	paint()
	drawChips()
	if total > before and before > 0 and held() == 0 and picture then
		Anim.punch(picture, 1.3)
	end
end

local function fly(from: Vector2)
	local at, over = layout, layer
	if not at or not over then
		return
	end
	local icon = Icons.new("ticket", if at.compact then 34 else 52, over)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.ZIndex = 40
	icon.Position = UDim2.fromOffset(from.X, from.Y)
	table.insert(flying, { icon = icon, from = from, age = 0 })
	Fx.play("coin_total", 1.4)
end

-- the server rolled a ticket for the Core with this loose-piece id
function Tickets.won(data: any)
	waiting[data.id] = os.clock()
	paint()
end

-- that Core reached the player, at `position` in the world
function Tickets.landed(id: number, position: Vector3)
	if not waiting[id] then
		return
	end
	waiting[id] = nil
	local at = layout
	local camera = Workspace.CurrentCamera
	if at and camera then
		local point = camera:WorldToViewportPoint(position)
		fly(Vector2.new(point.X, point.Y) / at.factor)
	end
	paint()
end

local function step(dt: number)
	local at = layout
	if not at then
		return
	end
	local now = os.clock()
	for id, since in waiting do
		if now - since > LOST then
			waiting[id] = nil
			fly(Vector2.new(at.screen.w / 2, at.screen.h / 2))
		end
	end
	local goal = Vector2.new(at.screen.w - at.corner.right - at.ticket.width + at.ticket.height / 2, top() + at.ticket.height / 2)
	for i = #flying, 1, -1 do
		local one = flying[i]
		one.age += dt
		local t = one.age / FLIGHT
		if t >= 1 then
			one.icon:Destroy()
			table.remove(flying, i)
			paint()
			if picture and box then
				Anim.punch(picture, 1.45)
				Anim.punch(box, 1.15)
			end
			Fx.play("coin_tick", 1.6)
		else
			-- up in an arc, then into the counter
			local along = t * t * (3 - 2 * t)
			local spot = one.from:Lerp(goal, along) - Vector2.new(0, math.sin(t * math.pi) * 90)
			one.icon.Position = UDim2.fromOffset(spot.X, spot.Y)
		end
	end
	if clock then
		local seconds = math.max(0, math.ceil(left - (now - stamped)))
		clock.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
	end
end

RunService.RenderStepped:Connect(FrameCost.wrap("tickets", step))

-- for the tests
function Tickets.shown(): (number, number, string)
	return total - held(), #flying, drawn
end

return Tickets
