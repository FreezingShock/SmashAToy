# Building destruction in Roblox: how it works

A guide for building a destruction game (tornado, bombs, monsters, wrecking balls) where buildings come apart piece by piece. It is a cut-down version of the system in *Realistic Tornado Sandbox*. The numbers come from that game unless a comment says otherwise.

## The idea

Buildings are ordinary **anchored parts**. Each breakable part has a `Strength` number. Several times a second the server compares the force at each nearby part with that number, and parts that lose are torn off.

```
force source (tornado, blast)
   -> find nearby parts            (one capped spatial query)
   -> force > part's Strength?     (plus a dice roll)
   -> tear it off, fracture it     (cut welds, un-anchor)
   -> flying debris                (hard limit on count)
   -> comes to rest -> re-anchor   (costs no physics again)
   -> too much rubble -> oldest fades out
```

There is no structural simulation. Realistic-looking collapse comes from **strength order**: roofs are weaker than walls and foundations never break. So a weak storm peels roofs, and a strong one leaves bare slabs.

## Rules that matter

1. **Keep everything anchored until it breaks.** A town of 20,000 anchored parts is fine. The same town un-anchored is not.
2. **Cap everything:** parts per query, breaks per scan, flying parts, rubble. When a cap is hit, delete the oldest debris. Never let the count grow.
3. **Do not weld walls to roofs or to each other.** One big welded assembly flies off as a single rigid house. Weld only small things (windows, doors, trim) to the wall they sit on.
4. **Welds have a direction:** `Part0` = host, `Part1` = dependent. If the host breaks, its dependents go too. If the dependent breaks, only its own weld is cut.
5. **Fracture big slabs** (longest edge over 13 studs) into about 2 to 6 chunks, or they look like flying cardboard.
6. **The server decides what breaks and owns debris physics** (`SetNetworkOwner(nil)`). Otherwise pieces stutter as ownership moves between players.
7. **Particles, sound and camera shake are client-only.** Send one batched message every 0.2 s, not one per part.
8. **Randomize strength per part.** Two identical walls should not fail in the same frame.

## Layout

```
ServerScriptService/Destruct   (Folder)
    Config, Force, Debris, Destruction, House   (ModuleScripts)
    Main                                        (Script)
StarterPlayer/StarterPlayerScripts/BreakFx      (LocalScript)
```

## 1. Config

`Strength` is a range in mph, and each part rolls its own value from it. Keep the order when you retune: props, roof, glass, door, walls, towers.

```lua
-- Config (ModuleScript)
local Config = {}

Config.Strength = {
	Fence = { 56, 74 },
	Roof = { 68, 98 },
	Glass = { 76, 106 },
	Door = { 98, 116 },
	Chimney = { 100, 116 },
	UpperWall = { 114, 134 },
	Car = { 118, 140 },
	Wall = { 124, 150 },
	TowerWall = { 150, 196 },
	Foundation = { 9999, 9999 }, -- never breaks
}

-- cash per part
Config.Value = {
	Fence = 5, Roof = 40, Glass = 20, Door = 30, Chimney = 45,
	UpperWall = 90, Car = 400, Wall = 100, TowerWall = 450, Foundation = 0,
}

-- these never leave attached to another part: they break as their own pieces
Config.Structural = { Wall = true, UpperWall = true, TowerWall = true, Roof = true, Chimney = true }

Config.Break = {
	ScanInterval = 0.2, -- seconds between damage scans
	MaxPartsPerQuery = 900,
	MaxBreaksPerScan = 22, -- spreads a collapse over time and avoids lag spikes
	ChanceRange = 22, -- mph over Strength at which a break is certain
	RoofCollapseAt = 0.45, -- share of ground walls left when the roof falls in
	FractureSize = 13, -- slabs longer than this split into chunks
	FractureChunk = 9,
	FractureMaxPieces = 6,
}

Config.Debris = {
	MaxActive = 600, -- flying parts, hard limit
	MaxRubble = 500, -- resting pieces
	MinForce = 35, -- mph below which loose pieces are left to normal physics
	Drag = 3.2, -- how fast a piece catches up with the wind
	MassRef = 30, -- pieces heavier than this react more slowly
	LiftOffBase = 45, -- mph at which a very light piece stops falling
	LiftOffPerMass = 40,
	LiftOffRange = 40,
	RubbleStrength = 72, -- mph that picks resting rubble back up
	SettleSpeed = 2.5, -- studs/s that counts as resting...
	SettleTime = 1.25, -- ...for this long
	MaxLifetime = 75,
	KillY = -60,
	FadeTime = 0.8,
}

return Config
```

