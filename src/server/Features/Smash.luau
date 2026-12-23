-- Swinging a weapon at the toy on the pad: the player's own, or in an Arcade they are helping in, its
-- owner's. `host` is whose toy it is throughout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AttackPose = require(Shared.AttackPose)
local Cannon = require(Shared.Cannon)
local Config = require(Shared.Config)
local CoopRules = require(Shared.Coop)
local Cuts = require(Shared.Cuts)
local Economy = require(Shared.Economy)
local FrameCost = require(Shared.FrameCost)
local Frenzy = require(Shared.Frenzy)
local Prestige = require(Shared.Prestige)
local Rules = require(Shared.Rules)
local Starter = require(Shared.Starter)
local Tools = require(Shared.Tools)
local WorkerJobs = require(Shared.WorkerJobs)

local Server = script.Parent.Parent
local Checkout = require(Server.Checkout)
local Coop = require(Server.Coop)
local Loose = require(Server.Loose)
local Sessions = require(Server.Sessions)
local ToyPad = require(Server.ToyPad)

type Session = Sessions.Session

local sessions, send, character, near = Sessions.all, Sessions.send, Sessions.character, Sessions.near

local Smash = {}

-- where pulled pieces land: toward the player, but never off the pad
local function pullSpot(session: Session, host: Session): Vector3?
	local _, root = character(session.player)
	if not root then
		return nil
	end
	local pad = host.plot.padPosition
	local offset = Vector3.new(root.Position.X - pad.X, 0, root.Position.Z - pad.Z)
	if offset.Magnitude > Config.PullRange then
		offset = offset.Unit * Config.PullRange
	end
	return pad + offset
end

-- shows an attack to everyone close enough to see it, except whoever made it
local function tellNearby(session: Session, kind: string, payload: { [string]: any })
	local _, root = character(session.player)
	if not root then
		return
	end
	payload.who = session.player
	for player in sessions do
		if player ~= session.player and near(player, root.Position, Config.Attack.Tell) then
			send(player, kind, payload)
		end
	end
end

-- the toy is all broken: the visitors who helped get their piece of the Core
local function finish(host: Session)
	local view, info = host.pad, host.padInfo
	if not view or not info then
		return
	end
	local helpers = {}
	for player, part in CoopRules.shares(Coop.of(view)) do
		local one = sessions[player]
		if one and one ~= host and part >= Config.Coop.Least then
			local value, voxels = CoopRules.cut(Economy, info.tier, one.data.tier)
			local bonus = Config.Coop.CoreShare / Config.Coop.Share
			table.insert(helpers, { player = player, name = player.DisplayName, share = part, value = value * bonus, voxels = voxels * bonus })
		end
	end
	ToyPad.finish(host, helpers)
end

-- Breaks all that is left of the player's toy at once (the free gift of server/Features/Stay). The parts
-- and the Core drop as they would from a hit.
function Smash.burst(session: Session)
	local view = session.pad
	if not view then
		return
	end
	local grid = view.grid
	local keys = grid:nearest(grid.gx / 2, grid.gy, grid.gz / 2, grid.total)
	ToyPad.spill(session, view:remove(keys), view.cframe.Position, { pieces = 40, fling = 1.6 })
	finish(session)
	session.dirty = true
end

