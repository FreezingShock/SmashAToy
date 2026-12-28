-- The BOOK's CHARMS page: a section for each rarity's row of four figures, each card with the power it gives,
-- and what opens when one is pressed: the figure turning, its numbers, and the row it belongs to, which
-- doubles its powers and pays once when it is full. It only draws what the server says.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Charms"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local BookDeck = require(script.Parent.BookDeck)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookView = require(script.Parent.BookView)
local CharmArt = require(script.Parent.CharmArt)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookCharms = {}

local ODDS = math.round(1 / Economy.Charms.chance)

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function haves(state: any): { [string]: boolean }
	return state.charms or {}
end

-- `claim` asks the server for a full row's coins
function BookCharms.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, claim: (id: string) -> ()): BookDeck.Page
	local sections: { BookPage.Section } = {}
	for i, row in Charms.Rows do
		local items = {}
		for j, charm in row.charms do
			items[j] = { id = charm.id, name = charm.name }
		end
		sections[i] = { id = "charms:" .. row.rarity, title = row.name, color = colorOf(row.rarity), icon = `shard_{string.lower(row.rarity)}`, items = items }
	end
	local M = if compact
		then { slot = 66, picture = 46, power = 14, bonus = 38, icon = 24, space = 4, text = 13 }
		else { slot = 116, picture = 80, power = 21, bonus = 54, icon = 38, space = 7, text = 18 }

	local page: BookDeck.Page

	-- the row's four figures side by side, and what filling it does
	local function drawRow(holder: Frame, width: number, state: any, charm: Charms.Charm)
		local row, have = Charms.row(charm.rarity) :: Charms.Row, haves(state)
		local color = colorOf(row.rarity)
		local found, full = Charms.count(have, row.rarity), Charms.full(have, row.rarity)
		local y = BookView.heading(holder, compact, 0, width, string.upper(row.name), color, `{found}/{#row.charms}`)
		local each = math.floor((width - M.space * 3) / 4)
		local block = if compact then 2 else 3
		for i, other in row.charms do
			local mine, on = have[other.id] == true, other.id == charm.id
			local button, body = Anim.tile({ Name = "Row_" .. other.id, Position = UDim2.fromOffset((i - 1) * (each + M.space), y), Size = UDim2.fromOffset(each, M.slot), Parent = holder }, { hover = 1.04, press = 0.95 })
			body.BackgroundTransparency = 1
			local border, face = BookPage.shades(color, mine)
			local lip = M.power + (if compact then 3 else 8)
			local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if on then C.text else border, face, lip, block)
			if on then
				Theme.glow(panel.root, color, 14, 0.35)
			end
			local picture = CharmArt.picture(body, other.id, M.picture)
			picture.ImageColor3 = if mine then Color3.new(1, 1, 1) else BookPage.shadow(color)
			picture.Position, picture.ZIndex = UDim2.new(0.5, -M.picture / 2, 0, block * 2), 3
			local power = Charms.Powers[other.perk]
			local line = Ui.clear({ Name = "Power", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -block * 2), Size = UDim2.new(1, 0, 0, lip), ZIndex = 4, Parent = body })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = line })
			Icons.new(power.icon, M.power, line).ZIndex = 4
			local words = Ui.text({ Name = "Amount", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, LayoutOrder = 2, ZIndex = 4, Parent = line,
				TextColor3 = if mine then C.green else color:Lerp(C.text, 0.5), Text = Charms.says(other.perk, if mine then Charms.gives(have, other) else other.amount) })
			Ui.value(words, M.power)
			button.Activated:Connect(function()
				Ui.onPress()
				page.open(other.id)
			end)
		end
		y += M.slot + M.space

		-- the bar under them: what a full row gives
		local gold = Theme.Faces.yellow[1]
		local bonus = BookParts.panel({ Name = "FullRow", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(width, M.bonus), Parent = holder }, if full then gold else gold:Lerp(C.ink, 0.45),
			gold:Lerp(C.ink, if full then 0.6 else 0.84), if compact then 4 else 7, block).root
		local star = Icons.new("double", M.icon, bonus) :: any
		star.Position, star.ZIndex = UDim2.new(0, if compact then 7 else 12, 0.5, -M.icon / 2 - 2), 3
		local id = `charms:{row.rarity}:full`
		local ready = full and not state.claimed[id]
		local right = if compact then 108 else 172
		local left = M.icon + (if compact then 14 else 24)
		local words = Ui.text({ Name = "Doubles", Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - right, 1, -(if compact then 4 else 8)), FontFace = Theme.Fonts.button, TextSize = M.text, TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if full then C.gold else C.cream, ZIndex = 3, Parent = bonus,
			Text = if full then "ROW COMPLETE: POWERS DOUBLED" else `FIND {#row.charms - found} MORE TO DOUBLE THESE POWERS` })
		Ui.make("UITextSizeConstraint", { MaxTextSize = M.text, MinTextSize = 8, Parent = words })
		Theme.outline(words, nil, 0.1)
		local coins = Ui.coinText(Economy.Charms.coins[row.rarity])
		if ready then
			local button = Ui.button({ parent = bonus, face = "lime", text = "CLAIM " .. coins, icon = "coin", glow = true, size = UDim2.fromOffset(right - 12, M.bonus - (if compact then 16 else 20)),
				anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -(if compact then 6 else 12), 0.5, -2), textSize = if compact then 13 else 20 }, function()
				claim(id)
			end)
			button.root.Name, button.root.ZIndex = "Reward_" .. id, 4
		else
			local pay = Ui.clear({ Name = "Pays", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(if compact then 8 else 14), 0, 0), Size = UDim2.new(0, right, 1, -(if compact then 4 else 8)), ZIndex = 3, Parent = bonus })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pay })
			Icons.new(if full then "check" else "coin", M.icon - (if compact then 8 else 14), pay).ZIndex = 3
			local number = Ui.text({ Name = "Coins", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, LayoutOrder = 2, ZIndex = 3, Parent = pay,
				TextColor3 = if full then C.green else C.gold, Text = coins })
			Ui.value(number, if compact then 17 else 26)
		end
	end
	local tall = (if compact then 18 else 26) + M.slot + M.space + M.bonus

	page = BookDeck.new(parent, compact, position, size, "CharmPage", {
		kind = "charms",
		noun = "CHARMS",
		sections = sections,
		columns = { 4, 4 },
		lines = 2,
		art = function(holder, item, wide)
			return CharmArt.picture(holder, item.id, wide)
		end,
		status = function(state, item)
			local charm = Charms.get(item.id) :: Charms.Charm
			local have = haves(state)
			local power, found = Charms.Powers[charm.perk], have[charm.id] == true
			return { found = found, lines = {
				{ icon = power.icon, text = Charms.says(charm.perk, if found then Charms.gives(have, charm) else charm.amount), color = if found then C.green else C.soft },
				{ text = power.label, color = if found then Theme.Faces[power.hue][1]:Lerp(C.text, 0.45) else C.muted },
			} }
		end,
		waiting = function(state, section)
			local rarity = string.match(section.id, "%a+$") :: string
			return if Charms.full(haves(state), rarity) and not state.claimed[section.id .. ":full"] then Economy.Charms.coins[rarity] else nil
		end,
		claim = function(section)
			claim(section.id .. ":full")
		end,
		tip = function(state, item)
			local charm = Charms.get(item.id) :: Charms.Charm
			local found, power = haves(state)[charm.id] == true, Charms.Powers[charm.perk]
			return { title = charm.name, kicker = if found then "In your cabinet" else "Not found yet", rarity = charm.rarity, icon = power.icon, color = colorOf(charm.rarity),
				text = if found then charm.line else `Smash {charm.rarity} toys you won. 1 in {ODDS} of their Cores holds a charm you are missing.`,
				rows = { { icon = power.icon, name = power.label, value = Charms.says(charm.perk, if found then Charms.gives(haves(state), charm) else charm.amount) } } }
		end,
		view = function(state, item)
			local charm = Charms.get(item.id) :: Charms.Charm
			local have = haves(state)
			local found, full = have[charm.id] == true, Charms.full(have, charm.rarity)
			local power, color = Charms.Powers[charm.perk], colorOf(charm.rarity)
			local marks = { charm.id, tostring(state.claimed[`charms:{charm.rarity}:full`]) }
			for _, other in (Charms.row(charm.rarity) :: Charms.Row).charms do
				table.insert(marks, tostring(have[other.id]))
			end
			return {
				key = `charms:{charm.id}:{found}`,
				stage = { template = CharmArt.template(charm.id), front = -1, found = found, color = color, dark = BookPage.shadow(color) },
				title = charm.name, color = color, found = found, tags = { Tag.rarity(charm.rarity) },
				line = if found then charm.line else `Smash {charm.rarity} toys you won. It hides in their Cores.`,
				stats = {
					{ label = power.label, value = Charms.says(charm.perk, if full then Charms.gives(have, charm) else charm.amount), icon = power.icon, hue = power.hue },
					{ label = "With a full row", value = Charms.says(charm.perk, charm.amount * Charms.Full), icon = "double", hue = "lime" },
					{ label = "Finding it pays", value = Ui.coinText(Economy.Charms.find[charm.rarity]), icon = "coin", hue = "yellow" },
					{ label = "Core it hides in", value = charm.rarity, icon = "core", hue = "violet" },
					{ label = "Core odds", value = `1 in {ODDS}`, icon = "luck", hue = "cyan" },
					{ label = "Full row pays", value = Ui.coinText(Economy.Charms.coins[charm.rarity]), icon = "coin_bag", hue = "orange" },
				},
				extra = { mark = table.concat(marks, ","), height = tall, draw = function(holder, width)
					drawRow(holder, width, state, charm)
				end },
			}
		end,
	})
	return page
end

return BookCharms
