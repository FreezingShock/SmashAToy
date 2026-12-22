-- One pass, product or deal in the Robux shop: its picture, what is inside, and the price button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DealSheet = require(Shared:WaitForChild("DealSheet"))
local Store = require(Shared:WaitForChild("Store"))
local StoreIds = require(Shared:WaitForChild("StoreIds"))

local Icons = require(script.Parent.Icons)
local Preload = require(script.Parent.Preload)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local DealCard = {}

export type View = {
	compact: boolean,
	store: any, -- Checkout.state from the server
	tools: { [string]: boolean },
	now: number,
	closed: boolean?, -- nothing is on sale yet, so no card is dimmed for it
	buy: (string) -> (),
}

-- the item's icon on its color, for a picture that is not uploaded or still loading
local function plainArt(hue: string, icon: string, width: number, height: number, parent: Instance): GuiObject
	local face = Theme.Faces[hue]
	local well = Ui.box({ Name = "Art", Size = UDim2.fromOffset(width, height), BackgroundColor3 = C.text, Parent = parent }, 5)
	Theme.gradient(well, { face[1], face[3] })
	local size = math.floor(math.min(width, height) * 0.86)
	local drawing = Icons.new(icon, size, well)
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
	return well
end

-- The item's picture filling width x height. A wide shape shows the middle band of the picture.
function DealCard.art(id: string, hue: string, icon: string, width: number, height: number, parent: Instance): GuiObject
	local cell = (DealSheet :: any)[id]
	local sheet = cell and StoreIds.sheets[cell[1]] or 0
	if sheet ~= 0 then
		local w, h = cell[4], cell[5]
		local showW, showH = w, h
		if width / height > w / h then
			showH = math.floor(w * height / width)
		else
			showW = math.floor(h * width / height)
		end
		local picture = Ui.make("ImageLabel", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromOffset(width, height),
			Image = "rbxassetid://" .. sheet, ImageRectSize = Vector2.new(showW, showH),
			ImageRectOffset = Vector2.new(cell[2] + math.floor((w - showW) / 2), cell[3] + math.floor((h - showH) / 2)),
			Parent = parent })
		Ui.round(12, picture)
		Preload.cover(picture, function(label)
			return plainArt(hue, icon, width, height, label)
		end)
		return picture
	end
	return plainArt(hue, icon, width, height, parent)
end

local function badge(parent: Instance, text: string, kind: string, compact: boolean)
	local tag = Tag.new(parent, { tag = kind, text = text }, if compact then 11 else 14)
	tag.Name, tag.Position, tag.ZIndex = "Badge", UDim2.fromOffset(8, 8), 3
end

local function statusOf(item: any, view: View): string
	return Store.status(item, {
		passes = view.store.passes,
		purchases = view.store.purchases,
		restricted = view.store.restricted,
		testing = view.store.testing,
	}, StoreIds, view.now)
end
DealCard.status = statusOf

local function robux(price: number): string
	return Store.Robux .. Ui.number(price)
end

-- the price button, or why there is none
local function priceButton(item: any, view: View, parent: Instance, size: UDim2, position: UDim2, anchor: Vector2)
	local status = statusOf(item, view)
	local height = size.Y.Offset
	if status == "soon" then
		-- a sign, not a button: there is nothing to press
		local plate = Ui.card({ Name = "Soon_" .. item.id, Size = size, Position = position, AnchorPoint = anchor,
			BackgroundColor3 = C.well, Parent = parent }, Theme.Faces[item.hue][1]:Lerp(C.card, 0.55))
		Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = math.floor(height * 0.4),
			TextColor3 = Rich.tone(item.hue), Text = "COMING SOON", TextWrapped = false, Parent = plate })
		return
	end
	local label, face, color = "", "grey", C.muted
	if status == "ok" then
		label, face, color = robux(Prices.of(item, view.store.member)), "lime", C.text
	elseif status == "owned" then
		label, color = "YOURS", C.green
	end
	local button = Ui.button({ parent = parent, face = face, text = label, glow = false, size = size, position = position, anchor = anchor,
		icon = if status == "owned" then "check" else nil,
		textSize = math.floor(height * (if status == "ok" then 0.56 else 0.46)) }, function()
		if status == "ok" then
			view.buy(item.id)
		end
	end)
	button.root.Name = "Buy_" .. item.id
	button.label.TextColor3 = color
end

-- the small line by the price: what it costs otherwise, or what members pay
local function priceNote(item: any, view: View): (string, Color3, number)
	if statusOf(item, view) ~= "ok" then
		return "", C.soft, 0
	end
	local member = view.store.member
	local function priceOf(other: any): number
		return Prices.of(other, member)
	end
	local price = priceOf(item)
	local saving = Store.saving(item, price, priceOf)
	if saving > 0 then
		local apart = robux(math.floor(Store.separately(item, priceOf) :: number))
		return `{Rich.paint(`<s>{apart}</s>`, Rich.tone("red"))} bought separately`, C.soft, saving
	end
	local lower = Prices.member(item)
	if member and lower then
		return "Your member price", C.blue, 0
	elseif lower then
		return `{robux(lower)} with Roblox Plus`, C.blue, 0
	end
	return "", C.soft, 0