## 2. Force source

Any weapon works if it can answer: *what is the force at this position, and which way does it push?* This one is a tornado. The wind peaks at the edge of the core, then falls off.

| | EF0 | EF1 | EF2 | EF3 | EF4 |
|---|---|---|---|---|---|
| Core radius | 13 | 17 | 21 | 30 | 42 |
| Outer radius | 60 | 90 | 130 | 180 | 240 |
| Max wind (mph) | 82 | 108 | 134 | 164 | 200 |
| Lift | 26 | 34 | 44 | 56 | 70 |
| Inward pull | 10 | 14 | 18 | 24 | 30 |

Against the strengths above, an EF0 can only take fences, the weaker roofs and a little glass, while an EF4 can take everything except foundations. That gap is what makes upgrades feel good.

```lua
-- Force (ModuleScript)
local Force = {}

local MPH_TO_STUDS = 0.5
local FALLOFF = 1.3

export type Vortex = {
	pos: Vector3, core: number, outer: number, height: number,
	maxWind: number, lift: number, inward: number,
}

-- wind in mph at a horizontal distance from the centre
function Force.speedAt(v: Vortex, r: number): number
	if r >= v.outer then
		return 0
	elseif r <= v.core then
		return v.maxWind * (0.8 + 0.2 * r / v.core)
	end
	return v.maxWind * (v.core / r) ^ FALLOFF
end

-- how far out the wind still reaches `mph` (used to size the query)
function Force.radiusFor(v: Vortex, mph: number): number
	if v.maxWind <= mph then
		return 0
	end
	return math.min(v.outer, v.core * (v.maxWind / mph) ^ (1 / FALLOFF))
end

-- velocity (studs/s) and speed (mph) at a point: spin + pull inward + lift
function Force.sample(v: Vortex, p: Vector3): (Vector3, number)
	local dx, dz = p.X - v.pos.X, p.Z - v.pos.Z
	local r = math.sqrt(dx * dx + dz * dz)
	local mph = Force.speedAt(v, r)
	if mph <= 0 or p.Y > v.pos.Y + v.height then
		return Vector3.zero, 0
	end
	local nx, nz = 0, 0
	if r > 0.01 then
		nx, nz = dx / r, dz / r
	end
	local spin = mph * MPH_TO_STUDS
	local pull = v.inward * math.min(1, r / v.core)
	local up = v.lift * math.max(0, 1 - (r / (v.core * 1.6)) ^ 2)
	return Vector3.new(-nz * spin - nx * pull, up, nx * spin - nz * pull), mph
end

return Force
```

## 3. Debris

This module owns every loose piece. A *piece* is a root part plus anything still welded to it. The step that keeps the game fast is `settle`: resting pieces are re-anchored, so they stop costing physics.

