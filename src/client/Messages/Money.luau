-- Messages for sales and purchases.
local Client = script.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoinFlight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CoinFlight"))

local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local SaleShow = require(Client.SaleShow)
local Shop = require(Client.Shop)
local Weapons = require(Client.Weapons)

return {
	sold = function(data)
		Hud.banner({ kind = "sold", amount = data.coins, sub = "coins for your parts" })
		local size = CoinFlight.size(data.coins, data.full)
		Hud.sale(data.coins, data.total, size, SaleShow.play(data.at, size))
		if data.first then
			Hud.firstDeal() -- once ever, when the first sale has played out
		end
	end,
	purchased = function(data)
		-- `from` is the friend who gave it
		Hud.toast(if data.from then `{data.from} gave you {data.name}!` else `{data.name} is yours!`, "good", { kind = "bought", item = data.id })
		Shop.bought(data.id)
	end,
	friends = Shop.friends, -- who a gift can go to
	cart = Shop.cart, -- how checking out goes
	bought = function(data)
		Fx.play("bought", 1 + 0.06 * (data.tier or 0))
		if data.key == "tool" then
			task.defer(Weapons.use, data.tool)
		elseif data.key == "weapon" and data.tier > data.from and Weapons.selected() == data.id then
			task.defer(Weapons.use, data.id) -- the server built it again in its new look
		end
	end,
} :: { [string]: (any) -> () }
