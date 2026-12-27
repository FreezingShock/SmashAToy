-- Messages for fighting workers (server/WorkerFight): the same attacks, shots, impacts and numbers as a
-- player's, on the worker's own avatar. Your screen and camera stay still for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Sounds = require(Shared:WaitForChild("Sounds"))
local Tools = require(Shared:WaitForChild("Tools"))

local Client = script.Parent.Parent
local Attack = require(Client.Attack)
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local Impact = require(Client.Impact)
local PriceTag = require(Client.PriceTag)
local React = require(Client.React)
local WorkerView = require(Client.WorkerView)

local QUIET, HEAR, GAP = 0.3, 45, 0.12 -- their hits' loudness, how far they are heard, seconds between two
local heard = 0

return {
	workerSwing = function(data)
		Attack.play(WorkerView.model(data.plot, data.id), Tools.get(data.tool), data.to, data.speed, data.from, data.strike)
	end,
	workerLaunch = function(data)
		Attack.launch(WorkerView.model(data.plot, data.id), Tools.get(data.tool), data.to, data.delay)
	end,
	workerHit = function(data)
		local model = WorkerView.model(data.plot, data.id)
		if not model then
			return -- too far away to be drawn, so its hits are too
		end
		local info = Tools.get(data.tool) :: any
		local far = (Workspace.CurrentCamera.CFrame.Position - data.position).Magnitude
		local mine = data.plot == Hud.plot()
		Impact.hit(info, {
			position = data.position, color = data.color, count = data.count, share = data.share, big = data.big,
			-- a zone's coins are paid as shown; the pad's parts still have to be sold
			worth = if not mine then 0 elseif data.zone then data.worth else data.worth * PriceTag.rate(),
			crew = if far <= Config.Workers.Numbers then "shown" else "far",
			toy = React.near(data.position, 12),
		})
		Attack.hit(model, info, data.position)
		if not data.zone and mine and Hud.nearPad() then
			React.hit(info.shake * 0.4)
		end
		if far <= HEAR and os.clock() - heard > GAP then
			heard = os.clock()
			Fx.play(if Sounds.get("hit_" .. info.id) then "hit_" .. info.id else "hit_toy", 0.92 + math.random() * 0.16, nil, QUIET * (1 - far / HEAR))
		end
	end,
} :: { [string]: (any) -> () }
