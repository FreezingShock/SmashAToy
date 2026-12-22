-- The Robux price this player really pays. Roblox changes it per player (Roblox Plus discount, price
-- tests), so it is asked for each live item; the planned price in Store is only shown until then.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoreIds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StoreIds"))

local Prices = {}

local known: { [string]: { [string]: number } } = { passes = {}, products = {}, members = {}, gifts = {} }
local asked = false

-- member: whether this player gets the lower member price
function Prices.of(item: any, member: boolean): number
	if item.kind == "pass" then
		return known.passes[item.id] or item.price
	end
	if member and item.member then
		return known.members[item.id] or item.member
	end
	return known.products[item.id] or item.price
end

-- what a member pays, to show to everyone else; nil when there is no member price
function Prices.member(item: any): number?
	return item.member and (known.members[item.id] or item.member)
end

-- what it costs to give to a friend. Roblox's own discounts are not known until its window opens.
function Prices.gift(item: any): number
	return known.gifts[item.id] or item.price
end

-- asks once per visit, then calls `done` if anything was learned
function Prices.load(done: () -> ())
	if asked then
		return
	end
	asked = true
	task.spawn(function()
		local learned = false
		for group, ids in { passes = StoreIds.passes, products = StoreIds.products, members = StoreIds.members, gifts = StoreIds.gifts } :: any do
			local kind = if group == "passes" then Enum.InfoType.GamePass else Enum.InfoType.Product
			for id, real in ids do
				if real ~= 0 then
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(real, kind)
					end)
					if ok and info.PriceInRobux then
						known[group][id] = info.PriceInRobux
						learned = true
					end
				end
			end
		end
		if learned then
			done()
		end
	end)
end

return Prices
