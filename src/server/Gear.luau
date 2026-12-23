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
	BagView.wear(session.player.Character, Bags.List[Rules.equippedBag(session.data)])
end

return Gear
