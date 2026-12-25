--!strict
-- Pure: everything in an Arcade that a button builds (docs/areas/tycoon.md), in the order the buttons come.
-- What a player has built is `data.built`; a table without it (a room nobody owns, a test) has everything.
local Economy = require(script.Parent.Economy)
local Layout = require(script.Parent.MapLayout)

export type Build = {
	id: string,
	name: string,
	about: string, -- the billboard's second line, 24 letters at most
	cap: string, -- the white picture on the button (BuildIcons)
	after: { string }, -- what has to stand first
	at: { number }, -- the button's place in the room, x and z, before the room grows
	free: boolean?, -- builds itself on a new player's arrival
	vip: boolean?, -- free for a VIP and never sold for coins (Nate, 2026-12-23)
}

local Builds = {}

Builds.Shown = 3 -- buttons on the floor at once, at most; a VIP one comes on top
Builds.Reach = 3 -- studs from the middle of a button that count as standing on it: all of its plate

Builds.List = {
	{ id = "pad", name = "Smash Zone", about = "Where toys get smashed", cap = "hammer", after = {}, at = { 0, 26 }, free = true },
	{ id = "sell", name = "Sell Stand", about = "Turns parts into coins", cap = "money", after = { "pad" }, at = { 26, 26 }, free = true },
	{ id = "claw", name = "Claw Machine", about = "Win toys to smash", cap = "claw", after = { "sell" }, at = { -30.5, 22.5 } },
	{ id = "rail", name = "Toy Line", about = "Pick which toy is next", cap = "line", after = { "claw" }, at = { -21.5, 12 } },
	{ id = "bench", name = "Workbench", about = "Upgrade your gear", cap = "workbench", after = { "claw" }, at = { -24.5, 36.5 } },
	{ id = "shelves", name = "Toy Collection", about = "Shows every toy you win", cap = "collection", after = { "rail" }, at = { 37, 3 } },
	{ id = "bags", name = "Bag Rack", about = "Bigger bags, bigger sales", cap = "bag", after = { "bench" }, at = { 13.2, 37 } },
	{ id = "drop", name = "Toy Drop", about = "A new way to win toys", cap = "capsule", after = { "shelves" }, at = { -33, 0 } },
	{ id = "plants", name = "Plants and Rugs", about = "Makes it feel like home", cap = "plant", after = { "shelves" }, at = { -20, 27 } },
	{ id = "chute", name = "Worker Chute", about = "Roll for new workers", cap = "worker", after = { "drop" }, at = { 31, -31.5 } },
	{ id = "zone1", name = "Worker Station 1", about = "A worker smashes for you", cap = "worker", after = { "chute" }, at = { -27, -34 } },
	{ id = "buyer", name = "Buyer Deal", about = "Get paid more per part", cap = "money", after = { "bags" }, at = { 19.8, 38.5 } },
	{ id = "zone2", name = "Worker Station 2", about = "Room for a second worker", cap = "worker", after = { "zone1" }, at = { -13, -34 } },
	{ id = "charms", name = "Charm Cabinet", about = "Keeps the charms you find", cap = "charm", after = { "buyer" }, at = { 39.5, -30 } },
	{ id = "art", name = "Wall Art", about = "Dress up the walls", cap = "picture", after = { "plants" }, at = { 10, 27.5 } },
	{ id = "keepers", name = "Keeper Shelf", about = "Toys that rebuild themselves", cap = "toy", after = { "charms" }, at = { -34, 37 } },
	{ id = "zone3", name = "Worker Station 3", about = "Room for a third worker", cap = "worker", after = { "zone2" }, at = { 1, -34 } },
	{ id = "trim", name = "Neon Trim", about = "Lights along every wall", cap = "light", after = { "art" }, at = { -10, 27.5 } },
	{ id = "blueprint", name = "Blueprint Table", about = "Restyle your Arcade", cap = "blueprint", after = { "trim" }, at = { 30, 7 } },
	{ id = "zone4", name = "Worker Station 4", about = "The full crew", cap = "worker", after = { "zone3" }, at = { 15, -34 } },
	{ id = "arch", name = "Golden Arch", about = "The grandest way in", cap = "arch", after = { "trim" }, at = { -9.5, 37 }, vip = true },
	{ id = "stand", name = "Golden Stand", about = "Your statue, in gold", cap = "stand", after = { "arch" }, at = { 7.5, 34 }, vip = true },
	{ id = "cannon", name = "Toy Cannon", about = "Fires at rows of rare toys", cap = "cannon", after = { "zone4" }, at = { -27, -15 } },
	{ id = "rebirth", name = "Rebirth Gate", about = "Start over, stronger", cap = "star", after = { "cannon" }, at = { 24, -3.5 } },
} :: { Build }

local byId: { [string]: Build } = {}
for _, thing in Builds.List do
	byId[thing.id] = thing
end

function Builds.get(id: any): Build?
	return if type(id) == "string" then byId[id] else nil
end

function Builds.all(): { [string]: boolean }
	local out = {}
	for id in byId do
		out[id] = true
	end
	return out
end

-- where a room's button is in the world, on the floor
function Builds.spot(plot: number, id: string): Vector3
	local room, at = Layout.rooms[plot], byId[id].at
	return CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0) * Vector3.new(at[1], 0, at[2])
end

-- What a save from before the buttons had, frozen: those players keep all of it. Things added to the list
-- later are bought by everyone, so never add to this. The arch came with a grown Arcade (Rules.sanitize).
local BEFORE = "pad sell claw rail bench shelves bags drop plants chute zone1 buyer zone2 charms art keepers zone3 trim zone4 rebirth"

