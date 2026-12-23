-- Characters and their conversations, joined to the player's coins, bag and room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Server = script.Parent.Parent
local ClawUpgrade = require(Server.ClawUpgrade)
local Npcs = require(Server.Npcs)
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local Teleport = require(Server.Teleport)
local ToyList = require(Server.ToyList)

type Session = Sessions.Session

local sessions, send, character = Sessions.all, Sessions.send, Sessions.character
local toys, allToys = ToyList.byId, ToyList.all

local Talk = {}

-- characters and their conversations (Npcs.luau); not while the claw game is running
local function screen(kind: string): (Player) -> ()
	return function(player)
		send(player, kind)
	end
end

-- after the first players join: building the characters takes a moment
function Talk.open(plots: { any }, hall: any)
	Npcs.init(plots, hall, {
		context = function(player)
			local session = sessions[player]
			if not session or session.game or ClawUpgrade.busy(session) or not character(player) then
				return nil
			end
			local data = session.data
			local won = 0
			for id, count in data.won do
				if count > 0 and toys[id] then
					won += 1
				end
			end
			local bonus = Sales.toyBonus(session)
			return {
				name = player.DisplayName,
				coins = data.coins,
				bag = math.floor(data.bagValue * Rules.sellMultiplier(data, Economy, Sales.saleBonus(session)) + 1e-6),
				voxels = data.bagVoxels,
				won = won,
				toys = #allToys,
				bonus = math.round(bonus * 1000) / 10,
			}
		end,
		position = function(player)
			local _, root = character(player)
			return root and root.Position
		end,
		send = send,
		sell = function(player, at)
			local session = sessions[player]
			if session then
				Sales.sell(session, at)
			end
		end,
		actions = {
			openUpgrades = screen("openUpgrades"),
			openTools = screen("openTools"),
			openBags = screen("openBags"),
			openBook = screen("openBook"),
			goRoom = function(player)
				local session = sessions[player]
				if session then
					Teleport.go(session.player, session.plot.spawnCFrame)
				end
			end,
		},
	})
end

local handlers: { [string]: (Session, any) -> () } = {}

handlers.choose = function(session, payload)
	Npcs.choose(session.player, payload)
end

handlers.leaveTalk = function(session)
	Npcs.stop(session.player)
end

Talk.handlers = handlers

return Talk
