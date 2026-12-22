-- The only place Robux purchases turn into things. The client asks for an item by name; this checks
-- it, shows Roblox's own prompt, and gives the goods only when Roblox says the purchase happened.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Rules = require(Shared.Rules)
local Store = require(Shared.Store)
local StoreIds = require(Shared.StoreIds)

local Checkout = {}

-- how long to keep asking Roblox about a pass that was just bought: its answer can lag
local PASS_CHECKS = { 0, 2, 5, 10, 20 }

local TESTING = RunService:IsStudio()

type Game = {
	sessions: { [Player]: any },
	send: (Player, string, any?) -> (),
	toast: (Player, string, string?, { [string]: any }?) -> (),
	save: (any) -> boolean,
	refresh: (any) -> (), -- after tools or passes change
}
local host: Game

-- which item each product id sells
local itemOf: { [number]: Store.Item } = {}
for _, group in { StoreIds.products, StoreIds.members } do
	for id, product in group do
		if product ~= 0 then
			itemOf[product] = assert(Store.get(id), "StoreIds lists an unknown item: " .. id)
		end
	end
end

-- Roblox Plus, or the older Premium. Asked separately, so one failing does not hide the other.
local function isMember(player: Player): boolean
	local okPlus, plus = pcall(function()
		return (player :: any).HasRobloxSubscription
	end)
	local okPremium, membership = pcall(function()
		return player.MembershipType
	end)
	return (okPlus and plus == true) or (okPremium and membership == Enum.MembershipType.Premium)
end

function Checkout.buyer(session: any): Store.Buyer
	return {
		passes = session.passes,
		purchases = session.data.purchases,
		restricted = session.restricted,
		testing = TESTING,
	}
end

-- what the shop screen needs to know
function Checkout.state(session: any): any
	return {
		passes = session.passes,
		purchases = session.data.purchases,
		boosts = session.data.boosts,
		full = session.data.boostFull,
		restricted = session.restricted,
		testing = TESTING,
		member = isMember(session.player),
	}
end

function Checkout.perk(session: any, kind: string): number
	return Store.perk(kind, session.passes, session.data.boosts)
end

local function celebrate(session: any, item: Store.Item)
	host.send(session.player, "purchased", { id = item.id, name = item.name })
	session.dirty = true
end

local function givePass(session: any, item: Store.Item)
	if session.passes[item.id] then
		return
	end
	session.passes[item.id] = true
	host.refresh(session)
	celebrate(session, item)
end

local function giveProduct(session: any, item: Store.Item)
	local data = session.data
	for _, content in (Store.contents(item, data.tools, data.purchases)) do
		if content.party then
			for player, other in host.sessions do
				Rules.addBoost(other.data, content.party, (content.minutes or 0) * 60)
				other.dirty = true
				if other ~= session then
					host.toast(player, `{session.player.DisplayName} started a {item.name}! {Store.describe(content)}.`, "good", { kind = "party", item = item.id })
				end
			end
		else
			Rules.give(data, content)
		end
	end
	data.purchases[item.id] = (data.purchases[item.id] or 0) + 1
	host.refresh(session)
	celebrate(session, item)
end

-- the player pressed a price in the shop
function Checkout.request(session: any, id: any)
	local item = Store.get(id)
	if not item then
		return
	end
	local status = Store.status(item, Checkout.buyer(session), StoreIds, Workspace:GetServerTimeNow())
	if status ~= "ok" then
		return
	end
	local member = isMember(session.player)
	local real = if item.kind == "pass"
		then StoreIds.passes[item.id]
		else (if member and (StoreIds.members[item.id] or 0) ~= 0 then StoreIds.members[item.id] else StoreIds.products[item.id])
	if (real or 0) == 0 then
		-- only a Studio play test gets here
		host.toast(session.player, "Studio test: no Robux spent.")
		if item.kind == "pass" then
			givePass(session, item)
		else
			giveProduct(session, item)
		end
		return
	end
	if item.kind == "product" and not session.canSave then
		host.toast(session.player, "Your progress can't be saved right now, so the shop is closed. Please rejoin.", "warn", { kind = "save" })
		return
	end
	if item.kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(session.player, real)
	else
		MarketplaceService:PromptProductPurchase(session.player, real)
	end
end

-- Roblox calls this for every product purchase, and again later until it hears PurchaseGranted.
local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local session = player and host.sessions[player]
	-- without a loaded save there is nowhere safe to put it
	if not session or not session.canSave then
		return later
	end
	local item = itemOf[receipt.ProductId]
	if not item then
		warn(`[Checkout] product {receipt.ProductId} is not in StoreIds`)
		return later
	end
	-- the purchase id is saved with the goods, so a repeated receipt never pays out twice
	if not table.find(session.data.receipts, receipt.PurchaseId) then
		giveProduct(session, item)
		Rules.recordReceipt(session.data, receipt.PurchaseId)
	end
	return if host.save(session) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

-- Only Roblox's own answer counts: a cheat script can fake the "prompt finished" event.
local function ownsPass(session: any, item: Store.Item): boolean
	local ok, owned = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(session.player.UserId, StoreIds.passes[item.id])
	end)
	return ok and owned == true
end

-- looks up what the player already owns and what Roblox allows them to buy
function Checkout.join(session: any)
	local ok, policy = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(session.player)
	end)
	-- when in doubt, the strict answer (which is also how a session starts)
	session.restricted = not ok or policy.ArePaidRandomItemsRestricted ~= false
	for _, item in Store.Passes do
		if (StoreIds.passes[item.id] or 0) ~= 0 and ownsPass(session, item :: any) then
			session.passes[item.id] = true
		end
	end
	if host.sessions[session.player] == session then
		host.refresh(session)
		session.dirty = true
	end
end

-- boost time runs only while playing
function Checkout.tick(session: any, dt: number)
	for id, seconds in session.data.boosts do
		if seconds > dt then
			session.data.boosts[id] = seconds - dt
		else
			session.data.boosts[id] = nil
			session.data.boostFull[id] = nil
			session.dirty = true
			local boost = Store.Boosts[id]
			if boost then
				host.toast(session.player, `Your {boost.name} has run out.`, nil, { kind = "boostOver", boost = id })
			end
		end
	end
end

function Checkout.init(game_: Game)
	host = game_
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		local session = host.sessions[player]
		if not bought or not session then
			return
		end
		for _, item in Store.Passes do
			if StoreIds.passes[item.id] == passId and passId ~= 0 then
				for _, pause in PASS_CHECKS do
					task.wait(pause)
					if host.sessions[player] ~= session then
						return
					end
					if ownsPass(session, item :: any) then
						givePass(session, item :: any)
						return
					end
				end
			end
		end
	end)
end

return Checkout
