-- Another player's ride down the Worker Chute, for whoever stands beside it. See Shows/Claw for what `s` is. The floors
-- come one at a time, as they do for the player, and play one after the other; behind, they play faster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorkerRoll = require(Shared:WaitForChild("WorkerRoll"))

local Client = script.Parent.Parent
local ChuteDoors = require(Client.ChuteDoors)
local ChuteHud = require(Client.ChuteHud)
local Motion = require(Client.Motion)
local PlayStage = require(Client.PlayStage)
local WorkerActor = require(Client.WorkerActor)

local K = Config.Chute
local TALL = 1.62 -- the worker in the tower
local HURRY = 3 -- how much faster a floor plays while others wait behind it

local Show = { finishes = true }

function Show.new(s: any)
	s.g = { origin = s.origin, folder = s.folder }
	s.hidden = {}
	for _, d in PlayStage.partsOf(s.machine, "Slats") do
		table.insert(s.hidden, d)
	end
	PlayStage.hide(s.hidden, true)
	s.at = Vector3.new(0, K.Top + K.Step, K.Deep)
	s.actor = WorkerActor.new(s.folder, nil, 1, TALL, s.origin * CFrame.new(s.at))
	s.actor:play("fall")
	s.queue, s.t = {}, 0
	if s.record.ride then
		table.insert(s.queue, s.record.ride)
	end
end

-- another part of the record has come
function Show.heard(s: any, part: any)
	if part.ride then
		table.insert(s.queue, part.ride)
	end
end

local function place(s: any, x: number, y: number, lean: number?)
	s.at = Vector3.new(x, y, K.Deep)
	s.actor:move(s.origin * CFrame.new(s.at) * CFrame.Angles(0, 0, lean or 0))
end

local function enter(s: any, ride: any)
	s.now, s.t, s.landed = ride, 0, false
	ChuteDoors.set(s.g, ride.number, ride.floor)
	ChuteDoors.place(s.g, 0)
	s.from = s.at
	s.actor:play("fall")
	s.actor:paint(ChuteHud.rarityColor(ride.rarity):Lerp(Color3.new(1, 1, 1), 0.3))
	s.sound("ride_wind", 0.95 + ride.number * 0.03)
end

local function dive(s: any, dt: number): boolean
	if not s.diving then
		s.diving, s.from = 0, s.at
		s.actor:play("fall")
		s.sound("ride_dive")
	end
	s.diving += dt
	local f = math.min(1, s.diving / K.Dive)
	place(s, Motion.lerp(s.from.X, 0, Motion.smooth(math.min(1, f * 2))), Motion.lerp(s.from.Y, 1.4, f * f))
	return f >= 1
end

function Show.step(s: any, dt: number, _: number): boolean
	local ride, won = s.now, s.record.prize
	if s.diving then
		return dive(s, dt)
	end
	if not ride then
		local first = table.remove(s.queue, 1)
		if first then
			enter(s, first)
		end
		return won ~= nil and first == nil and dive(s, dt)
	end
	s.t += dt * (if #s.queue > 1 then HURRY else 1)
	local floor, y, t = ride.floor, s.g.row.y, s.t
	local limit = K.Half - 0.45
	local x = math.clamp(ChuteDoors.across(floor.x), -limit, limit)
	-- up again on the fan's air, then down to the doors
	local lift = if ride.again then K.Fan else 0
	if t < lift then
		local f = t / lift
		place(s, s.from.X, Motion.lerp(s.from.Y, y + K.Step + 0.6, Motion.out(f)), math.sin(f * math.pi * 2) * 0.5)
		return false
	end
	local start = if ride.again then y + K.Step + 0.6 else s.from.Y
	local float = K.Drift + (if floor.event ~= "calm" then K.Card else 0)
	local f = (t - lift) / float
	if f < 1 then
		place(s, Motion.lerp(s.from.X, x, Motion.smooth(f)), Motion.lerp(start, y, f * f), math.sin(t * 9) * 0.06)
		return false
	end
	local landed = s.g.row.landed
	if not s.landed then
		s.landed = true
		place(s, x, y)
		s.actor:play("idle")
		s.sound("ride_land", 1 + ride.number * 0.04)
		s.sparks("drop", s.origin * Vector3.new(x, y + 0.1, 0.4), { color = landed.color, scale = 0.6 })
	end
	t -= lift + float + (if ride.fan then K.Choose else K.Stand)
	local following = s.queue[1]
	if t < 0 or not (following or won) then
		return false -- they have not said yet whether they go through
	end
	if following and following.again then
		enter(s, table.remove(s.queue, 1))
		return false
	end
	if not s.went or s.went ~= ride then
		s.went, s.goneAt = ride, s.t
		s.sound("ride_door")
		s.sparks("brace", s.origin * Vector3.new(x, y + 1, 0.8), { color = landed.color, scale = 0.7 })
	end
	local through = math.min(1, (s.t - s.goneAt) / K.Through)
	landed.open = Motion.out(through)
	ChuteDoors.door(s.g, landed, y, 0)
	place(s, x, y - math.max(0, through - 0.5) * 2.4)
	if through >= 1 then
		if following then
			enter(s, table.remove(s.queue, 1))
		else
			return dive(s, 0)
		end
	end
	return false
end

function Show.take(s: any)
	s.actor.model.Parent = nil
end

function Show.mouth(s: any): Vector3
	return s.origin * Vector3.new(0, 1, 4)
end

function Show.rest(s: any)
	PlayStage.hide(s.hidden, false)
	s.actor:destroy()
end

return Show
