-- The BOOK's TRAITS page: every trait from the usual to the cosmic, and the sizes, each with its odds and worth,
-- and what opens when one is pressed: one of the player's toys wearing it, a row of others to try it on, and
-- its numbers. One counts as found once any toy was won with it (`state.finds`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Breaking = require(Shared:WaitForChild("Breaking"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local BookDeck = require(script.Parent.BookDeck)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookView = require(script.Parent.BookView)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookTraits = {}

-- the traits in groups of five, the most common first
local GROUPS = { { "Everyday", "orange", "trait_wooden" }, { "Unusual", "lime", "trait_electric" }, { "Precious", "cyan", "trait_diamond" }, { "Cosmic", "violet", "trait_galaxy" } }
local EACH = 5

export type Group = { id: string, title: string, color: Color3, icon: string, traits: { any } }

-- the traits that can be rolled now, in their groups; the ODDS window has the same ones
function BookTraits.groups(): { Group }
	local out: { Group } = {}
	-- the season's own first, while it is on
	local seasonal = {}
	for _, info in Traits.List do
		if info.season and Traits.inSeason(info) then
			table.insert(seasonal, info)
		end
	end
	if #seasonal > 0 then
		table.insert(out, { id = "winter", title = "Winter", color = Theme.Faces.cyan[1], icon = "trait_snowcapped", traits = seasonal })
	end
	for i, group in GROUPS do
		local traits = {}
		-- the last group takes what is left over
		for at = (i - 1) * EACH + 1, if i == #GROUPS then #Traits.Always else math.min(i * EACH, #Traits.Always) do
			table.insert(traits, Traits.Always[at])
		end
		table.insert(out, { id = string.lower(group[1]), title = group[1], color = Theme.Faces[group[2]][1], icon = group[3], traits = traits })
	end
	return out
end

-- `toys` is every toy, the most common first; `tried` names the one they were last asked to be tried on
function BookTraits.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, toys: { any }, tried: () -> string?, odds: () -> ()): BookDeck.Page
	local about: { [string]: { kind: string, info: any } } = {}
	local byId: { [string]: any } = {}
	for _, toy in toys do
		byId[toy.id] = toy
	end
	local function item(kind: string, info: any): BookPage.Item
		local id = `{kind}_{info.id}`
		about[id] = { kind = kind, info = info }
		return { id = id, name = info.name, color = Color3.fromRGB(info.color[1], info.color[2], info.color[3]) }
	end
	local sections: { BookPage.Section } = {}
	for i, group in BookTraits.groups() do
		local items = {}
		for n, info in group.traits do
			items[n] = item("trait", info)
		end
		sections[i] = { id = group.id, title = group.title, color = group.color, icon = group.icon, items = items }
	end
	local sizes = {}
	for i, info in Traits.Sizes do
		sizes[i] = item("size", info)
	end
	table.insert(sections, { id = "sizes", title = "Sizes", color = Theme.Faces.yellow[1], icon = "size_huge", items = sizes })
	local biggest = 1
	for _, info in Traits.Sizes do
		biggest = math.max(biggest, info.scale)
	end

	local M = if compact then { toy = 58, across = 6, rows = 1, count = 11 } else { toy = 73, across = 6, rows = 2, count = 16 }
	local model: string? = nil -- the toy picked to wear them
	local asked: string? = nil

	-- how many of a toy were won with it; of all toys without one
	local function wins(state: any, id: string, toy: string?): number
		local one, total = about[id], 0
		for other, finds in state.finds or {} do
			if not toy or other == toy then
				for key, count in finds do
					local trait, sized = Traits.parseKey(key)
					total += if (if one.kind == "trait" then trait else sized) == one.info.id then count else 0
				end
			end
		end
		return total
	end
	-- the toys to try it on: those won with it, then the rarest the player has, then the first of the book
	local function models(state: any, id: string): { any }
		local list = {}
		for i, toy in toys do
			local with = wins(state, id, toy.id)
			local score = (if with > 0 then 2000 else 0) + (if (state.won[toy.id] or 0) > 0 then 1000 + (table.find(Rarity.All, toy.rarity) :: number) * 10 else 0)
			table.insert(list, { toy = toy, with = with, score = score, at = i })
		end
		table.sort(list, function(a, b)
			return if a.score == b.score then a.at < b.at else a.score > b.score
		end)
		return list
	end

	local function drawModels(holder: Frame, width: number, list: { any }, on: string, color: Color3, id: string, total: number, again: () -> ())
		local one = about[id]
		local y = BookView.heading(holder, compact, 0, width, "TRY IT ON", color, if total > 0 then `WON {Ui.number(total)}` else nil)
		local step = (width - M.toy) / (M.across - 1)
		local block = if compact then 2 else 3
		for i = 1, math.min(M.across * M.rows, #list) do
			local toy = list[i].toy
			local button, body = Anim.tile({ Name = "Try_" .. toy.id, Position = UDim2.fromOffset(math.floor((i - 1) % M.across * step), y + (i - 1) // M.across * (M.toy + 7)), Size = UDim2.fromOffset(M.toy, M.toy), Parent = holder }, { hover = 1.06, press = 0.93 })
			body.BackgroundTransparency = 1
			local rarity = Rarity.Info[toy.rarity].trim
			local border, face = BookPage.shades(Color3.fromRGB(rarity[1], rarity[2], rarity[3]), true)
			local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if toy.id == on then C.text else border, face, 0, block)
			if toy.id == on then
				Theme.glow(panel.root, color, 14, 0.35)
			end
			local wide = M.toy - block * 4 - 4
			local picture = ToyPreview.new(toy.id, body, if one.kind == "trait" then one.info.id else nil)
			picture.Size, picture.Position, picture.ZIndex = UDim2.fromOffset(wide, wide), UDim2.new(0.5, -wide / 2, 0.5, -wide / 2), 3
			if list[i].with > 0 then
				local mark = Ui.text({ Name = "With", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -block * 2 - 2, 1, -block * 2), Size = UDim2.fromOffset(M.toy / 2, M.count + 2), TextWrapped = false,
					TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.green, Text = "x" .. Ui.number(list[i].with), ZIndex = 5, Parent = body })
				Ui.value(mark, M.count)
				Theme.outline(mark, nil, 0.1)
			end
			button.Activated:Connect(function()
				Ui.onPress()
				model = toy.id
				again()
			end)
		end
	end
	local tall = (if compact then 18 else 26) + M.rows * (M.toy + 7) - 7

	return BookDeck.new(parent, compact, position, size, "TraitPage", {
		kind = "traits",
		noun = "TRAITS",
		sections = sections,
		columns = { 5, 5 },
		lines = 2,
		art = function(holder, one, wide)
			return Icons.card(one.id, wide, holder) or Icons.new(one.id, wide, holder)
		end,
		status = function(state, one)
			local info, count = about[one.id].info, wins(state, one.id)
			return { found = count > 0, corner = if count > 1 then "x" .. Ui.number(count) else nil, lines = {
				{ icon = "luck", text = Pool.oneIn(1 / info.oneIn), color = if count > 0 then C.green else C.soft },
				{ icon = "coin", text = `x{info.value}`, color = if count > 0 then C.gold else C.soft },
			} }
		end,
		tip = function(_, one)
			return Tips.variant(about[one.id].kind, about[one.id].info.id) :: any
		end,
		view = function(state, one, _, again)
			local info, sized = about[one.id].info, about[one.id].kind == "size"
			local color, count = one.color :: Color3, wins(state, one.id)
			local list = models(state, one.id)
			if asked ~= tried() then
				asked = tried()
				model = asked
			end
			local toy = if model and byId[model] then byId[model] else list[1].toy
			local tier = table.find(Rarity.All, toy.rarity) :: number
			local numbers = (if sized then Economy.Sizes else Economy.Traits)[info.id]
			local change = math.round((numbers.health - 1) * 100)
			local spec = (if sized then Tag.size(info.id) else Tag.trait(info.id)) :: any
			spec.value = nil
			local shown = { toy = toy, with = wins(state, one.id, toy.id) }
			local marks = { one.id, toy.id }
			-- the picked toy is always in the row
			local row = {}
			for i = 1, math.min(#list, M.across * M.rows) do
				row[i] = list[i]
			end
			local there = false
			for _, entry in row do
				there = there or entry.toy == toy
			end
			if not there then
				row[#row] = shown
			end
			for _, entry in row do
				table.insert(marks, `{entry.toy.id}{entry.with}`)
			end
			return {
				key = `traits:{one.id}:{toy.id}`,
				stage = { template = ToyPreview.template(toy.id, if sized then nil else info.id), front = -1, found = true, color = color,
					scale = if sized then info.scale else nil, room = if sized then biggest * 0.82 else nil },
				title = `{info.name} {toy.name}`, color = color, found = true, tags = { spec, Tag.rarity(toy.rarity) },
				line = if count == 0 then "No toy of yours has rolled it yet." else nil,
				stats = {
					{ label = "Chance", value = Pool.oneIn(1 / info.oneIn), icon = "luck", hue = "lime" },
					{ label = "Sells for", value = `x{info.value}`, icon = "coin", hue = "yellow" },
					{ label = "This toy pays", value = Ui.coinText(math.floor(Economy.toy(tier).value * Economy.Worth * info.value)), icon = "coin_bag", hue = "orange" },
					{ label = "Tougher", value = if change == 0 then "Same" else `{if change > 0 then "+" else ""}{change}%`, icon = "heart", hue = "red" },
					if sized then { label = "Size", value = `x{info.scale}`, icon = "expand", hue = "cyan" }
						else { label = "Toughness", value = Ui.number(Breaking.power(toy, tier, info.id)), icon = "power", hue = "cyan" },
					if sized then { label = "Bag space", value = if info.id == "colossal" then `x{Economy.ColossalBulk}` else "Normal", icon = "bag", hue = "violet" }
						else { label = "Stacks with", value = "A size", icon = "plus", hue = "violet" },
				},
				button = { text = "SEE ODDS", face = "cyan", icon = "luck", press = odds },
				extra = { mark = table.concat(marks, ","), height = tall, draw = function(holder, width)
					drawModels(holder, width, row, toy.id, color, one.id, count, again)
				end },
			}
		end,
	})
end

return BookTraits
