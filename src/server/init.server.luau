-- Server: owns every win, hit, coin and upgrade. Clients only send requests.
-- This script starts everything and runs the clock. What a message does is in Features/.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FrameCost = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameCost"))
local Flush = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Flush"))
local Server = script
local Away = require(Server.Away)
local BuildPads = require(Server.BuildPads)
local Checkout = require(Server.Checkout)
local Coop = require(Server.Coop)
local Crew = require(Server.Crew)
local Dev = require(Server.Dev)
local Doors = require(Server.Doors)
local Funnels = require(Server.Funnels)
local Gear = require(Server.Gear)
local HallShow = require(Server.HallShow)
local InstantSell = require(Server.InstantSell)
local Join = require(Server.Join)
local Loose = require(Server.Loose)
local Npcs = require(Server.Npcs)
local Pickup = require(Server.Pickup)
local RebirthStand = require(Server.RebirthStand)
local Reach = require(Server.Reach)
local Room = require(Server.Room)
local Sessions = require(Server.Sessions)
local Snapshot = require(Server.Snapshot)
local Spectate = require(Server.Spectate)
local ToyPad = require(Server.ToyPad)
local Uploads = require(Server.Uploads)
local World = require(Server.World)
local Book = require(Server.Features.Book)
local Talk = require(Server.Features.Talk)
local Rebirth = require(Server.Features.Rebirth)
local Rewards = require(Server.Features.Rewards)
local Stay = require(Server.Features.Stay)
local Tickets = require(Server.Tickets)

local sessions, character = Sessions.all, Sessions.character

-- a model line-up built in Studio for looking over is not part of play
local lineup = workspace:FindFirstChild("LineUp")
if lineup then
	lineup:Destroy()
end

Loose.init(Sessions.send)
Uploads.load()
local plots, hall = World.build(true) -- rooms are furnished as players move in (server/Join)
Room.init(plots)

-- Every module in Features may return `init`, run once here, and `handlers`, one per message a client sends.
local handlers: { [string]: (Sessions.Session, any) -> () } = {}
for _, module in script.Features:GetChildren() do
	local feature = require(module) :: any
	for kind, handler in feature.handlers or {} do
		assert(not handlers[kind], `two features handle "{kind}"`)
		handlers[kind] = FrameCost.wrap("on " .. kind, handler)
	end
	if feature.init then
		feature.init()
	end
end

-- these come in close together and are limited by the state of the game itself
local UNGUARDED = { press = true, drop = true, settle = true, swing = true, noshow = true, dropStop = true, dropLand = true, dropNoshow = true, dropReady = true,
	cannonFire = true, cannonRoll = true, cannonNoshow = true, cannonReady = true, rideOn = true, rideSkip = true }

Sessions.toServer.OnServerEvent:Connect(function(player, kind, payload)
	local session = sessions[player]
	local handler = type(kind) == "string" and handlers[kind]
	if not session or session.closing or not handler then
		return
	end
	-- simple flood guard; QTE presses are limited by the game state itself
	if kind == "seen" or kind == "sync" or kind == "titlePlay" or kind == "shopSeen" or kind == "sawDeal" or kind == "peek" then
		handler(session, payload) -- goes out as a game closes: a lost one would lock the won toy, and it must not cost the next message
		return
	end
	local now = os.clock()
	if not UNGUARDED[kind] and now - session.lastAction < 0.08 then
		return
	end
	if session.below and not Rebirth.allows(kind) then
		return -- down in the rebirth area there is only its own screen
	end
	session.lastAction = now
	if not BuildPads.allows(session, kind, payload) then
		return
	end
	handler(session, payload)
end)

Dev.start(handlers) -- Studio only; before anyone joins
Join.start(plots)

-- pickup and state updates, 10 times a second
local elapsed = 0
RunService.Heartbeat:Connect(FrameCost.wrap("serverTick", function(dt: number)
	-- every frame, so a button on the floor is bought as soon as it is stepped on
	for player, session in sessions do
		if not session.closing then
			local _, root = character(player)
			BuildPads.step(session, root)
		end
	end
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	local step = elapsed
	elapsed = 0
	Npcs.step()
	Spectate.step()
	for player, session in sessions do
		if session.closing then
			continue
		end
		local _, root = character(player)
		local before = Loose.count(player)
		if root then
			Book.look(session, root)
		end
		Room.settlePad(session)
		ToyPad.feed(session)
		Checkout.tick(session, step)
		Tickets.step(session, step)
		Rewards.step(session, step)
		Stay.step(session, step)
		Reach.step(session)
		Away.step(session, step)
		Funnels.step(session, step)
		local full = Pickup.step(session, if session.below then nil else root)
		InstantSell.step(session, if session.below then nil else root)
		Crew.step(session)
		Gear.step(session)
		Coop.step(session)
		Coop.arrivals(session)
		if Loose.count(player) ~= before then
			session.dirty = true
		end
		if full then
			Pickup.full(session)
		end
		if session.dirty then
			session.dirty = false
			Snapshot.send(session)
			Room.tellBuilt(session)
			RebirthStand.show(session.plot, session.data)
		end
	end
end))

Talk.open(plots, hall)
Doors.open(hall)
HallShow.open(plots, hall)
-- everything is standing now: whatever is left level with its neighbour would flicker
Flush.separate(workspace.Factories:GetDescendants(), 0)
