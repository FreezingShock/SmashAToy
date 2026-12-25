-- What everyone may know about a player, kept as attributes on the Player: who they are
-- (Shared/PlayerTag) and the numbers on their card (client/PlayerCard). And going to see their Arcade.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Layout = require(Shared.MapLayout)
local Rooms = require(Shared.Rooms)
local Rules = require(Shared.Rules)

local Server = script.Parent.Parent
local Checkout = require(Server.Checkout)
local Sessions = require(Server.Sessions)
local Teleport = require(Server.Teleport)

type Session = Sessions.Session

local EVERY = 0.5 -- seconds between looks
local TRIES = 4

local People = {}

local handlers: { [string]: (Session, any) -> () } = {}

local gameOwner: number? -- read once a server; 0 for a group without an owner

-- The UserId the game belongs to: its creator, or the owner of the group that made it. Not the rank in
-- the group: Studio answers 0 for the owner's. Nil while Roblox does not answer, and the next join asks again.
local function ownerId(): number?
	if game.CreatorType ~= Enum.CreatorType.Group then
		return game.CreatorId
	end
	for try = 1, TRIES do
		if gameOwner then
			break
		end
		local ok, info = pcall(function()
			return GroupService:GetGroupInfoAsync(game.CreatorId)
		end)
		if ok and info then
			gameOwner = if info.Owner then info.Owner.Id else 0
		elseif try < TRIES then
			task.wait(try * 2)
		end
	end
	return gameOwner
end

-- the Arcade a point is in, 0 for the hall
local function placeOf(point: Vector3): number
	local levels = {}
	for _, session in Sessions.all do
		levels[session.plot.index] = Rules.roomLevel(session.data, Economy)
	end
	for index = 1, #Layout.rooms do
		if Rooms.contains(index, levels[index] or 0, point) then
			return index
		end
	end
	return 0
end

-- setting the value it already has sends nothing
local function describe(session: Session)
	local player, data = session.player, session.data
	local found = 0
	for _ in data.won do
		found += 1
	end
	player:SetAttribute("Room", session.plot.index)
	player:SetAttribute("Rebirth", (data :: any).rebirths or 0)
	player:SetAttribute("Coins", math.floor(data.coins))
	player:SetAttribute("Found", found)
	player:SetAttribute("Tier", data.tier)
	player:SetAttribute("Premium", Checkout.isMember(player))
	local _, root = Sessions.character(player)
	if root then
		player:SetAttribute("At", placeOf(root.Position))
	end
end

function People.init()
	local function joined(player: Player)
		if player.UserId == ownerId() then
			player:SetAttribute("GameOwner", true)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		task.spawn(joined, player)
	end
	task.spawn(function()
		while true do
			for _, session in Sessions.all do
				describe(session)
			end
			task.wait(EVERY)
		end
	end)
end

-- the VISIT button of a player's card: just inside their door, where their own "my Arcade" button lands
handlers.visit = function(session, userId)
	local host = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	local other = host and Sessions.all[host]
	if other then
		Teleport.go(session.player, other.plot.spawnCFrame)
	elseif host == nil then
		Sessions.toast(session.player, "They have left the game.", "warn")
	end
end

People.handlers = handlers

return People
