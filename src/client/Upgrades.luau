-- The UPGRADES window: everything paid with coins. Tiles on the left, the chosen thing on a podium
-- in the middle (UpgradeStage.luau), and on the right what its next level brings and costs.
-- Weapons, gear and workers all climb levels in six tiers (Shared/Tiers). To add a section, add it
-- to Upgrades.Sections.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bags = require(Shared:WaitForChild("Bags"))
local Economy = require(Shared:WaitForChild("Economy"))
local Gloves = require(Shared:WaitForChild("Models"):WaitForChild("Gloves"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local Outfit = require(Shared:WaitForChild("Outfit"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Prestige = require(Shared:WaitForChild("Prestige"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))
local Tools = require(Shared:WaitForChild("Tools"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))
local Workers = require(Shared:WaitForChild("Workers"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local Rich = require(script.Parent.Rich)
local SectionWindow = require(script.Parent.SectionWindow)
local Theme = require(script.Parent.Theme)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local UpgradeStage = require(script.Parent.UpgradeStage)
local C = Theme.Colors

local Upgrades = {}

type Row = { name: string, now: string, next: string? }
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
	parts: () -> { UpgradeShow.Part }, -- as it stands on the podium
	main: Press,
	bulk: { price: number, tier: number, act: () -> () }?, -- every level up to the next tier
	extra: Press?,
}
export type Section = {
	id: string,
	label: string,
	face: string,
	icon: string,
	list: (state: any, actions: Panels.Actions, redraw: () -> ()) -> { Entry },
}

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

-- a value now and after the next level; no `next` when it stays the same
-- the rows whose number gets a picture
local ROW_KINDS = { Damage = "damage", ["Per second"] = "damage", Holds = "bag" }

local function row(name: string, now: string, following: string?): Row
	return { name = name, now = now, next = if following ~= now then following else nil }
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
	local reaches = goal == step.level + 1
	local look = Tiers.get(Tiers.of(step.level, step.max) + 1)
	local main: Press
	if state.coins >= price then
		main = { label = if reaches then "REACH " .. look.name else "UPGRADE", face = if reaches then look.face else "lime", icon = "up", act = function()
			actions.send(message, id)
		end }
	else
		main = { label = "NEED " .. Ui.number(price - state.coins), face = "grey", icon = "coin", act = function()
			short(price)
		end }
	end
	local bulk = nil
	if not reaches then
		local _, total = Rules.toNextTier(step.level, step.max, step.cost)
		bulk = { price = total, tier = Tiers.of(step.level, step.max) + 1, act = function()
			if state.coins >= total then
				actions.send(message, { id = id, tier = true })
			else
				short(total)
			end
		end }
	end
	return main, bulk, price
end

local function buying(state: any, actions: Panels.Actions, price: number, label: string, icon: string, act: () -> ()): Press
	if state.coins >= price then
		return { label = label, face = "lime", icon = icon, act = act }
	end
	return { label = "NEED " .. Ui.number(price - state.coins), face = "grey", icon = "coin", act = function()
		actions.warn("You still need", { kind = "broke", amount = math.ceil(price - state.coins) })
	end }
end

-- the three sections ---------------------------------------------------------------------

local function toolEntries(state: any, actions: Panels.Actions, redraw: () -> ()): { Entry }
	local out = {}
	local max = #Economy.Weapon.cost
	local harder = 1 + Prestige.perk(state, "damage")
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
		table.insert(rows, row("Speed", seconds(tool.interval) .. " a hit"))

		local main, bulk, price
		if mine then
			main, bulk, price = climbing(state, actions, Rules.weaponStep(state, Economy, tool.id), "upgradeTool", tool.id)
		else
			price = tool.cost
			main = buying(state, actions, tool.cost, "BUY", "coin", function()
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

-- the lines beside each gear upgrade at a level; names and icons are in Shared/GearInfo
local GEAR_ROWS: { [string]: (number, any) -> { { string } } } = {
	claw = function(at)
		local info = Economy.Upgrades.claw
		return { { "Perfect", seconds(info.perfectWindow[at + 1] * 2) }, { "Good", seconds(info.goodWindow[at + 1] * 2) },
			{ "Arrow push", percent(1 - Economy.Drift.steady * at) } }
	end,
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

local function gearEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	for _, id in Economy.GearOrder do
		local info, upgrade = GearInfo.List[id], state.upgrades[id]
		if not upgrade then
			continue
		end
		local level = upgrade.level
		local cost = (Economy.Upgrades :: any)[id].cost
		local main, bulk, price = climbing(state, actions, { level = level, max = #cost, cost = function(at)
			return cost[at + 1]
		end, set = nothing }, "buy", id)
		local rows, now, after = {}, GEAR_ROWS[id](level, state), GEAR_ROWS[id](math.min(level + 1, #cost), state)
		for i, value in now do
			rows[i] = row(value[1], value[2], after[i][2])
		end
		local bag = GearInfo.bag(id, level)
		local following = if bag then Bags.List[level + 2] else nil
		if following then
			table.insert(rows, { name = "Next bag", now = following.name })
		end
		table.insert(out, {
			id = id, name = GearInfo.name(id, level), about = if bag then bag.about else info.about,
			icon = if bag then Icons.bag(level + 1) else info.icon, owned = true, level = level, max = #cost, price = price, locked = false,
			rows = rows, perk = "A new look for your " .. string.lower(info.name), arrive = "Yours",
			look = GearInfo.look(id, level), style = id,
			parts = function()
				return GearInfo.parts(id, level)
			end,
			main = main, bulk = bulk,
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
			main = if room.cost then buying(state, actions, room.cost, "UPGRADE", "up", function()
				actions.send("expand")
			end) else { label = "MAXED", face = "grey", icon = "trophy", act = nothing },
		})
	end
	return out
end

local PACE = { cashier = "Waits", basher = "Swings every", stocker = "Restocks in" }
local PAYS = { cashier = "You keep", basher = "Parts worth", stocker = "Toy worth" }

local function workerEntries(state: any, actions: Panels.Actions): { Entry }
	local out = {}
	for _, worker in Workers.List do
		local level = state.workers[worker.id] or 0
		local hired = level > 0
		local locked = not hired and state.tier < worker.tier
		local tier = Tiers.of(level, Workers.MaxLevel)
		local now = math.max(1, level)
		local after = if hired then math.min(level + 1, Workers.MaxLevel) else now
		local rows = {}
		if worker.reach then
			table.insert(rows, row("Walk speed", tostring(worker.speed[now]), tostring(worker.speed[after])))
			table.insert(rows, row("Sweeps", worker.reach[now] .. " studs", worker.reach[after] .. " studs"))
		else
			local rate = worker.rate :: { number }
			table.insert(rows, row((PACE :: any)[worker.id], worker.work[now] .. "s", worker.work[after] .. "s"))
			table.insert(rows, row((PAYS :: any)[worker.id], percent(rate[now]), percent(rate[after])))
		end
		table.insert(rows, row("Earns", Ui.number(Workers.perMinute(now, state.tier)) .. "/min", Ui.number(Workers.perMinute(after, state.tier)) .. "/min"))
		table.insert(rows, row("Double pay", percent(Workers.lucky(now)), percent(Workers.lucky(after))))

		local main, bulk, price
		if hired then
			main, bulk, price = climbing(state, actions, Workers.step(state, worker.id), "hire", worker.id)
		elseif locked then
			local rarity = Economy.ToyTiers[worker.tier].rarity
			price = worker.cost
			main = { label = `NEEDS {string.upper(rarity)}`, face = "grey", icon = "coin", act = function()
				actions.warn(`Unlock {rarity} toys in PRIZES first.`, { kind = "locked" })
			end }
		else
			price = worker.cost
			main = buying(state, actions, worker.cost, "HIRE", "friends", function()
				actions.send("hire", worker.id)
			end)
		end
		local resting = state.resting[worker.id] == true
		table.insert(out, {
			id = worker.id, name = `{worker.name} the {worker.job}`, about = worker.about, icon = worker.icon, owned = hired,
			level = level, max = Workers.MaxLevel, price = price, locked = locked, rows = rows, arrive = "Hired",
			perk = `+{percent(Workers.Station.lucky)} chance of double pay`, look = `{worker.id}{tier}`, style = "worker",
			parts = function()
				local model = Outfit.build(worker.cast, tier, CFrame.identity)
				local parts = UpgradeShow.fromModel(model)
				model:Destroy()
				return UpgradeShow.fit(parts)
			end,
			main = main, bulk = bulk,
			extra = if hired then { label = if resting then "BACK TO WORK" else "TAKE A BREAK", face = if resting then "cyan" else "grey", act = function()
				actions.send("restWorker", worker.id)
			end } else nil,
		})
	end
	return out
end

Upgrades.Sections = {
	{ id = "tools", label = "WEAPONS", face = "orange", icon = "hammer", list = toolEntries },
	{ id = "gear", label = "GEAR", face = "lime", icon = "up", list = gearEntries },
	{ id = "workers", label = "WORKERS", face = "cyan", icon = "friends", list = workerEntries },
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
local ROW_ICONS = { Damage = "power", ["Per second"] = "speed", ["Double hits"] = "double", Recharge = "timer", Speed = "speed", Holds = "bag" }

local function tipOf(entry: Entry, coins: number): TooltipCard.Tip
	local tier = Tiers.of(entry.level, entry.max)
	local rows: { TooltipCard.Row } = {}
	for _, info in entry.rows do
		table.insert(rows, { icon = ROW_ICONS[info.name] or "level", name = info.name, value = info.now, gain = if info.next then "to " .. info.next else nil })
	end
	if entry.price then
		table.insert(rows, { icon = "coin", name = if entry.owned then "Next level" else "Price", value = Ui.number(entry.price),
			color = if entry.locked then C.muted elseif coins >= entry.price then C.green else C.red })
	end
	return { title = entry.name, kicker = if entry.owned then Tiers.get(tier).name elseif entry.locked then "Locked" else "Not yours yet", icon = entry.icon,
		color = tierColor(tier), glow = tier + 1, count = if not entry.owned then nil elseif entry.level >= entry.max then "MAX" else `LV{entry.level}`,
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
		setIcon(now.icon)
		local tier = Tiers.of(now.level, now.max)
		local can = now.price ~= nil and not now.locked and coins >= now.price
		local key = `{tier}{on}{now.owned}{can}`
		setTag(if now.owned then (if now.level >= now.max then "MAX" else `LV {now.level}`) elseif now.locked then "LOCKED" else Ui.number(now.price or 0),
			if now.owned or now.locked then "" else "coins")
		if key == shown then
			return
		end
		shown = key
		local color = tierColor(tier)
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
	for tier = 1, Tiers.Top do
		local cell = Ui.clear({ Position = UDim2.fromScale((tier - 1) * each, 0), Size = UDim2.new(each, -4, 1, 0), Parent = holder })
		names[tier] = Ui.text({ Size = UDim2.new(1, 0, 1, if compact then -10 else -14), FontFace = Theme.Fonts.button, TextSize = if compact then 11 else 15,
			TextWrapped = false, Text = Tiers.get(tier).name, Parent = cell })
		Theme.outline(names[tier], nil, 0.14)
		pips[tier] = Ui.clear({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, if compact then 8 else 12), Parent = cell })
	end
	local built, shown = 0, ""
	local blocks: { Frame } = {}
	return function(entry)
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
	local rowY, rowHeight, gap = if compact then 34 else 54, if compact then 19 else 29, if compact then 2 else 4
	local rows = {}
	for i = 1, ROWS do
		local line = Ui.box({ Name = "Row" .. i, Position = UDim2.fromOffset(pad, rowY + (i - 1) * (rowHeight + gap)), Size = UDim2.new(1, -pad * 2, 0, rowHeight),
			BackgroundColor3 = C.card, Parent = parent }, 6)
		local size = if compact then 11 else 15
		local name = Ui.text({ Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.5, -8, 1, 0), FontFace = Theme.Fonts.body, TextSize = size,
			TextColor3 = C.muted, TextWrapped = false, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = line })
		local _, setValue, value = Amount.new(line, { size = size, align = Enum.HorizontalAlignment.Right,
			props = { Name = "Figure", Position = UDim2.fromScale(0.3, 0), Size = UDim2.new(0.7, -8, 1, 0) } })
		rows[i] = { line = line, name = name, value = value, set = setValue }
	end
	-- from the bottom up: a small button, a whole tier, one level, the price
	local small, middle, big = if compact then 27 else 40, if compact then 30 else 46, if compact then 42 else 66
	local between = if compact then 5 else 9
	local floor = pad + (if extras then small + between else 0) -- gear has no small button
	local extra = Ui.button({ parent = parent, face = "grey", text = "", glow = false, size = UDim2.new(1, -pad * 2, 0, small), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -pad), textSize = if compact then 13 else 19 }, function()
		if current.extra then
			current.extra.act()
		end
	end)
	extra.root.Name = "Extra"
	local bulk = Ui.button({ parent = parent, face = "yellow", text = "", glow = false, size = UDim2.new(1, -pad * 2, 0, middle), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -floor), textSize = if compact then 14 else 20 }, function()
		if current.bulk then
			current.bulk.act()
		end
	end)
	bulk.root.Name = "Tier"
	local act = Ui.button({ parent = parent, face = "lime", text = "", icon = "up", size = UDim2.new(1, -pad * 2, 0, big), anchor = Vector2.new(0, 1),
		position = UDim2.new(0, pad, 1, -floor - middle - between), textSize = if compact then 18 else 28 }, function()
		current.main.act()
	end)
	act.root.Name = "Act"
	local tag = Ui.clear({ Name = "Price", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -floor - middle - big - between - 2),
		Size = UDim2.new(1, -pad * 2, 0, if compact then 22 else 32), Parent = parent })
	local coin = Icons.new("coin", if compact then 18 else 28, tag)
	coin.AnchorPoint, coin.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	local price = Ui.text({ Position = UDim2.fromOffset(if compact then 22 else 34, 0), Size = UDim2.new(0.5, 0, 1, 0), FontFace = Theme.Fonts.value,
		TextSize = if compact then 16 else 25, TextWrapped = false, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = tag })
	local wait = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.55, 1), FontFace = Theme.Fonts.body,
		TextSize = if compact then 10 else 14, TextColor3 = C.muted, TextWrapped = false, Text = "", TextXAlignment = Enum.TextXAlignment.Right, Parent = tag })

	local ahead = Ui.box({ Name = "NextTier", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -floor - middle - big - between - 40),
		Size = UDim2.new(1, -pad * 2, 0, 50), BackgroundColor3 = C.card, Visible = not compact, Parent = parent }, 6)
	local aheadBar = Ui.box({ Size = UDim2.new(0, 5, 1, 0), Parent = ahead }, 2)
	local perk = Ui.text({ Name = "Perk", Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -16, 1, 0), FontFace = Theme.Fonts.body, TextSize = 15,
		RichText = true, TextColor3 = C.soft, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = ahead })

	local punched = { punch = function()
		for i, one in rows do
			if one.line.Visible and current.rows[i].next or i == 1 then
				Anim.punch(one.line, 1.08)
			end
		end
		Anim.punch(act.body, 1.12)
		Particles.screen("coins", act.root, UDim2.fromScale(0.5, 0.5), { scale = if compact then 0.7 else 1 })
	end }
	return function(entry, state)
		current = entry
		about.Text = Rich.marks(entry.about, C.green)
		for i, one in rows do
			local info = entry.rows[i]
			one.line.Visible = info ~= nil
			if info then
				one.name.Text = info.name
				one.set(if info.next then `{info.now} {Rich.paint("> " .. string.gsub(info.next, ">", ""), C.green)}` else info.now, ROW_KINDS[info.name] or "")
				one.value.TextColor3 = if info.next then C.text else C.gold
			end
		end
		local tier = Tiers.of(entry.level, entry.max)
		if entry.level >= entry.max then
			perk.Text = Rich.paint("COSMIC", tierColor(Tiers.Top)) .. ": as good as it gets"
		elseif not entry.owned then
			perk.Text = if tier > 0 then `Arrives as {Rich.paint(Tiers.get(tier).name, tierColor(tier))}, level {entry.level}` else entry.about
		else
			perk.Text = `{Rich.paint(Tiers.get(tier + 1).name, tierColor(tier + 1))} at level {Tiers.start(tier + 1, entry.max)}: {entry.perk}`
		end
		aheadBar.BackgroundColor3 = tierColor(if entry.owned then math.min(tier + 1, Tiers.Top) else tier)
		act.label.Text = entry.main.label
		act.setFace(entry.main.face)
		if entry.main.icon then
			act.setIcon(entry.main.icon)
		end
		tag.Visible = entry.price ~= nil
		if entry.price then
			price.Text = Ui.number(entry.price)
			price.TextColor3 = if entry.locked then C.muted elseif state.coins >= entry.price then C.cream else C.red
			local minutes = entry.price / Economy.Income[state.tier]
			wait.Text = if minutes < 0.75 then "under a minute" elseif minutes > 59 then "over an hour" else `{math.floor(minutes + 0.5)} min of play`
		end
		bulk.root.Visible = entry.bulk ~= nil
		if entry.bulk then
			local look = Tiers.get(entry.bulk.tier)
			bulk.label.Text = `TO {look.name}: {Ui.number(entry.bulk.price)}`
			bulk.setIcon("coin")
			bulk.setFace(if state.coins >= entry.bulk.price then look.face else "grey")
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
	local stage = UpgradeStage.new(body, { position = UDim2.fromOffset(left + gap, 8), size = UDim2.new(1, -left - side - gap * 2 - 8, 1, -16) })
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
	local describe = newDetail(Ui.clear({ Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = card }), compact, section.id ~= "gear")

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
			local tier = Tiers.of(entry.level, entry.max)
			name.Text = entry.name
			rank.Text = if not entry.owned then (if section.id == "workers" then "NOT HIRED YET" else "NOT YOURS YET")
				else `{Tiers.get(tier).name}  LV {entry.level}/{entry.max}`
			rank.TextColor3 = tierColor(tier)
			setRim(tierColor(tier):Lerp(C.card, 0.3))
			ladder(entry)
			local detail = describe(entry, state)
			local was = shown
			shown = { id = entry.id, look = entry.look, level = entry.level, owned = entry.owned }
			if not was or was.id ~= entry.id then
				stage.show(entry.parts(), tier)
			elseif entry.owned and not was.owned then
				stage.evolve(entry.parts(), tier, entry.arrive, math.max(1, Tiers.get(tier).grand - 1), entry.style)
				detail.punch()
			elseif entry.level > was.level then
				if tier > Tiers.of(was.level, entry.max) then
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