-- `data.built` of a loaded save. Ids this version does not know stay.
function Builds.sanitize(saved: any): { [string]: boolean }
	local out = {}
	if type(saved) == "table" then
		for id, on in saved do
			if type(id) == "string" and on == true then
				out[id] = true
			end
		end
	else
		for _, id in string.split(BEFORE, " ") do
			out[id] = true
		end
	end
	for _, thing in Builds.List do
		out[thing.id] = if thing.free then true else out[thing.id]
	end
	return out
end

-- `data` is a save or the state message. The Toy Cannon is built as long as it has a rarity: a rebirth
-- covers it again and its button comes back. Everything else stays through a rebirth.
function Builds.has(data: any, id: string): boolean
	if not data.built then
		return true
	elseif id == "cannon" then
		return (data.cannonTier or 0) > 0
	end
	return data.built[id] == true
end

-- what else it takes: "vip", or the claw machine's rarity for the Toy Cannon
function Builds.needs(data: any, id: string, vip: boolean): (string | number)?
	if byId[id].vip and not vip then
		return "vip"
	end
	return if id == "cannon" and data.tier < Economy.Cannon.needs then Economy.Cannon.needs else nil
end

-- Nobody can run dry before the claw machine stands: it takes what there is when that is less.
function Builds.price(data: any, id: string): number
	if id == "cannon" then
		return Economy.Cannon.build
	end
	local price = Economy.Builds[id] or 0
	return if id == "claw" then math.min(price, math.max(0, math.floor(data.coins))) else price
end

-- the ones with a button on the floor now, in order
function Builds.offers(data: any): { Build }
	local out, sold = {}, 0
	for _, thing in Builds.List do
		if (thing.vip or sold < Builds.Shown) and not Builds.has(data, thing.id) then
			local open = true
			for _, id in thing.after do
				open = open and Builds.has(data, id)
			end
			if open then
				table.insert(out, thing)
				sold += if thing.vip then 0 else 1
			end
		end
	end
	return out
end

function Builds.offered(data: any, id: any): boolean
	for _, thing in Builds.offers(data) do
		if thing.id == id then
			return true
		end
	end
	return false
end

-- What a button shows. Its color: green when a step buys it, red while coins are missing, gold for what
-- only a VIP gets, grey while it waits for something else.
export type View = { state: string, face: string, price: number, missing: number, needs: (string | number)? }
function Builds.view(data: any, id: string, vip: boolean): View
	local price, needs = Builds.price(data, id), Builds.needs(data, id, vip)
	local missing = math.max(0, math.ceil(price - data.coins))
	local state = if needs == "vip" then "vip" elseif needs then "locked" elseif missing > 0 then "short"
		elseif price == 0 then "free" else "ready"
	local face = if byId[id].vip then "yellow" elseif state == "locked" then "grey" elseif state == "short" then "red" else "lime"
	return { state = state, face = face, price = price, missing = missing, needs = needs }
end

-- one that a step would build right now
function Builds.ready(data: any, id: string, vip: boolean): boolean
	local state = Builds.offered(data, id) and Builds.view(data, id, vip).state
	return state == "ready" or state == "free"
end

-- How many workers can be out at once: one for every station that stands.
local STATIONS = { "zone1", "zone2", "zone3", "zone4" }
function Builds.stations(data: any): number
	local n = 0
	for _, id in STATIONS do
		n += if Builds.has(data, id) then 1 else 0
	end
	return n
end

-- which thing a gear upgrade is bought at, by its id in Economy.Upgrades
Builds.Gear = { claw = "bench", magnet = "bench", core = "bench", frenzy = "bench", bag = "bags", buyer = "buyer" } :: { [string]: string }

-- which thing an object right under the room, or one level further down, belongs to -------------------
local TOP = {
	Sell = "sell", ClawMachine = "claw", TicketStand = "claw", MachineSign = "claw", DropMachine = "drop", CapsuleStand = "drop",
	CannonMachine = "cannon", FuseStand = "cannon", WorkerChute = "chute", Conveyor = "rail", Upgrades = "bench", Shelves = "shelves",
	Charms = "charms", KeeperShelf = "keepers", BlueprintTable = "blueprint",
	Toy = "toy", -- what is on the pad: only ever held back, never bought
}
local SECOND: { [string]: { [string]: string } } = {
	Gear = { ["gear-bench"] = "bench", ["gear-bag"] = "bags", ["gear-buyer"] = "buyer" },
	WallSigns = { workers = "chute", workbench = "bench", bags = "bags" },
	Stations = { Station1 = "zone1", Station2 = "zone2", Station3 = "zone3", Station4 = "zone4" },
	Decor = { WallTrim = "trim", Arch = "arch", GoldStand = "stand" },
	Dressing = { plant_cactus = "plants" },
	Bay = { RebirthStand = "rebirth" },
	Conveyor = { DropChute = "drop", CannonChute = "cannon" },
}
local OTHER = { Bay = "pad", Dressing = "art" } -- everything else in these

function Builds.thingOf(plot: Instance, object: Instance): string?
	local second: Instance? = nil
	local top = object
	while top.Parent ~= plot do
		second = top
		local up = top.Parent
		if not up then
			return nil
		end
		top = up
	end
	local id = TOP[top.Name]
	-- a chute hangs on the line but belongs to its machine
	if second and top.Name == "Conveyor" then
		return SECOND.Conveyor[second.Name] or id
	end
	if id or not second then
		return id
	end
	local names = SECOND[top.Name]
	return names and names[second.Name] or OTHER[top.Name]
end

-- whether an object in a room stands there for its owner; a room without the attribute "Built" has everything
function Builds.standsIn(plot: Instance, object: Instance): boolean
	local word = plot:GetAttribute("Built") :: string?
	local id = if word then Builds.thingOf(plot, object) else nil
	return not id or not Builds.get(id) or table.find(string.split(word :: string, ","), id) ~= nil
end

return Builds