```lua
-- Debris (ModuleScript)
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local D = require(script.Parent.Config).Debris

type Piece = { root: BasePart, parts: { BasePart }, born: number, rest: number, mass: number }
type Sampler = (Vector3) -> (Vector3, number)

local Debris = {}

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = Workspace
	return f
end
Debris.flying = folder("FlyingDebris")
Debris.rubble = folder("RestingRubble")

local active: { Piece } = {} -- oldest first
local activeParts = 0
local resting: { Piece } = {} -- oldest first
local restingByRoot: { [BasePart]: Piece } = {}
local sampler: Sampler? = nil
local rng = Random.new()

-- the force that carries loose pieces (nil = plain physics)
function Debris.setForce(fn: Sampler?)
	sampler = fn
end

function Debris.counts(): (number, number)
	return activeParts, #resting
end

local function fade(piece: Piece)
	for _, part in piece.parts do
		if part.Parent then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			TweenService:Create(part, TweenInfo.new(D.FadeTime), { Transparency = 1 }):Play()
			task.delay(D.FadeTime, function()
				part:Destroy()
			end)
		end
	end
end

local function removeActive(index: number): Piece
	local piece = table.remove(active, index) :: Piece
	activeParts -= #piece.parts
	return piece
end

local function launch(piece: Piece, velocity: Vector3)
	for _, part in piece.parts do
		part.Parent = Debris.flying
		part.Anchored = false
	end
	local root = piece.root
	root.CanCollide = true
	piece.born = os.clock()
	piece.rest = 0
	piece.mass = math.clamp(math.sqrt(root.AssemblyMass / D.MassRef), 0.6, 4)
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = rng:NextUnitVector() * 4 / piece.mass
	pcall(function()
		root:SetNetworkOwner(nil) -- the server keeps the physics
	end)
	table.insert(active, piece)
	activeParts += #piece.parts
end

-- parts[1] is the root, and the rest must be welded to it. Makes room by fading the oldest.
function Debris.add(parts: { BasePart }, velocity: Vector3)
	while activeParts + #parts > D.MaxActive and #active > 0 do
		fade(removeActive(1))
	end
	launch({ root = parts[1], parts = parts, born = 0, rest = 0, mass = 1 }, velocity)
end

-- throws resting rubble back into the air; false if `root` is not a rubble root
function Debris.relaunch(root: BasePart, velocity: Vector3): boolean
	local piece = restingByRoot[root]
	if not piece or activeParts + #piece.parts > D.MaxActive then
		return false
	end
	restingByRoot[root] = nil
	table.remove(resting, table.find(resting, piece) :: number)
	launch(piece, velocity)
	return true
end

local function settle(piece: Piece)
	for _, part in piece.parts do
		part.Anchored = true
		part.Parent = Debris.rubble
	end
	table.insert(resting, piece)
	restingByRoot[piece.root] = piece
	if #resting > D.MaxRubble then
		local oldest = table.remove(resting, 1) :: Piece
		restingByRoot[oldest.root] = nil
		fade(oldest)
	end
end

function Debris.step(dt: number)
	local now = os.clock()
	for i = #active, 1, -1 do
		local piece = active[i]
		local root = piece.root
		if not root.Parent then
			removeActive(i)
			continue
		end
		if root.Position.Y < D.KillY or now - piece.born > D.MaxLifetime then
			fade(removeActive(i))
			continue
		end
		local wind, mph = Vector3.zero, 0
		if sampler then
			wind, mph = sampler(root.Position)
		end
		local velocity = root.AssemblyLinearVelocity
		if mph > D.MinForce then
			piece.rest = 0
			-- drift toward the wind's velocity, heavy pieces more slowly
			local new = velocity + (wind - velocity) * math.min(1, D.Drag * dt / piece.mass)
			-- strong wind cancels gravity, light pieces first
			local liftOff = D.LiftOffBase + D.LiftOffPerMass * piece.mass
			local lift = math.clamp((mph - liftOff) / D.LiftOffRange, 0, 1)
			if lift > 0 then
				new += Vector3.new(0, Workspace.Gravity * lift * dt, 0)
			else
				new = Vector3.new(new.X, velocity.Y, new.Z) -- too heavy to fly: slides
			end
			root.AssemblyLinearVelocity = new
		elseif velocity.Magnitude < D.SettleSpeed then
			piece.rest += dt
			if piece.rest > D.SettleTime then
				settle(removeActive(i))
			end
		else
			piece.rest = 0
		end
	end
end

-- call when the map is rebuilt
function Debris.clear()
	table.clear(active)
	table.clear(resting)
	table.clear(restingByRoot)
	activeParts = 0
	Debris.flying:ClearAllChildren()
	Debris.rubble:ClearAllChildren()
end

function Debris.start()
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 1 / 30 then
			Debris.step(math.min(elapsed, 0.1))
			elapsed = 0
		end
	end)
end

return Debris
```

## 4. Destruction

`breakPart` tears off one part and sorts out what was attached to it:

- **glass** shatters (here it is removed, and the client draws the shards)
- **structural** dependents break as their own pieces
- **small stuff** (doors, trim) leaves with the part

`scan` is for continuous forces, and `blast` is for one-off explosions.

