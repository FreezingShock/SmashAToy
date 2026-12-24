-- The Robux price this player really pays. Roblox changes it per player (Roblox Plus discount, price
-- tests), so it is asked for each live item; the planned price in Store is only shown until then.
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StoreIds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StoreIds"))

local Prices = {}

local known: { [string]: { [string]: number } } = { passes = {}, products = {}, members = {}, gifts = {} }
local asked = false

-- What a member pays. nil when there is no member price, or when the item is on sale but its cheaper product is not
-- made yet: the server then sells the normal one, so no lower price may be shown.
local function lower(item: any): number?
	if not item.member or ((StoreIds.products[item.id] or 0) ~= 0 and (StoreIds.members[item.id] or 0) == 0) then
		return nil
	end
	return known.members[item.id] or item.member
end

-- member: whether this player gets the lower member price
function Prices.of(item: any, member: boolean): number
	if item.kind == "pass" then
		return known.passes[item.id] or item.price
	end
	return (if member then lower(item) else nil) or known.products[item.id] or item.price
end

-- what a member pays, to show to everyone else; nil when there is no member price
function Prices.member(item: any): number?
	return lower(item)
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
	-- all at the same time: a hundred items asked one after another would take too long
	local function learn(group: string, ids: { [string]: number })
		local kind = if group == "passes" then Enum.InfoType.GamePass else Enum.InfoType.Product
		local waiting, learned = 1, false
		local function answered()
			waiting -= 1
			if waiting == 0 and learned then
				done()
			end
		end
		for id, real in ids do
			if real ~= 0 then
				waiting += 1
				task.spawn(function()
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(real, kind)
					end)
					if ok and info.PriceInRobux then
						known[group][id] = info.PriceInRobux
						learned = true
					end
					answered()
				end)
			end
		end
		answered()
	end
	for _, group in { "products", "members", "passes", "gifts" } do
		learn(group, (StoreIds :: any)[group])
	end
end

return Prices
