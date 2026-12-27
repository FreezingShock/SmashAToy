-- Greets a returning player, and pays for the time they were away: the crew went on working in its smash zones at the rate it has
-- while they play, for the first Config.Workers.Away.Most seconds (Nate chose 2 hours). The coins can be spent like any
-- other, but count toward no rebirth and no deal, or waiting would beat playing.
--
-- When the WELCOME BACK card goes up (Welcome.due), the coins wait for its COLLECT (`session.owed`), so the
-- counter rolls up where the player sees it. They are paid anyway after Welcome.Wait, and on leaving.
--
-- `data.lastSeen` is the time the player was last here. It stands still from joining until the pay is in
-- the save, so leaving before that loses nothing, and moves on in the same step, so nothing is paid twice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Breaking = require(Shared.Breaking)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Store = require(Shared.Store)
local Welcome = require(Shared.Welcome)
local Config = require(Shared.Config)
local WorkerPay = require(Shared.WorkerPay)

local Server = script.Parent
local Sales = require(Server.Sales)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)

local Away = {}

-- what an ordinary toy of a rarity takes to break
local powers: { [number]: number } = {}
function Away.power(tier: number): number
	local power = powers[tier]
	if not power then
		local list = ToyList.byTier[tier]
		power = 0
		for _, toy in list do
			power += Breaking.power(toy, tier, nil, nil) / #list
		end
		powers[tier] = math.max(1, power)
	end
	return powers[tier]
end

-- the sale bonus without boosts, whose time stands still while the player is away
local function rate(session: any): number
	return (1 + Sales.toyBonus(session)) * Rules.salesLift(session.data) * Store.perk("sell", session.passes, {})
end

-- the card is shut, or has waited long enough: the coins go in, and the news counts as told
function Away.settle(session: any)
	local owed = session.owed
	if not owed then
		return
	end
	session.owed = nil
	local data = session.data
	if owed.coins > 0 then
		Rules.refund(data, owed.coins)
	end
	data.seenVersion = Welcome.Version
	data.lastSeen = math.max(data.lastSeen, os.time())
	session.dirty = true
end

local function pay(session: any)
	local data = session.data
	local seconds = if data.lastSeen > 0 then os.time() - data.lastSeen else 0
	local shares, total = WorkerPay.away(data, seconds, Away.power(data.tier), rate(session))
	local played = data.sold or data.grabs > 0
	if data.lastSeen == 0 or not played then
		data.seenVersion = Welcome.Version -- nothing is news to someone new
	end
	if Welcome.due(seconds, total, data.seenVersion, played, Config.Workers.Away.Show) then
		session.owed = { coins = total, left = Welcome.Wait }
		Sessions.send(session.player, "away", { card = true, seconds = seconds, coins = total, workers = shares, since = data.seenVersion })
	elseif total > 0 then
		Rules.refund(data, total)
		session.dirty = true
		Sessions.send(session.player, "away", { seconds = seconds, coins = total, workers = shares })
	end
end

-- called several times a second for everyone who is here
function Away.step(session: any, dt: number)
	if session.awayIn then
		session.awayIn -= dt
		-- the passes a player owns raise the pay, so wait for Roblox to say which; but not for ever
		if not session.passesRead and session.awayIn > 0 then
			return
		end
		session.awayIn = nil
		pay(session)
	end
	if session.owed then
		session.owed.left -= dt
		if session.owed.left > 0 then
			return
		end
		Away.settle(session)
	end
	session.data.lastSeen = math.max(session.data.lastSeen, os.time())
end

return Away
