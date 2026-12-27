-- The UPGRADES window: everything paid with coins. Tiles on the left, the chosen thing on a podium
-- in the middle (UpgradeStage.luau), and on the right what its next level brings and costs.
-- Weapons and gear climb levels in six tiers (Shared/Tiers). Workers have a window of their own
-- (WorkersWindow), which their section opens. To add a section, add it to Upgrades.Sections.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArcadeStages = require(Shared:WaitForChild("ArcadeStages"))
local Bags = require(Shared:WaitForChild("Bags"))
local Builds = require(Shared:WaitForChild("Builds"))
local BuyWords = require(Shared:WaitForChild("BuyWords"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local DiceModels = require(Shared:WaitForChild("Models"):WaitForChild("DiceModels"))
local Economy = require(Shared:WaitForChild("Economy"))
local Gloves = require(Shared:WaitForChild("Models"):WaitForChild("Gloves"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local Drift = require(Shared:WaitForChild("Drift"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Keepers = require(Shared:WaitForChild("Keepers"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Amount = require(script.Parent.Amount)
local ArcadeView = require(script.Parent.ArcadeView)
local Anim = require(script.Parent.Anim)
local BuyButton = require(script.Parent.BuyButton)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local Rich = require(script.Parent.Rich)
local SectionWindow = require(script.Parent.SectionWindow)
local StatRow = require(script.Parent.StatRow)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local UpgradeStage = require(script.Parent.UpgradeStage)
local C = Theme.Colors

local Upgrades = {}

type Row = { name: string, now: string, next: string?, same: boolean? }
type Press = { label: string, face: string, icon: string?, act: () -> () }
export type Entry = {
	id: string,
	name: string,
	about: string,
	icon: string,
	owned: boolean,
	level: number,
	max: number,
	price: number?, -- of the next level, or of the thing itself; nil at the top
	locked: boolean, -- something other than coins is missing
	rows: { Row },
	perk: string, -- what the next tier brings
	arrive: string, -- the word its cubes spell when it is new
	look: string, -- changes when it looks different
	style: string, -- how its cubes move (Shared/MorphStyles)
	parts: () -> any, -- as it stands on the podium: UpgradeShow.Parts, or an ArcadeView.Picture
	main: Press,
	bulk: { price: number, what: string, face: string?, act: () -> () }?, -- every level up to the next tier, or MAX on the weapon in hand
	extra: Press?,
	stages: boolean?, -- a part of the Arcade: `level` runs over its five stages (shared/ArcadeStages) instead of the six tiers
	-- something without levels, such as a Keeper or a kind of dice, which says this instead. `toy`: its tile
	-- shows the toy of its id, not an icon
	keeper: { tag: string, rank: string, color: Color3, toy: boolean? }?,
}
export type Section = {
	id: string,
	label: string,
	face: string,
	icon: string,
	list: ((state: any, actions: Panels.Actions, redraw: () -> ()) -> { Entry })?,
	opens: string?, -- a window of its own instead of a list
}

-- the tier whose colors an entry wears at a level
local function tierOf(entry: Entry, level: number): number
	return if entry.stages then ArcadeStages.Tiers[level + 1] else Tiers.of(level, entry.max)
end
local function rankName(entry: Entry, tier: number): string
	return if entry.stages and tier == 0 then ArcadeStages.name(1) else Tiers.get(tier).name
end

local ROWS = 5 -- most rows an entry may have

local function nothing() end

local function percent(share: number): string
	return `{math.floor(share * 100 + 0.5)}%`
end

local function times(value: number): string
	return "x" .. string.format("%.2f", value):gsub("0$", ""):gsub("%.0$", "")
end

local function seconds(value: number): string
	return (string.format("%.2f", value):gsub("0$", ""):gsub("%.0$", "")) .. "s"
end

-- the rows whose number gets a picture
local ROW_KINDS = { ["Each smash pays"] = "coins", Damage = "damage", ["Per second"] = "damage", Holds = "bag" }

-- a value now and after the next level; no `next` when it stays the same, and `same` says it could have
local function row(name: string, now: string, following: string?): Row
	return { name = name, now = now, next = if following ~= now then following else nil, same = following == now }
end

-- The rows the window shows: what the next level changes, and what is only ever told (a perk, the next bag).
-- With nothing to change (maxed, or not yours yet) it is every row, as the thing's description.
local function shownRows(entry: Entry): { Row }
	local out, changes = {}, false
	for _, info in entry.rows do
		changes = changes or info.next ~= nil
		if not info.same then
			table.insert(out, info)
		end
	end
	return if changes then out else entry.rows
end

-- what everything that climbs levels has in common: the big button and the one for a whole tier
local function climbing(state: any, actions: Panels.Actions, step: Rules.Step, message: string, id: string): (Press, any, number?)
	local price = step.cost(step.level)
	if not price then
		return { label = "MAXED", face = "grey", icon = "trophy", act = nothing }, nil, nil
	end
	local function short(cost: number)
		actions.warn("You still need", { kind = "broke", amount = math.ceil(cost - state.coins) })
	end
	local goal = Tiers.next(step.level, step.max) :: number
	local main: Press = { label = BuyWords.levels(step.level, step.level + 1, step.max), face = if state.coins >= price then "lime" else "grey", act = function()
		if state.coins >= price then
			actions.send(message, id)
		else
			short(price)
		end
	end }
	local bulk = nil
	if goal > step.level + 1 then
		local _, total = Rules.toNextTier(step.level, step.max, step.cost)
		bulk = { price = total, what = BuyWords.levels(step.level, goal, step.max), act = function()
			if state.coins >= total then
				actions.send(message, { id = id, tier = true })
			else
				short(total)
			end
		end }
	end
	return main, bulk, price
end

-- MAX, yellow as in the walk-in shops: every level the coins cover, and the next one's price while they cover none
local function reaching(state: any, actions: Panels.Actions, step: Rules.Step, message: string, id: string): any
	local count, total = Rules.reach(state.coins, step, "all")
	if not total then
		return nil -- fully upgraded
	end
	local ready = state.coins >= total
	return { price = total, what = if ready then `MAX + {count} LEVEL{if count == 1 then "" else "S"}` else "MAX", face = "yellow", act = function()
		if state.coins >= total then
			actions.send(message, { id = id, all = true })
		else
			actions.warn("You still need", { kind = "broke", amount = math.ceil(total - state.coins) })
		end
	end }
end

local function buying(state: any, actions: Panels.Actions, price: number, label: string, act: () -> ()): Press
	return { label = label, face = if state.coins >= price then "lime" else "grey", act = function()
		if state.coins >= price then
			act()
		else
			actions.warn("You still need", { kind = "broke", amount = math.ceil(price - state.coins) })
		end
	end }
end

-- the three sections ---------------------------------------------------------------------

local function toolEntries(state: any, actions: Panels.Actions, redraw: () -> ()): { Entry }
	local out = {}
	local max = #Economy.Weapon.cost
	local harder = Rules.harder(state)
	for _, tool in Tools.List do
		local mine = Panels.owns(state, tool)
		local level = Rules.toolLevel(state, tool.id)
		if not mine then -- it arrives at the start of the best weapon's tier
			level = math.max(level, Tiers.start(Tiers.of(Rules.bestLevel(state), max), max))
		end
		local tier = Tiers.of(level, max)
		local after = if mine and level < max then level + 1 else level
		local function damage(at: number): string
			return Ui.number(Rules.toolDamage(Economy, tool, at) * harder)
		end
		local function speed(at: number): string
			return Ui.number(Rules.toolDamage(Economy, tool, at) * harder / tool.interval)
		end
		local double, recharge = Rules.toolPerk(Economy, tool, level)
		local doubleAfter, rechargeAfter = Rules.toolPerk(Economy, tool, after)
		local rows = { row("Damage", damage(level), damage(after)) }
		if tool.cooldown > 0 then
			table.insert(rows, row("Recharge", seconds(tool.cooldown * recharge), seconds(tool.cooldown * rechargeAfter)))
		else
			table.insert(rows, row("Per second", speed(level), speed(after)))
			table.insert(rows, row("Double hits", percent(double), percent(doubleAfter)))
		end
		table.insert(rows, row("Speed", seconds(tool.interval) .. " a hit", seconds(tool.interval) .. " a hit"))

		local main, bulk, price
		if mine then
			local step = Rules.weaponStep(state, Economy, tool.id)
			main, bulk, price = climbing(state, actions, step, "upgradeTool", tool.id)
			if actions.held() == tool.id then
				bulk = reaching(state, actions, step, "upgradeTool", tool.id)
			end
		else
			price = tool.cost
			main = buying(state, actions, tool.cost, "BUY WEAPON", function()
				actions.send("buyTool", tool.id)
			end)
		end
		local extra: Press? = nil
		if mine and actions.held() == tool.id then
			extra = { label = "IN HAND", face = "grey", act = nothing }
		elseif mine then
			extra = { label = "EQUIP", face = "cyan", act = function()
				actions.equip(tool.id)
				redraw()
			end }
		end
		table.insert(out, {
			id = tool.id, name = if tool.bare then Gloves.name(tier) else tool.name, about = tool.about, icon = tool.id, owned = mine, level = level, max = max,
			price = price, locked = false, rows = rows, arrive = "Yours",
			perk = if tool.cooldown > 0 then `Recharges {percent(Economy.Weapon.recharge)} faster` else `+{percent(tool.bigHit or Economy.Weapon.bigHit)} chance of a double hit`,
			look = `{tool.id}{tier}`, style = "weapon",
			parts = function()
				return UpgradeShow.fit(UpgradeShow.fromSpecs(ToolModels.dressed(tool.id, tier)))
			end,
			main = main, bulk = bulk, extra = extra,
		})
	end
	return out
end

-- what a set of dice does: the bad and the good faces of one die, a rare roll in a play, and a DIVINE ROLL
local function diceShares(set: Drift.Set): (number, number, number, string)
	local shares = { bad = 0, plain = 0, good = 0, rare = 0 }
	for _, one in Drift.chances(Economy, set) do
		shares[(DiceKinds.roll(one.id) :: DiceKinds.Roll).group] += one.chance
	end
	return shares.bad, shares.good, 1 - (1 - shares.rare) ^ set.count, Pool.oneIn(Drift.often(Economy, set, "divine"))
end

-- the lines beside each gear upgrade at a level; names and icons are in Shared/GearInfo
local GEAR_ROWS: { [string]: (number, any) -> { { string } } } = {
	bag = function(at, state)
		local bag = Bags.List[at + 1]
		return { { "Holds", Ui.number(Rules.lifted(state, "bag", bag.capacity)) .. " parts" }, { "Reach", bag.reach .. " studs" } }
	end,
	buyer = function(at)
		return { { "Prices", times(Economy.Upgrades.buyer.sellMultiplier[at + 1]) } }
	end,
	magnet = function(at, state)
		return { { "Pull", times(Rules.lifted(state, "magnet", Economy.Upgrades.magnet.pull[at + 1])) } }
	end,
	core = function(at, state)
		return { { "Core value", times(Rules.lifted(state, "core", Economy.Upgrades.core.coreValue[at + 1])) } }
	end,
	frenzy = function(at, state)
		return { { "Frenzy", seconds(Rules.lifted(state, "frenzy", Economy.Upgrades.frenzy.seconds[at + 1])) } }
	end,
}

-- what the next kind of dice, or one more die, changes: for the card at the dice stand
function Upgrades.diceRows(now: Drift.Set, after: Drift.Set): { Row }
	local bad, _, rare = diceShares(now)
	local badAfter, _, rareAfter = diceShares(after)
	return { row("Bad rolls", percent(bad), percent(badAfter)), row("Rare roll a play", percent(rare), percent(rareAfter)) }
end

-- the same lines for the card at a gear stand: what it gives now, and after the next level
function Upgrades.gearRows(id: string, level: number, state: any): { Row }
	local now, after = GEAR_ROWS[id](level, state), GEAR_ROWS[id](math.min(level + 1, GearInfo.max(id)), state)
	local rows = {}
	for i, value in now do
		rows[i] = row(value[1], value[2], after[i][2])
	end
	return rows
end

local function gearEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	for _, id in Economy.GearOrder do
		local info, upgrade = GearInfo.List[id], state.upgrades[id]
		if not upgrade then
			continue
		end
		local level = upgrade.level
		local cost = (Economy.Upgrades :: any)[id].cost
		local stand = Builds.get(Builds.Gear[id]) :: Builds.Build
		local missing = not Builds.has(state, stand.id)
		local main, bulk, price = climbing(state, actions, { level = level, max = #cost, cost = function(at)
			return Rules.gearCost(state, Economy, id, at)
		end, set = nothing }, "buy", id)
		local rows = Upgrades.gearRows(id, level, state)
		local bag = GearInfo.bag(id, level)
		local following = if bag then Bags.List[level + 2] else nil
		if following then
			table.insert(rows, { name = "Next bag", now = following.name })
		end
		table.insert(out, {
			id = id, name = GearInfo.name(id, level), about = if bag then bag.about else info.about,
			icon = if bag then Icons.bag(level + 1) else info.icon, owned = true, level = level, max = #cost, price = if missing then nil else price, locked = missing,
			rows = rows, perk = "A new look for your " .. string.lower(info.name), arrive = "Yours",
			look = GearInfo.look(id, level), style = id,
			parts = function()
				return GearInfo.parts(id, level)
			end,
			main = if missing then { label = `BUILD THE {string.upper(stand.name)}`, face = "grey", icon = "lock", act = nothing } else main,
			bulk = if missing then nil else bulk,
		})
	end
	-- bigger rooms are off for now: the server leaves them out (Economy.RoomExpansions)
	local room = state.upgrades.room
	if room then
		local function size(level: number): string
			local width, depth = Rooms.size(level)
			return `{width} x {depth}`
		end
		table.insert(out, {
			id = "room", name = "Bigger Arcade", about = "Walls move out, more shelf space", icon = "expand", owned = true,
			level = room.level, max = room.max, price = room.cost, locked = false,
			rows = { row("Studs", size(room.level), size(math.min(room.level + 1, room.max))) }, perk = "", arrive = "Yours", look = "room", style = "buyer",
			parts = function()
				return GearInfo.parts("buyer", 0)
			end,
			main = if room.cost then buying(state, actions, room.cost, BuyWords.say(0, 1, "LEVEL"), function()
				actions.send("expand")
			end) else { label = "MAXED", face = "grey", icon = "trophy", act = nothing },
		})
	end
	return out
end

local function keeperEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	local pays = math.floor(Keepers.worth(Economy, state.tier) * (state.sellRate or 1) + 0.5)
	for _, keeper in Keepers.List do
		local owned, on = state.keepers[keeper.id] == true, state.keeperOut == keeper.id
		local color = Color3.fromRGB(keeper.color[1], keeper.color[2], keeper.color[3])
		local price = Economy.Keepers.cost[keeper.id]
		local main: Press
		if not owned then
			main = buying(state, actions, price, "BUY KEEPER", function()
				actions.send("buyKeeper", keeper.id)
			end)
		elseif on then
			main = { label = "SMASH IT", face = "lime", icon = "hammer", act = actions.close }
		else
			main = { label = "PUT ON PAD", face = "cyan", icon = "up", act = function()
				actions.send("putKeeper", keeper.id)
			end }
		end
		table.insert(out, {
			id = keeper.id, name = keeper.name, about = keeper.about, icon = "toys", owned = owned, level = if owned then 1 else 0, max = 1,
			price = if owned then nil else price, locked = false, perk = "", arrive = "KEEPER", look = keeper.id, style = "swirl",
			rows = {
				row("Each smash pays", Ui.coinText(pays)),
				row("Of a won toy", percent(Economy.Keepers.share)),
				row("Rebuilds in", `{Economy.Keepers.rebuild}s, no limit`),
				row("After a rebirth", "You keep it"),
			},
			parts = function()
				return UpgradeShow.fit(UpgradeShow.fromModel(ToyPreview.template(keeper.id) :: Model))
			end,
			main = main,
			extra = if on then { label = "PUT AWAY", face = "grey", act = function()
				actions.send("putKeeper", "")
			end } else nil,
			keeper = { tag = if on then "ON PAD" else "YOURS", rank = if on then "ON THE PAD WHEN NO WON TOY WAITS" else "YOURS FOR GOOD", color = color, toy = true },
		})
	end
	return out
end

-- DICE: how many are rolled, then the nine kinds. The best one owned sets the luck, whichever is worn.
local function diceEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	local missing = not Builds.has(state, "claw")
	local build: Press = { label = "BUILD THE CLAW", face = "grey", icon = "lock", act = nothing }
	local mine = Rules.diceSet(state)
	local function rows(after: Drift.Set): { Row }
		local bad, good, rare, divine = diceShares(mine)
		local badAfter, goodAfter, rareAfter, divineAfter = diceShares(after)
		return { row("Bad rolls", percent(bad), percent(badAfter)), row("Good rolls", percent(good), percent(goodAfter)),
			row("Rare roll a play", percent(rare), percent(rareAfter)), row("Divine a play", divine, divineAfter) }
	end

	local most = Economy.Drift.start + #Economy.Drift.slots
	local more, price = table.clone(mine), Rules.diceCost(state, Economy, "slot")
	more.count = math.min(mine.count + 1, most)
	local list = rows(more)
	list[1] = row("Dice a play", tostring(mine.count), tostring(more.count)) -- a die's own faces stay the same
	table.remove(list, 2)
	table.insert(out, {
		id = "count", name = `{mine.count} Dice`, about = "They roll at the claw, Toy Drop and the Toy Cannon, for you and your workers", icon = "luck", owned = true, level = mine.count, max = most,
		price = if missing then nil else price, locked = missing, rows = list, perk = "", arrive = `{mine.count} Dice`, look = `count{mine.count}{mine.worn}`, style = "claw",
		parts = function()
			return UpgradeShow.fit(UpgradeShow.fromSpecs(DiceModels.heap(DiceKinds.get(mine.worn).id, mine.count)))
		end,
		main = if missing then build elseif price then buying(state, actions, price, `ROLL {more.count} DICE`, function()
			actions.send("buyDie")
		end) else { label = "MAXED", face = "grey", icon = "trophy", act = nothing },
		keeper = { tag = `{mine.count} OF {most}`, rank = `YOU ROLL {mine.count} OF {most}`, color = C.gold },
	})
	for i, kind in DiceKinds.List do
		local owned, worn = i <= mine.kind, i == mine.worn
		local color = Color3.fromRGB(kind.color[1], kind.color[2], kind.color[3])
		local cost = Economy.Drift.cost[i]
		local after = table.clone(mine)
		after.kind = math.max(mine.kind, i)
		local lines = rows(after)
		table.insert(lines, row("Enchants most", (Traits.get(kind.trait) :: Traits.Trait).name))
		local main: Press
		if missing then
			main = build
		elseif worn then
			main = { label = "ROLLING THESE", face = "grey", icon = "check", act = nothing }
		elseif owned then
			main = { label = "ROLL THESE", face = "cyan", act = function()
				actions.send("wearDice", i)
			end }
		elseif i == mine.kind + 1 then
			main = buying(state, actions, cost, "BUY DICE", function()
				actions.send("buyDice")
			end)
		else
			main = { label = `FIRST {string.upper(DiceKinds.get(i - 1).name)}`, face = "grey", icon = "lock", act = nothing }
		end
		local far = missing or i > mine.kind + 1
		table.insert(out, {
			id = kind.id, name = `{kind.name} Dice`, about = kind.about, icon = `trait_{kind.trait}`, owned = owned, level = if owned then 1 else 0, max = 1,
			price = if owned then nil else cost, locked = far and not owned, rows = lines, perk = "", arrive = kind.name, look = kind.id, style = "claw",
			parts = function()
				return UpgradeShow.fit(UpgradeShow.fromSpecs(DiceModels.whole(kind.id)))
			end,
			main = main,
			keeper = { tag = if worn then "ROLLING" else "YOURS", rank = if worn then "YOU ROLL THESE" else "YOURS: YOUR BEST DICE SET THE ODDS", color = color:Lerp(C.text, 0.15) },
		})
	end
	return out
end

-- the Arcade itself, part by part: the same list the Blueprint Table opens
local function arcadeEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	for _, part in ArcadeStages.List do
		local stage = ArcadeStages.of(state, part.id)
		local top = stage >= ArcadeStages.Top
		local after = part.after and Builds.get(part.after)
		local missing = not ArcadeStages.open(state, part.id)
		local price = if missing then nil else ArcadeStages.price(part.id, stage)
		local gives = ArcadeStages.Gives[part.gives]
		local function share(of: number): string
			local value = math.floor(of * 1000 + 0.5) / 10
			return (if gives.down and value > 0 then "-" elseif value > 0 then "+" else "") .. value .. "%"
		end
		local shown = math.min(stage + 1, ArcadeStages.Top)
		local rows = { row(gives.name, share(ArcadeStages.share(part.id, stage)), share(ArcadeStages.share(part.id, shown))) }
		local all = ArcadeStages.bonus(state, part.gives)
		if all > ArcadeStages.share(part.id, stage) then
			table.insert(rows, row("Whole Arcade", share(all)))
		end
		table.insert(rows, row(`{ArcadeStages.name(shown)} parts`, `{ArcadeStages.count(state, shown)} of {#ArcadeStages.List}`))
		table.insert(rows, row("After a rebirth", "You keep it"))
		local main: Press
		if missing and after then
			main = { label = `BUILD THE {string.upper(after.name)}`, face = "grey", icon = "lock", act = nothing }
		elseif price then
			main = buying(state, actions, price, `MAKE IT {ArcadeStages.name(stage + 1)}`, function()
				actions.send("upgradeArcade", part.id)
			end)
		else
			main = { label = "MAXED", face = "grey", icon = "trophy", act = nothing }
		end
		table.insert(out, {
			id = part.id, name = part.name, about = part.about, icon = part.icon, owned = true, level = stage - 1, max = ArcadeStages.Top - 1, stages = true,
			price = price, locked = missing, rows = rows, arrive = "Yours", look = part.id .. stage, style = "bag",
			perk = if top then "" else "a whole new look in your Arcade",
			parts = function()
				return { area = part.id, stage = stage } -- ArcadeView draws it
			end,
			main = main,
		})
	end
	return out
end

Upgrades.Sections = {
	{ id = "tools", label = "WEAPONS", face = "orange", icon = "hammer", list = toolEntries },
	{ id = "gear", label = "GEAR", face = "lime", icon = "up", list = gearEntries },
	{ id = "arcade", label = "ARCADE", face = "pink", icon = "room", list = arcadeEntries },
	{ id = "dice", label = "DICE", face = "pink", icon = "luck", list = diceEntries },
	{ id = "keepers", label = "KEEPERS", face = "yellow", icon = "toys", list = keeperEntries },
	{ id = "workers", label = "WORKERS", face = "cyan", icon = "friends", opens = "workers" },
} :: { Section }

-- the pieces of the window -------------------------------------------------------------------
-- The coins change many times a second while a worker earns them. So everything is built once and
-- then updated: a press that spans a redraw is lost when its button is replaced.

local function tierColor(tier: number): Color3
	local glow = Tiers.get(tier).glow
	return Color3.fromRGB(glow[1], glow[2], glow[3])
end

-- shows an icon in the middle of `parent`, and draws it again only when it is another one
local function iconSlot(parent: Instance, size: number): (string) -> ()
	local shown: string? = nil
	return function(name: string)
		if name == shown then
			return
		end
		shown = name
		parent:ClearAllChildren()
		local icon = Icons.new(name, size, parent)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
	end
end

-- what a tile says before it is picked: its level, what the next one changes, and what it costs
local ROW_ICONS = { Damage = "power", ["Per second"] = "speed", ["Double hits"] = "double", Recharge = "timer", Speed = "speed", Holds = "bag",
	["Walk speed"] = "speed", Sweeps = "magnet", Earns = "coin", ["Each smash pays"] = "coin", ["Of a won toy"] = "toys", ["Rebuilds in"] = "timer", ["After a rebirth"] = "star", ["Double pay"] = "double",
	["Bad rolls"] = "scrap", ["Good rolls"] = "magnet", ["Rare roll a play"] = "luck", ["Divine a play"] = "trophy", ["Dice a play"] = "luck", ["Enchants most"] = "shiny" }

local function tipOf(entry: Entry, coins: number): TooltipCard.Tip
	local tier = tierOf(entry, entry.level)
	local rows: { TooltipCard.Row } = {}
	for _, info in entry.rows do
		table.insert(rows, { icon = ROW_ICONS[info.name] or "level", name = info.name, value = info.now, gain = if info.next then "to " .. info.next else nil })
	end
	if entry.price then
		table.insert(rows, { icon = "coin", name = if entry.owned then "Next level" else "Price", value = Ui.priceText(entry.price),
			color = if entry.locked then C.muted elseif coins >= entry.price then C.green else C.red })
	end
	local keeper = entry.keeper
	if keeper then
		return { title = entry.name, kicker = if entry.owned then keeper.tag else "Not yours yet", toy = if keeper.toy then { id = entry.id } else nil, icon = if keeper.toy then nil else entry.icon, color = keeper.color, text = entry.about, rows = rows }
	end
	return { title = entry.name, kicker = if entry.owned then rankName(entry, tier) elseif entry.locked then "Locked" else "Not yours yet", icon = entry.icon,
		color = tierColor(tier), glow = tier + 1, count = if not entry.owned then nil elseif entry.stages then `{entry.level + 1}/{entry.max + 1}` elseif entry.level >= entry.max then "MAX" else `LV{entry.level}`,
		text = entry.about, bar = if entry.owned then { share = entry.level / entry.max, face = Tiers.get(tier).face } else nil, rows = rows }
end

local function newTile(entry: Entry, order: number, compact: boolean, parent: Instance, pick: () -> ()): (Entry, boolean, number) -> ()
	local holder = Ui.make("TextButton", { Name = "Card_" .. entry.id, BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		LayoutOrder = order, Parent = parent })
	local body = Ui.box({ Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = holder }, 9)
	local shade = Theme.gradient(body, { C.card, C.card })
	body.BackgroundColor3 = C.text
	local rim = Ui.rim(body, C.card)
	local art = if compact then 38 else 58
	local slot = Ui.clear({ Position = UDim2.new(0.5, -art / 2, 0, if compact then 4 else 6), Size = UDim2.fromOffset(art, art), Parent = body })
	local setIcon = iconSlot(slot, art)
	if entry.keeper and entry.keeper.toy then
		ToyPreview.new(entry.id, slot).Size = UDim2.fromScale(1, 1)
	end
	local _, setTag, tag = Amount.new(body, { size = if compact then 13 else 17, align = Enum.HorizontalAlignment.Center, outline = 0.12,
		props = { Name = "Worth", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -4 else -6),
			Size = UDim2.new(1, -8, 0, if compact then 15 else 20), ZIndex = 2 } })
	local ready = Icons.new("up", if compact then 20 else 28, body) -- an arrow while it can be bought
	ready.AnchorPoint, ready.Position, ready.ZIndex = Vector2.new(1, 0), UDim2.new(1, 3, 0, -3), 3
	Anim.button(holder, body)
	holder.Activated:Connect(function()
		Ui.onPress()
		pick()
	end)
	local shown = ""
	local latest, purse = entry, 0
	Tooltip.attach(holder, function()
		return tipOf(latest, purse)
	end)
	return function(now, on, coins)
		latest, purse = now, coins
		local keeper = now.keeper
		if not keeper or not keeper.toy then
			setIcon(now.icon)
		end
		local tier = tierOf(now, now.level)
		local can = now.price ~= nil and not now.locked and coins >= now.price
		local key = `{tier}{on}{now.owned}{can}`
		setTag(if keeper and now.owned then keeper.tag elseif now.owned and not now.locked then (if now.level >= now.max then "MAX" elseif now.stages then `STAGE {now.level + 1}` else `LV {now.level}`) elseif now.locked then "LOCKED" else Ui.short(now.price or 0),
			if now.owned or now.locked then "" else "coins")
		if key == shown then
			return
		end
		shown = key
		local color = if keeper then keeper.color else tierColor(tier)
		rim(if on then C.text else color:Lerp(C.card, if now.owned then 0.25 else 0.8))
		shade.Color = ColorSequence.new(color:Lerp(C.card, if on then 0.45 elseif now.owned then 0.72 else 0.95), C.card)
		tag.TextColor3 = if now.owned then color:Lerp(C.text, 0.35) elseif can then C.cream else C.muted
		ready.Visible = can
	end
end

-- the six tiers under the podium: a name for each and a pip for every level
local function newLadder(parent: Instance, compact: boolean): (Entry) -> ()
	local holder = Ui.clear({ Name = "Ladder", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8),
		Size = UDim2.new(1, -16, 0, if compact then 26 else 40), ZIndex = 5, Parent = parent })
	local names, pips = {}, {}
	local each = 1 / Tiers.Top
	for tier = 1, Tiers.Top do -- the Arcade's five stages have their own words in the same five places
		local cell = Ui.clear({ Position = UDim2.fromScale((tier - 1) * each, 0), Size = UDim2.new(each, -4, 1, 0), Parent = holder })
		names[tier] = Ui.text({ Size = UDim2.new(1, 0, 1, if compact then -10 else -14), FontFace = Theme.Fonts.button, TextSize = if compact then 11 else 15,
			TextWrapped = false, Text = Tiers.get(tier).name, Parent = cell })
		Theme.outline(names[tier], nil, 0.14)
		pips[tier] = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, if compact then 8 else 12), Parent = cell })
	end
	local built, shown = 0, ""
	local blocks: { Frame } = {}
	return function(entry)
		holder.Visible = not entry.keeper
		if entry.stages then
			if `s{entry.level}` ~= shown then
				shown, built = `s{entry.level}`, 0
				for i, label in names do
					local color = tierColor(ArcadeStages.Tiers[i])
					local reached = i <= entry.level + 1
					label.Text = ArcadeStages.name(i)
					label.TextColor3 = if reached then color else C.edge:Lerp(C.text, 0.15)
					pips[i]:ClearAllChildren()
					Ui.box({ Position = UDim2.fromOffset(1, 0), Size = UDim2.new(1, -2, 1, 0), BackgroundColor3 = if reached then color else color:Lerp(C.well, 0.82), Parent = pips[i] }, 2)
				end
			end
			return
		end
		if `{entry.max}:{entry.level}` == shown then
			return
		end
		shown = `{entry.max}:{entry.level}`
		if built ~= entry.max then
			built = entry.max
			table.clear(blocks)
			for tier, line in pips do
				line:ClearAllChildren()
				local from, to = Tiers.start(tier - 1, entry.max), Tiers.start(tier, entry.max)
				for i = 1, to - from do
					blocks[from + i] = Ui.box({ Position = UDim2.new((i - 1) / (to - from), 1, 0, 0), Size = UDim2.new(1 / (to - from), -2, 1, 0),
						BackgroundColor3 = C.well, Parent = line }, 2)
				end
			end
		end
		local now = Tiers.of(entry.level, entry.max)
		for level, block in blocks do
			-- a group wears the color of the tier it leads to; until that tier is reached, its lit pips
			-- keep the color of the tier held now, so none looks like a tier not yet owned
			local leads = Tiers.of(level - 1, entry.max) + 1
			local color = tierColor(if level <= entry.level then math.min(leads, now) else leads)
			block.BackgroundColor3 = if level <= entry.level then color else color:Lerp(C.well, 0.82)
		end
		for tier, label in names do
			local reached = Tiers.of(entry.level, entry.max) >= tier
			label.TextColor3 = if reached then tierColor(tier) else C.edge:Lerp(C.text, 0.15)
		end
	end
end

-- the right side: what the next level brings and costs, and the buttons
local function newDetail(parent: Instance, compact: boolean, extras: boolean): (Entry, any) -> { punch: () -> () }
	local current: Entry
	local pad = if compact then 7 else 12
	local about = Ui.text({ Position = UDim2.fromOffset(pad, if compact then 4 else 8), Size = UDim2.new(1, -pad * 2, 0, if compact then 28 else 42), FontFace = Theme.Fonts.body,
		TextSize = if compact then 11 else 16, TextColor3 = C.soft, RichText = true, Text = "", Parent = parent })
	local rowY, rowHeight, gap = if compact then 33 else 52, if compact then 21 else 33, if compact then 1 else 3
	local rows = {}
	for i = 1, ROWS do
		rows[i] = StatRow.new(parent, { height = rowHeight, width = (if compact then 202 else 276) - pad * 2, color = C.edge, props = { Name = "Row" .. i,
			Position = UDim2.fromOffset(pad, rowY + (i - 1) * (rowHeight + gap)), Size = UDim2.new(1, -pad * 2, 0, rowHeight) } })
	end
	-- from the bottom up: a small button, a whole tier, one level, the price
	local small, middle, big = if compact then 27 else 40, if compact then 42 else 62, if compact then 50 else 78
	local between = if compact then 4 else 8
	local floor = pad + (if extras then small + between else 0) -- gear has no small button
	local extra = Ui.button({ parent = parent, face = "grey", text = "", glow = false, size = UDim2.new(1, -pad * 2, 0, small), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -pad), textSize = if compact then 13 else 19 }, function()
		if current.extra then
			current.extra.act()
		end
	end)
	extra.root.Name = "Extra"
	local bulk = BuyButton.new({ parent = parent, face = "lime", glow = false, size = UDim2.new(1, -pad * 2, 0, middle), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -floor), textSize = if compact then 16 else 23 }, function()
		if current.bulk then
			current.bulk.act()
		end
	end)
	bulk.root.Name = "Tier"
	local act = BuyButton.new({ parent = parent, face = "lime", size = UDim2.new(1, -pad * 2, 0, big), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -floor - middle - between), textSize = if compact then 20 else 30 }, function()
		current.main.act()
	end)
	act.root.Name = "Act"
	-- how far off the price is, just over the buttons: the bar of the card at a stand
	local waitHeight = if compact then 16 else 22
	local wait, fill = Ui.bar(parent, UDim2.new(0, pad, 1, -floor - middle - big - between - 3 - waitHeight), UDim2.new(1, -pad * 2, 0, waitHeight), "yellow")
	wait.Name = "Saving"
	local togo = Ui.text({ Name = "ToGo", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = if compact then 13 else 18,
		TextColor3 = C.text, TextStrokeTransparency = 0.15, Text = "", ZIndex = 5, Parent = wait })

	local ahead, paintAhead = StatRow.frame({ Name = "NextTier", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -floor - middle - big - between - 28),
		Size = UDim2.new(1, -pad * 2, 0, 50), Visible = not compact, Parent = parent }, C.edge, 2)
	local perk = Ui.text({ Name = "Perk", Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -16, 1, 0), FontFace = Theme.Fonts.body, TextSize = 15,
		RichText = true, TextColor3 = C.text, Text = "", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2, Parent = ahead })

	local punched = { punch = function()
		local shown = shownRows(current)
		for i, one in rows do
			if one.root.Visible and shown[i].next or i == 1 then
				Anim.punch(one.root, 1.08)
			end
		end
		Anim.punch(act.body, 1.12)
		Particles.screen("coins", act.root, UDim2.fromScale(0.5, 0.5), { scale = if compact then 0.7 else 1 })
	end }
	return function(entry, state)
		current = entry
		ahead.Visible = not compact and not entry.keeper
		about.Text = Rich.marks(entry.about, C.green)
		about.Visible = not compact -- a phone has no room for a sentence over its numbers
		local shown = shownRows(entry)
		for i, one in rows do
			local info = shown[i]
			one.root.Visible = info ~= nil
			one.root.Position = UDim2.fromOffset(pad, (if about.Visible then rowY else 8) + (i - 1) * (rowHeight + gap))
			if info then
				one.write({ icon = ROW_ICONS[info.name] or "level", name = info.name, unit = ROW_KINDS[info.name], value = info.now, color = if info.next then C.text else nil,
					gain = if info.next then "> " .. string.gsub(info.next, ">", "") else nil })
			end
		end
		local tier = tierOf(entry, entry.level)
		if entry.level >= entry.max then
			perk.Text = Rich.paint("COSMIC", tierColor(Tiers.Top)) .. ": as good as it gets"
		elseif not entry.owned then
			perk.Text = if tier > 0 then `Arrives as {Rich.paint(Tiers.get(tier).name, tierColor(tier))}, level {entry.level}` else entry.about
		elseif entry.stages then
			local following = tierOf(entry, entry.level + 1)
			perk.Text = `{Rich.paint(Tiers.get(following).name, tierColor(following))} next: {entry.perk}`
			tier = following - 1
		else
			perk.Text = `{Rich.paint(Tiers.get(tier + 1).name, tierColor(tier + 1))} at level {Tiers.start(tier + 1, entry.max)}: {entry.perk}`
		end
		paintAhead(tierColor(if entry.owned then math.min(tier + 1, Tiers.Top) else tier))
		act.label.Text = entry.main.label
		act.setFace(entry.main.face)
		act.setIcon(if entry.price then nil else entry.main.icon)
		local affordable = entry.price ~= nil and not entry.locked and state.coins >= entry.price
		act.price(entry.price, affordable)
		wait.Visible = entry.price ~= nil and not entry.locked and not affordable
		if wait.Visible then
			fill(state.coins / entry.price)
			togo.Text = `NEED {Ui.short(math.ceil(entry.price - state.coins))} MORE`
		end
		bulk.root.Visible = entry.bulk ~= nil
		if entry.bulk then
			local can = state.coins >= entry.bulk.price
			bulk.label.Text = entry.bulk.what
			bulk.price(entry.bulk.price, can)
			bulk.setFace(if can then entry.bulk.face or "lime" else "grey")
		end
		extra.root.Visible = entry.extra ~= nil
		if entry.extra then
			extra.label.Text = entry.extra.label
			extra.setFace(entry.extra.face)
		end
		return punched
	end
