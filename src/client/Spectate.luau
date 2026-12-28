-- What other players do, on this screen: their plays at the claw machine, Toy Drop, the Toy Cannon and the Worker Chute, the
-- prize they hold up, the toys waiting in their machines, and short moments such as a sale. The server says what happens
-- (server/Spectate); each machine's part is drawn by a module in Shows. Nothing here can be clicked or changes a thing.
--
-- It stays cheap: the nearest plays only, the idle toys of one Arcade only, a few new toys a frame, and nothing at all
-- while this player is in a game of their own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Config = require(Shared:WaitForChild("Config"))
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Intake = require(Shared:WaitForChild("Models"):WaitForChild("Intake"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))
local Workers = require(Shared:WaitForChild("Workers"))

local Client = script.Parent
local BeltQueue = require(Client.BeltQueue)
local Fx = require(Client.Fx)
local Machine = require(Client.Machine)
local Motion = require(Client.Motion)
local NameTags = require(Client.NameTags)
local Pace = require(Client.Pace)
local Particles = require(Client.Particles)
local Rig = require(Client.Rig)
local Theme = require(Client.Theme)
local ToyModel = require(Client.ToyModel)
local Ui = require(Client.Ui)
local Unbuilt = require(Client.Unbuilt)
local WorkerActor = require(Client.WorkerActor)
local Sign = require(Client.Shows.Sign)
local Toys = require(Client.Shows.Toys)

local K = Config.Spectate
local KINDS: { [string]: { show: any, near: (string?) -> Model?, find: (string?) -> Model?, thing: string } } = {
	claw = { show = require(Client.Shows.Claw), near = Machine.find, find = Machine.whole, thing = "claw" },
	drop = { show = require(Client.Shows.Drop), near = Machine.drop, find = Machine.wholeDrop, thing = "drop" },
	cannon = { show = require(Client.Shows.Cannon), near = Machine.cannon, find = function(room)
		return Machine.complete(Machine.cannon(room))
	end, thing = "cannon" },
	worker = { show = require(Client.Shows.Chute), near = Machine.chute, find = Machine.chute, thing = "chute" },
}
local BUILDS = 3 -- toys built a frame for a play; one for toys that only stand there
local LATE = 0.5 -- seconds: an effect further back than this is left out
local LOOK = 0.25 -- seconds between two looks at which plays and toys are near
local CATCH = 6 -- seconds a show may still take to its end once the player is done with it
local LAST = 0.9 -- seconds the prize stays once the player is done with it
local WORKER_TALL = 5
-- both hands on the controls, and both up with the prize
local PLAY = { right = { 62, 0, -6 }, rightElbow = { 22 }, left = { 62, 0, 6 }, leftElbow = { 22 }, body = { -4, 0, 0 } }
local CHEER = { right = { 168, 0, 10 }, rightElbow = { 8 }, left = { 168, 0, -10 }, leftElbow = { 8 }, head = { 14, 0, 0 } }

local Spectate = {}

local folder: Folder
local records: { [number]: any } = {} -- the plays this screen knows of, by id: { record, s }
local stands: { [string]: any } = {} -- the toys in others' machines, by room and machine: { data, toys }
local floats: { any } = {} -- the short signs over sales and such
local nextLook = 0
local busy = false

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function camera(): Vector3
	return Workspace.CurrentCamera.CFrame.Position
end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function playerOf(id: number): Player?
	for _, player in Players:GetPlayers() do
		if player.UserId == id then
			return player
		end
	end
	return nil
end

local function rootOf(player: Player?): BasePart?
	local body = player and player.Character
	return body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- quieter with the distance, and quieter than one's own
local function hear(at: Vector3, name: string, pitch: number?, loud: number?)
	local near = 1 - (camera() - at).Magnitude / K.Hear
	if near > 0.05 and not busy then
		Fx.play(name, pitch, nil, K.Loud * near * (loud or 1))
	end
end

-- the room of a plot, and whether that thing stands in it
local function ownerless(room: string): boolean
	local factories = Workspace:FindFirstChild("Factories")
	local plot = factories and factories:FindFirstChild(room)
	return plot ~= nil and plot:GetAttribute("Owner") == nil
