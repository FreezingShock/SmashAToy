-- The BOOK's CHARMS page: a row for each rarity with its four charms, how many are found and the coins a
-- full row pays. It draws what the server says; claiming is a request, as on the book's other pages.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Charms"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local CharmArt = require(script.Parent.CharmArt)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookCharms = {}

export type Page = {
	root: Frame,
	draw: (state: any, fresh: { [string]: boolean }) -> (),
	spot: (id: string) -> Vector2?, -- where a row's coins are, from the page's corner
}

local LAYOUT = {
	desktop = { bar = 22, count = 24, gap = 5, tag = 15, tagHeight = 26, name = 18, words = 220, slot = 74, value = 30, coin = 30, button = 236, pick = 21 },
	phone = { bar = 12, count = 15, gap = 3, tag = 14, tagHeight = 24, name = 15, words = 204, slot = 46, value = 19, coin = 18, button = 150, pick = 14 },
}

local function tipOf(charm: Charms.Charm, row: Charms.Row, found: boolean): any
	local one = math.round(1 / Economy.Charms.chance)
	return { title = charm.name, kicker = if found then "In your cabinet" else "Not found yet", rarity = charm.rarity, icon = "star",
		text = if found then `Part of {row.name}.` else `Smash {charm.rarity} toys you won. 1 in {one} of their Cores holds a charm you are missing.` }
end