end

local chosen: { [string]: string } = {} -- the shown entry of each section, kept while the window is closed

-- a section's tiles, stage and description; returns what to call with its new entries
local function newPage(section: Section, body: Frame, compact: boolean, redraw: () -> ()): ({ Entry }, any) -> ()
	Panels.clear(body)
	local left, side, gap = if compact then 172 else 256, if compact then 202 else 276, if compact then 4 else 8
	local grid = Panels.scroller({ Name = "Cards", Size = UDim2.new(0, left, 1, 0), Parent = body })
	if compact then
		grid.ScrollBarThickness = 3
	end
	Ui.make("UIGridLayout", { CellSize = if compact then UDim2.fromOffset(72, 66) else UDim2.fromOffset(110, 98),
		CellPadding = UDim2.fromOffset(if compact then 8 else 12, if compact then 8 else 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	local stage = (if section.id == "arcade" then ArcadeView.new else UpgradeStage.new)(body, { position = UDim2.fromOffset(left + gap, 8), size = UDim2.new(1, -left - side - gap * 2 - 8, 1, -16) })
	local setRim = Ui.rim(stage.root, C.edge)
	local name = Ui.text({ Name = "Title", Position = UDim2.fromOffset(8, if compact then 6 else 16), Size = UDim2.new(1, -16, 0, if compact then 22 else 34), FontFace = Theme.Fonts.name,
		TextScaled = true, Text = "", ZIndex = 5, Parent = stage.root })
	Theme.outline(name, nil, 0.12)
	local rank = Ui.text({ Name = "Rank", Position = UDim2.fromOffset(8, if compact then 27 else 50), Size = UDim2.new(1, -16, 0, if compact then 16 else 24), FontFace = Theme.Fonts.button,
		TextSize = if compact then 13 else 20, TextWrapped = false, Text = "", ZIndex = 5, Parent = stage.root })
	Theme.outline(rank, nil, 0.12)
	local ladder = newLadder(stage.root, compact)
	local card = Ui.card({ Name = "Detail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 8),
		Size = UDim2.new(0, side, 1, -16), BackgroundColor3 = C.dark, Parent = body }, C.blue)
	local describe = newDetail(Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card }), compact, section.id ~= "gear" and section.id ~= "arcade")

	local tiles: { [string]: (Entry, boolean, number) -> () } = {}
	local shown: { id: string, look: string, level: number, owned: boolean }? = nil
	return function(entries, state)
		local pick = chosen[section.id] or entries[1].id
		for i, entry in entries do
			local on = entry.id == pick
			if not tiles[entry.id] then
				tiles[entry.id] = newTile(entry, i, compact, grid, function()
					chosen[section.id] = entry.id
					redraw()
				end)
			end
			tiles[entry.id](entry, on, state.coins)
			if not on then
				continue
			end
			local tier = tierOf(entry, entry.level)
			name.Text = entry.name
			rank.Text = if not entry.owned then "NOT YOURS YET"
				elseif entry.stages then `{rankName(entry, tier)}  STAGE {entry.level + 1}/{entry.max + 1}`
				else `{Tiers.get(tier).name}  LV {entry.level}/{entry.max}`
			local keeper = entry.keeper
			if keeper and entry.owned then
				rank.Text = keeper.rank
			end
			rank.TextColor3 = if keeper then C.gold else tierColor(tier)
			setRim((if keeper then keeper.color else tierColor(tier)):Lerp(C.card, 0.3))
			ladder(entry)
			local detail = describe(entry, state)
			local was = shown
			shown = { id = entry.id, look = entry.look, level = entry.level, owned = entry.owned }
			if not was or was.id ~= entry.id then
				stage.show(entry.parts(), tier)
			elseif entry.owned and not was.owned then
				stage.evolve(entry.parts(), tier, entry.arrive, math.max(1, Tiers.get(tier).grand - 1), entry.style)
				detail.punch()
			elseif entry.level > was.level and keeper then -- one more die
				stage.evolve(entry.parts(), tier, entry.arrive, 2, entry.style)
				detail.punch()
			elseif entry.level > was.level then
				if tier > tierOf(entry, was.level) then
					stage.evolve(entry.parts(), tier, Tiers.get(tier).name, Tiers.get(tier).grand, entry.style)
				else
					stage.level(if entry.look == was.look then nil else entry.parts(), tier, entry.style)
				end
				detail.punch()
			elseif was.look ~= entry.look then
				stage.show(entry.parts(), tier)
			end
		end
	end
end

-- `start` is the section to open on, and `item` the tile to show in it
function Upgrades.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?, item: string?): Panels.Panel
	local tab = start or Upgrades.Sections[1].id
	if item then
		chosen[tab] = item
	end
	local last: any = nil
	local drawn: string? = nil
	local page: (({ Entry }, any) -> ())? = nil
	local draw: (any) -> ()
	local window = SectionWindow.new(parent, compact, { title = "UPGRADES", color = C.gold, signWidth = if compact then 220 else 380,
		sections = Upgrades.Sections, close = actions.close,
		pick = function(id)
			for _, section in Upgrades.Sections :: { Section } do
				if section.id == id and section.opens then
					actions.open(section.opens)
					return
				end
			end
			tab = id
			draw(last)
		end })
	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(window.coins, state.coins)
		window.choose(tab)
		local function redraw()
			draw(last)
		end
		local _, counts = Panels.affordable(state)
		for _, section in Upgrades.Sections do
			window.badge(section.id, counts[section.id])
			if section.id == tab then
				if drawn ~= tab then
					drawn = tab
					page = newPage(section, window.body, compact, redraw)
				end
				(page :: any)(section.list(state, actions, redraw), state)
			end
		end
	end
	return { name = "upgrades", root = window.root, draw = draw }
end

return Upgrades
