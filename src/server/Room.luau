-- A player's room as it changes: size, pad, stage, trophies and sign.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ArcadeStages = require(Shared.ArcadeStages)
local Builds = require(Shared.Builds)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local GearInfo = require(Shared.GearInfo)
local Rules = require(Shared.Rules)

local Server = script.Parent
local Cabinet = require(Server.Cabinet)
local CharmCabinet = require(Server.CharmCabinet)
local Checkout = require(Server.Checkout)
local GearStands = require(Server.GearStands)
local Loose = require(Server.Loose)
local Sessions = require(Server.Sessions)
local Statues = require(Server.Statues)
local World = require(Server.World)

type Session = Sessions.Session

local Room = {}

-- a grown room's pad moves to the new middle, with the toy on it, once no swing is in the air
function Room.settlePad(session: Session)
	local now = os.clock()
	if not World.padDue(session.plot) or now < session.busyUntil or now < session.landsAt then
		return
	end
	local delta = World.movePad(session.plot)
	if session.pad then
		session.pad:shift(delta)
	end
	Loose.shift(session.player, delta)
	session.dirty = true
end

-- what stands in this room, for every client that sees it (client/Builds)
function Room.tellBuilt(session: Session)
	local ids = {}
	for _, thing in Builds.List do
		if Builds.has(session.data, thing.id) then
			table.insert(ids, thing.id)
		end
	end
	session.plot.model:SetAttribute("Built", table.concat(ids, ","))
	session.plot.model:SetAttribute("Stages", ArcadeStages.write(session.data)) -- how it looks (client/ArcadeShow)
end

function Room.refresh(session: Session)
	World.setSize(session.plot, Rules.roomLevel(session.data, Economy))
	Room.settlePad(session)
	local data = session.data
	World.setStage(session.plot, Rules.storeStage(data, Config.StoreStages), Builds.has(data, "trim"), Builds.has(data, "arch"), Builds.has(data, "stand"))
	Statues.gild(session.plot.index, Builds.has(data, "stand"))
	Room.tellBuilt(session)
	local levels: { [string]: number } = table.clone(session.data.upgrades :: any)
	local set = Rules.diceSet(session.data)
	levels.dice = GearInfo.diceLevel(set.worn, set.count)
	GearStands.refresh(session.plot.model, levels)
end

-- marks the cabinets with the charms found and the toys the player has won, each in its best trait and size
function Room.refreshTrophies(session: Session)
	Cabinet.show(session.plot.model:FindFirstChild("Shelves") :: Instance, session.data.won, session.data.finds)
	CharmCabinet.show(session.plot.model, session.data.charms)
end

function Room.clearTrophies(plot: World.Plot)
	Cabinet.clear(plot.model:FindFirstChild("Shelves") :: Instance)
	CharmCabinet.show(plot.model, {})
end

local VIP_COLOR = Color3.fromRGB(255, 217, 46)
local signColors: { [any]: Color3 } = {} -- every room's own sign color

function Room.init(plots: { World.Plot })
	for _, plot in plots do
		signColors[plot] = plot.sign.TextColor3
	end
end

function Room.paintSign(session: Session)
	local vip = Checkout.perk(session, "sign") > 1
	session.plot.sign.Text = (if vip then "★ " else "") .. `{string.upper(session.player.DisplayName)}'S ARCADE` .. (if vip then " ★" else "")
	session.plot.sign.TextColor3 = if vip then VIP_COLOR else signColors[session.plot]
	session.plot.machine:SetAttribute("Rainbow", if Checkout.perk(session, "rainbow") > 1 then true else nil) -- client/RainbowClaw
end

-- the room is free again
function Room.clearSign(plot: World.Plot)
	plot.sign.Text = "OPEN ARCADE"
	plot.sign.TextColor3 = signColors[plot]
	if plot.machine:GetAttribute("Rainbow") then
		plot.machine:SetAttribute("Rainbow", nil)
		plot.machine:SetAttribute("Look", nil) -- the next owner gets it built again, in its own colors
	end
	plot.model:SetAttribute("Owner", nil)
	plot.model:SetAttribute("Stages", nil)
	plot.model:SetAttribute("Built", nil) -- a free room shows everything
	Statues.gild(plot.index, false)
end

return Room
