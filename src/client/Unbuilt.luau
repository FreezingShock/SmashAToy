-- What of each Arcade does not stand yet. The server always has all of it; this keeps the things a room has not
-- built (its attribute "Built", from server/BuildPads) out of sight and out of the way on this screen. Modules
-- that put things of their own into a room ask `stands` first. A free room, with no "Built", shows everything.
-- client/Builds plays a new thing being built and gives its parts back one by one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))

local Unbuilt = {}

type Saved = { [Instance]: { [string]: any } } -- what each thing was before it was hidden
type Room = {
	plot: Instance, owner: any, word: string?, -- as last read
	hidden: { [string]: Saved }, -- by thing
	building: { [string]: boolean }, -- hidden still, but on its way (client/Builds)
	watch: RBXScriptConnection?,
	due: { Instance }, -- arrived since the last frame
}
local rooms: { [Instance]: Room } = {}
local CHECK = 0.1 -- seconds between two looks at the rooms
local nextCheck, turn = 0, 0

-- a thing the owner bought while this screen was watching; Builds sets it
Unbuilt.onBought = function(_: Instance, _: string): boolean
	return false
end

-- which thing an object right under the room, or one level further down, belongs to -------------------
local TOP = {
	Sell = "sell", ClawMachine = "claw", TicketStand = "claw", MachineSign = "claw", DropMachine = "drop", CapsuleStand = "drop",
	CannonMachine = "cannon", FuseStand = "cannon", WorkerChute = "chute", Conveyor = "rail", Upgrades = "bench", Shelves = "shelves",
	Charms = "charms", KeeperShelf = "keepers",
	Toy = "toy", -- what is on the pad: only ever held back, never bought
}
local SECOND: { [string]: { [string]: string } } = {
	Gear = { ["gear-bench"] = "bench", ["gear-bag"] = "bags", ["gear-buyer"] = "buyer" },
	WallSigns = { workers = "chute", workbench = "bench", bags = "bags" },
	Stations = { Station1 = "zone1", Station2 = "zone2", Station3 = "zone3", Station4 = "zone4" },
	Decor = { WallTrim = "trim", Arch = "arch" },
	Dressing = { plant_cactus = "plants", rug_small = "plants" },
	Bay = { RebirthStand = "rebirth" },
}
local OTHER = { Bay = "pad", Dressing = "art" } -- everything else in these

function Unbuilt.thingOf(plot: Instance, object: Instance): string?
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
	if id or not second then
		return id
	end
	local names = SECOND[top.Name]
	return names and names[second.Name] or OTHER[top.Name]
end

-- hiding and giving back ------------------------------------------------------------------------------

local function put(object: Instance, saved: { [string]: any }, key: string, value: any)
	if saved[key] == nil then
		saved[key] = (object :: any)[key]
	end
	if (object :: any)[key] ~= value then
		(object :: any)[key] = value
	end
end

local function hide(object: Instance, all: Saved)
	local saved = all[object] or {}
	if object:IsA("BasePart") then
		put(object, saved, "LocalTransparencyModifier", 1)
		put(object, saved, "CanCollide", false)
		put(object, saved, "CanQuery", false)
	elseif object:IsA("Decal") then
		put(object, saved, "LocalTransparencyModifier", 1)
	elseif object:IsA("LayerCollector") or object:IsA("Light") or object:IsA("ParticleEmitter") or object:IsA("Beam") or object:IsA("Trail") then
		put(object, saved, "Enabled", false)
	elseif object:IsA("ProximityPrompt") then
		put(object, saved, "MaxActivationDistance", 0) -- Enabled belongs to what the prompt does
	else
		return
	end
	all[object] = saved
end

local function give(object: Instance, saved: { [string]: any })
	for key, value in saved do
		(object :: any)[key] = value
	end
end

local function hideThing(room: Room, id: string)
	if room.hidden[id] then
		return
	end
	room.hidden[id] = {}
end

-- everything of the hidden things that is in the room now
local function sweep(room: Room)
	for _, object in room.plot:GetDescendants() do
		local id = Unbuilt.thingOf(room.plot, object)
		local all = id and room.hidden[id]
		if all and not room.building[id :: string] then
			hide(object, all)
		end
	end
end

