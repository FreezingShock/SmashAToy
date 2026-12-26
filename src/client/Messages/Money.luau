-- Messages for sales and purchases.
local Client = script.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoinFlight = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CoinFlight"))

local InstantSell = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("InstantSell"))

local Fx = require(Client.Fx)
local Deals = require(Client.Deals)
local Hud = require(Client.Hud)
local PurchaseReveal = require(Client.PurchaseReveal)
local SaleShow = require(Client.SaleShow)
local SellArea = require(Client.SellArea)
local Shop = require(Client.Shop)
local Weapons = require(Client.Weapons)

return {
	sold = function(data)
		local left = data.left -- free instant sales still to come, when this was one
		Hud.banner({ kind = "sold", amount = data.coins, sub = if left then InstantSell.said(left) else "for your parts",
			note = if not left then nil elseif left == 0 then "SOLD! LAST FREE ONE" else `SOLD! {left} FREE LEFT` })
		local size = CoinFlight.size(data.coins, data.full)
		Hud.sale(data.coins, data.total, size, SaleShow.play(data.at, size))
		SellArea.flash(data.at)
		Deals.sold(data.first == true)
	end,
	purchased = function(data)
		-- `from` is the friend who gave it, `to` the friend it was bought for
		PurchaseReveal.add(data)
		if not data.to then
			Shop.bought(data.id)
		end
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