end

-- the toys on show ---------------------------------------------------------------------------------------

local function standOf(room: string, machine: string): any
	local key = `{room} {machine}`
	stands[key] = stands[key] or { room = room, machine = machine }
	return stands[key]
end

local function toysOf(stand: any, origin: CFrame): any
	if stand.toys and stand.toys.origin ~= origin then
		stand.toys:destroy() -- a bigger room moves its machines
		stand.toys = nil
	end
	stand.toys = stand.toys or Toys.new(folder, stand.machine, origin)
	return stand.toys
end

local function dropToys(stand: any)
	if stand.toys then
		stand.toys:destroy()
		stand.toys = nil
	end
end

function Spectate.onToys(data: any)
	standOf(data.room, data.machine).data = data
end

-- out of sight while that machine turns into its next stage (client/ClawUpgrade)
function Spectate.morphing(room: string, machine: string, on: boolean)
	local stand = standOf(room, machine)
	stand.morphing = on
	if on then
		dropToys(stand)
	end
end

-- one play ------------------------------------------------------------------------------------------------

local function putBack(entry: any)
	local s = entry.s
	if not s then
		return
	end
	entry.s = nil
	if s.prize then
		s.prize.model:destroy()
	end
	if s.sign then
		s.sign:Destroy()
	end
	if s.plate then
		NameTags.cover(s.plate, false)
	end
	if s.machine:IsDescendantOf(Workspace) then
		KINDS[entry.record.machine].show.rest(s)
	end
	s.folder:Destroy()
	if s.stand then
		s.stand.playing = nil
	end
end

-- what they won may go to their pad and line on this screen as well
local function release(entry: any)
	if not entry.released then
		entry.released = true
		BeltQueue.holdRoom(entry.record.room, false)
	end
end

local function forget(id: number, entry: any)
	putBack(entry)
	release(entry)
	records[id] = nil
end

local function open(entry: any, machine: Model)
	local record = entry.record
	local origin = machine:GetAttribute("Origin") :: CFrame
	local made = Instance.new("Folder")
	made.Name = "Show"
	made.Parent = folder
	local s: any = { record = record, machine = machine, origin = origin, folder = made, did = {}, pose = 0, began = os.clock() }
	s.color = if record.tier then rgb(Rarity.Info[Economy.ToyTiers[record.tier].rarity].trim) else Theme.Colors.gold
	s.sound = function(name: string, pitch: number?)
		hear(origin.Position, name, pitch)
	end
	s.sparks = function(name: string, at: Vector3, options: any?)
		if not busy then
			Particles.play(name, at, options)
		end
	end
	-- `run` once, when `t` is past `at`; not if that is long ago
	s.once = function(key: string, t: number, at: number, run: () -> ())
		if t >= at and not s.did[key] then
			s.did[key] = true
			if t < at + LATE then
				run()
			end
		end
	end
	s.say = function(words: string)
		local root = rootOf(playerOf(record.who))
		if root and not busy then
			Spectate.float(root, { { tag = "best", text = words } }, 4.6)
		end
	end
	if record.toys then
		s.stand = standOf(record.room, record.machine)
		s.stand.playing = true
		s.toys = toysOf(s.stand, origin)
	end
	entry.s = s
	KINDS[record.machine].show.new(s)
	local way = record.item and Intake.Ways[record.item]
	if way and now() - record.start < LATE then
		s.sparks("push_gold", origin * way.mouth, { scale = 0.8 })
		s.sound("claw_start")
	end
end

function Spectate.onShow(part: any)
	local entry = records[part.id]
	if not entry then
		if not part.room then
			return -- the end of one that never showed here
		end
		entry = { record = part }
		records[part.id] = entry
		-- the toy they win stays out of sight until they have shown it
		for id, old in records do
			if old.record.who == part.who and old ~= entry then
				forget(id, old) -- they play again already: one machine, one play
			end
		end
		BeltQueue.holdRoom(part.room, true)
		nextLook = 0
		return
	end
	for key, value in part do
		entry.record[key] = value
	end
	local show = entry.s and KINDS[entry.record.machine].show
	if show and show.heard then
		show.heard(entry.s, part)
	end
	if part.over then
		entry.overAt = os.clock()
		if not entry.record.prize or not entry.s then
			forget(part.id, entry)
		elseif busy or entry.s.prize or not show.finishes then
			release(entry)
		end
	end
