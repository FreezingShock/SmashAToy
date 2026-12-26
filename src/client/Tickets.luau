-- Under the bag count, top right: the column of play counts (CountRow.luau), the claw tickets first with
-- the time to the next one; capsules and fuses hang under them (PlayCounter), and under those a chip for
-- each kind of Core being carried. A ticket a Core drops flies from the player into the tickets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local CountRow = require(script.Parent.CountRow)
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
local glint: () -> () = function() end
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

local fuses = false -- there is a fuses row, so the Cores sit a row lower

local function coresTop(): number
	local at = layout :: HudLayout.Layout
	return at.cores.top - (if fuses then 0 else at.ticket.height + at.ticket.gap)
end

local MOST = 5 -- chips in the row of Cores
local function drawChips()
	local frame = row
	local at = layout
	if not frame or not at then
		return
	end
	local kinds = {}
	for i = #Rarity.All, 1, -1 do -- the rarest first, on the left
		local name = Rarity.All[i]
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
	-- more than five reach past the column, over a phone's boosts: the commonest become one plain chip
	local rest = 0
	if #kinds > MOST then
		for i = #kinds, MOST, -1 do
			rest += kinds[i].n
			kinds[i] = nil
		end
		local chip = Tag.new(frame, { tag = "rest", text = `+{rest}`, color = Theme.Faces.grey[1] }, 12, at.cores.height)
		chip.Name, chip.LayoutOrder = "CoreRest", MOST
	end
	for i, kind in kinds do
		-- one kind has room to say what it is; several are told apart by color
		local text = if #kinds == 1 then `{kind.name} CORE x{kind.n}`
			elseif #kinds == 2 then `{kind.name} x{kind.n}`
			else `x{kind.n}`
		local spec = Tag.rarity(kind.name)
		spec.text, spec.icon, spec.pips, spec.sparkle = text, if #kinds <= 3 then "core" else nil, nil, false
		local chip = Tag.new(frame, spec, 12, at.cores.height)
		chip.Name = "Core" .. kind.name
		chip.LayoutOrder = i
		Tooltip.attach(chip, function()
			return Tips.core(kind.name)
		end, { side = "left", tap = true })
	end
	if grew then
		Anim.punch(frame, 1.15)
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
	local corner, spot = newLayout.corner, newLayout.ticket

	row = Ui.clear({ Name = "Cores", AnchorPoint = Vector2.new(1, 0), ZIndex = 4,
		Position = UDim2.new(1, -corner.right, 0, coresTop()),
		Size = UDim2.fromOffset(corner.width, newLayout.cores.height), Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), Parent = row })

	-- the column: tickets at the top of it, and the other plays below (PlayCounter)
	local column = Ui.clear({ Name = "Counts", AnchorPoint = Vector2.new(1, 0), ZIndex = 4,
		Position = UDim2.new(1, -corner.right, 0, spot.top), Size = UDim2.fromOffset(spot.width, spot.height), Parent = parent })
	box = column
	local one = CountRow.new(column, "Tickets", "TICKETS", "ticket", Theme.Faces.yellow, spot.width, spot.height)
	local frame = one.root
	picture, glint, count, clock = one.picture, one.glint, one.count, one.note
	Tooltip.attach(frame, function()
		return Tips.ticket(left - (os.clock() - stamped))
	end, { side = "left", tap = true })
	paint()
	drawChips()
end

-- the column of play counts; capsules and fuses hang under the tickets in it (PlayCounter)
function Tickets.frame(): Frame?
	return box
end

function Tickets.setState(state: any)
	local before = total
	total, cores = state.tickets or 0, state.bagCores or {}
	left, stamped = state.ticketLeft or 0, os.clock()
	fuses = (state.cannonTier or 0) > 0
	if row and layout then
		row.Position = UDim2.new(1, -layout.corner.right, 0, coresTop())
	end
	paint()
	drawChips()
	if total > before and before > 0 and held() == 0 and picture then
		Anim.punch(picture, 1.3)
		glint()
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
	-- into the picture at the left end of the tickets' row
	local goal = Vector2.new(at.screen.w - at.corner.right - at.ticket.width + at.ticket.height / 2, at.ticket.top + at.ticket.height / 2)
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
