-- Every admin command, one entry each: the chat and the panel are both made from this list, so a new command
-- is a new entry and nothing else. Who may run them is not decided here but in Features/Admin, which is the
-- only caller.
--
-- `run` gets the target (a session, or a Player when `bare`), the values in the order of `args`, and the
-- owner's session. It returns what to say, or errors with `no(why)`.
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Builds = require(Shared.Builds)
local Charms = require(Shared.Charms)
local DevPresets = require(Shared.DevPresets)
local Economy = require(Shared.Economy)
local Frenzy = require(Shared.Frenzy)
local Rarity = require(Shared.Rarity)
local Rules = require(Shared.Rules)
local Store = require(Shared.Store)
local Tools = require(Shared.Tools)
local Traits = require(Shared.Traits)

local Server = script.Parent
local CharmCabinet = require(Server.CharmCabinet)
local Coop = require(Server.Coop)
local DropGame = require(Server.DropGame)
local Gear = require(Server.Gear)
local Loose = require(Server.Loose)
local Owner = require(Server.Owner)
local Pickup = require(Server.Pickup)
local Refit = require(Server.Refit)
local Room = require(Server.Room)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local Smash = require(Server.Features.Smash)
local Teleport = require(Server.Teleport)
local ToyList = require(Server.ToyList)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

export type Option = { id: string, name: string, rarity: string? }
export type Arg = {
	name: string,
	kind: string, -- "number", "option" or "text" (the rest of the line)
	need: boolean?, -- cannot be left out
	default: any?,
	min: number?,
	max: number?,
	whole: boolean?,
	picks: { number }?, -- one-press values in the panel
	options: { Option }?,
}
export type Command = {
	name: string,
	also: { string }?, -- other names for it in chat
	group: string,
	icon: string,
	title: string,
	about: string,
	who: string?, -- "me": left out it is the owner; "must": has to be named; "account": also someone who is not here
	bare: boolean?, -- works on a player whose save is still loading
	single: boolean?, -- one player at a time
	danger: boolean?, -- asked for a second time before it runs
	args: { Arg },
	run: (any, { any }, Session) -> string,
}

local Commands = {}

Commands.Groups = {
	{ id = "give", name = "GIVE", icon = "gift" },
	{ id = "progress", name = "PROGRESS", icon = "up" },
	{ id = "move", name = "MOVE", icon = "speed" },
	{ id = "keep", name = "SAVE & BAN", icon = "lock" },
	{ id = "server", name = "SERVER", icon = "gear" },
}

local list: { Command } = {}
Commands.List = list

-- An error whose words are for the owner to read
local REFUSED = "refused: "
local function no(why: string): never
	error(REFUSED .. why, 0)
