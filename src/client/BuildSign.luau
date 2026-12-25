-- The billboard over a build button (client/Builds): the same plate, title and price button as the upgrade
-- card. Green and FREE or a price when a step buys it, red with the coins still missing when it does not,
-- gold for what only a VIP gets, grey while it waits for a better claw machine.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Store = require(Shared:WaitForChild("Store"))

local Amount = require(script.Parent.Amount)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BuildSign = {}

local WIDE, PAD, TAIL = 324, 14, 22 -- the tail is how far the steps under the plate reach down
BuildSign.Wide = WIDE
local READS, BLURS = 0.68, 0.62 -- the scale, on a computer, at which the small line comes in, and at which it goes

local function percent(share: number): string
	return `+{math.round(share * 100)}%`
end

-- what a VIP has, read from the shop's own list so the two never differ
local function vipGives(): { { string } }
	local perk = (Store.get("vip") :: any).perk
	return { { "SALES", percent(perk.sell) }, { "HITS", percent(perk.power) }, { "ARCH", "FREE" } }
end

local function line(parent: Instance, name: string, said: string, y: number, tall: number, letters: number, color: Color3, font: Font): TextLabel
	local label = Ui.text({ Name = name, Position = UDim2.fromOffset(PAD, y), Size = UDim2.new(1, -PAD * 2, 0, tall), Text = said, TextColor3 = color,
		FontFace = font, TextSize = letters, TextScaled = true, TextWrapped = false, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if font == Theme.Fonts.value then Ui.valueSize(letters) else letters, Parent = label })
	Theme.outline(label, nil, 0.11)
	return label
end

-- the raised face with what to do on it, and the price on a dark plate. The second thing it returns turns the
-- word off, from afar: the price takes all of it then
local function face(card: Instance, color: string, word: string, y: number, price: number?, ink: Color3): (TextLabel?, ((close: boolean) -> ())?)
	local wide, tall = WIDE - PAD * 2, 56
	local made = Ui.button({ parent = card, face = color, text = word, size = UDim2.fromOffset(wide, tall), position = UDim2.fromOffset(PAD, y),
		textSize = 28, glow = false }, function() end)
	made.root.Name, made.root.Active, made.root.Interactable = "Face", false, false
	if not price then
		return nil, nil
	end
	local cost = 150
	made.label.Position, made.label.Size = UDim2.fromOffset(8, 0), UDim2.new(1, -cost - 20, 1, -5)
	local plate = Ui.box({ Name = "Cost", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.new(0, cost, 1, -19),
		BackgroundColor3 = C.well, ZIndex = 2, Parent = made.body }, 6)
	local amount, _, value = Amount.new(plate, { unit = "coins", text = Ui.number(price), size = 27, icon = 30, color = ink,
		align = Enum.HorizontalAlignment.Center, outline = 0.1 })
	amount.ZIndex, value.ZIndex = 3, 3
	amount.AnchorPoint, amount.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local grown = Ui.make("UIScale", { Scale = 1, Parent = amount })
	return value, function(close)
		made.label.Visible = close
		plate.Size = if close then UDim2.new(0, cost, 1, -19) else UDim2.new(1, -16, 1, -13)
		plate.Position = UDim2.new(1, -8, 0, if close then 7 else 4)
		grown.Scale = if close then 1 else 1.35
	end
end

export type Sign = {
	root: Frame, -- its size is the billboard's, the tail's tip in the middle of the lower edge
	height: number,
	price: TextLabel?, -- counts down while the coins fly
	save: ((view: Builds.View) -> ())?, -- moves the saving bar; only while coins are missing
	near: (scale: number) -> (), -- drawn this small: the line under the name shows only while it can be read
}

