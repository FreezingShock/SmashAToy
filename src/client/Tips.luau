-- What the shared tooltips say (Tooltip.luau shows them, TooltipCard.luau draws them). Every number is
-- worked out from the server's last state, by the same rules the server uses. A window with its own
-- list of things (UPGRADES, ITEMS) makes its tips from that list instead.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bags = require(Shared:WaitForChild("Bags"))
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))
local Goals = require(Shared:WaitForChild("Goals"))
local HitsLeft = require(Shared:WaitForChild("HitsLeft"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local SprintRules = require(Shared:WaitForChild("Sprint"))
local Store = require(Shared:WaitForChild("Store"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))

local Icons = require(script.Parent.Icons)
local Rich = require(script.Parent.Rich)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

type Tip = TooltipCard.Tip
type Row = TooltipCard.Row

local Tips = {}

local state: any = nil
local more: { buys: number, rewards: number } = { buys = 0, rewards = 0 }

-- the server's state, and what the screen has counted from it: things to buy and rewards to claim
function Tips.setState(s: any, counted: { buys: number, rewards: number }?)
	state = s
	more = counted or more
end

-- while helping in somebody's Arcade the health bar shows their toy
local visited: any = nil
function Tips.setToy(s: any?)
	visited = s
end

-- words ------------------------------------------------------------------------------

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function percent(share: number): string
	return `{math.floor(share * 1000 + 0.5) / 10}%`
end

local function seconds(value: number): string
	return `{math.floor(value * 100 + 0.5) / 100}s`
end

local function times(value: number): string
	return `x{math.floor(value * 100 + 0.5) / 100}`
end

local function clock(value: number): string
	local left = math.max(0, math.ceil(value))
	return string.format("%d:%02d", left // 60, left % 60)
end

local function coins(value: number): string
	return `\{coin} {Ui.number(math.floor(value + 1e-6))}`
end

-- "CLICK TO OPEN", in the words of what the player holds
function Tips.press(what: string): string
	local ok, kind = pcall(function()
		return UserInputService:GetLastInputType().Name
	end)
	local verb = if ok and string.find(kind, "Gamepad") then "PRESS A" elseif ok and kind == "Touch" then "TAP" else "CLICK"
	return `{verb} TO {what}`
end

local function tierOf(rarity: string): number
	return table.find(Rarity.Order, rarity) or 1
end

local function sellRate(): number
	return (state and state.sellRate) or 1
end

-- the menu tray ------------------------------------------------------------------------

local MENU: { [string]: { text: string, rows: ((any) -> { Row })? } } = {
	shop = { text = "Bundles, passes and boosts for Robux. You never need any of them to win." },
	upgrades = { text = "Level up weapons, gear and workers with coins.", rows = function(s)
		return { { icon = "up", name = "Ready to buy", value = tostring(more.buys), color = if more.buys > 0 then C.green else C.muted },
			{ icon = "coin", name = "You have", value = Ui.number(s.coins) } }
	end },
	machine = { text = "Every toy you can win, what a play costs, and the full odds.", rows = function(s)
		local rarity = s.tiers[s.tier].rarity
		return { { icon = "machine", name = "Newest machine", value = rarity, color = Tag.rarity(rarity).color:Lerp(C.text, 0.35) },
			{ icon = "ticket", name = "Free plays", value = tostring(s.tickets or 0) } }
	end },
	book = { text = "Your collection. Fill a set to earn coins.", rows = function(s)
		local found, all = 0, 0
		for _, tier in s.tiers do
			for _, toy in tier.toys do
				all += 1
				found += if toy.won > 0 then 1 else 0
			end
		end
		return { { icon = "toys", name = "Toys found", value = `{found} of {all}` },
			{ icon = "gift", name = "Rewards waiting", value = tostring(more.rewards), color = if more.rewards > 0 then C.green else C.muted } }
	end },
	rewards = { text = "Chests for time played, perks for members and gifts for bringing friends.", rows = function(s)
		local r = s.rewards or { ready = 0, friends = {} }
		return { { icon = "gift", name = "Ready to open", value = tostring(r.ready), color = if r.ready > 0 then C.green else C.muted },
			{ icon = "friends", name = "Friends here", value = tostring(#r.friends), color = if #r.friends > 0 then C.green else C.muted } }
	end },
	items = { text = "Pick the toy, the bag and the weapon you want to use.", rows = function(s)
		return { { icon = "toys", name = "Toys in line", value = `{#s.stash} of {s.stashMax}` },
			{ icon = "bag", name = "Bag space used", value = `{Ui.number(math.floor(s.bagVoxels))} / {Ui.number(s.capacity)}` } }
	end },
}

-- a button of Windows.Buttons; the title screen shows some before there is a state, so the numbers may be missing
function Tips.menu(info: { text: string, face: string, icon: string, opens: string? }): Tip
	local page = MENU[info.opens or ""]
	if not page then
		return { title = "My Arcade", kicker = "Teleport", icon = info.icon, face = info.face, text = "Takes you straight back to your own room.",
			hint = Tips.press("GO HOME") }
	end
	return { title = string.gsub(string.lower(info.text), "^%l", string.upper), kicker = "Menu", icon = info.icon, face = info.face,
		text = page.text, rows = if state and page.rows then page.rows(state) else nil, hint = Tips.press("OPEN") }
end

-- PLAY on the title screen
function Tips.play(): Tip
	local rows: { Row }? = nil
	if state then
		rows = { { icon = "coin", name = "You have", value = Ui.number(state.coins) },
			{ icon = "ticket", name = "Free plays", value = tostring(state.tickets or 0) } }
	end
	return { title = "Play", kicker = "Smash a Toy", icon = "play", face = "lime", glow = 4, text = "Win a toy, smash it, sell the parts and grow your Arcade.",
		rows = rows, hint = Tips.press("START") }
end

-- the head of the player list
function Tips.players(): Tip
	return { title = "Players", kicker = "Leaderboard", icon = "leaderboard", face = "violet",
		text = "Everyone here, most rebirths first, and the Arcade they are in. Pick a player for their card.", hint = Tips.press("SHOW OR HIDE") }
end

function Tips.settings(): Tip
	return { title = "Settings", kicker = "Menu", icon = "gear", face = "violet", text = "Sound, camera, particles and flashing.",
		hint = Tips.press("OPEN") }
end

-- the title screen's own pages
local TITLE = {
	howto = { title = "How to play", icon = "help", face = "cyan", text = "The loop in four steps, and the controls for what you are holding." },
	progress = { title = "Progress", icon = "trophy", face = "lime", text = "Toys found, weapons owned and everything else you have so far." },
	changelog = { title = "Changelog", icon = "quests", face = "violet", text = "What changed in each update." },
}

function Tips.title(id: string, version: string?): Tip
	local page = TITLE[id]
	return { title = page.title, kicker = if id == "changelog" and version then "v" .. version else "Menu", icon = page.icon,
		face = page.face, text = page.text, hint = Tips.press("OPEN") }
end

-- the top right corner --------------------------------------------------------------------

function Tips.coins(): Tip?
	if not state then
		return nil
	end
	local rows: { Row } = {
		{ icon = "deal", name = "Buyer deal", value = times((state.stats and state.stats.buyer) or 1) },
		{ icon = "toys", name = "Toy bonus", value = `+{percent(state.toyBonus or 0)}` },
	}
	local tip: Tip = { title = "Coins", kicker = Ui.number(state.coins), icon = "coins", color = C.gold, glow = 3,
		text = "Sell toy parts to earn them. They pay for plays and everything in UPGRADES.", rows = rows }
	local unlock = Goals.unlock(state)
	if unlock then
		table.insert(rows, { icon = unlock.icon, name = "Save for", value = unlock.name, color = C.text })
		table.insert(rows, { icon = "unlock", name = "It costs", value = coins(unlock.cost), color = if unlock.ready then C.green else nil })
		tip.bar = { share = unlock.progress, face = if unlock.ready then "lime" else "yellow" }
	end
	return tip
end

function Tips.bag(): Tip?
	if not state then
		return nil
	end
	local bag = Bags.List[state.bag]
	local share = math.clamp(state.bagVoxels / state.capacity, 0, 1)
	local full = state.bagVoxels >= state.capacity
	local magnet = (state.stats and state.stats.magnet) or 1
	if state.store then
		magnet *= Store.perk("reach", state.store.passes, state.store.boosts)
	end
	local cores = 0
	for _, n in state.bagCores or {} do
		cores += n
	end
	return { title = bag.name, kicker = "Your bag", icon = Icons.bag(state.bag), color = if full then C.red else rgb(bag.color), glow = if full then 3 else 1,
		text = if full then Rich.paint("It is full!", C.red) .. " Loose parts stay on the floor until you sell." else bag.about,
		bar = { share = share, face = if full then "red" elseif share >= 0.8 then "yellow" else "cyan" },
		rows = {
			{ icon = "bag", name = "Space used", value = `{Ui.number(math.floor(state.bagVoxels + 1e-6))} / {Ui.number(state.capacity)}` },
			{ icon = "coin_bag", name = "Sells for", value = coins(state.bagValue) },
			{ icon = "core", name = "Cores inside", value = tostring(cores) },
			{ icon = "magnet", name = "Grabs parts from", value = `{math.floor(bag.reach * magnet * 10 + 0.5) / 10} studs` },
		},
		lines = { "{info} Bigger bags are in UPGRADES" } }
end

-- a Core of this rarity, being carried
function Tips.core(rarity: string): Tip?
	local count = if state and state.bagCores then state.bagCores[rarity] or 0 else 0
	if count <= 0 then
		return nil
	end
	local tier = tierOf(rarity)
	local cracker = (state.stats and state.stats.core) or 1
	local each = Economy.ToyTiers[tier].value * Economy.CoreShare * Economy.CoreBonus * cracker * sellRate()
	return { title = `{rarity} Core`, kicker = "In your bag", icon = "core", rarity = rarity, count = `x{count}`,
		text = `The heart of {if string.find(rarity, "^[AEIOU]") then "an" else "a"} {string.lower(rarity)} toy, and the part worth the most.`,
		rows = {
			{ icon = "coin", name = "A plain one pays", value = coins(each) },
			{ icon = "core", name = "Core cracker", value = times(cracker) },
			{ icon = "ticket", name = "Ticket chance", value = percent(Economy.Tickets.chance[tier]) },
		},
		lines = { "{shiny} Traits and sizes make it worth more" } }
end

-- `left` is the seconds to the next one
function Tips.ticket(left: number): Tip?
	if not state then
		return nil
	end
	local every = state.ticketEvery or Economy.Tickets.every
	return { title = "Claw Tickets", kicker = "Free plays", icon = "ticket", color = C.gold, glow = 3, count = `x{state.tickets or 0}`,
		text = `One ticket is one free play on your {state.tiers[state.tier].rarity} machine, the newest you have.`,
		bar = { share = math.clamp(1 - left / every, 0, 1), face = "yellow" },
		rows = {
			{ icon = "timer", name = "Next one in", value = clock(left) },
			{ icon = "ticket", name = "One every", value = `{math.floor(every / 60 + 0.5)} min` },
		},
		lines = { "{core} Toy Cores can drop one too" } }
end

function Tips.capsule(): Tip?
	if not state then
		return nil
	end
	local every, done = Economy.Drop.every, state.capsuleToys or 0
	return { title = "Capsules", kicker = "Toy Drop", icon = "capsule", color = C.pink, glow = 3, count = `x{state.capsules or 0}`,
		text = "One capsule is one drop on your Toy Drop machine. Every drop wins a toy.",
		bar = { share = done / every, face = "pink" },
		rows = {
			{ icon = "hammer", name = "Next one", value = `{done} of {every} toys` },
		},
		lines = { "Smash toys yourself to make them" } }
end

function Tips.fuse(): Tip?
	if not state then
		return nil
	end
	return { title = "Fuses", kicker = "Toy Cannon", icon = "fuse", color = C.orange, glow = 3, count = `x{state.fuses or 0}`,
		text = `One fuse is one round on your Toy Cannon: {Economy.Cannon.balls} balls, and you always win a toy.`,
		lines = { "Start a frenzy to make one" } }
end

-- a step on the Toy Cannon's upgrade board
function Tips.cannonStep(tier: number, stage: number, total: number?, here: boolean, needs: boolean): Tip?
	if not state then
		return nil
	end
	local info, rarity = Economy.ToyTiers[tier], Rarity.Order[tier]
	local rows: { Row } = { { icon = "coin_bag", name = "Toys pay about", value = coins(info.value * Economy.Worth * Economy.StageValue[stage]) } }
	if total then
		table.insert(rows, { icon = "up", name = "To get here", value = coins(total), color = if state.coins >= total then C.green else C.red })
	end
	local claw = Rarity.Order[math.max(tier, Economy.Cannon.needs)]
	return { title = `{rarity} {string.rep("I", stage)}`, kicker = if here then "You are here" elseif total then "Toy Cannon upgrade" elseif needs then "Locked" else "Yours", icon = "fuse", rarity = rarity,
		text = if needs then `Upgrade your claw machine to {claw} first.` elseif stage == 1 then `Shoot {rarity} toys.` else "Its toys pay more.", rows = rows,
		hint = if total then Tips.press("PICK IT") else nil }
end

-- a step on Toy Drop's upgrade board; `needs` is the claw it waits for
function Tips.dropStep(tier: number, stage: number, total: number?, here: boolean, needs: boolean): Tip?
	if not state then
		return nil
	end
	local info, rarity = Economy.ToyTiers[tier], Rarity.Order[tier]
	local rows: { Row } = {
		{ icon = "coin_bag", name = "Toys pay about", value = coins(info.value * Economy.Worth * Economy.StageValue[stage]) },
		{ icon = "star", name = "Gold pegs", value = tostring(Economy.Drop.litPegs[stage]) },
	}
	if total then
		table.insert(rows, { icon = "up", name = "To get here", value = coins(total), color = if state.coins >= total then C.green else C.red })
	end
	return { title = `{rarity} {string.rep("I", stage)}`, kicker = if here then "You are here" elseif total then "Toy Drop upgrade" elseif needs then "Locked" else "Yours", icon = "capsule", rarity = rarity,
		text = if needs then `Upgrade your claw machine to {rarity} first.` elseif stage == 1 then `Drops {rarity} toys.` else `Its toys pay more, with more gold pegs.`, rows = rows,
		hint = if total then Tips.press("PICK IT") else nil }
end

-- `left` and `whole` are seconds
function Tips.boost(id: string, left: number, whole: number): Tip?
	if left <= 0 then
		return nil
	end
	local boost = Store.Boosts[id]
	local item = Store.get(boost.item) :: any
	return { title = boost.name, kicker = "Boost", icon = item.icon, face = item.hue, glow = 4, text = Rich.marks(boost.about, C.green),
		bar = { share = left / whole, face = item.hue },
		rows = {
			{ icon = "timer", name = "Time left", value = if left < 3600 then clock(left) else Store.minutes(math.ceil(left / 60)) },
			{ icon = item.icon, name = "Out of", value = Store.minutes(math.ceil(whole / 60)) },
		},
		lines = { "{bell} It only runs down while you play" } }
end

-- something bought that is used once
function Tips.charge(id: string, count: number): Tip
	local charge = Store.Charges[id]
	local item = Store.get(charge.item) :: any
	return { title = charge.name, kicker = if count == 1 then "1 use" else `{count} uses`, icon = item.icon, face = item.hue, glow = 4,
		text = Rich.marks(charge.about, C.green), lines = { "{check} Yours until you use it" }, hint = Tips.press("USE IT") }
end

function Tips.sprint(): Tip
	local faster = SprintRules.Speed / StarterPlayer.CharacterWalkSpeed - 1
	return { title = "Sprint", kicker = "Stamina", icon = "speed", face = "cyan",
		rows = {
			{ icon = "speed", name = "Faster by", value = `{math.floor(faster * 100 + 0.5)}%` },
			{ icon = "timer", name = "A full bar lasts", value = seconds(SprintRules.Seconds) },
			{ icon = "heart", name = "Refills in", value = seconds(SprintRules.Refill) },
		},
		hint = if UserInputService.TouchEnabled then "TAP TO RUN OR WALK" else "HOLD SHIFT TO RUN" }
end

-- weapons -----------------------------------------------------------------------------------

-- `key` is its number on the tray; `held` whether it is in hand
function Tips.weapon(id: string, key: string?, held: boolean): Tip?
	local tool = Tools.get(id)
	if not tool or not state then
		return nil
	end
	local level, max = Rules.toolLevel(state, id), #Economy.Weapon.cost
	local tier = Tiers.of(level, max)
	local double, left = Rules.toolPerk(Economy, tool, level)
	local damage = Rules.shownDamage(Economy, state, tool)
	local rows: { Row } = { { icon = "power", name = "Damage", value = Ui.number(damage) } }
	if tool.cooldown > 0 then
		table.insert(rows, { icon = "timer", name = "Recharge", value = seconds(tool.cooldown * left) })
	else
		table.insert(rows, { icon = "speed", name = "Hits a second", value = tostring(math.floor(10 / tool.interval + 0.5) / 10) })
		if double > 0 then
			table.insert(rows, { icon = "double", name = "Double hits", value = percent(double) })
		end
	end
	local hits = HitsLeft.count(state, tool)
	if hits then
		table.insert(rows, { icon = "toys", name = "Hits for this toy", value = `about {Ui.number(math.ceil(hits))}` })
	end
	local cost = Rules.weaponCost(state, Economy, level)
	if cost then
		table.insert(rows, { icon = "up", name = "Next level", value = coins(cost), color = if state.coins >= cost then C.green else nil })
	end
	local look = Tiers.get(tier)
	return { title = tool.name, kicker = if held then `{look.name}, in hand` else `{look.name} weapon`, icon = id, color = rgb(look.glow), glow = tier + 1,
		count = if cost then `LV{level}` else "MAX", text = tool.about, rows = rows,
		hint = if held then nil elseif key then `PRESS {key} TO USE` else Tips.press("USE") }
end

-- toys -----------------------------------------------------------------------------------------

-- the labels of a toy, without their odds
local function tagsOf(rarity: string?, trait: string?, size: string?): { Tag.Spec }
	local tags = {}
	for _, spec in { if rarity then Tag.rarity(rarity) else false, Tag.size(size) or false, Tag.trait(trait) or false } :: { any } do
		if spec then
			spec.value = nil
			table.insert(tags, spec)
		end
	end
	return tags
end

-- the toy on the smash pad
function Tips.toy(): Tip?
	local toy = (visited or state) and (visited or state).toy
	if not toy then
		return nil
	end
	local core = toy.core or 0
	local share = math.clamp((toy.left - core) / math.max(1, toy.total - core), 0, 1)
	local rows: { Row } = {
		{ icon = "heart", name = "Left to smash", value = `{math.ceil(share * 100 - 1e-6)}%` },
	}
	if toy.power then
		table.insert(rows, { icon = "power", name = "Toughness", value = Ui.number(toy.power) })
	end
	local tier = tierOf(toy.rarity)
	local whole = Economy.ToyTiers[tier].value * (toy.mult or 1) * Traits.value(toy.trait, toy.size) * sellRate()
	local cracker = (state.stats and state.stats.core) or 1
	table.insert(rows, { icon = "core", name = "Its Core pays", value = coins(whole * Economy.CoreShare * Economy.CoreBonus * cracker) })
	table.insert(rows, { icon = "ticket", name = "Ticket chance", value = percent(Economy.Tickets.chance[tier]) })
	return { title = toy.name, kicker = "On your smash pad", toy = { id = toy.id, trait = toy.trait }, rarity = toy.rarity,
		tags = tagsOf(toy.rarity, toy.trait, toy.size), bar = { share = share, face = if share > 0.55 then "lime" elseif share > 0.25 then "yellow" else "red" }, rows = rows }
end

-- a toy in a list of winnable ones: `toy` is one of state.tiers[n].toys
function Tips.prize(toy: { id: string, name: string, won: number, bonus: number }, rarity: string, hint: string?): Tip
	local tier = tierOf(rarity)
	local found = toy.won > 0
	return { title = toy.name, kicker = if found then `{rarity} toy` else `{rarity}, not won yet`, toy = { id = toy.id, unknown = not found }, rarity = rarity,
		text = if found then "Yours for good. Its bonus counts on every sale." else `Win it once for {Rich.paint(`+{percent(toy.bonus)}`, C.green)} on every sale, for good.`,
		rows = {
			{ icon = "trophy", name = "Times won", value = Ui.number(toy.won) },
			{ icon = "coin_bag", name = "Parts pay about", value = coins(Economy.ToyTiers[tier].value * Economy.Worth) },
			{ icon = "ticket", name = "Ticket chance", value = percent(Economy.Tickets.chance[tier]) },
		},
		hint = hint }
end

-- one shelf of PRIZES: `tier` is one of state.tiers
function Tips.shelf(tier: any): Tip?
	if not state then
		return nil
	end
	local index = tierOf(tier.rarity)
	local open = index <= state.tier
	local found = 0
	for _, toy in tier.toys do
		found += if toy.won > 0 then 1 else 0
	end
	return { title = `{tier.rarity} Machine`, kicker = if open then "Claw machine" else "Locked", icon = "machine", rarity = tier.rarity,
		text = if open then nil else "Upgrade at the sign beside your claw machine to open it.",
		bar = { share = found / math.max(1, #tier.toys), face = if found == #tier.toys then "lime" else "cyan" },
		rows = {
			{ icon = "toys", name = "Toys won", value = `{found} of {#tier.toys}` },
			{ icon = "claw", name = "A play costs", value = if tier.ticket then "{ticket} 1 ticket" else coins(Economy.ToyTiers[index].playCost) },
			{ icon = "coin_bag", name = "Toys pay about", value = coins(Economy.ToyTiers[index].value * Economy.Worth * Economy.StageValue[tier.stage or 1]) },
		} }
end

-- the toys waiting for the pad
function Tips.queue(): Tip?
	if not state then
		return nil
	end
	local rows: { Row } = {}
	for i = 1, math.min(5, #state.stash) do
		local toy = state.stash[i]
		table.insert(rows, { icon = `shard_{string.lower(toy.rarity)}`, name = Traits.title(toy.name, toy.trait, toy.size), value = "",
			color = Tag.rarity(toy.rarity).color:Lerp(C.text, 0.45) })
	end
	return { title = "Toys in Line", kicker = "Up next", icon = "toys", face = if #rows > 0 then "cyan" else "grey", count = `{#state.stash}/{state.stashMax}`,
		text = if #rows > 0 then nil else "Nothing is waiting. Win toys from your claw machine to fill the line.", rows = rows,
		lines = if #rows > 0 then { "{bag} Swap the order in ITEMS" } else nil }
end

-- a trait or a size, wherever its label stands: `kind` is "trait" or "size"
function Tips.variant(kind: string, id: string): Tip?
	local info: any = if kind == "size" then Traits.size(id) else Traits.get(id)
	if not info then
		return nil
	end
	local numbers = (if kind == "size" then Economy.Sizes else Economy.Traits :: any)[id]
	local change = math.floor((numbers.health - 1) * 100 + 0.5)
	local rare = numbers.oneIn
	local rows: { Row } = {
		{ icon = "luck", name = "Chance", value = `1 in {Ui.number(rare)}` },
		{ icon = "coin", name = "Worth", value = times(numbers.value) },
		{ icon = "heart", name = "Toughness", value = if change == 0 then "same" else `{if change > 0 then "+" else ""}{change}%`,
			color = if change > 0 then C.red elseif change < 0 then C.green else nil },
	}
	if id == "colossal" then
		table.insert(rows, { icon = "bag", name = "Bag space", value = times(Economy.ColossalBulk) })
	end
	return { title = info.name, kicker = if kind == "size" then "Toy size" else "Toy trait", icon = `{kind}_{id}`, color = rgb(info.color),
		glow = if rare >= 1000 then 7 elseif rare >= 400 then 6 elseif rare >= 200 then 5 elseif rare >= 80 then 4 else 2,
		text = if kind == "size" then "Rolled for each toy. It multiplies with a trait." else "Rolled for each toy. It multiplies with a size.", rows = rows }
end

-- the traits and size of the toy on the pad: one label at a time, or both on a phone's joined label
function Tips.padVariant(kind: string?): Tip?
	local toy = state and state.toy
	if not toy then
		return nil
	end
	if kind then
		return Tips.variant(kind, if kind == "size" then toy.size else toy.trait)
	end
	if not (toy.trait and toy.size) then
		return if toy.trait then Tips.variant("trait", toy.trait) elseif toy.size then Tips.variant("size", toy.size) else nil
	end
	local trait, size = Traits.get(toy.trait) :: any, Traits.size(toy.size) :: any
	return { title = Traits.prefix(toy.trait, toy.size), kicker = "Trait and size", icon = `trait_{toy.trait}`, color = rgb(trait.color), glow = 5,
		tags = tagsOf(nil, toy.trait, toy.size),
		rows = {
			{ icon = `trait_{toy.trait}`, name = `{trait.name} worth`, value = times(trait.value) },
			{ icon = `size_{toy.size}`, name = `{size.name} worth`, value = times(size.value) },
			{ icon = "coin", name = "Together", value = times(Traits.value(toy.trait, toy.size)), color = C.green },
		} }
end

function Tips.meter(): Tip?
	if not state then
		return nil
	end
	return { title = "Smash Meter", kicker = "Frenzy", icon = "hammer", face = "orange", glow = 3,
		text = `Hits fill it. A full one starts a {Rich.paint("FRENZY", C.gold)}: every weapon swings much faster.`,
		rows = { { icon = "timer", name = "A frenzy lasts", value = seconds((state.stats and state.stats.frenzy) or Economy.Upgrades.frenzy.seconds[1]) } },
		lines = { "{up} Frenzy battery in UPGRADES adds time" } }
end

-- the TEAM label under the health bar
function Tips.team(): Tip?
	return { title = "Smashing Together", kicker = "Team", icon = "friends", face = "lime",
		text = `Every hit is stronger while more of you smash this toy. Land two hits at the same moment for a {Rich.paint("TEAM HIT", C.green)}!`,
		rows = { { icon = "power", name = "Each extra smasher", value = `+{math.floor(Config.Coop.Boost * 100 + 0.5)}%` },
			{ icon = "hammer", name = "A team hit", value = `x{Config.Coop.TeamHit}` },
			{ icon = "bag", name = "A helper's own parts", value = `{math.floor(Config.Coop.Share * 100 + 0.5)}%` } },
		lines = { "The owner keeps all their parts and the Core" } }
end

-- a step of the loop on the guide card
function Tips.step(index: number): Tip
	local step = Goals.Steps[index]
	return { title = string.gsub(string.lower(step.name), "^%l", string.upper), kicker = `Step {index} of {#Goals.Steps}`, icon = step.icon, face = step.face, text = step.tip }
end

-- the thing to save for, in the guide's drawer
function Tips.unlock(): Tip?
	local unlock = if state then Goals.unlock(state) else nil
	if not unlock then
		return nil
	end
	local short = math.max(0, unlock.cost - state.coins)
	return { title = unlock.name, kicker = if unlock.ready then "You can buy it now" else "Saving for", icon = unlock.icon, face = if unlock.ready then "lime" else "yellow",
		glow = if unlock.ready then 4 else 2, bar = { share = unlock.progress, face = if unlock.ready then "lime" else "yellow" },
		rows = {
			{ icon = "unlock", name = "It costs", value = coins(unlock.cost) },
			{ icon = "coin_bag", name = "Still to earn", value = if short > 0 then coins(short) else "nothing", color = if short > 0 then nil else C.green },
		},
		lines = { if unlock.focus then "{up} In UPGRADES" else "{claw} At the sign beside your claw machine" } }
end

-- a step of the upgrade sign's path. `total` is what getting there costs from here, nil when it is owned
function Tips.clawStep(tier: number, stage: number, total: number?, here: boolean): Tip?
	if not state then
		return nil
	end
	local info, rarity = Economy.ToyTiers[tier], Rarity.Order[tier]
	local rows: { Row } = {
		{ icon = "coin_bag", name = "Toys pay about", value = coins(info.value * Economy.Worth * Economy.StageValue[stage]) },
		{ icon = "claw", name = "A play costs", value = coins(info.playCost) },
	}
	if total then
		table.insert(rows, { icon = "up", name = "To get here", value = coins(total), color = if state.coins >= total then C.green else C.red })
	end
	local bonus = math.floor((Economy.StageValue[stage] - 1) * 100 + 0.5)
	return { title = `{rarity} {string.rep("I", stage)}`, kicker = if here then "You are here" elseif total then "Claw upgrade" else "Yours", icon = "machine", rarity = rarity,
		text = if bonus > 0 then `Its toys pay {Rich.paint(`+{bonus}%`, C.green)} over {rarity} I.` else `Opens the {rarity} toys.`, rows = rows,
		hint = if total then Tips.press("PICK IT") else nil }
end

-- the shop: an item of Store.All and what this player gets in it. Prices stay on the card, where the real one is
function Tips.deal(item: any, contents: { any }): Tip
	local rows: { Row } = {}
	for i, content in contents do
		if i <= 5 then
			table.insert(rows, { icon = Store.contentIcon(content), name = Store.describe(content), value = "" })
		end
	end
	return { title = item.name, kicker = if item.soon then "Coming later" else "Shop", icon = if item.icon and Icons.ready(item.icon) then item.icon else "shop", face = item.hue,
		glow = if item.section == "hot" then 5 else 3, text = if item.about and item.about ~= "" then Rich.marks(item.about, C.green) else nil, rows = rows, hint = Tips.press("SEE ALL OF IT") }
end

return Tips
