--!strict
-- The running boosts on the play screen: a badge each, with a ring for the time left out of the
-- boost's whole (Ring.luau), and a tooltip with the details. Left of them, a button for each thing bought
-- to be used once (Store.Charges), with how many are left.
local Store = require(game:GetService("ReplicatedStorage").Shared.Store)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Ring = require(script.Parent.Ring)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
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

-- `touch` is the smallest a thumb can hit: a badge drawn smaller answers around itself
function Boosts.new(parent: Instance, size: number, compact: boolean, touch: number?, use: ((string) -> ())?): Boosts
	local tag = if compact then 14 else 18
	local drawn = size + tag - 4
	local reach = touch or 0
	local wide, tall = math.max(size, reach), math.max(drawn, reach)
	local row = Ui.clear({ Name = "Row", Position = UDim2.fromOffset(0, drawn - tall), Size = UDim2.new(1, 0, 0, tall), Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, if wide > size then 0 elseif compact then 6 else 10), Parent = row })

	local badges = {}
	local store: any, boosts, wholes, since = nil, {}, {}, 0

	local function leftOf(id: string): number
		return (boosts[id] or 0) - (os.clock() - since)
	end
	local function wholeOf(id: string): number
		return math.max(wholes[id] or DOSE, boosts[id] or 0)
	end

	local function update()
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
	end

	for i, id in Store.BoostOrder do
		local item = Store.get(Store.Boosts[id].item) :: any
		local button, body = Anim.tile({ Name = "Boost_" .. id, LayoutOrder = i, Visible = false,
			Size = UDim2.fromOffset(wide, tall), Parent = row }, { hover = 1.08 })
		body.BackgroundTransparency = 1
		local ring = Ring.new(body, size, Theme.Faces[item.hue][1])
		ring.root.AnchorPoint = Vector2.new(0.5, 0)
		ring.root.Position = UDim2.new(0.5, 0, 0, tall - drawn)
		local icon = Icons.new(item.icon, math.floor(size * 0.58), ring.root) :: any
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.48)
		icon.ZIndex = 4
		local plate = Ui.box({ Name = "Time", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -tag / 2),
			Size = UDim2.fromOffset(size, tag), BackgroundColor3 = C.ink, ZIndex = 2, Parent = body }, 4)
		local label = Ui.text({ Name = "Left", Size = UDim2.fromScale(1, 1), TextSize = if compact then 11 else 14, TextWrapped = false,
			Text = "", Parent = plate })
		badges[id] = { button = button, ring = ring, time = label }

		Tooltip.attach(button, function()
			return Tips.boost(id, leftOf(id), wholeOf(id))
		end, { side = "left", tap = true })
	end

	local charges = {}
	for i, id in Store.ChargeOrder do
		local item = Store.get(Store.Charges[id].item) :: any
		-- the slot is as tall as a badge, so the buttons line up with the rings
		local slot = Ui.clear({ Name = "Charge_" .. id, LayoutOrder = i - #Store.ChargeOrder - 1, Visible = false, Size = UDim2.fromOffset(wide, tall), Parent = row })
		local button = Ui.button({ parent = slot, face = item.hue, size = UDim2.fromOffset(size, size), anchor = Vector2.new(0.5, 0),
			position = UDim2.new(0.5, 0, 0, tall - drawn) }, function()
			if use then
				use(id)
			end
		end)
		button.root.Name = "Use_" .. id
		Ui.reach(button.root, button.body, reach, reach)
		local icon = Icons.new(item.icon, math.floor(size * 0.72), button.body) :: any
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.48), 4
		local plate = Ui.box({ Name = "Use", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, tall - tag / 2),
			Size = UDim2.fromOffset(size, tag), BackgroundColor3 = C.ink, ZIndex = 5, Parent = slot }, 4)
		Ui.text({ Size = UDim2.fromScale(1, 1), TextSize = if compact then 11 else 14, TextWrapped = false, TextColor3 = C.lime, Text = "USE", Parent = plate })
		local word = plate:FindFirstChildOfClass("TextLabel") :: TextLabel
		local count = Ui.badge(button.body, if compact then 16 else 24)
		charges[id] = { word = word, price = item.price, slot = slot, count = count, body = button.body, left = 0 }
		Tooltip.attach(button.root, function()
			return Tips.charge(id, charges[id].left)
		end, { side = "left" })
	end

	return {
		sync = function(state: any)
			for id, charge in charges do
				local left = state.store.charges and state.store.charges[id] or 0
				local offered = left == 0 and state.quickBuy == true and id ~= "confetti"
				charge.slot.Visible = left > 0 or offered
				charge.word.Text = if offered then Store.Robux .. charge.price else "USE"
				charge.count(if left > 1 then tostring(left) else nil)
				if left > charge.left then
					Anim.punch(charge.body)
				end
				charge.left = left
			end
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
