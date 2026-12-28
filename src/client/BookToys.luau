-- The BOOK's TOYS page: every toy by rarity in one long scroll, and what opens when one is pressed: the toy
-- turning, the best versions of it the player has won, every trait and size it has rolled, and its numbers.
-- It only draws what the server says. `state.finds` holds the traits: toy id -> "trait:size" -> wins.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Breaking = require(Shared:WaitForChild("Breaking"))
local Codex = require(Shared:WaitForChild("Codex"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookView = require(script.Parent.BookView)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookToys = {}

export type Page = {
	root: Frame,
	draw: (state: any, fresh: { [string]: boolean }) -> (),
	open: (toy: string) -> (), -- the enlarged view, on this toy
	shut: () -> boolean, -- back to the scroll; false when it was there already
	arrive: () -> (),
}

local PLAIN = ":" -- the key of a version with no trait and no size

local function rgb(color: { number }): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

local function percent(part: number): string
	return `{math.round(part * 1000) / 10}%`
end

-- `toys` is every toy by id, `sets` the collection's sets; `odds` and `traits` go to those windows
function BookToys.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, toys: { [string]: any }, sets: { Codex.Set },
	on: { odds: () -> (), traits: ((toy: string) -> ())?, looked: (toy: string) -> () }): Page
	local root = Ui.clear({ Name = "ToyPage", Position = position, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })
	local last: any = nil
	local news: { [string]: boolean } = {}
	local order: { string } = {} -- every toy, in the order of the page
	local tierOf: { [string]: number } = {}
	local open: string? = nil
	local worn: string? = nil -- the version on the stage, when one was picked
	local view: BookView.View? = nil
	local page: BookPage.Page
	local show: () -> ()

	local function won(id: string): number
		return last.won[id] or 0
	end
	local function findsOf(id: string): { Traits.Find }
		return Traits.ranked(last.finds and last.finds[id])
	end

	-- how often the player's claw machine puts out this very toy right now: its rarity's chance, shared by
	-- the rarity's toys
	local function chanceOf(tier: number): string
		local many = 0
		for _, other in tierOf do
			many += if other == tier then 1 else 0
		end
		local at = last.tier or 1
		local mine = last.tiers and last.tiers[at]
		local share = Pool.odds(Economy, at, mine and mine.stage or 1, { luck = last.luck ~= nil and last.luck.other > 1, rebirths = last.rebirths })[tier]
		if not share or share <= 0 then
			local past = Economy.Beyond[tier - #Economy.ToyTiers]
			return if past and (last.rebirths or 0) < past.rebirths then `Rebirth {past.rebirths}` else "Divine claw"
		end
		return Pool.said(share / 100 / math.max(1, many))
	end

	local function stats(id: string): { BookParts.Benefit }
		local toy, tier = toys[id], tierOf[id]
		return {
			{ label = "Parts pay", value = Ui.coinText(math.floor(Economy.toy(tier).value * Economy.Worth)), icon = "coin_bag", hue = "yellow" },
			{ label = "Sell bonus", value = "+" .. percent(Economy.ToyBonus[toy.rarity]), icon = "up", hue = "lime" },
			{ label = "Toughness", value = Ui.number(Breaking.power(toy, tier)), icon = "heart", hue = "red" },
			{ label = "Ticket drop", value = `{math.round(Economy.Tickets.chance[math.min(tier, #Economy.Tickets.chance)] * 100)}%`, icon = "ticket", hue = "pink" },
			{ label = "Your odds", value = chanceOf(tier), icon = "luck", hue = "cyan" },
			{ label = "Times won", value = Ui.number(won(id)), icon = "trophy", hue = "orange" },
		}
	end

	local function tip(id: string): TooltipCard.Tip
		local toy, found = toys[id], won(id) > 0
		local past = Economy.Beyond[tierOf[id] - #Economy.ToyTiers] -- nil for the machines' own seven
		local rows: { TooltipCard.Row } = {}
		for i, info in stats(id) do
			if i <= 4 then
				rows[i] = { icon = info.icon, name = info.label, value = info.value }
			end
		end
		return { title = toy.name, kicker = if found then `{toy.rarity} toy` else "Not found yet", toy = { id = id, unknown = not found }, rarity = toy.rarity,
			color = rgb(Rarity.Info[toy.rarity].trim), text = if found then "Press to see your best ones." else if not past then "Win it from a toy machine." elseif past.rebirths > 0 then `Drops from a Divine machine after rebirth {past.rebirths}.` else "Drops from a Divine machine.", rows = rows }
	end

	local function look(id: string)
		open, worn = id, nil
		on.looked(id)
		show()
		page.choose(id)
	end

	local sections: { BookPage.Section } = {}
	for _, group in sets do
		if group.category == "toys" then
			local items = {}
			for i, entry in group.entries do
				items[i] = { id = entry.id, name = entry.name }
				tierOf[entry.id] = group.tier
				table.insert(order, entry.id)
			end
			local rarity = group.rarity :: string
			table.insert(sections, { id = group.id, title = rarity, color = rgb(Rarity.Info[rarity].trim), icon = `shard_{string.lower(rarity)}`, items = items })
		end
	end
	page = BookPage.new(root, compact, UDim2.new(), size, {
		noun = "TOYS",
		sections = sections,
		art = function(holder, item)
			local picture = ToyPreview.new(item.id, holder)
			picture.Name = "Art_" .. item.id
			return picture
		end,
		tip = function(item)
			return if open then nil else tip(item.id) -- the panel says it all
		end,
		press = function(item)
			look(item.id)
		end,
	})

	-- the enlarged view -------------------------------------------------------------

	local M = if compact
		then { finds = 58, picture = 34, socket = 24, space = 3, name = 10, value = 14, tag = 8, tagHeight = 15 }
		else { finds = 80, picture = 52, socket = 32, space = 5, name = 14, value = 21, tag = 13, tagHeight = 23 }
	local PER_ROW = 13 -- 20 traits and 5 sizes make two rows

	-- one of the best versions: press it to see the toy wear it
	local function findCard(holder: Frame, x: number, y: number, width: number, rank: number, find: Traits.Find?, on: boolean)
		local trait, sized = Traits.get(find and find.trait), Traits.size(find and find.size)
		local color = if trait then rgb(trait.color) elseif sized then rgb(sized.color) else C.edge
		local button, body = Anim.tile({ Name = `Find_{rank}`, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, M.finds), Parent = holder }, { hover = 1.03, press = 0.95 })
		body.BackgroundTransparency = 1
		local block = if compact then 2 else 3
		local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if on then C.text elseif find then color else color:Lerp(C.ink, 0.4),
			color:Lerp(C.ink, if on then 0.5 elseif find then 0.68 else 0.86), if compact then 5 else 9, block)
		if on then
			Theme.glow(panel.root, color, 16, 0.3)
		end
		if not find then
			local empty = Ui.text({ Name = "Empty", Size = UDim2.new(1, 0, 1, -8), FontFace = Theme.Fonts.heading, TextSize = if compact then 20 else 32, TextColor3 = C.edge, Text = "?", ZIndex = 3, Parent = body })
			Theme.outline(empty, nil, 0.08)
			return
		end
		local card = (if trait then "trait_" .. find.trait :: string else "size_" .. find.size :: string)
		local picture = Icons.card(card, M.picture, body) or Icons.new(card, M.picture, body)
		local pad = if compact then 5 else 8
		picture.Position, picture.ZIndex = UDim2.fromOffset(pad, math.floor((M.finds - M.picture) / 2) - (if compact then 2 else 4)), 3
		local left = pad + M.picture + (if compact then 4 else 6)
		local both = trait ~= nil and sized ~= nil
		local top = if compact then 5 else 8
		local names = Ui.text({ Name = "FindName", Position = UDim2.fromOffset(left, top), Size = UDim2.new(1, -left - 5, 0, if compact then 23 else 32), FontFace = Theme.Fonts.button, TextSize = M.name,
			TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color:Lerp(C.text, 0.5), ZIndex = 3, Parent = body,
			Text = string.upper(if both then `{(sized :: any).name} {(trait :: any).name}` elseif trait then trait.name else (sized :: any).name) })
		Ui.make("UITextSizeConstraint", { MaxTextSize = if both then M.name else M.name + (if compact then 1 else 3), MinTextSize = 8, Parent = names })
		Theme.outline(names, nil, 0.1)
		local worth = Ui.text({ Name = "FindValue", Position = UDim2.fromOffset(left, top + (if compact then 22 else 31)), Size = UDim2.new(1, -left - 6, 0, if compact then 15 else 24), TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.gold, Text = `{math.round(find.value * 100) / 100}x`, ZIndex = 3, Parent = body })
		Ui.value(worth, M.value)
		Theme.outline(worth, nil, 0.1)
		if find.count > 1 then
			local times = Ui.text({ Name = "FindCount", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromOffset(pad + 1, picture.Position.Y.Offset + M.picture + 1), Size = UDim2.fromOffset(M.picture - 4, if compact then 13 else 18), TextWrapped = false,
				TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.text, Text = `x{Ui.number(find.count)}`, ZIndex = 4, Parent = body })
			Ui.value(times, if compact then 11 else 16)
			Theme.outline(times, nil, 0.14)
		end
		button.Activated:Connect(function()
			Ui.onPress()
			worn = if on then PLAIN else find.key
			show()
		end)
	end

	-- every trait and size there is, lit when this toy has rolled it
	local function socket(holder: Frame, x: number, y: number, kind: string, info: any, count: number, wear: string?)
		local color = rgb(info.color)
		local button, body = Anim.tile({ Name = `Roll_{kind}_{info.id}`, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(M.socket, M.socket), Parent = holder }, { hover = 1.12, press = 0.9 })
		body.BackgroundTransparency = 1
		BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if count > 0 then color else color:Lerp(C.ink, 0.6), color:Lerp(C.ink, if count > 0 then 0.55 else 0.86), 0, 2)
		local wide = M.socket - 10
		local picture = Icons.new(`{kind}_{info.id}`, wide, body) :: any
		picture.Position, picture.ZIndex = UDim2.new(0.5, -wide / 2, 0.5, -wide / 2), 3
		if count == 0 and (picture:IsA("ImageLabel") or picture:IsA("ViewportFrame")) then
			picture.ImageColor3 = Color3.fromRGB(70, 64, 96)
		end
		Tooltip.attach(button, function()
			return Tips.variant(kind, info.id)
		end)
		button.Activated:Connect(function()
			if wear then
				Ui.onPress()
				worn = wear
				show()
			end
		end)
	end

	local function drawFinds(holder: Frame, width: number, color: Color3, list: { Traits.Find }, on: string, found: boolean)
		local y = BookView.heading(holder, compact, 0, width, "YOUR BEST", color)
		local space = if compact then 4 else 6
		if #list == 0 then
			local panel = BookParts.panel({ Name = "None", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(width, M.finds), Parent = holder }, color:Lerp(C.ink, 0.4), color:Lerp(C.ink, 0.84),
				if compact then 5 else 9, if compact then 2 else 3)
			local art = if compact then 30 else 46
			local star = Icons.new(if found then "luck" else "lock", art, panel.root)
			star.Position, star.ZIndex = UDim2.new(0, if compact then 10 else 18, 0.5, -art / 2 - 3), 3
			Ui.text({ Position = UDim2.fromOffset(art + (if compact then 18 else 34), 0), Size = UDim2.new(1, -art - (if compact then 26 else 50), 1, -8), FontFace = Theme.Fonts.name,
				TextSize = if compact then 12 else 18, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.soft, ZIndex = 3, Parent = panel.root,
				Text = if found then "Only plain ones so far. Win it again for a trait or a size!" else "Win this toy to start collecting its traits and sizes." })
		else
			local each = math.floor((width - space * 2) / 3)
			for i = 1, 3 do
				findCard(holder, (i - 1) * (each + space), y, each, i, list[i], list[i] ~= nil and list[i].key == on)
			end
		end
		y += M.finds + space

		-- the best version with each trait and size, and how many times it came
		local counts: { [string]: number }, wear: { [string]: string } = {}, {}
		for _, find in list do
			for _, id in { find.trait and "trait_" .. find.trait, find.size and "size_" .. find.size } :: { any } do
				if id then
					counts[id] = (counts[id] or 0) + find.count
					wear[id] = wear[id] or find.key
				end
			end
		end
		local all, have = {}, 0
		for _, info in Traits.List do
			-- a season's trait is only listed while it can roll, or once this toy came with it
			if Traits.inSeason(info) or counts["trait_" .. info.id] then
				table.insert(all, { "trait", info })
			end
		end
		for _, info in Traits.Sizes do
			table.insert(all, { "size", info })
		end
		for _ in counts do
			have += 1
		end
		y += BookView.heading(holder, compact, y, width, "TRAITS AND SIZES", color, `{have}/{#all}`)
		local across = (width - M.socket) / (PER_ROW - 1)
		for i, one in all do
			local id = `{one[1]}_{(one[2] :: any).id}`
			socket(holder, math.floor((i - 1) % PER_ROW * across), y + (i - 1) // PER_ROW * (M.socket + M.space), one[1] :: string, one[2], counts[id] or 0, wear[id])
		end
	end

	local heading = if compact then 18 else 26
	local extraTall = heading * 2 + M.finds + (if compact then 4 else 6) + M.socket * 2 + M.space

	local function paint()
		page.draw(function(item)
			local count = won(item.id)
			local trait, sized = Traits.best(last.finds and last.finds[item.id])
			local icons = {}
			if trait then
				table.insert(icons, "trait_" .. trait)
			end
			if sized then
				table.insert(icons, "size_" .. sized)
			end
			return { found = count > 0, fresh = news["toys:" .. item.id], corner = if count > 1 then "x" .. Ui.number(count) else nil, icons = icons }
		end, function(section, found)
			local bonus = Economy.ToyBonus[string.match(section.id, "%a+$") :: string]
			return if found > 0 then `SELL +{percent(bonus * found)}` else nil
		end)
	end

	local function close(): boolean
		if not open then
			return false
		end
		paint() -- it has been looked at, so NEW goes
		open, worn = nil, nil
		if view then
			view.hide()
		end
		return true
	end

	show = function()
		local id = open
		if not id or not last then
			return
		end
		local v: BookView.View
		if view then
			v = view
		else
			v = BookView.beside(root, compact, page, size, {
				step = function(way: number)
					look(order[((table.find(order, open :: string) :: number) - 1 + way) % #order + 1])
				end,
				back = close,
			})
			view = v
		end
		local toy, found, list = toys[id], won(id) > 0, findsOf(id)
		local color = rgb(Rarity.Info[toy.rarity].trim)
		local wearing = if not found then PLAIN else worn or (if list[1] then list[1].key else PLAIN)
		local trait, sized = Traits.parseKey(wearing)
		local grown = Traits.size(sized)
		local tags = { Tag.rarity(toy.rarity) }
		for _, spec in { Tag.trait(trait) or false, Tag.size(sized) or false } :: { any } do
			if spec then
				spec.value = nil
				table.insert(tags, spec)
			end
		end
		local marks = { id, wearing, tostring(found) }
		for _, find in list do
			table.insert(marks, `{find.key}={find.count}`)
		end
		v.show({
			key = `toys:{id}:{found}:{wearing}`,
			stage = { template = ToyPreview.template(id, trait), front = -1, found = found, color = color, dark = BookPage.shadow(color),
				scale = if grown then grown.scale else nil, room = if grown then math.max(1, grown.scale) else nil },
			title = toy.name,
			color = color,
			found = found,
			tags = tags,
			stats = stats(id),
			button = if not found then { text = "SEE ODDS", face = "cyan", icon = "luck", press = on.odds }
				elseif on.traits then { text = "TRY TRAITS", face = "pink", icon = "star", press = function()
					(on.traits :: any)(open)
				end }
				else nil,
			extra = { mark = table.concat(marks, ","), height = extraTall, draw = function(holder, width)
				drawFinds(holder, width, color, list, wearing, found)
			end },
		})
	end

	return {
		root = root,
		draw = function(state, fresh)
			last = state
			news = fresh
			paint()
			show()
		end,
		open = look,
		shut = close,
		arrive = page.arrive,
	}
end

return BookToys
