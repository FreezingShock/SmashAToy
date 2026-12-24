-- Things bought to be used once (Store.Charges): the button on the play screen, or USE NOW after a purchase.
-- One is spent only when it does something: a bomb whose toy is gone by the time it lands is kept.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cuts = require(Shared.Cuts)
local Economy = require(Shared.Economy)
local Frenzy = require(Shared.Frenzy)
local Rules = require(Shared.Rules)
local Store = require(Shared.Store)
local Tools = require(Shared.Tools)

local Server = script.Parent.Parent
local Coop = require(Server.Coop)
local Sessions = require(Server.Sessions)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local sessions, send, toast, character = Sessions.all, Sessions.send, Sessions.toast, Sessions.character

local BOMB = Tools.get("nuke") :: Tools.Tool
local CONFETTI_GAP = 1 -- seconds between two pops

local Charges = {}

local falling: { [Session]: any } = setmetatable({} :: any, { __mode = "k" }) -- the toy a bomb is on its way to
local popped: { [Session]: number } = setmetatable({} :: any, { __mode = "k" })

-- why the toy on the player's own pad can't take one now, nil when it can
local function blocked(session: Session, now: number): string?
	local view, info = session.pad, session.padInfo
	if not view or not info then
		return "Win a toy first. This one stays saved for you."
	elseif now < session.risingUntil then
		return "Wait until your toy has landed."
	elseif not Sessions.near(session.player, session.plot.padPosition, Tools.reach(BOMB, true)) then
		return "Go to your toy first. This one stays saved for you."
	end
	return nil
end

local function spend(session: Session, id: string)
	Rules.useCharge(session.data, id)
	session.dirty = true
end

-- the whole toy comes off in one hit, worth exactly what smashing it by hand is
local function land(session: Session, view: any)
	falling[session] = nil
	if sessions[session.player] ~= session or session.closing or session.pad ~= view or (session.data.charges.nuke or 0) < 1 then
		return
	end
	local info = session.padInfo :: any
	local grid = view.grid
	local left = grid.count - grid.coreCount
	if left <= 0 then
		return
	end
	spend(session, "nuke")
	local x, y, z = grid.gx / 2, grid.gy / 2, grid.gz / 2
	local at = (view.cframe * CFrame.new(0, y * view.scale, 0)).Position
	local removed, fallen = view:carve(Cuts.pick(grid, BOMB.cut, { x = x, y = y, z = z, fromX = x, fromZ = -1 }, left, BOMB.shape, math.random))
	local rest, more = view:carve(grid:ordinary()) -- whatever the cut's shape left standing
	for _, list in { fallen, rest, more } do
		table.move(list, 1, #list, #removed + 1, removed)
	end
	local color = view:style({ x = removed[1].x, y = removed[1].y, z = removed[1].z, w = 1, h = 1, d = 1, p = removed[1].p }).color
	ToyPad.spill(session, removed, at, { pieces = BOMB.pieces, fling = BOMB.fling, blast = BOMB.blast })
	Coop.took(session, session.player, #removed)
	Coop.show(session, "hit", { tool = BOMB.id, position = at, color = color, count = #removed, big = true,
		share = left / math.max(1, grid.total - grid.coreTotal), worth = #removed * info.perVoxel, host = session.player.UserId })
	Coop.finish(session)
end

local use: { [string]: (Session, number) -> () } = {}

function use.nuke(session, now)
	if falling[session] then
		return
	end
	local why = blocked(session, now)
	if not why and (session.padInfo :: any).first then
		why = "Smash your first toy yourself! This one stays saved for you."
	end
	if why then
		toast(session.player, why, "warn")
		return
	end
	local _, root = character(session.player)
	local view = session.pad
	falling[session] = view
	-- the pad stays put until it has landed
	session.landsAt = math.max(session.landsAt, now + BOMB.delay)
	Coop.show(session, "launch", { tool = BOMB.id, from = (root :: BasePart).Position, to = (view.cframe * CFrame.new(0, view.grid.gy * view.scale / 2, 0)).Position,
		delay = BOMB.delay, bought = true })
	task.delay(BOMB.delay, land, session, view)
end

function use.frenzy(session, now)
	local why = blocked(session, now)
	if not why and Frenzy.left(session.frenzy, now) > 0 then
		why = "A Frenzy is already running."
	end
	if why then
		toast(session.player, why, "warn")
		return
	end
	-- never shorter than one the player earns
	local seconds = math.max(Store.FrenzySeconds, Rules.stat(session.data, Economy, "frenzy"))
	if Frenzy.start(session.frenzy, seconds, now) then
		spend(session, "frenzy")
		-- no Toy Cannon fuse for buying it (a meter filled by smashing still gives one): a fuse wins a random toy, and those are never sold
		Coop.meter(session, seconds)
	end
end

function use.confetti(session, now)
	local _, root = character(session.player)
	if not root or now - (popped[session] or -math.huge) < CONFETTI_GAP then
		return
	end
	popped[session] = now
	spend(session, "confetti")
	Coop.show(session, "confetti", { position = root.Position + Vector3.new(0, 4, 0) })
end

Charges.handlers = {
	useCharge = function(session: Session, id: any)
		if type(id) ~= "string" or not use[id] or session.game or (session.data.charges[id] or 0) < 1 then
			return
		end
		use[id](session, os.clock())
	end,
}

return Charges
