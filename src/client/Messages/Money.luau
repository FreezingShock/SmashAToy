-- Messages for sales and purchases.
local Client = script.Parent.Parent
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local Weapons = require(Client.Weapons)

return {
	sold = function(data)
		Hud.banner({ kind = "sold", amount = data.coins, sub = "coins for your parts" })
		Hud.sale(data.coins, data.total)
	end,
	purchased = function(data)
		Hud.toast(`{data.name} is yours!`, "good", { kind = "bought", item = data.id })
	end,
	bought = function(data)
		Fx.play("bought", 1 + 0.06 * (data.tier or 0))
		if data.key == "tool" then
			task.defer(Weapons.use, data.tool)
		elseif data.key == "weapon" and data.tier > data.from and Weapons.selected() == data.id then
			task.defer(Weapons.use, data.id) -- the server built it again in its new look
		end
	end,
} :: { [string]: (any) -> () }