-- the part of a hit that changes the toy
local function strike(session: Session, host: Session, tool: Tools.Tool, aim: Cuts.Aim, at: Vector3)
	local view, info = host.pad, host.padInfo
	if not view or not info then
		return
	end
	local toward = if tool.pull then pullSpot(session, host) else nil
	if toward then
		Loose.gather(session.player, toward)
	end
	local data = session.data
	local big = math.random() < Rules.toolPerk(Economy, tool, Rules.toolLevel(data, tool.id)) + Prestige.perk(data, "bigHit")
	-- the first hit on a toy nobody has touched yet
	local first = if view.grid.count == view.grid.total then math.max(1, Prestige.perk(data, "firstHit")) else 1
	local now = os.clock()
	local crew = Coop.of(view)
	if host ~= session and not crew.hits[session.player] then
		Coop.welcome(host, session)
	end
	local boost, together = CoopRules.land(crew, session.player, now)
	local helper: ToyPad.Helper? = nil
	if host ~= session then
		local value, voxels = CoopRules.cut(Economy, info.tier, session.data.tier)
		helper = { player = session.player, value = value, voxels = voxels }
	end
	local n = Rules.voxelsPerSwing(Rules.shownDamage(Economy, data, tool) * Checkout.perk(session, "power") * (if big then 2 else 1) * first * boost,
		info.power, view.grid.total)
	local fling = tool.fling
	if info.first then
		-- its own pacing, with no lucky double hits
		local ordinary = view.grid.total - view.grid.coreTotal
		local left = view.grid.count - view.grid.coreCount
		n = Starter.voxels(Rules.shownDamage(Economy, data, tool) * Checkout.perk(session, "power"), view.grid.total, left, ordinary)
		if n >= left then
			fling *= 2.2 -- the last hit throws what is left across the pad
		end
	end
	local rate = if Frenzy.left(host.frenzy, now) > 0 then 1 + Prestige.perk(data, "frenzyValue") else 1
	local before = view.grid.count - view.grid.coreCount
	local removed, fallen = view:carve(Cuts.pick(view.grid, tool.cut, aim, n, tool.shape, math.random))
	CoopRules.took(crew, session.player, #removed + #fallen)
	ToyPad.spill(host, removed, at, { pieces = tool.pieces, fling = fling, toward = toward, blast = tool.blast, helper = helper, rate = rate })
	ToyPad.spill(host, fallen, at, { pieces = tool.pieces, fling = fling, toward = toward, falls = true, helper = helper, rate = rate })

	local chip = removed[1]
	-- where the weapon touched: teeth wander, and an anvil lands on top
	local touched = if tool.bites then chip else nil
	if tool.cut == "crush" then
		for _, voxel in removed do
			touched = if not touched or voxel.y > touched.y then voxel else touched
		end
	end
	local shown = if touched then view:position(touched.x, touched.y, touched.z, 1, 1, 1).Position else at
	local shows: { [string]: any } = {
		tool = tool.id,
		position = shown,
		color = if chip
			then view:style({ x = chip.x, y = chip.y, z = chip.z, w = 2, h = 2, d = 1, p = chip.p }).color
			else Color3.new(1, 1, 1),
		count = #removed + #fallen,
		big = big,
		-- how much of the whole toy this took off, and what those voxels are worth before the sale's bonuses
		share = (before - (view.grid.count - view.grid.coreCount)) / math.max(1, view.grid.total - view.grid.coreTotal),
		worth = (#removed + #fallen) * info.perVoxel * rate * (if helper then helper.value else 1),
		host = host.player.UserId,
		team = together, -- it landed together with somebody else's
	}
	send(session.player, "hit", shows)
	tellNearby(session, "hit", table.clone(shows))

	local rules = table.clone(Config.Frenzy)
	rules.Seconds = Rules.stat(host.data, Economy, "frenzy")
	-- one meter for the pad: everyone there fills it, and everyone gets the frenzy
	local started = Frenzy.add(host.frenzy, rules, (#removed + #fallen) / view.grid.total * (1 + Prestige.perk(data, "frenzyFill")), now)
	local everyone = Coop.crew(host)
	if not table.find(everyone, session) then
		table.insert(everyone, session)
	end
	if started and Cannon.frenzied(session.data, Economy) then
		-- one fuse a frenzy, for whoever set it off
		session.dirty = true
		send(session.player, "fuse", { position = host.plot.padPosition + Vector3.new(0, 6, 0), count = session.data.fuses })
	end
	local helped = #everyone > 1
	if not table.find(everyone, host) then
		table.insert(everyone, host) -- away in the hall: their meter fills, without the banner
	end
	for _, one in everyone do
		local away = one == host and host ~= session and not near(host.player, host.plot.padPosition, Config.Coop.Leave)
		if started then
			-- everything is ready at once, to open the frenzy with a bang
			table.clear(one.readyAt)
		end
		send(one.player, "frenzy", {
			meter = host.frenzy.meter,
			full = Config.Frenzy.Full,
			seconds = if started then rules.Seconds else 0,
			team = helped,
			quiet = away or one.game ~= nil,
		})
	end
	if view.grid.count > view.grid.coreCount and host.mood then
		host.mood:hit((view.grid.count - view.grid.coreCount) / (view.grid.total - view.grid.coreTotal))
	end

	if view.grid.count - view.grid.coreCount <= 0 then
		finish(host)
	else
		ToyPad.save(host)
	end
	host.dirty = true
end

-- the carving happens after the wind-up, outside the message, so it is counted on its own
strike = FrameCost.wrap("strike", strike)

-- A close-up weapon jumps round the toy on screen: which side a strike comes from, and which strike
-- of the combo it is. Neither changes what a hit is worth, so they only have to make sense.
local function comboOf(host: Session, tool: Tools.Tool, payload: any): (Vector3?, number?)
	local from, number = payload.from, payload.strike
	if tool.kind ~= "swing" then
		return nil, nil
	end
	local near = typeof(from) == "Vector3" and from == from and (from - host.plot.padPosition).Magnitude <= Config.Attack.Blink
	local whole = type(number) == "number" and number >= 0 and number < 1e7 and number % 1 == 0
	return if near then from else nil, if whole then number else nil
end

-- the tool has to be in the character's hand; fists need the hands empty
local function holds(model: Model, tool: Tools.Tool): boolean
	local held = model:FindFirstChildOfClass("Tool")
	if tool.bare then
		return held == nil
	end
	return held ~= nil and held:GetAttribute("SmashTool") == tool.id
end

-- used with no toy to hit: everyone nearby sees it, nothing breaks and nothing recharges
local function freeSwing(session: Session, tool: Tools.Tool, payload: any)
	local aim = payload.aim
	local now = os.clock()
	local model, root = character(session.player)
	if not model or not root or not holds(model, tool) or now < session.freeAt or now < (session.readyAt[tool.id] or 0) then
		return
	end
	if typeof(aim) ~= "Vector3" or aim ~= aim or (aim - root.Position).Magnitude > Config.Attack.Range + 15 then
		return
	end
	session.freeAt = now + Tools.freeGap(tool) * 0.9
	tellNearby(session, "attack", { tool = tool.id, to = if AttackPose.get(tool.id).far then aim else nil, speed = 1, strike = select(2, comboOf(session, tool, payload)) })
	if not Tools.shoots(tool) then
		return
	end
	task.delay(math.max(0, AttackPose.get(tool.id).hit - session.player:GetNetworkPing()), function()
		if sessions[session.player] == session then
			local shot = { tool = tool.id, from = root.Position, to = aim, delay = tool.delay, free = true }
			send(session.player, "launch", shot)
			tellNearby(session, "launch", table.clone(shot))
		end
	end)
end

local function swing(session: Session, payload: any)
	if type(payload) ~= "table" or session.game then
		return
	end
	local tool = Tools.get(payload.tool)
	if not tool or not Rules.ownsTool(session.data, tool) or WorkerJobs.lent(session.data, tool.id) then
		return
	end
	if payload.free then
		freeSwing(session, tool, payload)
		return
	end
	local host = Coop.host(session, payload.host)
	if not host then
		return -- its owner does not let this player help
	end
	local view = host.pad
	local now = os.clock()
	-- a toy still on its way to the pad is only its owner's to judge: their screen shows it first
	if host ~= session and now < host.risingUntil then
		return
	end
	-- the 0.9 allows for uneven delivery of the client's messages
	if not view or now < session.busyUntil or (session.unseen and now < session.risingUntil) or now < (session.readyAt[tool.id] or 0) then
		return
	end
	local model, root = character(session.player)
	-- the client decides whether the pointer was on the toy; it only makes a shot fly further
	if not model or not root or (root.Position - host.plot.padPosition).Magnitude > Tools.reach(tool, true) then
		return
	end
	if not holds(model, tool) then
		return
	end
	local frenzied = Frenzy.left(host.frenzy, now) > 0
	session.busyUntil = now + tool.interval * 0.9 * (if frenzied then Config.Frenzy.Interval else 1)
	if tool.cooldown > 0 then
		local seconds = tool.cooldown * Checkout.perk(session, "recharge")
			* select(2, Rules.toolPerk(Economy, tool, Rules.toolLevel(session.data, tool.id))) * (if frenzied then Config.Frenzy.Cooldown else 1)
			* (1 - Prestige.perk(session.data, "recharge"))
		session.readyAt[tool.id] = now + seconds * 0.98
		send(session.player, "cooldown", { tool = tool.id, seconds = seconds })
	end

	-- aim is only a hint: a point away from the toy falls back to the side facing the player
	local aim = payload.aim
	local target = root.Position
	if typeof(aim) == "Vector3" and aim == aim and (aim - host.plot.padPosition).Magnitude < Config.MaxToyHeight + 8 then
		target = aim
	end
	local px, py, pz = view:toVoxel(target)
	px = math.clamp(px, 0, view.grid.gx)
	py = math.clamp(py, 0, view.grid.gy)
	pz = math.clamp(pz, 0, view.grid.gz)
	local hit = view.cframe * CFrame.new(
		(px - view.grid.gx / 2) * view.scale,
		py * view.scale,
		(pz - view.grid.gz / 2) * view.scale
	)

	local source, number = comboOf(host, tool, payload)
	local fromX, _, fromZ = view:toVoxel(source or root.Position)
	local where: Cuts.Aim = { x = px, y = py, z = pz, fromX = fromX, fromZ = fromZ }
	local function land()
		-- only the toy that was aimed at can be hit
		-- (a player whose save is closing neither hits nor is hit)
		if sessions[session.player] == session and not session.closing and sessions[host.player] == host and not host.closing and host.pad == view then
			strike(session, host, tool, where, hit.Position)
		end
	end
	-- the player's own screen started the swing one trip ago, so the wait is that much shorter
	local pace = if frenzied then Config.Frenzy.Interval else 1
	local windUp = AttackPose.get(tool.id).hit * pace
	-- the pad stays put until the last bite has landed
	host.landsAt = math.max(host.landsAt, os.clock() + windUp + tool.delay + ((tool.bites or 1) - 1) * (tool.biteGap or 0))
	tellNearby(session, "attack", { tool = tool.id, to = hit.Position, speed = 1 / pace, from = source, strike = number })
	task.delay(math.max(0, windUp - session.player:GetNetworkPing()), function()
		if tool.delay == 0 then
			land()
			return
		end
		if sessions[session.player] ~= session then
			return
		end
		local shot = { tool = tool.id, from = root.Position, to = hit.Position, delay = tool.delay }
		send(session.player, "launch", shot)
		tellNearby(session, "launch", table.clone(shot))
		for bite = 1, tool.bites or 1 do
			task.delay(tool.delay + (bite - 1) * (tool.biteGap or 0), land)
		end
	end)
end

Smash.handlers = { swing = swing }

return Smash