```lua
-- Destruction (ModuleScript)
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Config)
local Debris = require(script.Parent.Debris)

local B = Config.Break

local Destruction = {}

export type BreakInfo = { kind: string, pos: Vector3, size: Vector3, value: number, owner: Player? }

local rng = Random.new()
local world: Instance? = nil
local listeners: { (BreakInfo) -> () } = {}
local records: { [Instance]: { walls: number, left: number, fallen: boolean } } = {}
local collapseQueue: { BasePart } = {}

local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.MaxParts = B.MaxPartsPerQuery

-- `root` holds every breakable model. Call again (with Debris.clear) after a map reset.
function Destruction.setWorld(root: Instance)
	world = root
	table.clear(records)
	table.clear(collapseQueue)
	params.FilterDescendantsInstances = { root, Debris.rubble }
end

-- cash, effects, sounds and quests hook in here. Runs once per part: keep it cheap.
function Destruction.onBreak(fn: (BreakInfo) -> ())
	table.insert(listeners, fn)
end

-- when too few ground walls are left, the roof is queued to fall
local function wallLost(model: Instance)
	local record = records[model]
	if not record then
		local walls = 0
		for _, child in model:GetChildren() do
			if child:GetAttribute("Kind") == "Wall" then
				walls += 1
			end
		end
		record = { walls = walls, left = walls, fallen = false }
		records[model] = record
	end
	record.left -= 1
	if not record.fallen and record.left / record.walls <= B.RoofCollapseAt then
		record.fallen = true
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") and child:GetAttribute("Kind") == "Roof" then
				table.insert(collapseQueue, child)
			end
		end
	end
end

local function isBig(part: BasePart, kind: string): boolean
	local s = part.Size
	return Config.Structural[kind] == true
		and part:IsA("Part")
		and part.Shape == Enum.PartType.Block
		and math.max(s.X, s.Y, s.Z) > B.FractureSize
end

-- replaces a slab with a grid of slightly uneven chunks
local function fracture(part: BasePart, velocity: Vector3)
	local size, cf = part.Size, part.CFrame
	local n = {
		math.max(1, math.round(size.X / B.FractureChunk)),
		math.max(1, math.round(size.Y / B.FractureChunk)),
		math.max(1, math.round(size.Z / B.FractureChunk)),
	}
	while n[1] * n[2] * n[3] > B.FractureMaxPieces do
		local most = if n[1] >= n[2] and n[1] >= n[3] then 1 elseif n[2] >= n[3] then 2 else 3
		n[most] -= 1
	end
	local cell = Vector3.new(size.X / n[1], size.Y / n[2], size.Z / n[3])
	for x = 1, n[1] do
		for y = 1, n[2] do
			for z = 1, n[3] do
				local offset = Vector3.new(x - 0.5, y - 0.5, z - 0.5) * cell - size / 2
				local chunk = Instance.new("Part")
				chunk.Anchored = true
				chunk.Size = cell * rng:NextNumber(0.82, 0.98)
				chunk.CFrame = cf * CFrame.new(offset) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15))
				chunk.Color = part.Color
				chunk.Material = part.Material
				chunk.CastShadow = false
				chunk.CanTouch = false
				local out = cf:VectorToWorldSpace(offset)
				local spread = if out.Magnitude > 0.1 then out.Unit * rng:NextNumber(3, 10) else Vector3.zero
				Debris.add({ chunk }, velocity + spread)
			end
		end
	end
	part:Destroy()
end

-- Tears one part out. `velocity` is the local wind or blast in studs/s.
function Destruction.breakPart(part: BasePart, velocity: Vector3, owner: Player?)
	if not world or not part:IsDescendantOf(world) then
		return -- already broken
	end
	local model = part.Parent :: Instance
	local kind = part:GetAttribute("Kind") or "Prop"
	local big = isBig(part, kind)

	-- walk the welds from host to dependent
	local group, glass, split = { part }, {}, {}
	local seen = { [part] = true }
	local index = 1
	while index <= #group do
		local current = group[index]
		for _, joint in current:GetJoints() do
			if not joint:IsA("WeldConstraint") then
				continue
			end
			local host, dependent = joint.Part0, joint.Part1
			if index == 1 and dependent == current then
				joint:Destroy() -- cut loose from its own host
			elseif host == current and dependent and not seen[dependent] then
				seen[dependent] = true
				local childKind = dependent:GetAttribute("Kind")
				if childKind == "Glass" then
					joint:Destroy()
					table.insert(glass, dependent)
				elseif Config.Structural[childKind or ""] or (index == 1 and big) then
					joint:Destroy()
					table.insert(split, dependent)
				else
					table.insert(group, dependent)
				end
			end
		end
		index += 1
	end

	local value = 0
	for _, list in { group, glass } do
		for _, member in list do
			value += Config.Value[member:GetAttribute("Kind") or ""] or 0
		end
	end
	local info: BreakInfo = { kind = kind, pos = part.Position, size = part.Size, value = value, owner = owner }

	-- 60% of the wind plus a random kick up
	local launch = velocity * 0.6 + Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(6, 16), rng:NextNumber(-6, 6))
	for _, pane in glass do
		pane:Destroy()
	end
	if kind == "Glass" then
		for _, member in group do
			member:Destroy()
		end
	elseif big then
		fracture(part, launch)
	else
		Debris.add(group, launch)
	end

	if kind == "Wall" then
		wallLost(model)
	end
	for _, fn in listeners do
		fn(info)
	end
	for _, dependent in split do
		Destruction.breakPart(dependent, velocity * 0.6, owner)
	end
end

-- One damage pass. forceAt(position) returns velocity (studs/s) and strength (mph).
function Destruction.scan(center: Vector3, radius: number, height: number, forceAt: (Vector3) -> (Vector3, number), owner: Player?): number
	local broken = 0
	for _ = 1, math.min(4, #collapseQueue) do
		Destruction.breakPart(table.remove(collapseQueue) :: BasePart, Vector3.new(0, -6, 0), owner)
		broken += 1
	end
	if radius <= 0 then
		return broken
	end

	local box = Vector3.new(radius * 2, height, radius * 2)
	local parts = Workspace:GetPartBoundsInBox(CFrame.new(center + Vector3.new(0, height / 2 - 4, 0)), box, params)
	local count = #parts
	if count == 0 then
		return broken
	end
	local start = rng:NextInteger(1, count) -- a random start, so one corner is not always first
	for i = 0, count - 1 do
		if broken >= B.MaxBreaksPerScan then
			break
		end
		local part = parts[(start + i - 1) % count + 1]
		local isRubble = part.Parent == Debris.rubble
		local strength = if isRubble then Config.Debris.RubbleStrength else part:GetAttribute("Strength")
		if not strength or not part.Parent then
			continue
		end
		local velocity, mph = forceAt(part.Position)
		local chance = math.clamp((mph - strength) / B.ChanceRange, 0.08, 1)
		if mph > strength and rng:NextNumber() < chance then
			if isRubble then
				if Debris.relaunch(part, velocity * 0.6 + Vector3.new(0, 10, 0)) then
					broken += 1
				end
			else
				Destruction.breakPart(part, velocity, owner)
				broken += 1
			end
		end
	end
	return broken
end

-- One-off explosion: nearest parts first, thrown outward.
function Destruction.blast(pos: Vector3, radius: number, speed: number, maxBreaks: number, owner: Player?): number
	local parts = Workspace:GetPartBoundsInRadius(pos, radius, params)
	table.sort(parts, function(a, b)
		return (a.Position - pos).Magnitude < (b.Position - pos).Magnitude
	end)
	local broken = 0
	for _, part in parts do
		if broken >= maxBreaks then
			break
		end
		local offset = part.Position - pos
		local falloff = 1 - math.clamp(offset.Magnitude / radius, 0, 1)
		local direction = if offset.Magnitude > 0.1 then offset.Unit else Vector3.yAxis
		local push = (direction + Vector3.new(0, 0.6, 0)).Unit * speed * falloff
		local strength = part:GetAttribute("Strength")
		if part.Parent == Debris.rubble then
			if Debris.relaunch(part, push) then
				broken += 1
			end
		elseif strength and strength < 9999 and part.Parent then
			-- close parts always go; strong parts further out can survive
			if falloff > 0.55 or rng:NextNumber() < falloff * 220 / strength then
				Destruction.breakPart(part, push / 0.6, owner) -- breakPart uses 60% of it
				broken += 1
			end
		end
	end
	return broken
end

return Destruction
```

