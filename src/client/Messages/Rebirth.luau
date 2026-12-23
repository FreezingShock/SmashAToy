-- What the server says about rebirths and the upgrades their Stars buy.
local Client = script.Parent.Parent
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)

return {
	rebirthed = function(data)
		Hud.toast(`Rebirth {data.rebirths}! You got {data.stars} Stars.`, "good", { kind = "reward" })
	end,
	-- the answer to buying an upgrade: its id, or no
	star = function(data)
		Fx.play(if data.no then "news_no" else "bought")
	end,
} :: { [string]: (any) -> () }