end

local function frame(item: any, view: View, width: number, height: number, order: number, parent: Instance): Frame
	local dim = not view.closed and statusOf(item, view) == "soon"
	local holder = Ui.card({ Name = "Deal_" .. item.id, Size = UDim2.fromOffset(width, height), LayoutOrder = order,
		BackgroundColor3 = if dim then C.dark else C.card, Parent = parent },
		if item.section == "hot" then C.gold elseif item.section == "first" then C.pink
			else Theme.Faces[item.hue][1]:Lerp(C.card, if dim then 0.65 else 0.35))
	return holder
end

-- one thing inside, in colors: coins gold, time blue, boosts and tools their own
local function colored(content: any): string
	if content.coins then
		return Rich.paint(Ui.number(content.coins), C.gold) .. " coins"
	elseif content.tool then
		return Rich.paint(Store.describe(content), Rich.tone("orange"))
	end
	local boost = Store.Boosts[content.party or content.boost]
	local hue = (Store.get(boost.item) :: any).hue
	return `{Rich.paint(Store.minutes(content.minutes), C.blue)} of {Rich.paint(boost.name, Rich.tone(hue))}`
		.. (if content.party then " for everyone" else "")
end

-- a boost goes by the picture it has on its own card
local function thing(content: any, size: number, parent: Instance)
	local boost = content.party or content.boost
	if boost then
		local item = Store.get(if content.party then "boost_party" else Store.Boosts[boost].item) :: any
		DealCard.art(item.id, item.hue, item.icon, size, size, parent)
	else
		Icons.new(Store.contentIcon(content), size, parent).Position = UDim2.new()
	end
end

-- what is said when a tool inside is owned already, and how many lines that takes
local function swapNote(swapped: { string }, compact: boolean, width: number): (string, number)
	if #swapped == 0 then
		return "", 0
	end
	local text = `You own {table.concat(swapped, " and ")}: extra Double Fizz instead`
	return text, math.ceil(#text * (if compact then 5.8 else 7.4) / width)
end

-- how many lines the inside of a wide card takes
function DealCard.lines(item: any, view: View, width: number): number
	local contents, swapped = Store.contents(item, view.tools, view.store.purchases)
	local _, extra = swapNote(swapped, view.compact, width - 24)
	return #contents + extra
end

-- the things inside, one line each, with their picture
local function inside(item: any, view: View, parent: Instance, x: number, y: number, width: number)
	local row = if view.compact then 16 else 25
	local contents, swapped = Store.contents(item, view.tools, view.store.purchases)
	for i, content in contents do
		local line = Ui.clear({ Position = UDim2.fromOffset(x, y + (i - 1) * row), Size = UDim2.fromOffset(width, row), Parent = parent })
		thing(content, row - 2, line)
		Ui.text({ Position = UDim2.fromOffset(row + 5, 0), Size = UDim2.new(1, -row - 5, 1, -2), FontFace = Theme.Fonts.body,
			TextSize = if view.compact then 12 else 17, TextColor3 = C.text, RichText = true, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left, Text = colored(content), Parent = line })
	end
	local note, lines = swapNote(swapped, view.compact, width)
	if lines > 0 then
		Ui.text({ Position = UDim2.fromOffset(x, y + #contents * row), Size = UDim2.fromOffset(width, row * lines), FontFace = Theme.Fonts.body,
			TextSize = if view.compact then 11 else 14, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Text = note, Parent = parent })
	end
end

function DealCard.wideHeight(compact: boolean, width: number, lines: number): number
	local art = math.floor(width * (if compact then 0.44 else 0.5))
	return art + (if compact then 30 + lines * 16 + 56 else 44 + lines * 25 + 78)
end

-- bundles, first-time deals and hot deals: a scene on top, the contents and the price below
function DealCard.wide(item: any, view: View, width: number, lines: number, order: number, parent: Instance)
	local compact = view.compact
	local height = DealCard.wideHeight(compact, width, lines)
	local holder = frame(item, view, width, height, order, parent)
	local pad = 6
	local artHeight = math.floor(width * (if compact then 0.44 else 0.5)) - pad
	local art = DealCard.art(item.id, item.hue, item.icon, width - pad * 2, artHeight, holder)
	art.Position = UDim2.fromOffset(pad, pad)
	local note, noteColor, saving = priceNote(item, view)
	if saving > 0 then
		badge(art, `SAVE {saving}%`, "red", compact)
	elseif item.section == "first" then
		badge(art, "ONE PER PLAYER", "pink", compact)
	end
	local y = artHeight + pad + (if compact then 4 else 8)
	local nameSize = if compact then 15 else 22
	Ui.text({ Position = UDim2.fromOffset(12, y), Size = UDim2.new(1, -24, 0, nameSize + 6), TextSize = nameSize, TextColor3 = Rich.tone(item.hue),
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Text = item.name, Parent = holder })
	inside(item, view, holder, 12, y + nameSize + 8, width - 24)
	local buttonHeight = if compact then 32 else 46
	if note ~= "" then
		Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -buttonHeight - (if compact then 13 else 16)),
			Size = UDim2.new(1, -24, 0, if compact then 12 else 17), FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 15,
			TextColor3 = noteColor, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, Text = note, Parent = holder })
	end
	priceButton(item, view, holder, UDim2.new(1, -20, 0, buttonHeight), UDim2.new(0, 10, 1, -7), Vector2.new(0, 1))
