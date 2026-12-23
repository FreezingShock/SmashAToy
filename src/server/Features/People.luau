-- What everyone may know about a player, kept as attributes on the Player: who they are
-- (Shared/PlayerTag) and the numbers on their card (client/PlayerCard). And going to see their Arcade.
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
local OWNER_RANK = 255 -- in a Roblox group only its owner has it
local TRIES = 4

local People = {}

local handlers: { [string]: (Session, any) -> () } = {}

-- The game belongs to a person or to a group; then its owner is the group's. Never decided by name.
local function ownsGame(player: Player): boolean
	if game.CreatorType ~= Enum.CreatorType.Group then
		return player.UserId == game.CreatorId
	end
	for try = 1, TRIES do
		local ok, rank = pcall(function()
			return player:GetRankInGroupAsync(game.CreatorId)
		end)
		if ok then
			return rank == OWNER_RANK
		end
		task.wait(try * 2)
		if not player.Parent then
			return false
		end
	end
	return false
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
		if ownsGame(player) then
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
		Teleport.go(session.player, other.plot.doorCFrame)
	elseif host == nil then
		Sessions.toast(session.player, "They have left the game.", "warn")
	end
end

People.handlers = handlers

return People
