-- Messages for swings, hits, the smash meter and loose parts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Sounds = require(Shared:WaitForChild("Sounds"))
local Tools = require(Shared:WaitForChild("Tools"))

local Client = script.Parent.Parent
local Attack = require(Client.Attack)
local AutoAim = require(Client.AutoAim)
local CombatCam = require(Client.CombatCam)
local Coop = require(Client.Coop)
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local Impact = require(Client.Impact)
local Meter = require(Client.Meter)
local Music = require(Client.Music)
local React = require(Client.React)
local Voxels = require(Client.Voxels)
local Weapons = require(Client.Weapons)

return {
	cooldown = function(data)
		Weapons.setCooldown(data.tool, data.seconds)
	end,
	-- somebody else's swing; your own starts the moment you press
	attack = function(data)
		Attack.play(data.who and data.who.Character, Tools.get(data.tool), data.to, data.speed, data.from, data.strike)
	end,
	launch = function(data)
		local info = Tools.get(data.tool)
		local character = (data.who or Players.LocalPlayer).Character
		Attack.launch(character, info, data.to, data.delay, data.free)
	end,
	hit = function(data)
		local info = Tools.get(data.tool) :: any
		-- somebody else's hit is smaller, unless it landed together with one of ours on the same toy
		local ours = data.host == Coop.owner() and Hud.nearPad()
		data.team = data.team and ours
		Impact.hit(info, data)
		if data.team then
			Fx.play("news_good", 1.35)
		end
		if not data.who then
			AutoAim.hit(data.count)
		end
		Attack.hit((data.who or Players.LocalPlayer).Character, info, data.position)
		if data.who then
			if ours then
				React.hit(info.shake * 0.4) -- the toy minds whoever hits it
			end
			return -- no shaking for somebody else's hits
		end
		Hud.struck()
		Music.hit()
		if not CombatCam.calm() then
			Fx.shake(info.shake)
		end
		CombatCam.hit(info)
		React.hit(info.shake, Weapons.shoveOf(info, data.position))
		Fx.play(if Sounds.get("hit_" .. info.id) then "hit_" .. info.id else "hit_toy", 0.92 + math.random() * 0.16)
	end,
	frenzy = function(data)
		Meter.set(data)
		if data.seconds > 0 then
			for _, tool in Tools.List do
				Weapons.setCooldown(tool.id, 0)
			end
			if not data.quiet then
				Hud.banner({ kind = "frenzy", sub = if data.team then "Everyone smashes faster!" else "Smash faster!" })
			end
		end
	end,
	-- loose parts: thrown, picked up, gathered to a spot, moved with the pad, cleared
	loose = Voxels.loose,
	taken = Voxels.taken,
	merge = Voxels.merge,
	toss = Voxels.toss,
	shift = Voxels.shift,
	clear = Voxels.clear,
	-- whose toy this player smashes now, and with how many
	coop = function(data)
		Coop.set(data)
		if data.meter then
			Meter.move(data.meter)
		end
		Hud.coop()
	end,
	core = function(data)
		Fx.burst(data.position, data.color, 30)
		Fx.shake(1.2)
		Fx.play("core")
		if data.first then
			-- the first smash of the game ends bigger: three more bursts in other colors and a harder shake
			Fx.shake(2.4)
			for i, color in { Color3.fromRGB(255, 215, 64), Color3.fromRGB(255, 90, 200), Color3.fromRGB(80, 230, 255) } do
				task.delay(i * 0.12, function()
					Fx.burst(data.position + Vector3.new((i - 2) * 3, i, 0), color, 30)
					Fx.play("core", 1 + i * 0.15)
				end)
			end
		end
		local sub = if data.owner then `You smashed {math.max(1, math.floor(data.share * 100 + 0.5))}% of {data.owner}'s toy`
			elseif data.twin then `{data.name}: a Twin Core, worth double`
			elseif data.helpers then `Grab the Core! With {data.helpers}`
			else `{data.name}: grab the Core`
		Hud.banner({ kind = "smashed", toy = data.toy, trait = data.trait, size = data.size, rarity = data.rarity, sub = sub })
	end,
} :: { [string]: (any) -> () }
