-- The shop's cart: what is in it, and its page. It lives until the player leaves and is never saved.
-- Roblox sells one thing per window, so CHECK OUT opens its windows one after another (Checkout.luau)
-- and each row says how its own went.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))

local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local Struck = require(script.Parent.Struck)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ShopCart = {}

local ids: { string } = {}
local at: { [string]: string } = {} -- "asking" or "closed", from the server
local paying = false

function ShopCart.has(id: string): boolean
	return table.find(ids, id) ~= nil
end

function ShopCart.count(): number
	return #ids
end

function ShopCart.remove(id: string)
	local place = table.find(ids, id)
	if place then
		table.remove(ids, place)
		at[id] = nil
	end
end

-- false when it is full
function ShopCart.add(id: string): boolean
	if ShopCart.has(id) then
		return true
	elseif #ids >= Store.CartMax then
		return false
	end
	table.insert(ids, id)
	return true
end

function ShopCart.paying(): boolean
	return paying
end

-- takes out what can't be bought any more: a pass that is owned by now, a deal that ended
function ShopCart.tidy(view: DealCard.View)
	for i = #ids, 1, -1 do
		if DealCard.status(Store.get(ids[i]), view) ~= "ok" then
			ShopCart.remove(ids[i])
		end
	end
end

-- how the paying goes, from the server. Returns the id of something that was just bought.
function ShopCart.hear(data: any): string?
	if data.at == "over" then
		paying = false
		for id, state in at do
			at[id] = if state == "closed" then state else nil
		end
	elseif data.at == "bought" or data.at == "gone" then
		ShopCart.remove(data.id)
		return if data.at == "bought" then data.id else nil
	else
		paying = true
		at[data.id] = data.at
	end
	return nil
end

export type Page = { root: Frame, draw: () -> () }

local function words(contents: { any }, item: any): string
	if #contents == 0 then
		return Rich.marks(item.about, C.green)
	end
	local out = {}
	for _, content in contents do
		local color = if content.coins then C.gold elseif content.tool then Rich.tone("orange") else C.blue
		table.insert(out, Rich.paint(Store.describe(content), color))
	end
	return table.concat(out, ", ")
end

