-- The collection book's window: the tabs, and a page for each: BookToys, BookTools, BookMachines, BookCharms
-- and BookTraits. This file turns the pages, keeps what is new since the last look and flies the coins.
-- It only draws what the server says the player has; claiming is a request.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CardPicture = require(Shared:WaitForChild("CardPicture"))
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog"))
local Codex = require(Shared:WaitForChild("Codex"))
local Economy = require(Shared:WaitForChild("Economy"))
local MemorySwitches = require(Shared:WaitForChild("MemorySwitches"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local BookCharms = require(script.Parent.BookCharms)
local BookDeck = require(script.Parent.BookDeck)
local BookMachines = require(script.Parent.BookMachines)
local BookModels = require(script.Parent.BookModels)
local BookTools = require(script.Parent.BookTools)
local BookToys = require(script.Parent.BookToys)
local BookTraits = require(script.Parent.BookTraits)
local CharmArt = require(script.Parent.CharmArt)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Book = {}

local toys: { [string]: any } = {}
local toyList: { any } = {}
for _, module in Shared:WaitForChild("Toys"):GetChildren() do
	local ok, toy = pcall(require, module)
	if ok and Rarity.Info[toy.rarity] then
		toys[toy.id] = toy
		table.insert(toyList, toy)
	end
end
table.sort(toyList, function(a, b)
	local first, second = table.find(Rarity.All, a.rarity) :: number, table.find(Rarity.All, b.rarity) :: number
	return if first == second then a.id < b.id else first < second
end)
local sets = Codex.build(Economy, toyList, Tools.List, Catalog.List)

local TABS = { { "toys", "TOYS", "violet", "toys" }, { "tools", "TOOLS", "orange", "hammer" }, { "machines", "MACHINES", "cyan", "machine" }, { "charms", "CHARMS", "yellow", "star" } }

-- What the book has shown the player as found, so a new find can be celebrated the next time they
-- look. Kept for this visit only: the first state seen is what they already had.
local known: { [string]: boolean }? = nil

local function finds(state: any): { string }
	local out = {}
	for _, group in sets do
		for _, entry in group.entries do
			if Codex.has(state, group.category, entry.id) then
				table.insert(out, `{group.category}:{entry.id}`)
			end
		end
	end
	return out
end

local function remember(state: any)
	if not known then
		local first: { [string]: boolean } = {}
		for _, key in finds(state) do
			first[key] = true
		end
		known = first
	end
end

-- rewards waiting to be collected, for the side button's badge
function Book.waiting(state: any): number
	remember(state)
	return Codex.waiting(state, sets)
end

-- Makes the 3D previews ahead of time: toys from the first machine up, the charms, then the tools. A machine
-- is hundreds of blocks, so those are made when their page scrolls to them.
-- With MemorySwitches.MemBook on, none are made ahead.
function Book.warm()
	if MemorySwitches.on("MemBook") then
		return -- each is made as its card scrolls near, and dropped with the window
	end
	for _, toy in toyList do
		ToyPreview.warm(toy.id)
	end
	CharmArt.warm()
	BookModels.warm()
end

-- panel -------------------------------------------------------------------------

-- where everything goes, for the desktop window and for the short one on phones
local LAYOUT = {
	desktop = { width = 1120, height = 620, pad = 28, top = 96 },
	phone = { width = 804, height = 350, pad = 16, top = 60 },
}

-- the tabs the window has now: the traits page is only there once its cards are uploaded
local function shownTabs(): { { string } }
	local shown = table.clone(TABS)
	for _, trait in Traits.List do
		if CardPicture.ready("trait_" .. trait.id) then
			table.insert(shown, { "traits", "TRAITS", "pink", "star" })
			break
		end
	end
	return shown
end

function Book.tabs(): { string }
	local ids = {}
	for _, entry in shownTabs() do
		table.insert(ids, entry[1])
	end
	return ids
end

-- `start` is the tab to open on
function Book.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?, show: string?): Panels.Panel
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local window, header = Panels.frame(parent, compact, Theme.Faces.violet[1], "BOOK")
	if MemorySwitches.on("MemBook") then
		-- what the book makes for its cards goes when the window does
		local drops = { ToyPreview.hold(), CharmArt.hold(), BookModels.hold() }
		window.Destroying:Connect(function()
			for _, drop in drops do
				drop()
			end
		end)
	end
	local coins = Panels.closeAndCoins(header, compact, actions.close)
	-- over the flying coins (ZIndex 30), so they slip in behind the balance and never cover it
	header.ZIndex = 31
	local bodyHeight = L.height - L.top - (if compact then 8 else 16)

	local tab = "toys"
	local last: any = nil
	local draw: (any) -> ()
	local changed = Panels.changes()
	local turned = "" -- the page on screen
	-- found since the last visit, and rewards this window has already seen paid
	local fresh: { [string]: boolean } = {}
	local paid: { [string]: boolean }? = nil

	local shown = shownTabs()
	if start and table.find(Book.tabs(), start) then
		tab = start
	end
	local pages: { [string]: BookDeck.Page } = {}
	local four, five = #shown > 3, #shown > 4
	local tabs = {} :: { [string]: { button: Ui.Button, face: string, badge: ((string?) -> ())? } }
	for i, entry in shown do
		-- narrow enough that a coin count in the billions still shows whole beside them
		local width = if five then (if compact then 73 else 97) elseif four then (if compact then 80 else 104) else (if compact then 108 else 150)
		local button = Ui.button({ parent = header, face = entry[3], text = entry[2], glow = false, sound = "tab",
			icon = if compact or four then nil else entry[4],
			size = UDim2.fromOffset(width, if compact then 40 else 54),
			position = UDim2.fromOffset((if compact then 108 else 200) + (i - 1) * (width + (if compact or five then 5 else 8)), 2),
			textSize = if five then (if compact then 15 else 20) elseif compact then 16 else 21 }, function()
			if tab == entry[1] then
				pages[tab].shut() -- pressed again: back to all of them
			end
			tab = entry[1]
			draw(last)
		end)
		tabs[entry[1]] = { button = button, face = entry[3] }
	end

	local corner, area = UDim2.fromOffset(L.pad, L.top), Vector2.new(L.width - L.pad * 2, bodyHeight)
	local function claim(id: string)
		actions.send("claim", id)
	end
	local function odds()
		actions.open("machine")
	end
	-- the rewards of a page that is one set
	local function claims(category: string): BookDeck.Claims
		local function ready(state: any): { Codex.Milestone }
			local out = {}
			for _, group in sets do
				for _, milestone in group.milestones do
					if group.category == category and Codex.ready(state, group, milestone) then
						table.insert(out, milestone)
					end
				end
			end
			return out
		end
		return {
			waiting = function(state)
				local coins = 0
				for _, milestone in ready(state) do
					coins += milestone.coins
				end
				return if coins > 0 then coins else nil
			end,
			claim = function()
				for _, milestone in ready(last) do
					claim(milestone.id)
				end
			end,
		}
	end
	-- each page is built the first time it is turned to
	local tried: string? = nil -- the toy TRY TRAITS was pressed on
	local build: { [string]: () -> BookDeck.Page } = {
		charms = function()
			return BookCharms.new(window, compact, corner, area, claim)
		end,
		machines = function()
			return BookMachines.new(window, compact, corner, area, claims("machines"), toyList, odds)
		end,
		tools = function()
			return BookTools.new(window, compact, corner, area, claims("tools"), function(id: string)
				actions.open("upgrades", { tab = "tools", item = id })
			end)
		end,
		traits = function()
			return BookTraits.new(window, compact, corner, area, toyList, function(): string?
				return tried
			end, odds)
		end,
		toys = function()
			return BookToys.new(window, compact, corner, area, toys, sets, {
				odds = odds,
				traits = if tabs.traits then function(id: string)
					tried, tab = id, "traits"
					draw(last)
				end else nil,
				looked = function(id: string)
					fresh["toys:" .. id] = nil
				end,
			})
		end,
	}
	if show and toys[show] then
		tab = "toys"
	end

	-- coins hop from a reward to the wallet when the server has paid it
	local function burst(from: Vector2)
		if Anim.reduced() then
			return
		end
		-- inside the balance's pill however short the number is
		local to = Vector2.new(L.width - L.pad - (if compact then 50 else 58) - 18 - 50, if compact then 34 else 52)
		local size = if compact then 24 else 36
		for i = 1, 9 do
			local coin = Icons.new("coin", size, window)
			coin.Name = "Flying"
			coin.AnchorPoint = Vector2.new(0.5, 0.5)
			coin.ZIndex = 30
			coin.Position = UDim2.fromOffset(from.X, from.Y)
			local out = from + Vector2.new(math.cos(i * 0.7) * 60, math.sin(i * 0.7) * 36 - 20)
			Anim.tween(coin, 0.22, { Position = UDim2.fromOffset(out.X, out.Y) })
			task.delay(0.22 + i * 0.03, function()
				if coin.Parent then
					Anim.tween(coin, 0.4, { Position = UDim2.fromOffset(to.X, to.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end)
			task.delay(0.66 + i * 0.03, function()
				coin:Destroy()
			end)
		end
	end

	-- coins for anything paid since the last draw
	local function celebrate(state: any)
		local first = paid == nil
		local seen: { [string]: boolean } = paid or {}
		paid = seen
		for _, group in sets do
			for _, milestone in group.milestones do
				if state.claimed[milestone.id] and not seen[milestone.id] then
					seen[milestone.id] = true
					if not first and tab == group.category then
						burst(Vector2.new(L.width / 2, L.top + bodyHeight / 2))
					end
				end
			end
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		for name, entry in tabs do
			entry.button.setFace(if name == tab then entry.face else "grey")
		end

		remember(state)
		for _, key in finds(state) do
			local have = known :: { [string]: boolean }
			if not have[key] then
				have[key], fresh[key] = true, true
			end
		end

		-- a tab with a reward waiting on it wears their number
		local waiting: { [string]: number } = {}
		for _, group in sets do
			for _, milestone in group.milestones do
				if Codex.ready(state, group, milestone) then
					waiting[group.category] = (waiting[group.category] or 0) + 1
				end
			end
		end
		for name, entry in tabs do
			local count = waiting[name]
			if changed("badge " .. name, count) then
				entry.badge = entry.badge or if count then Ui.badge(entry.button.root, if compact then 18 else 26) else nil
				if entry.badge then
					entry.badge(if count then tostring(count) else nil)
				end
			end
		end

		if turned ~= tab then
			-- turned away: what was new on the last page has been seen
			for key in fresh do
				if string.sub(key, 1, #turned + 1) == turned .. ":" then
					fresh[key] = nil
				end
			end
			local before = pages[turned]
			if before then
				before.draw(state, fresh)
			end
			pages[tab] = pages[tab] or build[tab]()
			for name, page in pages do
				page.root.Visible = name == tab
			end
		end
		local page = pages[tab]
		page.draw(state, fresh)
		if tab == "toys" and show and toys[show] then -- opened from the collection shelves: that toy's own page
			page.open(show)
			show = nil
		elseif turned ~= tab then
			page.arrive()
		end
		turned = tab
		celebrate(state)
	end

	return { name = "book", root = window, draw = draw }
end

return Book