end
function Commands.why(problem: any): string?
	local text = tostring(problem)
	return if string.sub(text, 1, #REFUSED) == REFUSED then string.sub(text, #REFUSED + 1) else nil
end

local function number(name: string, min: number, max: number, picks: { number }, default: number?): Arg
	return { name = name, kind = "number", min = min, max = max, picks = picks, default = default, need = default == nil, whole = true }
end
local function option(name: string, options: { Option }, need: boolean?): Arg
	return { name = name, kind = "option", options = options, need = need }
end
local function words(name: string, need: boolean?): Arg
	return { name = name, kind = "text", need = need }
end

local function n(value: number): string
	local text = string.format("%.0f", value)
	while true do
		local next_, changed = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = next_
		if changed == 0 then
			return text
		end
	end
end
local function nameOf(target: any): string
	return if typeof(target) == "Instance" then target.Name else target.player.Name
end

-- what changes the room or the save as a whole has to wait for a machine, an animation or the rebirth area
local function settled(session: Session)
	local why = if session.closing then "is leaving"
		elseif session.game then "is playing a machine"
		elseif session.below then "is in the rebirth area"
		elseif session.refit or session.morphing then "has a machine changing right now"
		else nil
	if why then
		no(`{session.player.Name} {why}. Try again in a moment.`)
	end
end

local function body(player: Player): (Model, BasePart, Humanoid)
	local model, root = Sessions.character(player)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not model or not root or not humanoid then
		no(`{player.Name} has no body right now.`)
	end
	return model :: Model, root :: BasePart, humanoid :: Humanoid
end

-- the limits a loaded save gets, and the room put in step with it
local function rebuild(session: Session)
	local data = session.data :: any
	for key, value in Rules.sanitize(data, Economy) :: any do
		data[key] = value
	end
	Refit.all(session)
end

-- give ------------------------------------------------------------------------------------

local MOST = 1e15 -- what a save can hold

local function counter(command: { [string]: any }, field: string, what: string, max: number)
	table.insert(list, {
		name = command.name, also = command.also, group = "give", icon = command.icon, title = command.title, about = command.about, who = "me",
		args = { number("amount", -max, max, command.picks) },
		run = function(session: Session, values)
			local data = session.data :: any
			data[field] = math.clamp(data[field] + values[1], 0, max)
			session.dirty = true
			return `{session.player.Name} has {n(data[field])} {what}.`
		end,
	})
end

table.insert(list, {
	name = "coins", also = { "givecoins", "cash", "money" }, group = "give", icon = "coins", title = "Give coins", about = "A minus takes them away. They do not count as earned", who = "me",
	args = { number("amount", -MOST, MOST, { 1000, 100000, 10000000 }) },
	run = function(session: Session, values)
		Rules.refund(session.data, math.clamp(values[1], -session.data.coins, MOST - session.data.coins))
		session.data.paidCoins = math.min(session.data.paidCoins, session.data.coins)
		session.dirty = true
		return `{session.player.Name} has {n(session.data.coins)} coins.`
	end,
})
table.insert(list, {
	name = "setcoins", group = "give", icon = "coin", title = "Set coins", about = "Exactly this many", who = "me",
	args = { number("amount", 0, MOST, { 0, 50, 1000000 }) },
	run = function(session: Session, values)
		session.data.coins = values[1]
		session.data.paidCoins = math.min(session.data.paidCoins, values[1])
		session.dirty = true
		return `{session.player.Name} has {n(values[1])} coins.`
	end,
})
counter({ name = "tickets", icon = "ticket", title = "Claw tickets", about = "Free plays of the claw machine", picks = { 1, 5, 20 } }, "tickets", "claw tickets", Economy.Tickets.max)
counter({ name = "capsules", icon = "capsule", title = "Capsules", about = "Plays of Toy Drop", picks = { 1, 5, 20 } }, "capsules", "capsules", Economy.Drop.max)
counter({ name = "fuses", icon = "fuse", title = "Fuses", about = "Shots of the Toy Cannon", picks = { 1, 5, 20 } }, "fuses", "fuses", Economy.Cannon.max)
counter({ name = "workertickets", also = { "wtickets" }, icon = "worker_ticket", title = "Worker tickets", about = "Rides of the Worker Chute", picks = { 1, 5, 20 } }, "workerTickets",
	"worker tickets", Economy.Workers.max)
counter({ name = "stars", icon = "star", title = "Stars", about = "To spend in the rebirth area", picks = { 1, 10, 100 } }, "stars", "Stars", 1e6)

local toyOptions: { Option } = {}
for tier, toys in ToyList.byTier do
	for _, toy in toys do
		table.insert(toyOptions, { id = toy.id, name = toy.name, rarity = Rarity.Order[tier] })
	end
end
local function named(things: { any }): { Option }
	local out = {}
	for _, thing in things do
		table.insert(out, { id = thing.id, name = thing.name, rarity = thing.rarity })
	end
	return out
end
table.insert(list, {
	name = "toy", also = { "givetoy" }, group = "give", icon = "toys", title = "Give a toy", about = "Straight to the pad, or into the line. Counts as won", who = "me",
	args = { option("toy", toyOptions, true), option("trait", named(Traits.List)), option("size", named(Traits.Sizes)) },
	run = function(session: Session, values)
		settled(session)
		local toy, trait, size = ToyList.byId[values[1]], values[2], values[3]
		if session.pad then
			if #session.data.stash >= Rules.StashMax then
				no(`{session.player.Name}'s line is full.`)
			end
			table.insert(session.data.stash, { id = toy.id, mult = 1, removed = 0, trait = trait, size = size })
		else
			ToyPad.set(session, toy, 1, 0, trait, size)
		end
		Rules.recordWin(session.data, toy.id, if trait or size then Traits.key(trait, size) else nil)
		Room.refreshTrophies(session)
		session.dirty = true
		return `{session.player.Name} got a {Traits.title(toy.name, trait, size)}.`
	end,
})

local ALL: Option = { id = "all", name = "Everything" }
local toolOptions = { ALL }
for _, tool in Tools.List do
	if tool.cost > 0 then
		table.insert(toolOptions, { id = tool.id, name = tool.name })
	end
end
table.insert(list, {
	name = "tool", also = { "weapon", "givetool" }, group = "give", icon = "hammer", title = "Give a weapon", about = "One of them, or every one", who = "me",
	args = { option("weapon", toolOptions, true) },
	run = function(session: Session, values)
		for _, entry in toolOptions do
			if entry.id ~= "all" and (values[1] == "all" or values[1] == entry.id) and not session.data.tools[entry.id] then
				Rules.addTool(session.data, entry.id)
			end
		end
		Gear.giveTools(session)
		session.dirty = true
		return `{session.player.Name} has {if values[1] == "all" then "every weapon" else "the " .. (Tools.get(values[1]) :: any).name}.`
	end,
})

local charmOptions = { ALL }
for _, row in Charms.Rows do
	for _, charm in row.charms do
		table.insert(charmOptions, { id = charm.id, name = charm.name, rarity = charm.rarity })
	end
end
table.insert(list, {
	name = "charm", also = { "givecharm" }, group = "give", icon = "luck", title = "Give a charm", about = "One of them, or the whole cabinet", who = "me",
	args = { option("charm", charmOptions, true) },
	run = function(session: Session, values)
		for _, entry in charmOptions do
			if entry.id ~= "all" and (values[1] == "all" or values[1] == entry.id) then
				session.data.charms[entry.id] = true
			end
		end
		CharmCabinet.show(session.plot.model, session.data.charms)
		session.dirty = true
		return `{session.player.Name} has {Charms.count(session.data.charms)} of {Charms.Total} charms.`
	end,
})

local boostOptions = {}
for _, id in Store.BoostOrder do
	table.insert(boostOptions, { id = id, name = Store.Boosts[id].name })
end
table.insert(list, {
	name = "boost", group = "give", icon = "double", title = "Start a boost", about = "Use EVERYONE for a server party", who = "me",
	args = { option("boost", boostOptions, true), number("minutes", 1, 1440, { 10, 30, 60 }, 30) },
	run = function(session: Session, values)
		Rules.addBoost(session.data, values[1], values[2] * 60)
		session.dirty = true
		return `{Store.Boosts[values[1]].name} runs for {session.player.Name}: {math.ceil(session.data.boosts[values[1]] / 60)} minutes left.`
	end,
})
local chargeOptions = {}
for _, id in Store.ChargeOrder do
	table.insert(chargeOptions, { id = id, name = Store.Charges[id].name })
end
table.insert(list, {
	name = "charge", also = { "item" }, group = "give", icon = "nuke", title = "Give a one-use item", about = "Mini Nuke, Frenzy Now or Confetti Pop", who = "me",
	args = { option("item", chargeOptions, true), number("count", 1, 999, { 1, 5, 20 }, 1) },
	run = function(session: Session, values)
		Rules.give(session.data, { charge = values[1], count = values[2] })
		session.dirty = true
		return `{session.player.Name} has {session.data.charges[values[1]]} of {Store.Charges[values[1]].name}.`
	end,
})
table.insert(list, {
	name = "frenzy", group = "give", icon = "power", title = "Start a Frenzy", about = "Faster smashing right now", who = "me",
	args = { number("seconds", 5, 600, { 15, 60, 120 }, 60) },
	run = function(session: Session, values)
		if not Frenzy.start(session.frenzy, values[1], os.clock()) then
			no(`{session.player.Name} already has a Frenzy.`)
		end
		Coop.meter(session, values[1])
		return `{session.player.Name}: {values[1]} seconds of Frenzy.`
	end,
})

-- progress ----------------------------------------------------------------------------------

local rarityOptions = {}
for tier, name in Rarity.Order do
	table.insert(rarityOptions, { id = tostring(tier), name = name, rarity = name })
end
table.insert(list, {
	name = "machine", also = { "tier" }, group = "progress", icon = "claw", title = "Set the claw machine", about = "Its rarity and stage 1 to 3", who = "me",
	args = { option("rarity", rarityOptions, true), number("stage", 1, #Economy.StageValue, { 1, 2, 3 }, 1) },
	run = function(session: Session, values)
		settled(session)
		session.data.tier, session.data.clawStage = tonumber(values[1]) :: number, values[2]
		rebuild(session)
		return `{session.player.Name}'s claw machine is {Rarity.Order[session.data.tier]} {string.rep("I", session.data.clawStage)}.`
	end,
})
table.insert(list, {
	name = "gear", also = { "upgrades" }, group = "progress", icon = "up", title = "Set all gear levels", about = "Claw, bag, buyer, magnet, core, frenzy. Stops at each one's top", who = "me",
	args = { number("level", 0, 99, { 0, 5, 99 }, 99) },
	run = function(session: Session, values)
		settled(session)
		for key, upgrade in Economy.Upgrades :: any do
			(session.data.upgrades :: any)[key] = math.min(values[1], #upgrade.cost)
		end
		rebuild(session)
		return `{session.player.Name}'s gear is set to level {values[1]}, or its top.`
	end,
})
table.insert(list, {
	name = "weaponlevel", also = { "toollevel" }, group = "progress", icon = "level", title = "Set all weapon levels", about = "Every weapon they own", who = "me",
	args = { number("level", 0, #Economy.Weapon.cost, { 0, 5, #Economy.Weapon.cost }, #Economy.Weapon.cost) },
	run = function(session: Session, values)
		settled(session)
		for _, tool in Tools.List do
			if Rules.ownsTool(session.data, tool) then
				session.data.toolLevels[tool.id] = values[1]
			end
		end
		rebuild(session)
		return `{session.player.Name}'s weapons are level {values[1]}.`
	end,
})
table.insert(list, {
	name = "buildall", also = { "build" }, group = "progress", icon = "expand", title = "Build the Arcade", about = "Everything the floor buttons build", who = "me", args = {},
	run = function(session: Session)
		settled(session)
		for id in Builds.all() do
			session.data.built[id] = true
		end
		rebuild(session)
		return `{session.player.Name}'s Arcade is fully built.`
	end,
})
table.insert(list, {
	name = "rebirths", group = "progress", icon = "star", title = "Set rebirths", about = "The number only: nothing is taken away", who = "me",
	args = { number("count", 0, 10000, { 0, 1, 10 }) },
	run = function(session: Session, values)
		session.data.rebirths = values[1]
		session.dirty = true
		return `{session.player.Name} has {n(values[1])} rebirths.`
	end,
})
table.insert(list, {
	name = "finish", also = { "smash" }, group = "progress", icon = "dynamite", title = "Smash their toy", about = "The toy on the pad bursts, parts and Core drop", who = "me", args = {},
	run = function(session: Session)
		settled(session)
		if not session.pad then
			no(`{session.player.Name} has no toy on the pad.`)
		end
		Smash.burst(session)
		return `{session.player.Name}'s toy is smashed.`
	end,
})
table.insert(list, {
	name = "sell", group = "progress", icon = "coin_bag", title = "Collect and sell", about = "Everything on the floor and in the bag", who = "me", args = {},
	run = function(session: Session)
		settled(session)
		Pickup.bank(session.player, session.data)
		local before = session.data.coins
		Rules.sell(session.data, Economy, Sales.saleBonus(session))
		session.dirty = true
		return `{session.player.Name} sold for {n(session.data.coins - before)} coins.`
	end,
})

-- What was paid for with Robux, and the records that stop anything being paid out twice. A reset and a
-- preset leave them alone.
local PAID = { purchases = true, gifted = true, kept = true, charges = true, boosts = true, boostFull = true, paidCoins = true, settings = true }
local ALWAYS = { version = true, receipts = true, gifting = true, invitedBy = true, inviteGift = true, invitePaid = true, friendsBrought = true, funnel = true }

local function start(session: Session, made: Rules.Data, everything: boolean)
	local data = session.data :: any
	DropGame.leave(session) -- a running play gives its ticket back before all that counts for nothing
	ToyPad.clear(session)
	Loose.drain(session.player)
	table.clear(session.pits) -- the machine's toys were picked for the old progress
	local paid = if everything then 0 else math.min(data.paidCoins, data.coins)
	for key in table.clone(data) do
		if not ALWAYS[key] and (everything or not PAID[key]) then
			data[key] = nil
		end
	end
	for key, value in made :: any do
		if data[key] == nil then
			data[key] = value
		end
	end
	data.paidCoins = paid
	data.coins += paid
	for id in data.kept do
		Rules.addTool(data, id)
	end
end

local presetOptions = { { id = "early", name = "Early" }, { id = "mid", name = "Middle" }, { id = "late", name = "Late" }, { id = "max", name = "Everything" } }
for tier, name in Rarity.Order do
	table.insert(presetOptions, { id = `tier{tier}`, name = `{name} player`, rarity = name })
end
table.insert(list, {
	name = "preset", also = { "stage" }, group = "progress", icon = "trophy", title = "Jump to a stage", about = "Replaces their progress with a ready-made one", who = "me", danger = true,
	args = { option("stage", presetOptions, true) },
	run = function(session: Session, values)
		settled(session)
		start(session, assert(DevPresets.build(values[1])), false)
		rebuild(session)
		return `{session.player.Name} now plays from "{values[1]}".`
	end,
})

-- move ---------------------------------------------------------------------------------------

table.insert(list, {
	name = "goto", also = { "tp", "to" }, group = "move", icon = "teleport", title = "Go to a player", about = "You land beside them", who = "must", bare = true, single = true, args = {},
	run = function(player: Player, _, me)
		if player == me.player then
			no("That is you.")
		end
		settled(me)
		local _, root = body(player)
		Teleport.go(me.player, root.CFrame * CFrame.new(4, 0, 0))
		return `On your way to {player.Name}.`
	end,
})
table.insert(list, {
	name = "bring", group = "move", icon = "magnet", title = "Bring players", about = "They land in front of you", who = "must", args = {},
	run = function(session: Session, _, me)
		if session == me then
			no("That is you.")
		end
		settled(session)
		local _, root = body(me.player)
		Teleport.go(session.player, root.CFrame * CFrame.new(math.random(-3, 3), 0, -6) * CFrame.Angles(0, math.pi, 0))
		return `{session.player.Name} is on the way.`
	end,
})
table.insert(list, {
	name = "home", group = "move", icon = "room", title = "Send home", about = "Back to their own Arcade", who = "me", args = {},
	run = function(session: Session)
		settled(session)
		Teleport.go(session.player, session.plot.spawnCFrame)
		return `{session.player.Name} is going home.`
	end,
})
table.insert(list, {
	name = "visit", also = { "arcade" }, group = "move", icon = "map", title = "Visit an Arcade", about = "You go to theirs", who = "must", single = true, args = {},
	run = function(session: Session, _, me)
		settled(me)
		Teleport.go(me.player, session.plot.spawnCFrame)
		return `On your way to {session.player.Name}'s Arcade.`
	end,
})
-- these two run on the owner's own screen: a player's body is moved by their own computer
table.insert(list, {
	name = "fly", group = "move", icon = "rocket", title = "Fly", about = "You only. Space goes up, Q goes down. Again to land",
	args = { number("speed", 10, 400, { 60, 120, 250 }, 80) },
	run = function(_, values, me)
		Sessions.send(me.player, "admin", { act = "fly", speed = values[1] })
		return "Flying switched."
	end,
})
table.insert(list, {
	name = "noclip", group = "move", icon = "expand", title = "Walk through walls", about = "You only, best while flying. Again to stop", args = {},
	run = function(_, _, me)
		Sessions.send(me.player, "admin", { act = "noclip" })
		return "Walls switched."
	end,
})
table.insert(list, {
	name = "speed", group = "move", icon = "speed", title = "Walking speed", about = "16 is normal. Until they respawn or play a machine", who = "me", bare = true,
	args = { number("speed", 1, 250, { 16, 50, 120 }) },
	run = function(player: Player, values)
		local _, _, humanoid = body(player)
		humanoid.WalkSpeed = values[1]
		return `{player.Name} walks at {values[1]}.`
	end,
})
table.insert(list, {
	name = "jump", group = "move", icon = "next", title = "Jump height", about = "7 is normal. Until they respawn or play a machine", who = "me", bare = true,
	args = { number("height", 1, 200, { 7, 25, 80 }) },
	run = function(player: Player, values)
		local _, _, humanoid = body(player)
		humanoid.JumpHeight = values[1]
		humanoid.JumpPower = math.sqrt(2 * Workspace.Gravity * values[1])
		return `{player.Name} jumps {values[1]} studs.`
	end,
})
table.insert(list, {
	name = "size", also = { "scale" }, group = "move", icon = "size_huge", title = "Body size", about = "1 is normal, 3 is a giant. Until they respawn", who = "me", bare = true,
	args = { { name = "size", kind = "number", min = 0.3, max = 5, picks = { 0.5, 1, 3 }, need = true } },
	run = function(player: Player, values)
		local model = body(player)
		model:ScaleTo(values[1])
		return `{player.Name} is {values[1]} times their size.`
	end,
})
table.insert(list, {
	name = "freeze", group = "move", icon = "trait_frozen", title = "Freeze", about = "They cannot move until you unfreeze them", who = "must", args = {},
	run = function(session: Session)
		settled(session)
		local _, root = body(session.player)
		root.Anchored = true
		return `{session.player.Name} is frozen.`
	end,
})
table.insert(list, {
	name = "unfreeze", also = { "thaw" }, group = "move", icon = "trait_fiery", title = "Unfreeze", about = "They can move again", who = "must", args = {},
	run = function(session: Session)
		settled(session)
		local _, root = body(session.player)
		root.Anchored = false
		return `{session.player.Name} can move.`
	end,
})
local SEEN = "AdminSeen" -- how see-through a hidden piece was before
local function hide(player: Player, on: boolean)
	local model = body(player)
	for _, piece in model:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") then
			local before = piece:GetAttribute(SEEN)
			if on and before == nil then
				piece:SetAttribute(SEEN, (piece :: any).Transparency)
				;(piece :: any).Transparency = 1
			elseif not on and before ~= nil then
				(piece :: any).Transparency = before
				piece:SetAttribute(SEEN, nil)
			end
		end
	end
	model:SetAttribute("Hidden", if on then true else nil) -- client/PlayerPlates leaves the name off
end
table.insert(list, {
	name = "hide", also = { "invisible" }, group = "move", icon = "search", title = "Turn invisible", about = "Body and name, for everyone. Until they respawn", who = "me", bare = true, args = {},
	run = function(player: Player)
		hide(player, true)
		return `{player.Name} is invisible.`
	end,
})
table.insert(list, {
	name = "show", also = { "visible" }, group = "move", icon = "photo", title = "Turn visible", about = "Everyone sees them again", who = "me", bare = true, args = {},
	run = function(player: Player)
		hide(player, false)
		return `{player.Name} can be seen.`
	end,
})
table.insert(list, {
	name = "respawn", also = { "re" }, group = "move", icon = "heart", title = "Respawn", about = "A new body, at home", who = "me", args = {},
	run = function(session: Session)
		settled(session)
		session.player:LoadCharacter()
		return `{session.player.Name} gets a new body.`
	end,
})
table.insert(list, {
	name = "confetti", group = "move", icon = "gift", title = "Confetti", about = "A pop over their head that everyone nearby sees", who = "me", args = {},
	run = function(session: Session)
		local _, root = body(session.player)
		Coop.show(session, "confetti", { position = root.Position + Vector3.new(0, 4, 0) })
		return `Pop! {session.player.Name}.`
	end,
})

-- saves and people ---------------------------------------------------------------------------------

-- What the owner writes to others goes through Roblox's filter first, as its rules ask of every game.
-- `to` is the one player who will read it; without it everyone does.
local function filtered(text: string, me: Session, to: number?): string
	local ok, clean = pcall(function()
		local result = TextService:FilterStringAsync(text, me.player.UserId)
		return if to then result:GetNonChatStringForUserAsync(to) else result:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(clean) ~= "string" then
		no("Roblox could not check that text, so nothing was sent. Try again.")
	end
	return clean
end

table.insert(list, {
	name = "stats", also = { "info", "check" }, group = "keep", icon = "info", title = "Look at a save", about = "Their numbers, read only", who = "me", args = {},
	run = function(session: Session)
		local data = session.data
		local won = 0
		for _ in data.won do
			won += 1
		end
		return `{session.player.Name} (id {session.player.UserId}): {n(data.coins)} coins, {n(data.earned)} earned, {Rarity.Order[data.tier]} {string.rep("I", data.clawStage)} claw, `
			.. `{n(data.rebirths)} rebirths, {n(data.stars)} Stars, {won} toys found, {Charms.count(data.charms)} charms, {data.tickets} tickets, `
			.. `{string.format("%.1f", data.playSeconds / 3600)} hours played, {if session.canSave then "saving works" else "SAVING IS OFF"}.`
	end,
})
table.insert(list, {
	name = "reset", also = { "resetsave", "wipe" }, group = "keep", icon = "trash", title = "Reset a save", who = "me", danger = true,
	about = "Back to a new player, then they rejoin. Keeps what Robux bought, unless you pick Everything",
	args = { option("how", { { id = "everything", name = "Everything" } }) },
	run = function(session: Session, values)
		if session.closing or session.morphing then
			settled(session)
		end
		start(session, Rules.newData(), values[1] == "everything")
		-- nothing may write to it from here on; leaving saves it
		session.closing = true
		session.player:Kick("Your save was reset. Join again to start fresh!")
		return `{session.player.Name}'s save is reset.`
	end,
})
table.insert(list, {
	name = "save", group = "keep", icon = "check", title = "Save now", about = "Writes their progress at once", who = "me", args = {},
	run = function(session: Session)
		if not session.canSave then
			no("Saving is off on this server.")
		end
		if session.awayIn then
			no("Their pay for the time away is still coming in. Try again in a moment.")
		end
		-- the time in it tells this write from the ones before
		local now = os.time()
		session.data.lastSeen = math.max(session.data.lastSeen, now)
		if not session.save.commit(function(saved)
			return type(saved) == "table" and (saved.lastSeen or 0) >= now
		end) then
			no(`Roblox did not confirm the save of {session.player.Name}. It is tried again by itself.`)
		end
		return `{session.player.Name}'s save is written.`
	end,
})

table.insert(list, {
	name = "kick", group = "keep", icon = "close", title = "Kick", about = "They can come straight back", who = "must", bare = true, args = { words("reason") },
	run = function(player: Player, values, me)
		if Owner.is(player) then
			no("You can't kick yourself.")
		end
		player:Kick(if values[1] then filtered(values[1], me, player.UserId) else "You were removed from this server.")
		return `{player.Name} is kicked.`
	end,
})
table.insert(list, {
	name = "ban", group = "keep", icon = "lock", title = "Ban", about = "Every server. 0 days is forever", who = "account", danger = true, single = true,
	args = { number("days", 0, 3650, { 1, 7, 0 }, 7), words("reason") },
	run = function(account: { id: number, name: string }, values, me)
		if Owner.isId(account.id) then
			no("You can't ban yourself.")
		end
		local days = values[1]
		local reason = if values[2] then filtered(values[2], me) else "You broke the rules of this game."
		local ok, problem = pcall(function()
			Players:BanAsync({ UserIds = { account.id }, Duration = if days == 0 then -1 else days * 86400, DisplayReason = string.sub(reason, 1, 390),
				PrivateReason = "From the admin panel", ExcludeAltAccounts = false, ApplyToUniverse = true })
		end)
		if not ok then
			no(`Roblox refused the ban: {problem}`)
		end
		return `{account.name} is banned {if days == 0 then "forever" elseif days == 1 then "for a day" else `for {days} days`}.`
	end,
})
table.insert(list, {
	name = "unban", group = "keep", icon = "unlock", title = "Unban", about = "Type their full username, or # and their id", who = "account", single = true, args = {},
	run = function(account: { id: number, name: string })
		local ok, problem = pcall(function()
			Players:UnbanAsync({ UserIds = { account.id }, ApplyToUniverse = true })
		end)
		if not ok then
			no(`Roblox refused: {problem}`)
		end
		return `{account.name} may play again.`
	end,
})

-- muted accounts, until this server closes. Each channel has its own switch for each player in it
local muted: { [number]: boolean } = {}
local function quiet(source: Instance)
	if source:IsA("TextSource") and muted[source.UserId] ~= nil then
		source.CanSend = not muted[source.UserId]
	end
end
local function mute(player: Player, on: boolean)
	muted[player.UserId] = on
	for _, piece in TextChatService:GetDescendants() do
		quiet(piece)
	end
	if not on then
		muted[player.UserId] = nil
	end
end
table.insert(list, {
	name = "mute", group = "keep", icon = "mute", title = "Mute", about = "They cannot chat on this server", who = "must", bare = true, args = {},
	run = function(player: Player)
		if Owner.is(player) then
			no("You can't mute yourself. /adminchat keeps your words to you.")
		end
		mute(player, true)
		return `{player.Name} is muted.`
	end,
})
table.insert(list, {
	name = "unmute", group = "keep", icon = "sound", title = "Unmute", about = "They can chat again", who = "must", bare = true, args = {},
	run = function(player: Player)
		mute(player, false)
		return `{player.Name} can chat.`
	end,
})

-- the server --------------------------------------------------------------------------------------------

local TOPIC = "OwnerSays"
local locked = false

local function tellAll(text: string)
	for player in Sessions.all do
		Sessions.toast(player, text, "good", { kind = "owner" })
	end
end

table.insert(list, {
	name = "say", also = { "announce" }, group = "server", icon = "bell", title = "Announce here", about = "A pop-up for everyone on this server", args = { words("text", true) },
	run = function(_, values, me)
		tellAll(filtered(values[1], me))
		return "Everyone here has it."
	end,
})
table.insert(list, {
	name = "sayall", also = { "announceall", "global" }, group = "server", icon = "friends", title = "Announce everywhere", about = "A pop-up on every server of the game", danger = true,
	args = { words("text", true) },
	run = function(_, values, me)
		local text = filtered(values[1], me)
		if not pcall(function()
			MessagingService:PublishAsync(TOPIC, text)
		end) then
			no("Roblox did not take the message. Try again in a minute.")
		end
		return "Sent to every server."
	end,
})
table.insert(list, {
	name = "players", also = { "who" }, group = "server", icon = "leaderboard", title = "Who is here", about = "Everyone on this server, with ids", args = {},
	run = function()
		local out = {}
		for _, player in Players:GetPlayers() do
			table.insert(out, `{player.Name} (#{player.UserId})`)
		end
		return `{#out} here: {table.concat(out, ", ")}`
	end,
})
table.insert(list, {
	name = "lock", also = { "lockserver" }, group = "server", icon = "lock", title = "Lock this server", about = "Nobody new gets in, except you", args = {},
	run = function()
		locked = true
		return "This server is locked."
	end,
})
table.insert(list, {
	name = "unlock", also = { "unlockserver" }, group = "server", icon = "unlock", title = "Unlock this server", about = "Anyone can join again", args = {},
	run = function()
		locked = false
		return "This server is open."
	end,
})
table.insert(list, {
	name = "shutdown", group = "server", icon = "power", title = "Shut this server down", about = "Saves and sends everyone out, you too", danger = true, args = {},
	run = function()
		locked = true
		for _, player in Players:GetPlayers() do
			player:Kick("This server is restarting. Your progress is saved. Join again!")
		end
		return "This server is closing."
	end,
})

-- Runs once as the server starts: the lock, mutes in new channels, and announcements from other servers.
function Commands.init()
	Players.PlayerAdded:Connect(function(player)
		if locked and not Owner.is(player) then
			player:Kick("This server is closed right now. Try another one!")
		end
	end)
	TextChatService.DescendantAdded:Connect(quiet)
	task.spawn(pcall, function()
		MessagingService:SubscribeAsync(TOPIC, function(message)
			if type(message.Data) == "string" then
				tellAll(message.Data)
			end
		end)
	end)
end

Commands.nameOf = nameOf

local byName: { [string]: Command } = {}
for _, command in list do
	for _, name in { command.name, table.unpack(command.also or {}) } do
		assert(not byName[name], `two admin commands are called "{name}"`)
		byName[name] = command
	end
end
function Commands.get(name: string): Command?
	return byName[string.lower(name)]
end

return Commands