function ShopCart.page(parent: Frame, compact: boolean, view: DealCard.View, width: number, height: number, actions: {
	pay: ({ string }) -> (),
	back: () -> (),
	changed: () -> (),
}): Page
	local root = Ui.clear({ Name = "CartPage", Size = UDim2.fromOffset(width, height), Parent = parent })
	local shine = Shine.group(root)
	local side = if compact then 206 else 300
	local gap = if compact then 8 else 16
	local listWidth = width - side - gap
	local list = Panels.scroller({ Name = "CartList", Position = UDim2.fromOffset(-8, -8), Size = UDim2.fromOffset(listWidth + 18, height + 16), Parent = root })
	Ui.make("UIListLayout", { Padding = UDim.new(0, if compact then 6 else 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })

	local block = if compact then 2 else 3
	local bill = BookParts.panel({ Name = "Bill", Position = UDim2.fromOffset(width - side, 0), Size = UDim2.fromOffset(side, height), Parent = root },
		C.pink, C.pink:Lerp(C.ink, 0.82), if compact then 6 else 10, block)
	local pad = if compact then 12 else 22
	local art = if compact then 40 else 84
	local cart = Icons.new("cart", art, bill.root)
	cart.Position, cart.ZIndex = UDim2.fromOffset(pad, if compact then 10 else 20), 3
	shine.sparkles(cart, { count = 3, color = C.pink })
	local count = Ui.text({ Position = UDim2.fromOffset(pad + art + 10, if compact then 10 else 20), Size = UDim2.new(1, -pad * 2 - art - 10, 0, art),
		TextSize = if compact then 14 else 21, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = bill.root })
	local y = (if compact then 10 else 20) + art + (if compact then 6 else 16)
	Ui.text({ Position = UDim2.fromOffset(pad, y), Size = UDim2.new(1, -pad * 2, 0, if compact then 18 else 30), FontFace = Theme.Fonts.heading,
		TextSize = if compact then 16 else 26, TextXAlignment = Enum.TextXAlignment.Left, Text = "TOTAL", ZIndex = 3, Parent = bill.root })
	local total = Ui.text({ Name = "Total", Position = UDim2.fromOffset(pad, y), Size = UDim2.new(1, -pad * 2, 0, if compact then 18 else 30), FontFace = Theme.Fonts.value,
		TextSize = if compact then 21 else 36, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = bill.root })
	Theme.outline(total)
	y += if compact then 20 else 34
	local withoutAt, without = y, nil :: GuiObject?
	local function showWithout(full: number)
		if without then
			without:Destroy()
		end
		without = if full > 0 then Struck.text({ Name = "Without", Position = UDim2.fromOffset(pad, withoutAt), Size = UDim2.new(1, -pad * 2, 0, if compact then 14 else 20),
			FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 16, TextColor3 = C.blue, TextXAlignment = Enum.TextXAlignment.Right,
			Text = `{Struck.price(DealCard.robux(full))} with Roblox Plus`, ZIndex = 3, Parent = bill.root }) else nil
	end
	y += if compact then 16 else 26
	Ui.text({ Position = UDim2.fromOffset(pad, y), Size = UDim2.new(1, -pad * 2, 0, if compact then 66 else 130), FontFace = Theme.Fonts.body,
		TextSize = if compact then 11 else 16, TextColor3 = C.soft, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3, Parent = bill.root,
		Text = `Roblox asks you about {Rich.paint("each thing", C.cream)} in its own window. Close one to stop: what you bought is yours, the rest stays here.` })
	local tall = if compact then 40 else 62
	local bottom = height - (if compact then 14 else 26)
	local back = Ui.button({ parent = bill.root, face = "violet", text = "KEEP SHOPPING", glow = false, size = UDim2.fromOffset(side - pad * 2, if compact then 32 else 48),
		position = UDim2.fromOffset(pad, bottom - (if compact then 32 else 48)), textSize = if compact then 15 else 22 }, actions.back)
	back.root.Name, back.root.ZIndex = "CartBack", 4
	local pay = Ui.button({ parent = bill.root, face = "lime", text = "CHECK OUT", size = UDim2.fromOffset(side - pad * 2, tall),
		position = UDim2.fromOffset(pad, bottom - (if compact then 32 else 48) - 10 - tall), textSize = if compact then 21 else 32 }, function()
		if #ids > 0 and not paying then
			paying = true
			actions.pay(table.clone(ids))
			actions.changed()
		end
	end)
	pay.root.Name, pay.root.ZIndex = "CheckOut", 4
	shine.glint(pay.body, { every = 4 })

	local rowHeight = if compact then 60 else 92
	local function row(i: number, item: any, contents: { any }, swapped: { string })
		local state = at[item.id]
		local color = if state == "asking" then C.gold else Theme.Faces[item.hue][1] :: Color3
		local panel = BookParts.panel({ Name = "CartRow_" .. item.id, LayoutOrder = i, Size = UDim2.fromOffset(listWidth, rowHeight), Parent = list }, color,
			(Theme.Faces[item.hue][1] :: Color3):Lerp(C.ink, 0.76), if compact then 5 else 8, block)
		local edge = block * 2
		local tallArt = rowHeight - edge * 2
		local wide = if compact then tallArt else math.floor(tallArt * 1.5)
		local picture = DealCard.art(item.id, item.hue, item.icon, wide, tallArt, panel.root)
		picture.Position, picture.ZIndex = UDim2.fromOffset(edge, edge), 2
		BookParts.corners(picture, color, block, { "tl", "bl" })
		shine.glint(picture, { every = 5, delay = i * 0.3 })
		local left = edge + wide + (if compact then 8 else 14)
		local priceWidth = if compact then 64 else 110
		local size = if compact then 32 else 46
		local room = listWidth - left - priceWidth - size - (if compact then 22 else 36)
		Ui.text({ Position = UDim2.fromOffset(left, if compact then 6 else 10), Size = UDim2.fromOffset(room, if compact then 18 else 28), TextSize = if compact then 14 else 22,
			TextColor3 = Rich.tone(item.hue), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
			Text = item.name, ZIndex = 3, Parent = panel.root })
		local note = words(contents, item)
		if state == "asking" then
			note = Rich.paint("Waiting for Roblox's window", C.gold)
		elseif state == "closed" then
			note = "Not bought. Still in your cart."
		elseif #swapped > 0 then
			note ..= `. {DealCard.swapNote(swapped, "You own")}`
		end
		Ui.text({ Name = "Note", Position = UDim2.fromOffset(left, if compact then 24 else 38), Size = UDim2.fromOffset(room, if compact then 28 else 40),
			FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 15, TextColor3 = C.soft, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, Text = note, ZIndex = 3, Parent = panel.root })
		local price = Ui.text({ Position = UDim2.new(1, -size - priceWidth - (if compact then 16 else 24), 0, 0), Size = UDim2.new(0, priceWidth, 1, if compact then -5 else -8),
			FontFace = Theme.Fonts.value, TextSize = if compact then 19 else 30, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Right,
			Text = DealCard.robux(Prices.of(item)), ZIndex = 3, Parent = panel.root })
		Theme.outline(price)
		local struck = DealCard.struck(item)
		if struck then
			-- both prices as one block in the middle of the row
			local small = if compact then 13 else 18
			price.Position -= UDim2.fromOffset(0, small // 2)
			Struck.text({ Name = "Before", Position = UDim2.new(1, -size - priceWidth - (if compact then 16 else 24), 0.5, if compact then 4 else 8), Size = UDim2.fromOffset(priceWidth, small + 3),
				FontFace = Theme.Fonts.value, TextSize = small, RichText = true, TextXAlignment = Enum.TextXAlignment.Right, Text = struck, ZIndex = 3, Parent = panel.root })
		end
		local x = Ui.button({ parent = panel.root, face = if paying then "grey" else "red", text = "X", glow = false, size = UDim2.fromOffset(size, size),
			anchor = Vector2.new(1, 0.5), position = UDim2.new(1, if compact then -10 else -16, 0.5, if compact then -2 else -4), textSize = if compact then 17 else 25 }, function()
			if not paying then
				ShopCart.remove(item.id)
				actions.changed()
			end
		end)
		x.root.Name, x.root.ZIndex = "Remove_" .. item.id, 4
	end

	local changed = Panels.changes()
	local function draw()
		ShopCart.tidy(view)
		local items, sum, full = {}, 0, 0
		for _, id in ids do
			local item = Store.get(id) :: any
			table.insert(items, item)
			sum += Prices.of(item)
			full += Prices.before(item) or Prices.of(item)
		end
		count.Text = if #items == 0 then "Nothing yet" elseif #items == 1 then "1 thing" else `{#items} things`
		total.Text = DealCard.robux(sum)
		showWithout(if full > sum then full else 0)
		pay.setFace(if #items > 0 and not paying then "lime" else "grey")
		pay.label.Text = if paying then "PAYING..." else "CHECK OUT"
		local inside = Store.cart(items, view.tools, view.store.purchases, view.store.scale)
		local signs = { tostring(paying), tostring(sum), tostring(full) }
		for i, item in items do
			table.insert(signs, item.id .. (at[item.id] or "") .. words(inside[i].contents, item))
		end
		if not changed("rows", table.concat(signs, ";")) then
			return
		end
		local scroll = list.CanvasPosition
		Panels.clear(list)
		if #items == 0 then
			local empty = Ui.clear({ Name = "Empty", Size = UDim2.fromOffset(listWidth, height - 20), Parent = list })
			local size = if compact then 84 else 150
			local picture = Icons.new("cart", size, empty)
			picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, if compact then -26 else -44)
			Ui.text({ Position = UDim2.new(0, 0, 0.5, if compact then 24 else 44), Size = UDim2.new(1, 0, 0, if compact then 24 else 36), TextSize = if compact then 18 else 28,
				Text = "Your cart is empty", Parent = empty })
			Ui.text({ Position = UDim2.new(0, 0, 0.5, if compact then 48 else 82), Size = UDim2.new(1, 0, 0, if compact then 18 else 26), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 17, TextColor3 = C.soft, Text = "Open anything you like and press ADD TO CART.", Parent = empty })
		end
		for i, item in items do
			row(i, item, inside[i].contents, inside[i].swapped)
		end
		list.CanvasPosition = scroll
	end
	return { root = root, draw = draw }
end

return ShopCart