-- `building`: it was just bought, and says so
function BuildSign.draw(parent: Instance, thing: Builds.Build, view: Builds.View, building: boolean?): Sign
	local tone = Theme.Faces[if building and not thing.vip then "lime" else view.face][1]
	local root = Ui.clear({ Name = "Sign", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Parent = parent }) -- its tail on the button
	local card = Ui.box({ Name = "Card", Size = UDim2.new(1, 0, 1, -TAIL), BackgroundColor3 = C.window, Parent = root }, 9)
	Ui.rim(card, tone)
	Theme.glow(card, tone, 22, 0.4)
	for i, wide in { 40, 26, 12 } do
		Ui.box({ Name = "Tail", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -TAIL + 1 + (i - 1) * 7), Size = UDim2.fromOffset(wide, 7),
			BackgroundColor3 = tone, Parent = root }, 0)
	end
	local title = line(card, "Title", string.upper(thing.name), 8, 60, 44, C.text, Theme.Fonts.heading)
	local most = title:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
	local about = line(card, "About", thing.about, 42, 26, 23, C.text, Theme.Fonts.button)
	about.Visible = false
	local word: ((close: boolean) -> ())? = nil
	local sign: Sign = { root = root, height = 0, near = function(scale)
		local close = scale > (if about.Visible then BLURS else READS)
		if close ~= about.Visible then
			about.Visible = close
			title.Size = UDim2.new(1, -PAD * 2, 0, if close then 32 else 60) -- far off, the name takes the whole space
			most.MaxTextSize = if close then 27 else 44
			if word then
				word(close)
			end
		end
	end }
	local y = 74
	if building then
		sign.price = face(card, if thing.vip then "yellow" else "lime", "BUILDING", y, view.price, C.green)
		y += 56
	elseif view.state == "vip" then
		local gives = vipGives()
		local gap = 8
		local wide = (WIDE - PAD * 2 - gap * (#gives - 1)) / #gives
		face(card, "yellow", "VIP ONLY", y, nil, C.text)
		y += 66
		for i, one in gives do
			local plate = Ui.box({ Name = "Gives" .. i, Position = UDim2.fromOffset(PAD + (i - 1) * (wide + gap), y), Size = UDim2.fromOffset(wide, 52),
				BackgroundColor3 = C.well, Parent = card }, 8)
			local name = Ui.text({ Name = "Name", Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 18), Text = one[1], TextSize = 16, TextColor3 = C.soft,
				FontFace = Theme.Fonts.button, Parent = plate })
			Theme.outline(name, nil, 0.1)
			local value = Ui.text({ Name = "Value", Position = UDim2.fromOffset(0, 21), Size = UDim2.new(1, 0, 0, 28), Text = one[2], TextSize = 25, TextColor3 = C.gold,
				FontFace = Theme.Fonts.value, Parent = plate })
			Theme.outline(value, nil, 0.1)
		end
		y += 52
	elseif view.state == "locked" then
		face(card, "grey", "NEEDS A BETTER CLAW", y, nil, C.text)
		local row = Ui.clear({ Name = "Needs", Position = UDim2.fromOffset(PAD, y + 64), Size = UDim2.new(1, -PAD * 2, 0, 34), Parent = card })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center, Parent = row })
		Tag.new(row, Tag.rarity(Rarity.Order[view.needs :: number]), 20, 34)
		y += 98
	else
		local short = view.state == "short"
		local free = view.state == "free"
		sign.price, word = face(card, view.face, if free then (if thing.vip then "FREE FOR VIP" else "FREE") elseif short then "NOT YET" else "BUILD", y,
			if free then nil else view.price, if short then C.red else C.green)
		y += 56
		if short then
			local bar, set = Ui.bar(card, UDim2.fromOffset(PAD + 4, y + 11), UDim2.fromOffset(WIDE - PAD * 2 - 8, 22), "red")
			bar.Name = "Saving"
			local label = Ui.text({ Name = "ToGo", Size = UDim2.fromScale(1, 1), TextSize = 19, FontFace = Theme.Fonts.value, ZIndex = 5, Parent = bar })
			Theme.outline(label, nil, 0.15)
			sign.save = function(now)
				set(1 - now.missing / math.max(1, now.price))
				label.Text = `{Ui.number(now.missing)} {if now.missing == 1 then "COIN" else "COINS"} TO GO`
			end
			;(sign.save :: any)(view)
			y += 33
		end
	end
	if word then
		word(false)
	end
	sign.height = y + 14 + TAIL
	root.Size = UDim2.fromOffset(WIDE, sign.height)
	return sign
end

return BuildSign