local function watch(room: Room)
	local any_ = next(room.hidden) ~= nil
	if any_ and not room.watch then
		room.watch = room.plot.DescendantAdded:Connect(function(object)
			table.insert(room.due, object)
		end)
	elseif not any_ and room.watch then
		room.watch:Disconnect()
		room.watch = nil
		table.clear(room.due)
	end
end

function Unbuilt.stands(plot: Instance?, id: string): boolean
	local room = plot and rooms[plot]
	return not room or room.hidden[id] == nil
end

-- the same by a room's name, "Plot3"
function Unbuilt.inRoom(name: string, id: string): boolean
	local factories = Workspace:FindFirstChild("Factories")
	return Unbuilt.stands(factories and factories:FindFirstChild(name), id)
end

-- the room an object is in
function Unbuilt.plotOf(object: Instance): Instance?
	local at: Instance? = object
	while at and not rooms[at] do
		at = at.Parent
	end
	return at
end

function Unbuilt.known(plot: Instance): boolean
	return rooms[plot] ~= nil
end

-- the objects of a hidden thing, for the show that builds it
function Unbuilt.objects(plot: Instance, id: string): Saved
	local room = rooms[plot]
	return room and room.hidden[id] or {}
end

-- one of them is there now
function Unbuilt.reveal(plot: Instance, id: string, object: Instance)
	local all = Unbuilt.objects(plot, id)
	local saved = all[object]
	if saved then
		all[object] = nil
		give(object, saved)
	end
end

-- all of it stands
function Unbuilt.finish(plot: Instance, id: string)
	local room = rooms[plot]
	local all = room and room.hidden[id]
	if room and all then
		room.hidden[id], room.building[id] = nil, nil
		for object, saved in all do
			give(object, saved)
		end
		watch(room)
	end
end

-- a thing that is built, taken away again until its show: the first arrival
function Unbuilt.hold(plot: Instance, id: string)
	local room = rooms[plot]
	if room then
		hideThing(room, id)
		sweep(room)
		room.building[id] = true
		watch(room)
	end
end

-- reading the rooms ------------------------------------------------------------------------------------

local function read(plot: Instance)
	local word, owner = plot:GetAttribute("Built") :: string?, plot:GetAttribute("Owner")
	local room = rooms[plot]
	if room and room.word == word and room.owner == owner then
		return
	end
	local fresh = not room or room.owner ~= owner or room.word == nil
	if not room then
		room = { plot = plot, owner = owner, word = nil, hidden = {}, building = {}, watch = nil, due = {} }
		rooms[plot] = room :: Room
	end
	local mine = room :: Room
	mine.word, mine.owner = word, owner
	local built: { [string]: boolean } = {}
	for _, id in string.split(word or "", ",") do
		built[id] = true
	end
	local more = false
	for _, thing in Builds.List do
		local id = thing.id
		local stands = word == nil or built[id] == true
		if not stands and not mine.hidden[id] then
			hideThing(mine, id)
			more = true
		elseif not stands then
			mine.building[id] = nil
			more = true
		elseif mine.hidden[id] and not mine.building[id] then
			if not fresh and Unbuilt.onBought(plot, id) then
				mine.building[id] = true
			else
				Unbuilt.finish(plot, id)
			end
		end
	end
	if more then
		sweep(mine)
	end
	watch(mine)
end

function Unbuilt.update()
	for _, room in rooms do
		if #room.due > 0 then
			local due = room.due
			room.due = {}
			for _, object in due do
				local id = object:IsDescendantOf(room.plot) and Unbuilt.thingOf(room.plot, object)
				local all = id and room.hidden[id]
				if all then
					hide(object, all)
				end
			end
		end
	end
	local now = os.clock()
	if now < nextCheck then
		return
	end
	nextCheck = now + CHECK
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		if string.match(plot.Name, "^Plot%d+$") then
			read(plot)
		end
	end
	-- a few modules fade parts of a machine and put them back; one thing of each room is gone over again a time
	turn = turn % #Builds.List + 1
	local id = Builds.List[turn].id
	for plot, room in rooms do
		if not plot:IsDescendantOf(Workspace) then
			if room.watch then
				room.watch:Disconnect()
			end
			rooms[plot] = nil
			continue
		end
		local all = room.hidden[id]
		if all and not room.building[id] then
			for object in all do
				if object:IsDescendantOf(plot) then
					hide(object, all)
				else
					all[object] = nil
				end
			end
		end
	end
end

return Unbuilt