## 5. A breakable building

Split each side into several wall parts, so a house fails gradually instead of all at once. The sizes here are just an example.

```lua
-- House (ModuleScript)
local Config = require(script.Parent.Config)

local House = {}
local rng = Random.new()

local function make(model: Model, kind: string, size: Vector3, cf: CFrame, color: Color3, host: BasePart?): Part
	local part = Instance.new("Part")
	part.Name = kind
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cf
	part.Color = color
	local range = Config.Strength[kind]
	part:SetAttribute("Kind", kind)
	part:SetAttribute("Strength", math.floor(rng:NextNumber(range[1], range[2])))
	part.Parent = model
	if host then
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = host -- if the host goes, this goes with it
		weld.Part1 = part
		weld.Parent = part
	end
	return part
end

-- `at` = centre of the house on the ground
function House.build(parent: Instance, at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "House"
	local brick, glassColor = Color3.fromRGB(196, 120, 96), Color3.fromRGB(180, 220, 240)

	make(model, "Foundation", Vector3.new(30, 1, 24), at * CFrame.new(0, 0.5, 0), Color3.fromRGB(150, 150, 150))

	-- front and back: two 14-stud walls each, with a window or the door on them
	for _, z in { -11, 11 } do
		for _, x in { -7, 7 } do
			local wall = make(model, "Wall", Vector3.new(14, 10, 1), at * CFrame.new(x, 6, z), brick)
			local face = z + math.sign(z) * 0.6
			if z < 0 and x > 0 then
				make(model, "Door", Vector3.new(4, 7, 0.4), at * CFrame.new(x, 4.5, face), Color3.fromRGB(90, 60, 40), wall)
			else
				local pane = make(model, "Glass", Vector3.new(5, 4, 0.3), at * CFrame.new(x, 6.5, face), glassColor, wall)
				pane.Material = Enum.Material.Glass
				pane.Transparency = 0.4
			end
		end
	end
	-- sides: two walls each
	for _, x in { -13.5, 13.5 } do
		for _, z in { -5.25, 5.25 } do
			make(model, "Wall", Vector3.new(1, 10, 10.5), at * CFrame.new(x, 6, z), brick)
		end
	end
	-- the roof is NOT welded to the walls (see wallLost)
	local tilt = math.rad(25)
	for _, side in { -1, 1 } do
		local slope = make(model, "Roof", Vector3.new(30, 1, 14), at * CFrame.new(0, 13.9, side * 6) * CFrame.Angles(side * tilt, 0, 0), Color3.fromRGB(90, 70, 65))
		if side == 1 then
			make(model, "Chimney", Vector3.new(3, 7, 3), at * CFrame.new(8, 17, 5), brick, slope)
		end
	end
	model.Parent = parent
	return model
end

return House
```

