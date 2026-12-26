-- Messages for swings, hits, the smash meter and loose parts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tools = require(Shared:WaitForChild("Tools"))

local Client = script.Parent.Parent
local Attack = require(Client.Attack)
local AutoAim = require(Client.AutoAim)
local CombatCam = require(Client.CombatCam)
local Coop = require(Client.Coop)
local Deals = require(Client.Deals)
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local Impact = require(Client.Impact)
local Meter = require(Client.Meter)
local Particles = require(Client.Particles)
local React = require(Client.React)
local Voxels = require(Client.Voxels)
local Weapons = require(Client.Weapons)
local FinalSmash = require(Client.FinalSmash)

local CONFETTI = { Color3.fromRGB(255, 90, 200), Color3.fromRGB(255, 215, 64), Color3.fromRGB(80, 230, 255) }

local broke: string? = nil -- what the last hit took off, for the blow that finishes the toy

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
		if data.bought and not data.who then
			CombatCam.strike(info, data.to, nil, nil, 1) -- a bought bomb has no swing before it to turn the camera
		end
	end,
	-- the Confetti Pop, and a toy finished with the Confetti Smash pass
	confetti = function(data)
		for i, color in CONFETTI do
			task.delay((i - 1) * 0.12, Particles.play, "confetti", data.position, { color = color, scale = if data.toy then 1.3 else 1 })
		end
		if not data.toy then
			Fx.play("news_good", 1.2)
		end
	end,
	hit = function(data)
		local info = Tools.get(data.tool) :: any
		-- somebody else's hit is smaller, unless it landed together with one of ours on the same toy
		local ours = data.host == Coop.owner() and Hud.nearPad()
		data.team = data.team and ours
		data.tint, data.second, data.stage = Attack.glow((data.who or Players.LocalPlayer).Character, info.id)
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
		broke = data.material
		Fx.hit(info, data.share, data.big, CombatCam.calm(), CombatCam.active(), broke)
		CombatCam.hit(info)
		React.hit(info.shake, Weapons.shoveOf(info, data.position))
	end,
	frenzy = function(data)
		Meter.set(data)
		if data.seconds > 0 then
			Deals.frenzy(data.bought == true)
			for _, tool in Tools.List do
				Weapons.setCooldown(tool.id, 0)
			end
			if not data.quiet and not Hud.busy() then
				Fx.play("news_frenzy") -- the smash meter shows the rest (SmashMeter)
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
		Attack.hold(Players.LocalPlayer.Character, 0.09)
		Fx.finish(broke)
		broke = nil
		FinalSmash.play(data)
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
		local sub = if data.keeper then `{data.name} will be back in {data.keeper} seconds`
			elseif data.owner then `You smashed {math.max(1, math.floor(data.share * 100 + 0.5))}% of {data.owner}'s toy`
			elseif data.twin then `{data.name}: a Twin Core, worth double`
			elseif data.helpers then `Grab the Core! With {data.helpers}`
			else `{data.name}: grab the Core`
		Hud.smashed({ sub = sub, core = not data.keeper, toy = data.toy, name = data.name, trait = data.trait, size = data.size, rarity = data.rarity })
	end,
} :: { [string]: (any) -> () }
