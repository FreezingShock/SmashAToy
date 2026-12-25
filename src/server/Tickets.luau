-- Claw tickets and Cores: the timer that hands tickets out, and what happens when a Core is bagged.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)

local Checkout = require(script.Parent.Checkout)
local Sessions = require(script.Parent.Sessions)

type Session = Sessions.Session

local Tickets = {}

-- Roblox Plus members, and those with the older Premium, get tickets faster
function Tickets.premium(player: Player): boolean
	return Checkout.isMember(player)
end

-- `dt` seconds of being in the game
function Tickets.step(session: Session, dt: number)
	local premium = Tickets.premium(session.player)
	local arrived = Rules.tickTickets(session.data, Economy, dt, premium)
	-- joining or leaving changes the countdown the screen is showing
	if arrived > 0 or premium ~= session.premium then
		session.premium = premium
		session.dirty = true
	end
end

-- A whole Core went into the bag, or was banked as the player left. `id` is the loose piece's, so
-- the screen can send the ticket flying from it.
function Tickets.core(session: Session, rarity: string, id: number?)
	Rules.addCore(session.data, rarity)
	if Rules.rollTicket(session.data, Economy, Config.Rarity[rarity].tier, math.random()) and id then
		Sessions.send(session.player, "ticket", { id = id, rarity = rarity })
	end
	session.dirty = true
end

return Tickets
