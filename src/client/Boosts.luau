--!strict
-- The running boosts on the play screen: a badge each, with a ring for the time left out of the
-- boost's whole (Ring.luau), and a card with the details on hover or press.
local Store = require(game:GetService("ReplicatedStorage").Shared.Store)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Ring = require(script.Parent.Ring)
local Rich = require(script.Parent.Rich)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Boosts = {}

export type Boosts = {
	sync: (state: any) -> (), -- the server's state
	update: () -> (), -- every frame: counts down between states
}

-- the ring of a boost with no saved whole (an old save) is measured against one bought dose
local DOSE = 30 * 60
-- the last minute pulses
local ENDING = 60
-- a pressed card stays this long
local PINNED = 4

-- the badge has room for one unit, or two when the hours are few
function Boosts.short(seconds: number): string
	seconds = math.ceil(seconds)
	if seconds < 60 then
		return `{seconds}s`
	end
	local minutes = math.ceil(seconds / 60)
	if minutes < 60 then
		return `{minutes}m`
	end
	local hours = minutes // 60
	if hours >= 10 or minutes % 60 == 0 then
		return `{hours}h`
	end
	return `{hours}h {minutes % 60}m`
end

function Boosts.new(parent: Instance, size: number, compact: boolean): Boosts
	local tag = if compact then 14 else 18
	local row = Ui.clear({ Name = "Row", Size = UDim2.new(1, 0, 0, size + tag - 4), Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, if compact then 6 else 10), Parent = row })

	local width = if compact then 190 else 250
	local card, rim = Ui.card({ Name = "Detail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, size + tag + 4),
		Size = UDim2.fromOffset(width, if compact then 70 else 90), Visible = false, ZIndex = 5, Parent = parent }, C.gold)
	local function line(y: number, height: number, text: number, color: Color3, font: Font?): TextLabel
		return Ui.text({ Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, height), TextSize = text,
			TextColor3 = color, FontFace = font or Theme.Fonts.name, TextXAlignment = Enum.TextXAlignment.Left, RichText = true,
			ZIndex = 2, Text = "", Parent = card })
	end
	local title = line(if compact then 6 else 8, 18, if compact then 14 else 18, C.text)
	local time = line(if compact then 26 else 32, 18, if compact then 12 else 15, C.soft)
	local about = line(if compact then 46 else 56, if compact then 18 else 26, if compact then 10 else 13, C.muted, Theme.Fonts.body)

	local badges = {}
	local store: any, boosts, wholes, since = nil, {}, {}, 0
	local hovered: string?, pinned: string?, pinnedUntil = nil, nil, 0

	local function leftOf(id: string): number
		return (boosts[id] or 0) - (os.clock() - since)
	end
	local function wholeOf(id: string): number
		return math.max(wholes[id] or DOSE, boosts[id] or 0)
	end

	local function update()
		if pinned and os.clock() > pinnedUntil then
			pinned = nil
		end
		for id, badge in badges do
			local left = leftOf(id)
			local running = left > 0
			badge.button.Visible = running
			if not running then
				Anim.stop(badge.time.Parent :: any)
				continue
			end
			badge.ring.set(left / wholeOf(id))
			local short = Boosts.short(left)
			if badge.time.Text ~= short then
				badge.time.Text = short
			end
			if left < ENDING then
				Anim.breathe(badge.time.Parent :: any, 1.16, 0.8)
			else
				Anim.stop(badge.time.Parent :: any)
			end
		end
		local open = hovered or pinned
		if not open or leftOf(open) <= 0 then
			card.Visible = false
			return
		end
		local boost = Store.Boosts[open]
		local face = Theme.Faces[(Store.get(boost.item) :: any).hue][1]
		title.Text = boost.name
		title.TextColor3 = face
		rim(face)
		time.Text = `{Rich.paint(Store.minutes(math.ceil(leftOf(open) / 60)), C.blue)} left of {Store.minutes(math.ceil(wholeOf(open) / 60))}`
		about.Text = boost.about
		card.Visible = true
	end

	for i, id in Store.BoostOrder do
		local item = Store.get(Store.Boosts[id].item) :: any
		local button, body = Anim.tile({ Name = "Boost_" .. id, LayoutOrder = i, Visible = false,
			Size = UDim2.fromOffset(size, size + tag - 4), Parent = row }, { hover = 1.08 })
		body.BackgroundTransparency = 1
		local ring = Ring.new(body, size, Theme.Faces[item.hue][1])
		ring.root.AnchorPoint = Vector2.new(0.5, 0)
		ring.root.Position = UDim2.fromScale(0.5, 0)
		local icon = Icons.new(item.icon, math.floor(size * 0.58), ring.root) :: any
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.48)
		icon.ZIndex = 4
		local plate = Ui.box({ Name = "Time", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -tag / 2),
			Size = UDim2.new(1, 0, 0, tag), BackgroundColor3 = C.ink, ZIndex = 2, Parent = body }, 4)
		local label = Ui.text({ Name = "Left", Size = UDim2.fromScale(1, 1), TextSize = if compact then 11 else 14, TextWrapped = false,
			Text = "", Parent = plate })
		badges[id] = { button = button, ring = ring, time = label }

		local function over(on: boolean)
			hovered = if on then id elseif hovered == id then nil else hovered
			update()
		end
		button.MouseEnter:Connect(function()
			over(true)
		end)
		button.MouseLeave:Connect(function()
			over(false)
		end)
		button.SelectionGained:Connect(function()
			over(true)
		end)
		button.SelectionLost:Connect(function()
			over(false)
		end)
		-- touch screens have no hover: a press holds the card up, another puts it away
		button.Activated:Connect(function()
			if pinned == id then
				pinned, hovered = nil, nil
			else
				pinned, pinnedUntil = id, os.clock() + PINNED
			end
			update()
		end)
	end

	return {
		sync = function(state: any)
			-- the same state is painted again after other changes, and must not restart the count
			if state.store ~= store then
				store = state.store
				boosts, wholes, since = store.boosts, store.full or {}, os.clock()
			end
			update()
		end,
		update = update,
	}
end

return Boosts
