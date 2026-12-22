-- A player's room as it changes: size, pad, stage, trophies and sign.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Rules = require(Shared.Rules)
local Traits = require(Shared.Traits)

local Server = script.Parent
local Checkout = require(Server.Checkout)
local GearStands = require(Server.GearStands)
local Loose = require(Server.Loose)
local Sessions = require(Server.Sessions)
local ToyList = require(Server.ToyList)
local ToyView = require(Server.ToyView)
local World = require(Server.World)

type Session = Sessions.Session

local toys = ToyList.byId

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

function Room.refresh(session: Session)
	World.setSize(session.plot, Rules.roomLevel(session.data, Economy))
	Room.settlePad(session)
	World.setStage(session.plot, Rules.storeStage(session.data, Config.StoreStages))
	GearStands.refresh(session.plot.model, session.data.upgrades)
end

-- mini copies of the toys the player has won, each in its best trait and size, rarest first, on the room's shelves
function Room.refreshTrophies(session: Session)
	local plot = session.plot
	plot.trophies:ClearAllChildren()
	local ids = {}
	for id, count in session.data.won do
		if count > 0 and toys[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ta, tb = Config.Rarity[toys[a].rarity].tier, Config.Rarity[toys[b].rarity].tier
		if ta ~= tb then
			return ta > tb
		end
		return a < b
	end)
	for i, id in ids do
		local at = World.trophyCFrame(plot, i)
		if not at then
			break
		end
		local toy = toys[id]
		local trait, size = Traits.best(session.data.finds[id])
		local sizeInfo = Traits.size(size)
		local scale = Traits.scale(toy.grid, Config.TrophySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3]),
			if sizeInfo then sizeInfo.shelf else 1, Config.TrophyMax, Config.TrophyMax)
		ToyView.new(plot.trophies, toy, at, scale, false, { trait = trait, size = size })
	end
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
end

-- the room is free again
function Room.clearSign(plot: World.Plot)
	plot.sign.Text = "OPEN ARCADE"
	plot.sign.TextColor3 = signColors[plot]
	plot.model:SetAttribute("Owner", nil)
end

return Room