end

-- the prize -------------------------------------------------------------------------------------------------

local function specsOf(prize: any, name: string): { any }
	if prize.worker then
		local kind = Workers.kind(prize.worker.kind) :: any
		return { { text = `{name} HIRED {string.upper(prize.worker.name)}`, color = Theme.Colors.window, upper = false },
			{ tag = "rarity", text = `{Workers.rarityName(kind)} {kind.name}`, color = rgb(Rarity.Info[Workers.rarityName(kind)].trim) } }
	end
	local toy = ToyModel.data(prize.id)
	local odds: any = { tag = "rarity", text = prize.rarity, color = rgb(Rarity.Info[prize.rarity].trim), icon = `shard_{string.lower(prize.rarity)}` }
	if prize.chance then
		odds.value = Pool.oneIn(prize.chance)
	end
	return { { text = `{name} WON {string.upper(Traits.title(toy.name, prize.trait, prize.size))}`, color = Theme.Colors.window, upper = false }, odds }
end

-- where the prize ends up: over the player's hands, or a worker beside them. Without a body here, over the machine's front
local function held(s: any, won: any): CFrame
	local root = rootOf(playerOf(s.record.who))
	if won.worker then
		return if root then root.CFrame * CFrame.new(3.4, -3, 0) * CFrame.Angles(0, math.pi, 0) else s.origin * CFrame.new(3, 0, 9)
	end
	return if root then CFrame.new(root.Position + Vector3.new(0, 3.4, 0)) else s.origin * CFrame.new(0, 5, 8)
end

local function present(s: any, won: any)
	local from = KINDS[s.record.machine].show.mouth(s)
	KINDS[s.record.machine].show.take(s)
	local at = held(s, won)
	local model
	if won.worker then
		model = WorkerActor.new(s.folder, won.worker.kind, won.worker.look, WORKER_TALL, CFrame.new(from), won.worker.trait)
		model:play("fall")
	else
		local grid = ToyModel.data(won.id).grid
		model = ToyModel.new(s.folder, won.id, K.Prize / math.max(grid[1], grid[2], grid[3]), CFrame.new(from), won.trait, won.size, "aura")
	end
	s.prize = { model = model, from = from, since = os.clock(), won = won }
	local rarity = if won.worker then Workers.rarityName(Workers.kind(won.worker.kind) :: any) else won.rarity
	s.prize.rarity = rarity
	s.sound("chute_pop")
	s.sparks("reveal", at.Position + Vector3.new(0, 1, 0), { rarity = rarity, trait = won.trait, tier = table.find(Rarity.Order, rarity), scale = 0.5 })
end

local function stepPrize(entry: any, dt: number): boolean
	local s = entry.s
	local prize = s.prize
	local t = os.clock() - prize.since
	local f = math.min(1, t / K.Hold)
	local at = held(s, prize.won)
	local spot = prize.from:Lerp(at.Position, Motion.smooth(f)) + Vector3.new(0, math.sin(f * math.pi) * 2.2, 0)
	if prize.won.worker then
		prize.model:move(CFrame.new(spot) * at.Rotation)
		if f >= 1 and not prize.cheers then
			prize.cheers = true
			prize.model:play("cheer")
		end
	else
		prize.turn = (prize.turn or 0) + dt * (1.4 + (1 - f) * 9)
		prize.model:move(CFrame.new(spot) * CFrame.Angles(0, prize.turn, 0))
	end
	local player = playerOf(s.record.who)
	if f >= 1 and not s.sign then
		local on = if prize.won.worker then prize.model.model.PrimaryPart else prize.model.parts[1]
		-- on something that keeps its place while the prize turns
		local root = rootOf(player)
		if not prize.won.worker and root then
			on = root
		end
		s.sign = Sign.new(on, if prize.won.worker then 3.2 elseif on == root then 3.6 + prize.model.height else 1.5, specsOf(prize.won, if player then player.DisplayName else "Someone"))
		hear(spot, "reveal_land")
		s.sparks("confetti", spot + Vector3.new(0, 1.5, 0), { scale = 0.6 })
		-- their name would stand in the toy; the sign says it
		local head = player and player.Character and player.Character:FindFirstChild("Head")
		local plate = head and head:FindFirstChild("PlayerPlate") :: BillboardGui?
		if plate and not prize.won.worker then
			s.plate = plate
			NameTags.cover(plate, true)
		end
	end
	if entry.record.over then
		s.leaving = s.leaving or math.max(t, K.Hold) + LAST
		if t >= s.leaving then
			if not prize.won.worker then
				s.sparks("poof", spot + Vector3.new(0, 1, 0), { scale = 0.6 })
			end
			return true
		end
	end
	return false