end

-- how many coins a pack gives, as big as the price
local function amount(item: any, view: View, parent: Instance, left: number, y: number)
	local compact = view.compact
	local first = Store.firstDoubles(item, view.store.purchases)
	local normal = item.contents[1].coins
	local size = if compact then 19 else 28
	local line = Ui.clear({ Position = UDim2.fromOffset(left, y), Size = UDim2.new(1, -left - 8, 0, size), Parent = parent })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = if compact then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), Parent = line })
	Icons.new("coin", size, line).LayoutOrder = 1
	local number = Ui.text({ Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.button,
		TextSize = size - 1, TextColor3 = C.gold, TextWrapped = false, LayoutOrder = 2,
		Text = Ui.number(Store.contents(item, view.tools, view.store.purchases)[1].coins :: number), Parent = line })
	Theme.outline(number)
	if first then
		local note = { FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 15, TextColor3 = C.soft, TextWrapped = false,
			Text = if compact then `then {Ui.number(normal)}` else `{Ui.number(normal)} after your first` }
		if compact then
			note.Size, note.AutomaticSize, note.LayoutOrder, note.Parent = UDim2.new(0, 0, 1, 0), Enum.AutomaticSize.X, 3, line
		else
			note.Position, note.Size, note.Parent = UDim2.fromOffset(left, y + size), UDim2.new(1, -left - 8, 0, 16), parent
		end
		Ui.text(note)
	end
end

DealCard.SquareHeight = 338
DealCard.RowHeight = 104

-- passes, coins and boosts: picture on top on a computer, picture on the left on a phone
function DealCard.square(item: any, view: View, width: number, order: number, parent: Instance)
	local compact = view.compact
	local holder = frame(item, view, width, if compact then DealCard.RowHeight else DealCard.SquareHeight, order, parent)
	local side = if compact then DealCard.RowHeight - 12 else width - 12
	local art = DealCard.art(item.id, item.hue, item.icon, side, if compact then side else 178, holder)
	art.Position = UDim2.fromOffset(6, 6)
	local tag, tagHue = nil, "cyan"
	if item.section == "boosts" then
		tag = string.upper(Store.minutes(item.contents[1].minutes))
	elseif item.section == "coins" and Store.firstDoubles(item, view.store.purchases) then
		tag, tagHue = "FIRST x2", "pink"
	end
	if tag and compact then
		-- the picture is too small for a plate, so it goes beside the name
		Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 7), Size = UDim2.fromOffset(70, 18), TextSize = 12,
			TextColor3 = Rich.tone(tagHue), TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Text = tag, Parent = holder })
	elseif tag then
		badge(art, tag, if tagHue == "pink" then "deal" else "boost", compact)
	end
	local note, noteColor = priceNote(item, view)
	local left = if compact then side + 16 else 10
	local align = if compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	Ui.text({ Position = UDim2.fromOffset(left, if compact then 6 else 188), Size = UDim2.new(1, -left - 8, 0, if compact then 18 else 26),
		TextSize = if compact then 15 else 21, TextColor3 = Rich.tone(item.hue), TextXAlignment = align, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = item.name, Parent = holder })
	if item.section == "coins" then
		amount(item, view, holder, left, if compact then 27 else 213)
	else
		Ui.text({ Position = UDim2.fromOffset(left, if compact then 25 else 214), Size = UDim2.new(1, -left - 8, 0, if compact then 28 else 50),
			FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 15, TextColor3 = C.soft, TextXAlignment = align,
			TextYAlignment = Enum.TextYAlignment.Top, RichText = true, Text = Rich.marks(item.about, C.green), Parent = holder })
	end
	local buttonHeight = if compact then 30 else 46
	if note ~= "" then
		Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, left, 1, -buttonHeight - (if compact then 12 else 16)),
			Size = UDim2.new(1, -left - 8, 0, if compact then 12 else 18), FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 15,
			TextColor3 = noteColor, RichText = true, TextWrapped = false, TextXAlignment = align, Text = note, Parent = holder })
	end
	priceButton(item, view, holder, UDim2.new(1, -left - 10, 0, buttonHeight), UDim2.new(0, left, 1, -7), Vector2.new(0, 1))
end

return DealCard
