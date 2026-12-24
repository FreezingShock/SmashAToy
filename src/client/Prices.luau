-- The Robux price this player really pays. Roblox changes it per player: Roblox Plus takes 10% off, 20% from the third
-- month, on top of what a region or a price test does. So Roblox is asked for each live item, and nothing here works a
-- discount out. The planned price in Store shows until Roblox has answered.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local Store = require(Shared:WaitForChild("Store"))
local StoreIds = require(Shared:WaitForChild("StoreIds"))

local Prices = {}

export type Price = { pays: number, before: number? } -- before: the price without Roblox Plus, when that took some off

local known: { [string]: { [string]: Price } } = { passes = {}, products = {}, gifts = {} }
local offSale: { [string]: boolean } = {} -- passes Roblox would refuse to sell
local listeners: { [string]: () -> () } = {}
local asked, watching = false, false
local RETRY = 3 -- seconds until Roblox is asked once more

local function of(item: any): Price?
	return known[if item.kind == "pass" then "passes" else "products"][item.id]
end

function Prices.of(item: any): number
	local price = of(item)
	return if price then price.pays else item.price
end

-- whether Roblox sells this pass now; nil until it has answered. Products are always sold.
function Prices.sold(item: any): boolean?
	if item.kind ~= "pass" then
		return true
	elseif offSale[item.id] == nil then
		return nil
	end
	return not offSale[item.id]
end

-- the price without Roblox Plus; nil when this player gets nothing off
function Prices.before(item: any): number?
	local price = of(item)
	return price and price.before
end

-- whether Roblox takes something off for this player. The older Premium may not, so only its answers count.
function Prices.lower(): boolean
	for _, group in known do
		for _, price in group do
			if price.before then
				return true
			end
		end
	end
	return false
end

-- what it costs to give to a friend
function Prices.gift(item: any): number
	local price = known.gifts[item.id]
	return if price then price.pays else item.price
end

-- a pass that is not on sale has no price, or 0
local function priced(price: any): boolean
	return type(price) == "number" and price > 0
end

local function read(info: any): Price?
	if type(info) ~= "table" or not priced(info.PriceInRobux) then
		return nil
	end
	local plus = false
	for _, discount in info.PriceDiscountDetails or {} do
		plus = plus or discount.Type == "RobloxPlusSubscription"
	end
	local full = info.UserBasePriceInRobux
	return { pays = info.PriceInRobux, before = if plus and full and full > info.PriceInRobux then full else nil }
end

-- Studio only (DevFlags.plus): what a member would see, on an account Roblox gives no discount. Also for items that are
-- not on sale yet, which have no price on Roblox.
local function pretend(info: any, item: any): Price
	local full = if priced(info.UserBasePriceInRobux) then info.UserBasePriceInRobux elseif priced(info.PriceInRobux) then info.PriceInRobux else item.price
	return { pays = math.floor(full * 0.9), before = full }
end

-- Asks once per visit, and again if the player joins or leaves Roblox Plus. `done` runs whenever prices come in; a
-- later one with the same name takes its place.
function Prices.load(name: string, done: () -> ())
	listeners[name] = done
	if asked then
		return
	end
	asked = true
	-- all at the same time: many items asked one after another would take too long
	for group, ids in { passes = StoreIds.passes, products = StoreIds.products, gifts = StoreIds.gifts } :: any do
		local kind = if group == "passes" then Enum.InfoType.GamePass else Enum.InfoType.Product
		local waiting, learned = 1, false
		local function answered()
			waiting -= 1
			if waiting == 0 and learned then
				for _, listener in listeners do
					listener()
				end
			end
		end
		for id, real in ids do
			if real ~= 0 then
				waiting += 1
				task.spawn(function()
					for try = 1, 2 do
						local ok, info = pcall(function()
							return MarketplaceService:GetProductInfoAsync(real, kind)
						end)
						if ok then
							if group == "passes" then
								offSale[id] = type(info) == "table" and (info.IsForSale == false or not priced(info.PriceInRobux))
							end
							known[group][id] = if DevFlags.plus() then pretend(info, Store.get(id)) else read(info)
							learned = true
							break
						elseif try == 1 then
							task.wait(RETRY)
						end
					end
					answered()
				end)
			end
		end
		answered()
	end
	if not watching then
		watching = true
		pcall(function()
			(Players.LocalPlayer :: any):GetPropertyChangedSignal("HasRobloxSubscription"):Connect(function()
				asked = false
				Prices.load(name, listeners[name])
			end)
		end)
	end
end

return Prices