end

local function step(entry: any, dt: number): boolean
	local s = entry.s
	local record, show = entry.record, KINDS[entry.record.machine].show
	if not s.machine:IsDescendantOf(Workspace) then
		return true
	end
	if s.prize then
		return stepPrize(entry, dt)
	end
	if s.toys then
		s.toys:step(if Pace.light() then 1 else BUILDS)
	end
	-- The player has already put it away: what still falls or flies here comes to its end first, because this
	-- screen is behind theirs. The claw goes straight to the prize.
	local out = if record.over and not (show.finishes and os.clock() - entry.overAt < CATCH) then true else show.step(s, dt, now())
	if out and record.prize then
		present(s, record.prize)
		if record.over then
			release(entry)
		end
	end
	return record.over and not record.prize
end

-- short moments -----------------------------------------------------------------------------------------------

-- labels that rise over somebody and are gone; `lift` studs over the middle of `on`
function Spectate.float(on: BasePart, specs: { any }, lift: number)
	table.insert(floats, { gui = Sign.new(on, lift, specs), since = os.clock(), base = nil })
end

local function stepFloats()
	for i = #floats, 1, -1 do
		local one = floats[i]
		local t = os.clock() - one.since
		one.base = one.base or one.gui.StudsOffsetWorldSpace
		if t > 1.6 then
			one.gui:Destroy()
			table.remove(floats, i)
		else
			one.gui.StudsOffsetWorldSpace = one.base + Vector3.new(0, Motion.out(math.min(1, t / 1.2)) * 1.4, 0)
		end
	end
end

local MOMENTS: { [string]: (any) -> () } = {
	popped = function(data)
		Fx.burst(data.at, data.color, 16)
		Particles.play("reveal", data.at, { rarity = data.rarity, scale = 0.4 })
		hear(data.at, "core")
	end,
	sold = function(data)
		Particles.play("coins", data.at + Vector3.new(0, 2, 0), { scale = 0.8 })
		hear(data.at, "coin_total")
		local root = rootOf(playerOf(data.who))
		if root then
			Spectate.float(root, { { tag = "worth", text = "+" .. Ui.coinText(data.coins) } }, 4.6)
		end
	end,
	rebirth = function(data)
		Particles.play("levelup", data.at + Vector3.new(0, 1, 0), { rarity = "Divine", scale = 1.6 })
		hear(data.at, "up_built")
		local root = rootOf(playerOf(data.who))
		if root then
			Spectate.float(root, { { tag = "rebirth", text = `REBIRTH {data.rebirths}` } }, 4.6)
		end
	end,
}

function Spectate.onMoment(data: any)
	if not busy and MOMENTS[data.kind] and (camera() - data.at).Magnitude < K.Far then
		MOMENTS[data.kind](data)
	end
end

-- how a player at a machine stands ------------------------------------------------------------------------------

local rigs: { [Model]: { rig: any, weight: number, cheer: number, seen: boolean } } = {}