## 6. Running it

Builds a street, drives an EF3 down it, pays for damage and sends effects to clients.

```lua
-- Main (Script)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Config)
local Force = require(script.Parent.Force)
local Debris = require(script.Parent.Debris)
local Destruction = require(script.Parent.Destruction)
local House = require(script.Parent.House)

local breakFx = Instance.new("RemoteEvent")
breakFx.Name = "BreakFx"
breakFx.Parent = ReplicatedStorage

local town = Instance.new("Folder")
town.Name = "Town"
town.Parent = Workspace
for i = 1, 6 do
	House.build(town, CFrame.new(i * 50, 0, 40))
	House.build(town, CFrame.new(i * 50, 0, -40))
end
Destruction.setWorld(town)
Debris.start()

Players.PlayerAdded:Connect(function(player)
	player:SetAttribute("Cash", 0)
end)

-- collect breaks, then pay and send effects in batches
local fx: { { any } } = {}
local owed: { [Player]: number } = {}
Destruction.onBreak(function(info)
	if #fx < 40 then
		table.insert(fx, { info.pos, info.kind, math.max(info.size.X, info.size.Y, info.size.Z) })
	end
	if info.owner then
		owed[info.owner] = (owed[info.owner] or 0) + info.value
	end
end)

local function flush()
	if #fx > 0 then
		breakFx:FireAllClients(fx)
		fx = {}
	end
	for player, amount in owed do
		player:SetAttribute("Cash", (player:GetAttribute("Cash") or 0) + amount)
	end
	table.clear(owed)
end

task.wait(5)
local owner = Players:GetPlayers()[1]
local vortex: Force.Vortex = {
	pos = Vector3.new(-40, 0, 0), core = 30, outer = 180, height = 300, maxWind = 164, lift = 56, inward = 24,
}
local function forceAt(p: Vector3): (Vector3, number)
	return Force.sample(vortex, p)
end
Debris.setForce(forceAt)

local timer = 0
RunService.Heartbeat:Connect(function(dt)
	if vortex.pos.X < 420 then
		vortex.pos += Vector3.new(14 * dt, 0, 0)
	else
		Debris.setForce(nil) -- storm over: debris falls and settles
	end
	timer += dt
	if timer >= Config.Break.ScanInterval then
		timer = 0
		local radius = if vortex.pos.X < 420 then Force.radiusFor(vortex, 52) else 0
		Destruction.scan(vortex.pos, radius, vortex.height, forceAt, owner)
		flush()
	end
end)

-- Want a bomb instead? This is the whole weapon:
-- Destruction.blast(Vector3.new(100, 3, 40), 24, 95, 26, owner)
```

