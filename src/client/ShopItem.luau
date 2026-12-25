-- An item's own page in the Robux shop, for a closer look before buying: its picture, everything inside
-- and the price. FOR ME can buy now or fill the cart; FOR A FRIEND picks someone on this server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DealFacts = require(Shared:WaitForChild("DealFacts"))
local Store = require(Shared:WaitForChild("Store"))
local StoreIds = require(Shared:WaitForChild("StoreIds"))
local Traits = require(Shared:WaitForChild("Traits"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Prices = require(script.Parent.Prices)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local ShopParts = require(script.Parent.ShopParts)
local Struck = require(script.Parent.Struck)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ShopItem = {}

export type Friend = { id: number, name: string, display: string, can: string, contents: { any }, swapped: { string } }
export type Page = {
	root: Frame,
	id: string,
	draw: () -> (),
	friends: (list: { Friend }) -> (), -- who is here, from the server
	bought: () -> (), -- it went through
}

local WIDE = { pad = 18, art = Vector2.new(456, 304), name = 52, benefit = 50, button = 62, tile = 74, friend = 66 }
local PHONE = { pad = 10, art = Vector2.new(234, 156), name = 30, benefit = 34, button = 38, tile = 44, friend = 42 }

local CANNOT = { owned = "Has it already", cannot = "Can't get this one" }

function ShopItem.new(parent: Frame, compact: boolean, item: any, view: DealCard.View, width: number, height: number, actions: {
	buy: (id: string) -> (),
	gift: (id: string, to: number) -> (),
	ask: (id: string) -> (), -- for the list of friends
	cart: (id: string) -> (),
	back: () -> (),
}): Page
	local L = if compact then PHONE else WIDE
	local block = if compact then 2 else 3
	local color = DealCard.color(item)
	local lip = L.button + (if compact then 12 else 24)
	local root = Ui.clear({ Name = "ItemPage", Size = UDim2.fromOffset(width, height), Parent = parent })
	BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = root }, color, (Theme.Faces[item.hue][1] :: Color3):Lerp(C.ink, 0.8), lip, block)
	local shine = Shine.group(root)
	local changed = Panels.changes()
	local forFriend = false
	local chosen: Friend? = nil
	local here: { Friend }? = nil

	-- left: the picture, then who it is for
	local gifting = Store.Gifting
	local artSize = L.art + Vector2.new(0, if gifting then 0 else L.tile + (if compact then 6 else 12))
	local art = DealCard.art(item.id, item.hue, item.icon, artSize.X, artSize.Y, root)
	art.Position, art.ZIndex = UDim2.fromOffset(L.pad, L.pad), 2
	shine.glint(art, { every = 3.6 })
	shine.sparkles(art, { count = 6, color = Rich.tone(item.hue), size = if compact then 18 else 30 })
	shine.motes(art, { count = 5, color = Rich.tone(item.hue), size = if compact then 5 else 8 })
	local frame = Ui.clear({ Position = art.Position, Size = art.Size, ZIndex = 4, Parent = root })
	shine.chase(frame, artSize.X, artSize.Y, { count = 3, color = color, block = if compact then 4 else 6 })
	local bigger: Frame? = nil
	if view.store.tier > 1 and Store.holdsCoins(item) then
		bigger = DealCard.badge(art, `x{Store.growth(view.store.tier)} coins`, "worth", if compact then 12 else 17, UDim2.fromOffset(8, 8))
	end

	local tileTop = L.pad + L.art.Y + (if compact then 6 else 12)
	local tileWidth = math.floor((L.art.X - (if compact then 6 else 12)) / 2)
	local pick: (friend: boolean) -> ()
	local function who(name: string, x: number, hue: string, icon: string, title: string, sub: string, friend: boolean): (ShopParts.Tile, TextLabel)
		local tile = ShopParts.tile({ Name = name, Position = UDim2.fromOffset(L.pad + x, tileTop), Size = UDim2.fromOffset(tileWidth, L.tile), ZIndex = 4, Parent = root },
			hue, if compact then 4 else 7, function()
				pick(friend)
			end)
		local _, line = ShopParts.words(tile.body, L.tile - (if compact then 4 else 7), icon, title, if compact then 13 else 21, sub)
		return tile, line :: TextLabel
	end
	local me, friend, friendLine
	if gifting then -- otherwise everything is for the one who buys, and the picture takes this room
		me = who("ForMe", 0, "cyan", "bag", "FOR ME", "Buy it or cart it", false)
		friend, friendLine = who("ForFriend", tileWidth + (if compact then 6 else 12), "pink", "gift", "FOR A FRIEND", "In this server", true)
	end

	-- right: the name, then what is inside or who gets it
	local left = L.pad * 2 + L.art.X
	local room = width - left - L.pad
	DealCard.title(item, { Position = UDim2.fromOffset(left, L.pad - 4), Size = UDim2.fromOffset(room, L.name + 6), Parent = root }, L.name + 4)
	local top = L.pad + L.name + (if compact then 4 else 8)
	local middle = Ui.clear({ Name = "Middle", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(room, height - top - lip - block * 2), ZIndex = 3, Parent = root })

	-- the bar along the bottom
	local barTop = height - block * 2 - lip + math.floor((lip - L.button) / 2) - 1
	local back = Ui.button({ parent = root, face = "violet", text = "BACK", glow = false, size = UDim2.fromOffset(if compact then 84 else 150, L.button),
		position = UDim2.fromOffset(L.pad, barTop), textSize = if compact then 17 else 27 }, actions.back)
	back.root.Name, back.root.ZIndex = "PageBack", 4
	Controls.badge(back, "back", { press = actions.back, scale = 0.85 })
	local buyWidth, cartWidth = if compact then 190 else 300, if compact then 136 else 220
	local priceLines: { GuiObject } = {}
	-- up to two lines, one over the other: side by side they would run under the buttons
	local function showPrice(lines: { string })
		for _, line in priceLines do
			line:Destroy()
		end
		table.clear(priceLines)
		local size = if compact then 11 else 17
		local high = if #lines > 1 then size + 5 else L.button
		for i, text in lines do
			table.insert(priceLines, Struck.text({ Name = "Price" .. i, FontFace = Theme.Fonts.body,
				Position = UDim2.fromOffset(L.pad + (if compact then 96 else 172), barTop + (L.button - high * #lines) // 2 + (i - 1) * high),
				Size = UDim2.fromOffset(width - buyWidth - cartWidth - L.pad * 2 - (if compact then 116 else 204), high), Text = text,
				TextSize = size, TextColor3 = C.soft, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = root }))
		end
	end
	local cart = Ui.button({ parent = root, face = "cyan", text = "ADD TO CART", icon = "cart", together = true, glow = false, size = UDim2.fromOffset(cartWidth, L.button),
		position = UDim2.fromOffset(width - L.pad - buyWidth - cartWidth - (if compact then 8 else 14), barTop), textSize = if compact then 14 else 23 }, function()
		actions.cart(item.id)
	end)
	cart.root.Name, cart.root.ZIndex = "PageCart", 4
	local buy = Ui.button({ parent = root, face = "lime", text = "BUY NOW", size = UDim2.fromOffset(buyWidth, L.button),
		position = UDim2.fromOffset(width - L.pad - buyWidth, barTop), textSize = if compact then 18 else 30 }, function()
		if not forFriend then
			actions.buy(item.id)
		elseif chosen then
			actions.gift(item.id, chosen.id)
		else
			Anim.shake(middle)
		end
	end)
	buy.root.Name, buy.root.ZIndex = "PageBuy", 4
	local eager = Shine.group(buy.root) -- only shines while there is something to press
	eager.glint(buy.body, { every = 3.6, delay = 0.7, zIndex = 1 })
	local plate: Frame? = nil

	local function small(y: number, text: string, tint: Color3, lines: number?): number
		local size = if compact then 13 else 18
		local high = math.ceil(size * 1.35 * (lines or 1))
		Ui.text({ Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(room, high), FontFace = Theme.Fonts.body, TextSize = size, TextColor3 = tint,
			RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = text, ZIndex = 3, Parent = middle })
		return y + high + (if compact then 3 else 6)
	end
	local function title(y: number, text: string): number
		local size = if compact then 14 else 21
		local label = Ui.text({ Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(room, size + 4), FontFace = Theme.Fonts.button, TextSize = size, TextColor3 = C.cream,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = text, ZIndex = 3, Parent = middle })
		label.Name = "Heading"
		return y + size + (if compact then 5 else 9)
	end
	-- everything inside, for whoever gets it
	local function inside(y: number, contents: { any }, across: number, high: number): number
		local list = DealFacts.panels(item, contents)
		return y + DealCard.panels(list, middle, 0, y, room, high, across) + (if #list > 0 then (if compact then 5 else 10) else 0)
	end

	-- what is good to know before paying, on a plate at the bottom; returns the height it takes
	local function notes(list: { string }): number
		local line, size = if compact then 18 else 27, if compact then 13 else 18
		local high = #list * line + (if compact then 10 else 22)
		local board = BookParts.panel({ Name = "Notes", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, if compact then -4 else -10), Size = UDim2.fromOffset(room, high),
			ZIndex = 3, Parent = middle }, C.edge, C.well, if compact then 3 else 5, 2)
		for i, text in list do
			local y = (if compact then 4 else 8) + (i - 1) * line
			local mark = Icons.new("check", line - 4, board.root)
			mark.Position, mark.ZIndex = UDim2.fromOffset(if compact then 7 else 12, y + 1), 3
			Ui.text({ Position = UDim2.fromOffset(line + (if compact then 8 else 14), y), Size = UDim2.new(1, -line - 20, 0, line), TextSize = size,
				TextColor3 = C.text, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = text, ZIndex = 3, Parent = board.root })
		end
		return high + (if compact then 4 else 10)
	end

	local function drawMine(contents: { any }, swapped: { string })
		local list = {}
		if Store.firstDoubles(item, view.store.purchases) then
			table.insert(list, `Your first is {Rich.paint("doubled", C.gold)}. The next holds {Ui.number(contents[1].coins / 2)}`)
		end
		if item.kind == "pass" then
			table.insert(list, if item.soon then "Still being built" else `Works {Rich.paint("right away", C.green)}`)
		end
		for _, content in contents do
			if content.boost or content.party then
				table.insert(list, `Time only runs {Rich.paint("while you play", C.blue)}`)
				break
			end
		end
		if contents[1] and contents[1].charge then
			table.insert(list, `Use it {Rich.paint("now", C.green)} or {Rich.paint("save it", C.blue)} for later`)
		end
		if Store.holdsLuck(item) then
			-- in numbers, before it is bought: Roblox's rule for luck
			table.insert(list, if #contents > 1 then `Luck: {Traits.share(2)}% of toys get a trait, not {Traits.share(1)}%` else `Every chance is in {Rich.paint("ODDS", C.blue)}`)
		end
		if Store.holdsCoins(item) then
			table.insert(list, `Coins can pay for claw plays. Chances: {Rich.paint("ODDS", C.blue)}`)
		end
		if DealCard.status(item, view) == "ok" then
			table.insert(list, "Roblox asks you once more before you pay")
		end
		local taken = if #list > 0 then notes(list) else 0
		local y = 0
		if item.soon then
			y = small(y, item.about, C.text)
		else
			-- the panels fill the page down to the notes
			local count = #DealFacts.panels(item, contents)
			local across = if count > 2 then 2 else 1
			local rows = math.ceil(count / across)
			y = title(y, if #contents > 0 then "YOU GET" else "WHAT IT DOES")
			local space = middle.Size.Y.Offset - taken - y - (if #swapped > 0 then (if compact then 24 else 36) else 0) - (if compact then 8 else 16)
			y = inside(y, contents, across, math.clamp(DealCard.fill(space, rows), if compact then 28 else 46, if compact then 90 else 150))
		end
		if #swapped > 0 then
			y = small(y, DealCard.swapNote(swapped, "You own") .. ".", C.cream)
		end
	end

	-- the picture of a player, with an icon until it has loaded
	local function face(to: Friend, size: number, holder: Instance): GuiObject
		local well = Ui.box({ Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.ink, ClipsDescendants = true, Parent = holder })
		local picture = Ui.make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = `rbxthumb://type=AvatarHeadShot&id={to.id}&w=150&h=150`,
			ZIndex = 3, Parent = well })
		local waiting = Icons.new("friends", size, well)
		picture:GetPropertyChangedSignal("IsLoaded"):Connect(function()
			waiting.Visible = not picture.IsLoaded
		end)
		return well
	end

	local draw: () -> ()
	local tiles: { [number]: ShopParts.Tile } = {}
	local function drawFriends()
		table.clear(tiles)
		local y = title(0, "WHO IS IT FOR?")
		local list = here
		local across = 2
		local high = if compact then 92 else 146
		if not list or #list == 0 then
			local empty = BookParts.panel({ Name = "NoFriends", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(room, high), ZIndex = 3, Parent = middle }, C.edge, C.well, 6, 2)
			ShopParts.words(empty.root, high - 6, "friends", if list then "Nobody else is here" else "Looking around...", if compact then 16 else 26,
				if list then "A friend has to be on this server to get a gift." else "One moment.")
			return
		end
		local scroller = Panels.scroller({ Name = "Friends", Position = UDim2.fromOffset(-8, y - 8), Size = UDim2.fromOffset(room + 16, high + 16), ZIndex = 3, Parent = middle })
		local gap = if compact then 6 else 10
		local each = math.floor((room - gap * (across - 1) - 8) / across)
		Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(each, L.friend), CellPadding = UDim2.fromOffset(gap, gap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroller })
		for i, one in list do
			local can = one.can == "ok"
			local tile: ShopParts.Tile
			tile = ShopParts.tile({ Name = "Friend_" .. one.id, LayoutOrder = i, Parent = scroller }, "pink", if compact then 4 else 6, function()
				if can then
					chosen = one
					draw()
				else
					Anim.shake(tile.body)
				end
			end)
			local size = L.friend - (if compact then 14 else 20)
			face(one, size, tile.body).Position = UDim2.fromOffset(if compact then 6 else 9, if compact then 5 else 7)
			local words = Ui.clear({ Position = UDim2.fromOffset(size + (if compact then 4 else 8), 0), Size = UDim2.new(1, -size - 8, 1, 0), ZIndex = 3, Parent = tile.body })
			ShopParts.words(words, L.friend - (if compact then 4 else 6), nil, one.display, if compact then 14 else 21, CANNOT[one.can] or "@" .. one.name)
			tiles[one.id] = tile
		end
	end

	pick = function(toFriend: boolean)
		if toFriend and DealCard.giftStatus(item, view) ~= "ok" then
			if friend then
				Anim.shake(friend.body)
			end
			return
		end
		forFriend = toFriend
		if toFriend then
			actions.ask(item.id)
		end
		draw()
	end

	draw = function()
		if not root.Parent then
			return
		end
		local status, gift = DealCard.status(item, view), DealCard.giftStatus(item, view)
		if forFriend and gift ~= "ok" then
			forFriend = false
		end
		-- the same person in the newest list, who may have left or bought it since
		if chosen then
			local same: Friend? = nil
			for _, one in here or {} do
				if one.id == chosen.id and one.can == "ok" then
					same = one
				end
			end
			chosen = same
		end
		if bigger then
			bigger.Visible = not forFriend -- a friend's coins grow with the friend
		end
		if me and friend and friendLine then
			me.light(not forFriend)
			friend.light(forFriend, gift ~= "ok")
			friendLine.Text = if gift == "ok" then "In this server" elseif gift == "never" then "Only for yourself" else "Not yet"
		end

		local contents, swapped = DealCard.contents(item, view)
		if forFriend then
			local who = {}
			for _, one in here or {} do
				table.insert(who, one.id .. one.can .. one.display)
			end
			if changed("middle", "friends", here == nil, table.concat(who, ";")) then
				Panels.clear(middle)
				drawFriends()
				changed("gets", "")
			end
			for id, tile in tiles do
				local can = true
				for _, one in here or {} do
					can = if one.id == id then one.can == "ok" else can
				end
				tile.light(chosen ~= nil and chosen.id == id, not can)
			end
			local gets = {}
			for _, content in if chosen then chosen.contents else {} do
				table.insert(gets, Store.describe(content))
			end
			if changed("gets", if chosen then chosen.id else 0, table.concat(gets, ";")) then
				local old = middle:FindFirstChild("Gets")
				if old then
					old:Destroy()
				end
				if chosen then
					local y = if compact then 118 else 184
					local holder = Ui.clear({ Name = "Gets", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(room, 10), ZIndex = 3, Parent = middle })
					local real = middle
					middle = holder
					local at = title(0, "THEY GET")
					at = inside(at, chosen.contents, 3, L.benefit)
					if #chosen.swapped > 0 then
						small(at, DealCard.swapNote(chosen.swapped, "They own") .. ".", C.cream)
					elseif #chosen.contents == 0 and not item.perk then
						small(at, item.about, C.text)
					end
					middle = real
				end
			end
		elseif changed("middle", DealCard.sign(item, view)) then
			Panels.clear(middle)
			drawMine(contents, swapped)
		end

		-- the price and the buttons
		local note, _, saving = DealCard.note(item, view)
		local cost = if forFriend then Prices.gift(item) else Prices.of(item)
		local open = status == "ok" or forFriend
		if open then
			local line = if forFriend then "Gifts cost the normal price." elseif saving > 0 then `{note}. {Rich.paint(`You save {saving}%`, C.green)}` else note
			local lines = { line }
			-- a saving takes the card's one line, so the page is where Roblox Plus shows under it
			local before = Prices.before(item)
			if before and saving > 0 and not forFriend then
				table.insert(lines, Rich.paint(`{DealCard.robux(before)} without Roblox Plus`, C.blue))
			end
			showPrice(lines)
		else
			showPrice({})
		end
		cart.root.Visible = open and not forFriend
		buy.root.Visible = open
		if open then
			local ready = not forFriend or chosen ~= nil
			eager.light(ready)
			local glint = buy.body:FindFirstChild("Glint")
			if glint and not ready then
				(glint :: Frame).Visible = false
			end
			buy.setFace(if ready then (if forFriend then "pink" else "lime") else "grey")
			buy.label.Text = if not forFriend then `BUY NOW  {DealCard.robux(cost)}` elseif ready then `SEND GIFT  {DealCard.robux(cost)}` else "PICK A FRIEND"
			cart.setFace(if view.inCart(item.id) then "lime" else "cyan")
			cart.setIcon(if view.inCart(item.id) then "check" else "cart")
			cart.label.Text = if view.inCart(item.id) then "IN YOUR CART" else "ADD TO CART"
		end
		if changed("plate", if open then "" else status) then
			if plate then
				plate:Destroy()
				plate = nil
			end
			if not open then
				local owned = status == "owned"
				plate = DealCard.plate(root, if owned then "PageOwned" else "PageSoon", if owned then "YOURS" elseif status == "soon" then "COMING SOON" else "OVER FOR NOW",
					if owned then C.green else Rich.tone(item.hue), if owned then "check" else "lock", UDim2.fromOffset(width - L.pad - buyWidth, barTop), Vector2.new(buyWidth, L.button))
				plate.ZIndex = 4
			end
		end
	end

	-- people come and go while the page is open
	local function moved()
		if forFriend and root.Parent then
			actions.ask(item.id)
		end
	end
	local connections = {
		Players.PlayerAdded:Connect(function()
			task.delay(2, moved) -- once their save has loaded
		end),
		Players.PlayerRemoving:Connect(function()
			task.delay(0.5, moved)
		end),
	}
	root.Destroying:Connect(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)

	return {
		root = root,
		id = item.id,
		draw = draw,
		friends = function(list)
			here = list
			draw()
		end,
		bought = function()
			Shine.burst(root, UDim2.fromOffset(L.pad + L.art.X / 2, L.pad + L.art.Y / 2), color, 34)
			Anim.punch(art, 1.08)
		end,
	}
end

return ShopItem