local function pose(dt: number)
	for _, one in rigs do
		one.seen = false
	end
	for _, entry in records do
		local s = entry.s
		local player = s and playerOf(entry.record.who)
		local body = player and player.Character
		if not body or not body:IsDescendantOf(Workspace) then
			continue
		end
		local one = rigs[body]
		if not one then
			local rig = Rig.new(body)
			if not rig:ready() then
				continue
			end
			one = { rig = rig, weight = 0, cheer = 0, seen = true }
			rigs[body] = one
		end
		one.seen = true
		one.cheer = Motion.lerp(one.cheer, if s.prize then 1 else 0, Motion.follow(9, dt))
	end
	for body, one in rigs do
		one.weight = Motion.lerp(one.weight, if one.seen then 1 else 0, Motion.follow(9, dt))
		if not body:IsDescendantOf(Workspace) then
			rigs[body] = nil
			continue
		end
		if one.weight < 0.02 and not one.seen then
			one.weight = 0
			rigs[body] = nil
		end
		one.rig:apply(one.rig:turns(AttackPose.blend(PLAY, CHEER, one.cheer), CFrame.identity), 0, one.weight, one.weight)
	end
end

-- the clock -------------------------------------------------------------------------------------------------------

-- which plays are drawn, and whose idle toys stand
local function look()
	local eye = camera()
	local list = {}
	for id, entry in records do
		local player = playerOf(entry.record.who)
		if not player then
			-- they left the game
			forget(id, entry)
			continue
		end
		local kind = KINDS[entry.record.machine]
		local machine = if entry.s then entry.s.machine else kind.find(entry.record.room)
		if machine and machine:GetAttribute("Origin") and Unbuilt.inRoom(entry.record.room, kind.thing) then
			table.insert(list, { entry = entry, machine = machine, far = ((machine:GetAttribute("Origin") :: CFrame).Position - eye).Magnitude })
		end
	end
	table.sort(list, function(a, b)
		return a.far < b.far
	end)
	for i, one in list do
		local drawn = i <= (if Pace.light() then 1 else K.Shows)
		if drawn and not one.entry.s then
			open(one.entry, one.machine)
		elseif not drawn then
			putBack(one.entry)
		end
	end
	-- one Arcade's worth of waiting toys: the nearest
	local nearest, least = nil, K.Idle
	for key, stand in stands do
		if ownerless(stand.room) then
			if not stand.playing then
				dropToys(stand)
				stands[key] = nil
			end
			continue
		end
		-- parts of it may still be on their way; its place is known already
		local model = stand.data and stand.data.toys[1] and KINDS[stand.machine].near(stand.room)
		stand.model = model or nil
		if model then
			local far = ((model:GetAttribute("Origin") :: CFrame).Position - eye).Magnitude
			if far < least then
				nearest, least = stand.room, far
			end
		end
	end
	for _, stand in stands do
		stand.idle = stand.room == nearest and stand.model ~= nil and not Pace.light() and Unbuilt.inRoom(stand.room, stand.machine)
		if not stand.idle and not stand.playing then
			dropToys(stand)
		end
	end
end

-- `playing`: this player is in a game of their own, which covers the screen
function Spectate.update(dt: number, playing: boolean)
	busy = playing
	if busy then
		return -- what goes on meanwhile is caught up with afterwards
	end
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	if os.clock() >= nextLook then
		nextLook = os.clock() + LOOK
		look()
	end
	for id, entry in records do
		if entry.s then
			if step(entry, dt) then
				if entry.record.over then
					forget(id, entry)
				else
					putBack(entry)
				end
			end
		elseif entry.record.over then
			forget(id, entry)
		end
	end
	for _, stand in stands do
		if stand.idle and not stand.playing and not stand.morphing and stand.model:IsDescendantOf(Workspace) then
			local toys = toysOf(stand, stand.model:GetAttribute("Origin"))
			if toys.want ~= stand.data.toys then
				toys:put(stand.data.toys, stand.data.tier)
			end
			toys:step(1)
		end
	end
	stepFloats()
end

-- for tests and previews: the plays drawn now
function Spectate.drawn(): { any }
	local out = {}
	for _, entry in records do
		if entry.s then
			table.insert(out, entry.s)
		end
	end
	return out
end

function Spectate.init()
	folder = Instance.new("Folder")
	folder.Name = "Spectate"
	folder.Parent = Workspace
	RunService.PreSimulation:Connect(FrameCost.wrap("spectatePose", pose))
end

return Spectate