The tornado has no visible funnel here. Add one on the client with particles or a mesh that follows a replicated position.

## 7. Client effects

Reuses a few emitters instead of creating new ones, and skips anything far away.

```lua
-- BreakFx (LocalScript)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RANGE = 700
local POOL = 12

local anchor = Instance.new("Part")
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.Transparency = 1
anchor.Position = Vector3.new(0, -200, 0)
anchor.Parent = Workspace

local pool = {}
for i = 1, POOL do
	local attachment = Instance.new("Attachment")
	attachment.Parent = anchor
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Speed = NumberRange.new(8, 22)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(1.5, 6)
	emitter.Transparency = NumberSequence.new(0.25, 1)
	emitter.Parent = attachment
	pool[i] = { attachment = attachment, emitter = emitter }
end

local COLORS = {
	Glass = Color3.fromRGB(214, 240, 255),
	Roof = Color3.fromRGB(176, 140, 100),
	Wall = Color3.fromRGB(190, 120, 96),
}
local nextSlot = 1

ReplicatedStorage:WaitForChild("BreakFx").OnClientEvent:Connect(function(list)
	local camera = Workspace.CurrentCamera
	for _, entry in list do
		local pos, kind, size = entry[1], entry[2], entry[3]
		if camera and (pos - camera.CFrame.Position).Magnitude < RANGE then
			local slot = pool[nextSlot]
			nextSlot = nextSlot % POOL + 1
			slot.attachment.WorldPosition = pos
			slot.emitter.Color = ColorSequence.new(COLORS[kind] or Color3.fromRGB(190, 186, 178))
			slot.emitter:Emit(math.clamp(math.round(size / 2), 4, 10))
		end
	end
end)
```

## What the full game adds

Build these once the basics feel good:

- **Two-pass scan.** The box query stops at `MaxPartsPerQuery` in no useful order. For wide storms, query the core first and spend what is left of the budget on the outer area, or houses under the funnel get skipped.
- **Bigger budget for bigger storms**, up to 2.5x `MaxBreaksPerScan`.
- **Tower cores.** Tag one tall part per tower with CollectionService and check it separately, because a capped query can miss it. Weld the tower's other parts to it as dependents, so losing the core brings the tower down.
- **Debris ejection.** After 2.5 to 7 s in the air, throw the piece out and let the wind ignore it for 4 s. Otherwise debris collects at the top of the funnel forever.
- **Small rubble stops colliding** (under 6 studs across), so cars do not get stuck on planks.
- **Chain reactions.** Give gas pumps an `Explosive` attribute, and on break queue a `blast` 0.25 to 0.9 s later. Limit it to about 3 blasts per second.
- **Compact effects.** Pack each effect into 8 bytes with `buffer` instead of sending tables.

## Common problems

| Problem | Cause |
|---|---|
| Whole house flies off in one piece | Walls or roof are welded together |
| Roof floats with no walls | Ground walls are not `Kind = "Wall"`, or are not direct children of the house model |
| Lag spike when a big building goes | `MaxBreaksPerScan` or `MaxActive` is too high |
| Debris jitters near players | Missing `SetNetworkOwner(nil)` |
| Game slows down over time | Rubble is not re-anchored, or has no limit |
| Everything breaks at once | Strength is not randomized, or force is far above every strength |
| Nothing breaks | Parts have no `Strength`, or are outside the folder given to `setWorld` |
