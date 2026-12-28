-- What a player carries: weapons in the backpack, the bag on their back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bags = require(Shared.Bags)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Tiers = require(Shared.Tiers)
local Tools = require(Shared.Tools)
local WorkerJobs = require(Shared.WorkerJobs)

local Server = script.Parent
local BagView = require(Server.BagView)
local Checkout = require(Server.Checkout)
local GloveView = require(Server.GloveView)
local Sessions = require(Server.Sessions)
local ToolView = require(Server.ToolView)

type Session = Sessions.Session

local Gear = {}

-- puts every unlocked tool in the backpack, in shop order so hotbar numbers stay put, and takes out
-- those a worker was lent
function Gear.giveTools(session: Session)
	local backpack = session.player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	local model = session.player.Character
	for _, info in Tools.List do
		local held = model and model:FindFirstChild(info.name)
		if WorkerJobs.lent(session.data, info.id) then
			for _, tool in { held, backpack:FindFirstChild(info.name) } :: { any } do
				tool:Destroy()
			end
			continue
		end
		if not info.bare and Rules.ownsTool(session.data, info) and not held and not backpack:FindFirstChild(info.name) then
			ToolView.new(info, Tiers.of(Rules.toolLevel(session.data, info.id), #Economy.Weapon.cost)).Parent = backpack
		end
	end
	Gear.wearGloves(session)
end

-- the gloves of the Fists' tier, on both hands
function Gear.wearGloves(session: Session)
	GloveView.wear(session.player.Character, Tiers.of(Rules.toolLevel(session.data, "fists"), #Economy.Weapon.cost))
end

-- a weapon that reached a new tier is built again in its new look; the client takes it back in hand
function Gear.remakeTool(session: Session, info: any)
	if info.bare then
		Gear.wearGloves(session)
		return
	end
	for _, place in { session.player.Character, session.player:FindFirstChildOfClass("Backpack") } do
		local old = place and place:FindFirstChild(info.name)
		if old then
			old:Destroy()
		end
	end
	Gear.giveTools(session)
end

function Gear.wearBag(session: Session)
	BagView.wear(session.player.Character, Bags.get(Rules.equippedBag(session.data)))
	Gear.fillBag(session)
end

-- how full it is, on the bar of the bag
function Gear.fillBag(session: Session)
	local data = session.data
	local bag = Bags.get(Rules.equippedBag(data))
	BagView.fill(session.player.Character, data.bagVoxels, Rules.stat(data, Economy, "bag"), bag.endless)
end

-- Lends the bags that come with a pass or a membership, and takes them back when that ends. One that arrives while
-- the player is in the game is put on at once, if it holds more; after joining, what they wore last stays.
function Gear.lendBags(session: Session)
	local data = session.data
	local before = session.lent
	local now, changed = {}, before == nil
	for _, bag in Bags.Special do
		if if bag.from == "member" then Checkout.isMember(session.player) else session.passes[bag.pass :: string] == true then
			now[bag.index] = true
		end
		changed = changed or now[bag.index] ~= (before :: any)[bag.index]
	end
	if not changed then
		return
	end
	local worn = Rules.equippedBag(data)
	Rules.lend(data, now)
	session.lent = now
	if before and session.lentAll then
		for index in now do
			if not before[index] and Rules.bagRoom(data, Economy, index) > Rules.stat(data, Economy, "bag") then
				data.bag = index
			end
		end
	end
	if Rules.equippedBag(data) ~= worn then
		Gear.wearBag(session)
	end
	session.dirty = true
end

-- 10 times a second
function Gear.step(session: Session)
	Gear.lendBags(session)
	session.lentAll = session.passesRead -- from now on a new one was bought in this game
	Gear.fillBag(session)
end

return Gear
