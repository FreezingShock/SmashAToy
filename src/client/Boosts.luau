--!strict
-- What a buy is giving the player, as cards left of the top-right counts, on the counters' plate
-- (CounterPlate.luau). First a button for each thing bought to be used once (Store.Charges), with how many
-- are left, then each running boost with its name, its time left and a bar of that time out of the boost's
-- whole. A column holds `per` of them; more start a second column.
local Store = require(game:GetService("ReplicatedStorage").Shared.Store)
local Anim = require(script.Parent.Anim)
local CounterPlate = require(script.Parent.CounterPlate)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Boosts = {}

export type Boosts = {
	sync: (state: any) -> (), -- the server's state
	update: () -> (), -- every frame: counts down between states
	columns: () -> number, -- how many columns of cards show
	aside: (on: boolean) -> (), -- a phone's columns after the first make room for a pop-up over them
}

export type Spot = { width: number, height: number, gap: number, per: number }

-- the bar of a boost with no saved whole (an old save) is measured against one bought dose
local DOSE = 30 * 60
-- the last minute pulses
local ENDING = 60

-- what a card calls each thing: what it does, in the fewest words
local NAMES: { [string]: string } = {
	nuke = "MINI NUKE", frenzy = "FRENZY", confetti = "CONFETTI",
	double = "2x COINS", power = "2x POWER", luck = "2x LUCK",
}

-- the card has room for one unit, or two when the hours are few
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

function Boosts.new(parent: Instance, spot: Spot, compact: boolean, use: ((string) -> ())?): Boosts
	local width, height = spot.width, spot.height
	local medal = if compact then 26 else height
	local cards: { GuiObject } = {} -- in the order they stack
	local badges = {}
	local tucked = false -- see aside
	local store: any, boosts, wholes, since = nil, {}, {}, 0

	local back = Ui.clear({ Name = "Back", Size = UDim2.fromScale(1, 1), Parent = parent }) -- the columns after the first

	-- a plate with the thing's picture, its name on top and room under it
	local function card(name: string, id: string, icon: string, face: { Color3 })
		local button, body = Anim.tile({ Name = name, Visible = false, Size = UDim2.fromOffset(width, height), Parent = parent },
			{ hover = 1.06, press = 0.94 })
		body.BackgroundTransparency = 1
		local plate = CounterPlate.new(body, width, height, medal, face)
		local art = math.floor(medal * 0.8)
		local picture = Icons.new(icon, art, plate.medal) :: any
		picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 4
		local left = plate.left + (if compact then 1 else 2)
		local room = width - left - (if compact then 5 else 9)
		local top, line = if compact then 4 else 5, if compact then 14 else 15
		local title = Ui.text({ Name = "CardName", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(room, line),
			FontFace = Theme.Fonts.button, TextSize = if compact then 12 else 15, TextScaled = true, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left, Text = NAMES[id] or string.upper(id), Parent = plate.body })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 12 else 15, Parent = title })
		table.insert(cards, button)
		return button, body, plate, { left = left, room = room, top = top + line, height = height - top - line - (if compact then 5 else 6) }
	end

	-- the cards that show, one under another, then a second column to the left
	local function place()
		local n = 0
		for _, button in cards do
			if button.Visible then
				button.Parent = if n < spot.per then parent else back
				button.Position = UDim2.fromOffset(-(n // spot.per) * (width + spot.gap), (n % spot.per) * (height + spot.gap))
				n += 1
			end
		end
	end

	local charges = {}
	for _, id in Store.ChargeOrder do
		local item = Store.get(Store.Charges[id].item) :: any
		local button, body, plate, under = card("Use_" .. id, id, item.icon, Theme.Faces[item.hue])
		button.Activated:Connect(function()
			if use then
				use(id)
			end
		end)
		-- a green key that says what pressing does, and how many are left
		local key = Ui.box({ Name = "Key", Position = UDim2.fromOffset(under.left, under.top), Size = UDim2.fromOffset(under.room, under.height),
			BackgroundColor3 = Theme.Faces.lime[1], ZIndex = 4, Parent = plate.body }, 4)
		local words = Ui.text({ Name = "Left", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 11 else 15,
			TextColor3 = C.ink, TextWrapped = false, ZIndex = 5, Text = "USE", Parent = key })
		charges[id] = { button = button, body = body, words = words, left = 0 }
		Tooltip.attach(button, function()
			return Tips.charge(id, charges[id].left)
		end, { side = "left" })
	end

	for _, id in Store.BoostOrder do
		local item = Store.get(Store.Boosts[id].item) :: any
		local button, _, plate, under = card("Boost_" .. id, id, item.icon, Theme.Faces[item.hue])
		local thick = if compact then 4 else 5
		local time = Ui.text({ Name = "Left", Position = UDim2.fromOffset(under.left, under.top - 1), Size = UDim2.fromOffset(under.room, under.height - thick),
			FontFace = Theme.Fonts.value, TextSize = if compact then 11 else 16, TextColor3 = Theme.Faces[item.hue][1], TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = plate.body })
		local well = Ui.box({ Name = "Well", Position = UDim2.fromOffset(under.left, under.top + under.height - thick),
			Size = UDim2.fromOffset(under.room, thick), BackgroundColor3 = C.well, Parent = plate.body }, 0)
		local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme.Faces[item.hue][1], ZIndex = 2, Parent = well }, 0)
		badges[id] = { button = button, time = time, fill = fill }

		Tooltip.attach(button, function()
			return Tips.boost(id, (boosts[id] or 0) - (os.clock() - since), math.max(wholes[id] or DOSE, boosts[id] or 0))
		end, { side = "left", tap = true })
	end

	local function update()
		local moved = false
		for id, badge in badges do
			local left = (boosts[id] or 0) - (os.clock() - since)
			local running = left > 0
			moved = moved or badge.button.Visible ~= running
			badge.button.Visible = running
			if not running then
				Anim.stop(badge.time)
				continue
			end
			badge.fill.Size = UDim2.fromScale(math.clamp(left / math.max(wholes[id] or DOSE, boosts[id] or 0), 0, 1), 1)
			local words = `{Boosts.short(left)} left`
			if badge.time.Text ~= words then
				badge.time.Text = words
			end
			if left < ENDING then
				Anim.breathe(badge.time, 1.12, 0.8)
			else
				Anim.stop(badge.time)
			end
		end
		if moved then
			place()
		end
	end

	return {
		sync = function(state: any)
			for id, charge in charges do
				local left = state.store.charges and state.store.charges[id] or 0
				charge.button.Visible = left > 0
				charge.words.Text = if left > 1 then `USE x{left}` else "USE"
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
			place()
		end,
		update = update,
		columns = function(): number
			local n = 0
			for _, button in cards do
				n += if button.Visible then 1 else 0
			end
			return math.ceil(n / spot.per)
		end,
		aside = function(on: boolean)
			if on ~= tucked then
				tucked = on
				back.Visible = not on
			end
		end,
	}
end

return Boosts