function BookCharms.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, claim: (id: string) -> ()): Page
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local root = Ui.clear({ Name = "CharmPage", Position = position, Size = UDim2.fromOffset(size.X, size.Y), Visible = false, Parent = parent })
	local counted = if compact then 110 else 190
	local edge = if compact then 62 else 0 -- a phone's X reaches down to this line
	local _, fill = Ui.bar(root, UDim2.fromOffset(3, 3), UDim2.fromOffset(size.X - counted - edge - 6, L.bar), "yellow")
	local count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -edge, 0, 0), Size = UDim2.fromOffset(counted - 8, L.bar + 6),
		TextSize = L.count, TextWrapped = false, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right, Text = "", Parent = root })
	local top = L.bar + (if compact then 9 else 14)
	local height = math.floor((size.Y - top - L.gap * (#Charms.Rows - 1)) / #Charms.Rows)
	local rows: { { root: Frame, changed: (...any) -> boolean } } = {}
	for i in Charms.Rows do
		rows[i] = { root = Ui.clear({ Name = "CharmRow_" .. Charms.Rows[i].rarity, Position = UDim2.fromOffset(0, top + (i - 1) * (height + L.gap)),
			Size = UDim2.fromOffset(size.X, height), Parent = root }), changed = Panels.changes() }
	end

	local function drawRow(state: any, haves: { [string]: boolean }, index: number, fresh: { [string]: boolean })
		local row, place = Charms.Rows[index], rows[index]
		local id = `charms:{row.rarity}:full`
		local claimed = state.claimed[id] == true
		local marks = {}
		for j, charm in row.charms do
			marks[j] = (if haves[charm.id] then "1" else "0") .. (if fresh["charms:" .. charm.id] then "n" else "")
		end
		-- only a row that changed is built again, so a press on CLAIM is never lost
		if not place.changed("row", claimed, table.concat(marks, ",")) then
			return
		end
		Panels.clear(place.root)
		local trim = Rarity.Info[row.rarity].trim
		local color = Color3.fromRGB(trim[1], trim[2], trim[3])
		local card = Ui.card({ Name = "Card", Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), BackgroundColor3 = C.dark, Parent = place.root }, color)
		local tall = height - 6
		local left = if compact then 8 else 14
		local tag = Tag.new(card, Tag.rarity(row.rarity), L.tag, L.tagHeight)
		local name = Ui.text({ Name = "RowName", TextSize = L.name, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = row.name, Parent = card })
		if compact then -- side by side: the row is too low for two lines
			tag.AnchorPoint, tag.Position = Vector2.new(0, 0.5), UDim2.new(0, left, 0.5, 0)
			name.Position, name.Size = UDim2.fromOffset(left + 100, 0), UDim2.new(0, L.words - 102, 1, 0)
		else
			local first = math.floor((tall - L.tagHeight - L.name - 2) / 2)
			tag.Position = UDim2.fromOffset(left, first)
			name.Position, name.Size = UDim2.fromOffset(left + 2, first + L.tagHeight), UDim2.fromOffset(L.words, L.name + 4)
		end

		local have = 0
		for j, charm in row.charms do
			local found = haves[charm.id] == true
			have += if found then 1 else 0
			local inset = if compact then 1 else 4
			local button, slot = Anim.tile({ Name = "Charm_" .. charm.id, Position = UDim2.fromOffset(left + L.words + (j - 1) * (L.slot + (if compact then 5 else 10)), inset),
				Size = UDim2.fromOffset(L.slot, tall - inset * 2), ZIndex = 2, Parent = card }, { hover = 1.08, press = 0.94 })
			slot.BackgroundTransparency = 0
			slot.BackgroundColor3 = if found then color:Lerp(C.card, 0.68) else C.well
			Ui.round(if compact then 4 else 7, slot)
			local picture = CharmArt.picture(slot, charm.id, tall - inset * 2 - (if compact then 2 else 5), not found)
			picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 2
			if not found then
				local mark = Ui.text({ Name = "Unknown", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.heading, TextSize = math.floor(tall * 0.42),
					TextColor3 = C.soft, Text = "?", ZIndex = 4, Parent = slot })
				Theme.outline(mark, nil, 0.1)
			elseif fresh["charms:" .. charm.id] then
				local new = Tag.new(slot, { tag = "new", text = "New", sparkle = false }, if compact then 7 else 10, if compact then 12 else 17)
				new.AnchorPoint, new.Position, new.ZIndex = Vector2.new(1, 0), UDim2.new(1, 4, 0, -4), 5
				Anim.stamp(new, 2.4, 16, 0.25)
			end
			Tooltip.attach(button, function()
				return tipOf(charm, row, found)
			end, { tap = true })
		end

		local done = have == #row.charms
		local after = left + L.words + #row.charms * (L.slot + (if compact then 5 else 10))
		local number = Ui.text({ Name = "Have", Position = UDim2.fromOffset(after, 0), Size = UDim2.new(1, -after - L.button - left, 1, 0), TextWrapped = false,
			TextColor3 = if done then C.green else C.soft, Text = `{have}/{#row.charms}`, Parent = card })
		Ui.value(number, L.value)
		local coins = Ui.number(Economy.Charms.coins[row.rarity])
		if done and not claimed then
			local button = Ui.button({ parent = card, face = "lime", text = "CLAIM " .. coins, icon = "coin", glow = true, size = UDim2.fromOffset(L.button, tall - (if compact then 4 else 10)),
				anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -(if compact then 4 else 8), 0.5, 0), textSize = L.pick }, function()
				claim(id)
			end)
			button.root.Name = "Reward_" .. id
		else
			local icon = Icons.new(if claimed then "check" else "coin", L.coin, card)
			icon.AnchorPoint, icon.Position = Vector2.new(0, 0.5), UDim2.new(1, -L.button + 14, 0.5, 0)
			local pay = Ui.text({ Name = "Pays", Position = UDim2.new(1, -L.button + 14 + L.coin + 6, 0, 0), Size = UDim2.new(0, L.button - L.coin - 24, 1, 0), TextWrapped = false,
				TextColor3 = if claimed then C.green else C.gold, TextXAlignment = Enum.TextXAlignment.Left, Text = if claimed then "CLAIMED" else coins, Parent = card })
			Ui.value(pay, L.value)
		end
	end

	return {
		root = root,
		draw = function(state: any, fresh: { [string]: boolean })
			local haves = state.charms or {}
			local found = Charms.count(haves)
			count.Text = `{found} of {Charms.Total} found`
			fill(found / Charms.Total, if found == Charms.Total then "lime" else nil)
			for i in Charms.Rows do
				drawRow(state, haves, i, fresh)
			end
		end,
		spot = function(id: string): Vector2?
			for i, row in Charms.Rows do
				if id == "charms:" .. row.rarity then
					return Vector2.new(size.X - L.button / 2, top + (i - 0.5) * (height + L.gap))
				end
			end
			return nil
		end,
	}
end

return BookCharms
