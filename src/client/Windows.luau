-- The windows: what builds each one, and the side button that opens it. A new window is a new row here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Supplies = require(Shared:WaitForChild("Supplies"))
local ArcadeStages = require(Shared:WaitForChild("ArcadeStages"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Workers = require(Shared:WaitForChild("Workers"))

local AwayWindow = require(script.Parent.AwayWindow)
local Book = require(script.Parent.Book)
local Changelog = require(script.Parent.Changelog)
local ClawMenu = require(script.Parent.ClawMenu)
local Controls = require(script.Parent.Controls)
local ChuteMenu = require(script.Parent.ChuteMenu)
local ClawPath = require(script.Parent.ClawPath)
local CannonMenu = require(script.Parent.CannonMenu)
local DailyWindow = require(script.Parent.DailyWindow)
local DropMenu = require(script.Parent.DropMenu)
local Inventory = require(script.Parent.Inventory)
local Panels = require(script.Parent.Panels)
local PlayerCard = require(script.Parent.PlayerCard)
local RebirthWindow = require(script.Parent.RebirthWindow)
local RewardsWindow = require(script.Parent.RewardsWindow)
local RoadWindow = require(script.Parent.RoadWindow)
local Shop = require(script.Parent.Shop)
local SupplyWindow = require(script.Parent.SupplyWindow)
local StayWindow = require(script.Parent.StayWindow)
local TitlePages = require(script.Parent.TitlePages)
local UpgradeResult = require(script.Parent.UpgradeResult)
local Upgrades = require(script.Parent.Upgrades)
local WorkersWindow = require(script.Parent.WorkersWindow)

local Windows = {}

-- `focus` opens a window on one of its tabs (`Windows.tabs`). UPGRADES also takes an item in it:
-- the walk-in shop's stands use that.
export type Focus = { tab: string, item: string? }
type Build = (parent: Frame, compact: boolean, actions: Panels.Actions, focus: Focus?) -> Panels.Panel

local BUILD: { [string]: Build } = {
	shop = function(parent, compact, actions, focus) -- Robux
		return Shop.panel(parent, compact, actions, focus and focus.tab, focus and focus.item)
	end,
	upgrades = function(parent, compact, actions, focus) -- coins
		return Upgrades.panel(parent, compact, actions, focus and focus.tab, focus and focus.item)
	end,
	machine = ClawMenu.panel,
	clawpath = ClawPath.panel, -- the claw machine's sign
	drop = DropMenu.panel, -- Toy Drop
	droppath = ClawPath.drop, -- and its steps
	cannon = CannonMenu.panel, -- the Toy Cannon
	cannonpath = ClawPath.cannon,
	upgraded = function(parent, compact, actions, focus) -- after a new rarity
		return UpgradeResult.panel(parent, compact, actions, focus and focus.tab, focus and focus.item)
	end,
	away = AwayWindow.panel, -- what the crew made while the player was away
	chute = function(parent, compact, actions, focus) -- the Worker Chute
		return ChuteMenu.panel(parent, compact, actions, focus and focus.tab)
	end,
	supplies = SupplyWindow.panel, -- tickets, capsules and fuses for coins
	workers = function(parent, compact, actions, focus) -- who is at work and on the bench
		return WorkersWindow.panel(parent, compact, actions, focus and focus.item)
	end,
	items = function(parent, compact, actions, focus)
		if focus then
			Inventory.show(focus.tab)
		end
		return Inventory.new(parent, compact, actions)
	end,
	book = function(parent, compact, actions, focus)
		return Book.panel(parent, compact, actions, focus and focus.tab, focus and focus.item)
	end,
	rewards = function(parent, compact, actions, focus) -- timed, for members, and with friends
		return RewardsWindow.panel(parent, compact, actions, focus and focus.tab)
	end,
	daily = DailyWindow.panel, -- the seven chests for coming back
	leaving = StayWindow.panel, -- the free gift offered when Roblox's menu is opened
	rebirth = RebirthWindow.panel, -- the console at the smash pad
	settings = Panels.settings,
	player = PlayerCard.panel, -- another player's card, by their id
	howto = TitlePages.howto, -- from the title screen
	progress = RoadWindow.panel, -- the road through the game, from the title screen and the guide card
	changelog = Changelog.panel, -- from the title screen
}

-- the menu tray, in order; a button without `opens` takes the player home. `key` is its keyboard key.
Windows.Buttons = {
	{ text = "SHOP", key = Controls.Menu.shop, face = "pink", icon = "shop", opens = "shop" },
	{ text = "UPGRADES", key = Controls.Menu.upgrades, face = "yellow", icon = "up", opens = "upgrades" },
	{ text = "ODDS", key = Controls.Menu.odds, face = "cyan", icon = "claw", opens = "machine" },
	{ text = "BOOK", key = Controls.Menu.book, face = "violet", icon = "book", opens = "book" },
	{ text = "WORKERS", key = Controls.Menu.workers, face = "blue", icon = "friends", opens = "workers" },
	{ text = "ITEMS", key = Controls.Menu.items, pad = "Y", face = "orange", icon = "bag", opens = "items" },
	{ text = "REWARDS", key = Controls.Menu.rewards, face = "mint", icon = "gift", opens = "rewards" },
	{ text = "MY ARCADE", key = Controls.Menu.home, face = "lime", icon = "room" },
}

-- a window that not everybody has (server/OwnerKit)
function Windows.register(name: string, build: Build)
	BUILD[name] = build
end

function Windows.build(name: string, parent: Frame, compact: boolean, actions: Panels.Actions, focus: Focus?): Panels.Panel
	local build = assert(BUILD[name], `no window called "{name}"`)
	return build(parent, compact, actions, focus)
end

-- the tabs a window can be opened on; none for a window without them
function Windows.tabs(name: string): { string }
	if name == "shop" then
		return Shop.tabs()
	elseif name == "book" then
		return Book.tabs()
	elseif name == "rewards" then
		return RewardsWindow.tabs()
	elseif name == "items" then
		return Inventory.tabs()
	elseif name == "upgrades" then
		local ids = {}
		for _, section in Upgrades.Sections do
			if section.list then
				table.insert(ids, section.id)
			end
		end
		return ids
	end
	return {}
end

-- what a window shows; it is only redrawn when this changes
function Windows.shownBy(s: any): string
	local parts = { s.coins, s.run or 0, s.tier, s.toyBonus, s.bag, Shop.shownBy(s), RewardsWindow.shownBy(s) }
	-- a Lucky Potion starting or ending changes the odds on show
	if s.luck then
		table.insert(parts, s.luck.other)
		table.insert(parts, s.luck.claw.trait)
	end
	for _, found in { s.seen, s.claimed, s.charms or {} } do
		local count = 0
		for _ in found do
			count += 1
		end
		table.insert(parts, count)
	end
	for _, key in Economy.GearOrder do
		table.insert(parts, if s.upgrades[key] then s.upgrades[key].level else 0)
	end
	for _, tool in Tools.List do
		table.insert(parts, if tool.cost == 0 or s.tools[tool.id] then 1 + Rules.toolLevel(s, tool.id) else 0)
	end
	table.insert(parts, ArcadeStages.write(s))
	table.insert(parts, Workers.sign(s))
	table.insert(parts, Supplies.sign(s))
	for _, tier in s.tiers do
		for _, toy in tier.toys do
			table.insert(parts, toy.won)
		end
	end
	return table.concat(parts, ",")
end

return Windows
