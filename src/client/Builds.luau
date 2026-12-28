-- The build buttons of the player's own Arcade, and everybody's things being built out of them.
-- What there is to buy: shared/Builds. The button: BuildButton. Its billboard: BuildSign. How the pieces
-- fly: shared/BuildShow. What is not built stays hidden: Unbuilt. Buying is the server's (server/BuildPads):
-- this screen only sees the room's attribute change and plays the show.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local BuildShow = require(Shared:WaitForChild("BuildShow"))
local Config = require(Shared:WaitForChild("Config"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local Layout = require(Shared:WaitForChild("MapLayout"))
local PartAnim = require(Shared:WaitForChild("Models"):WaitForChild("PartAnim"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local BuildButton = require(script.Parent.BuildButton)
local BuildSign = require(script.Parent.BuildSign)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Pace = require(script.Parent.Pace)
local Panorama = require(script.Parent.Panorama)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Unbuilt = require(script.Parent.Unbuilt)

local BuildButtons = {}

local T = BuildShow.Times
local clamp, smooth, backOut = BuildShow.clamp, BuildShow.smooth, BuildShow.backOut
local GREEN, GOLD, WHITE, UNLIT = Theme.Faces.lime[1], Theme.Faces.yellow[1], Color3.new(1, 1, 1), Theme.hex("2A2440")
local BUDGET, BUDGET_LIGHT = 650, 240 -- tiles in one show; a thing with more parts than that gets one a part
local SEE = 150 -- studs from the camera at which another room's show is left out
local RISE, GAP = 0.45, 0.16 -- a button comes out of the floor, the next one this much later
local NEAR, FAR, SPARE = 5, 140, 10 -- studs: the billboard goes up out of the player's way, and is put away past FAR
local TALL = 260 -- pixels, the frame every billboard is drawn in
local REF, SMALLEST = 22, 0.45 -- a billboard is full size this near the camera, shrinks as it goes farther, and no further than this
local APPEAR, LEAVE = 0.3, 0.18 -- seconds it takes to pop in, and to shrink away
local CANNON_RARITY = 5 -- the Toy Cannon starts as a Legendary one (Rules.sanitize)
local PEEK = 4 -- seconds a far billboard shows everything after a click that could not buy
local ARRIVE = 1.4 -- the first two build themselves faster than what is bought
local SIGHT, CLOSE, PATIENCE = 75, 24, 40 -- the sell stand builds once it is looked at from this near, or walked up to, or after so many seconds
local TICK = 0.05 -- seconds between two landing sounds
-- a room somebody just moved into builds itself in: every thing it has, one after another and quickly, with
-- fewer tiles than a bought one, since several fly at once
local WELCOME_RATE, WELCOME_GAP, WELCOME_BUDGET, WELCOME_BUDGET_LIGHT = 2.8, 0.1, 160, 60

local LOOK = 0.1 -- seconds between two looks at what is on offer

local state: any = nil
local send: (kind: string, payload: any?) -> () = function() end
local nextLook = 0
local lastStep = 0 -- when the billboards last moved
local folder: Folder? = nil

local function home(): Folder
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "BuildButtons"
		made.Parent = Workspace
		folder = made
	end
	return folder :: Folder
end

-- the middle of a room's floor, the door toward +Z, as the server has it (server/World)
local function frameOf(plot: Instance): CFrame?
	local room = Layout.rooms[tonumber(string.match(plot.Name, "%d+")) or 0]
	return room and CFrame.new(room.x, 0, room.z) * CFrame.Angles(0, math.rad(room.yaw), 0)
end

local function mine(plot: Instance): boolean
	return plot:GetAttribute("Owner") == Players.LocalPlayer.UserId
end

-- the pieces, used again and again ---------------------------------------------------------------------

local spare: { BasePart } = {}
local function piece(): BasePart
	local part = table.remove(spare)
	if not part then
		part = Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = "Piece", true, false, false, false, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	end
	local made = part :: BasePart
	made.Transparency, made.Reflectance = 0, 0
	made.Parent = home()
	return made
end
local function putBack(part: BasePart)
	if #spare < BUDGET then
		part.Parent = nil
		table.insert(spare, part)
	else
		part:Destroy()
	end
end

-- shows --------------------------------------------------------------------------------------------------

type Solid = { part: BasePart, left: number, tiles: { BasePart }, neon: boolean, color: Color3, material: Enum.Material, up: boolean, whole: boolean }
type Flyer = { tile: BuildShow.Tile, part: BasePart, solid: Solid, shape: number, tint: number, landed: boolean }
type Pop = { real: BasePart, copy: BasePart, start: number, how: string, size: Vector3, seconds: number }
type Show = {
	plot: Instance, id: string, start: number, rate: number, own: boolean, frame: CFrame, from: Vector3, planned: boolean,
	tiles: { BuildShow.Tile }, solids: { Solid }, sent: number, flying: { Flyer }, late: { { object: BasePart, at: number, how: string } }, pops: { Pop },
	lamps: { Instance }, lit: boolean, low: Vector3, high: Vector3, ticks: number, ticked: number, plane: BasePart?, coins: { BasePart }, coined: number,
	onLit: (() -> ())?,
	over: boolean?, -- called off: a play began at the machine
	quiet: boolean, budget: number?, -- moving in: blocks knock where they land instead of the upgrade sounds; tiles at most
}
local shows: { Show } = {}

-- whole pieces that come after what they hang on or stand on
local function wholeOf(plot: Instance, id: string, object: Instance): string?
	local at: Instance? = object
	while at and at ~= plot do
		local up = at.Parent
		if at.Name == "WallSigns" or at.Name == "MachineSign" or (up and up.Name == "WallSigns") then
			return "hang"
		elseif at:IsA("Model") and at:FindFirstChildOfClass("Humanoid") then
			return "stand"
		elseif id == "claw" and at.Name == "Claw" then
			return "lower"
		elseif id == "plants" and at.Name == "plant_cactus" then
			return "grow"
		end
		at = up
	end
	return nil
end

-- everything that is about to stand, sorted into tiles, late pieces and lamps
local function prepare(show: Show)
	show.planned = true
	local solids: { BuildShow.Solid } = {}
	local last = BuildShow.last(show.id)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for object in Unbuilt.objects(show.plot, show.id) do
		if not object:IsDescendantOf(show.plot) then
			continue
		elseif not object:IsA("BasePart") then
			table.insert(show.lamps, object)
			continue
		end
		local part = object :: BasePart
		if part.Transparency >= 0.98 then
			Unbuilt.reveal(show.plot, show.id, part) -- nothing to see: a wall or a place for a prompt
			continue
		end
		local at = show.frame:ToObjectSpace(part.CFrame)
		local whole = wholeOf(show.plot, show.id, part)
		if whole ~= "hang" then
			low, high = low:Min(at.Position), high:Max(at.Position)
		end
		if whole then
			table.insert(show.late, { object = part, at = if whole == "grow" then T.first + 0.5 elseif whole == "hang" then last - 0.45 else last - 0.3, how = whole })
		elseif part.Transparency >= 0.3 then
			table.insert(show.late, { object = part, at = 0, how = "glass" })
		else
			local moves = part:HasTag(PartAnim.Tag)
			local plain = part.ClassName == "Part" and (part :: Part).Shape == Enum.PartType.Block and not part:FindFirstChildWhichIsA("DataModelMesh")
			table.insert(solids, { at = at, size = part.Size, whole = moves or not plain })
			table.insert(show.solids, { part = part, left = 0, tiles = {}, neon = part.Material == Enum.Material.Neon, color = part.Color,
				material = part.Material, up = false, whole = moves or not plain })
		end
	end
	if low.X > high.X then
		low, high = show.from, show.from
	end
	show.low, show.high = low, high
	for _, late in show.late do
		if late.how == "glass" then
			-- panes go in from the bottom up, once the frame round them stands
			local y = show.frame:PointToObjectSpace(late.object.Position).Y
			late.at = T.first + BuildShow.Looks[show.id].time * (0.55 + 0.4 * clamp((y - low.Y) / math.max(1, high.Y - low.Y)))
		end
	end
	table.sort(show.late, function(a, b)
		return a.at < b.at
	end)
	show.tiles = BuildShow.plan(show.id, solids, show.from, show.budget or (if Pace.light() then BUDGET_LIGHT else BUDGET), #show.solids + 13)
	for _, tile in show.tiles do
		show.solids[tile.solid].left += 1
	end
end

local function reveal(show: Show, solid: Solid)
	solid.up = true
	Unbuilt.reveal(show.plot, show.id, solid.part)
	for _, tile in solid.tiles do
		putBack(tile)
	end
	table.clear(solid.tiles)
end

-- a copy grows, drops or slides into place, then the real one is shown
local function pop(show: Show, real: BasePart, how: string, now: number)
	local copy = real:Clone()
	for _, child in copy:GetDescendants() do
		if not child:IsA("DataModelMesh") and not child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	for _, tag in copy:GetTags() do
		copy:RemoveTag(tag)
	end
	copy.LocalTransparencyModifier, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.Anchored = 0, false, false, false, true
	copy.Parent = home()
	table.insert(show.pops, { real = real, copy = copy, start = now, how = how, size = real.Size,
		seconds = if how == "hang" then 0.6 elseif how == "lower" then 0.7 elseif how == "grow" then 0.75 else 0.22 })
end

local function stepPops(show: Show, now: number)
	for i = #show.pops, 1, -1 do
		local one = show.pops[i]
		local u = (now - one.start) / one.seconds
		if u >= 1 then
			one.copy:Destroy()
			Unbuilt.reveal(show.plot, show.id, one.real)
			table.remove(show.pops, i)
			continue
		end
		local v = clamp(u)
		local at, size = one.real.CFrame, 1
		if one.how == "hang" then
			at += Vector3.new(0, (1 - BuildShow.bounce(v)) * 10, 0)
			size = clamp(v * 5)
		elseif one.how == "lower" then
			at += Vector3.new(0, (1 - backOut(v, 1.4)) * 7, 0)
			size = clamp(v * 5)
		elseif one.how == "glass" then
			at += Vector3.new(0, (1 - smooth(v)) * 1.5, 0)
			size = 1
			one.copy.LocalTransparencyModifier = 1 - v
		else
			size = backOut(v, if one.how == "grow" then 2.2 else 1.8)
		end
		if one.how == "grow" then
			-- out of the ground: up from its own foot
			local foot = show.frame.Y
			at = CFrame.new(at.X, foot + (at.Y - foot) * size, at.Z) * at.Rotation
		end
		one.copy.Size, one.copy.CFrame = one.size * math.max(0.05, size), at
	end
end

local function lightUp(show: Show)
	show.lit = true
	for _, solid in show.solids do
		if not solid.up then
			reveal(show, solid)
		end
	end
	for _, lamp in show.lamps do
		Unbuilt.reveal(show.plot, show.id, lamp)
	end
	local mid = show.frame * ((show.low + show.high) / 2)
	local foot = show.frame * Vector3.new((show.low.X + show.high.X) / 2, 0.4, (show.low.Z + show.high.Z) / 2)
	local wide = math.clamp((show.high - show.low).Magnitude / 12, 0.8, 2.4)
	if not BuildShow.Looks[show.id].flat then
		Particles.play("land", foot, { scale = wide })
	end
	Particles.play("confetti", mid, { scale = wide, color = GREEN, accent = GOLD })
	if show.own and not show.quiet then
		Fx.play("up_built")
		task.delay(0.35, Fx.play, "up_cheer")
		if not Settings.on("calm") then
			Fx.shake(0.35)
		end
	end
	if show.onLit then
		show.onLit()
	end
end

local moving: { BasePart } = {}
local frames: { CFrame } = {}

local function finish(show: Show)
	for _, one in show.pops do
		one.copy:Destroy()
	end
	for _, solid in show.solids do
		for _, tile in solid.tiles do
			putBack(tile)
		end
	end
	for _, flyer in show.flying do
		if not flyer.landed then
			putBack(flyer.part)
		end
	end
	for _, coin in show.coins do
		coin:Destroy()
	end
	if show.plane then
		show.plane:Destroy()
	end
	Unbuilt.finish(show.plot, show.id)
end

-- coins jump from the player into the button
local function stepCoins(show: Show, t: number)
	local character = Players.LocalPlayer.Character
	local body = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if #show.coins == 0 or not body then
		return
	end
	local hole = show.frame * show.from
	for i, coin in show.coins do
		local u = (t - i / #show.coins * T.coins * 0.45) / (T.coins * 0.55)
		if u <= 0 then
			continue
		elseif u >= 1 then
			if coin.Transparency < 1 then
				coin.Transparency = 1
				show.coined += 1
				Fx.play("coin_tick", 1 + show.coined * 0.03)
			end
			continue
		end
		coin.Transparency = 0
		local at = body.Position:Lerp(hole, u) + Vector3.new(math.sin(i * 2.4) * (1 - u) * 1.4, math.sin(u * math.pi) * (2.6 + i % 3), math.cos(i * 2.4) * (1 - u) * 1.4)
		coin.CFrame = CFrame.new(at) * CFrame.Angles(u * 9 + i, i, 0)
	end
end

local function stepShow(show: Show): boolean
	local t = (os.clock() - show.start) * show.rate
	if not show.plot:IsDescendantOf(Workspace) or t > BuildShow.seconds(show.id) or show.over then
		return false
	end
	if show.own and not show.quiet then
		stepCoins(show, t)
	end
	if t < T.open - 0.06 then
		return true
	elseif not show.planned then
		prepare(show)
		if show.own and not show.quiet then
			Fx.play("up_crumble")
		end
		Particles.play("poof", show.frame * show.from, { scale = 1.3 })
	end

	-- the next ones leave the button
	while show.sent < #show.tiles and show.tiles[show.sent + 1].born <= t do
		show.sent += 1
		local tile = show.tiles[show.sent]
		local solid = show.solids[tile.solid]
		if not solid.part.Parent then
			continue
		end
		local part = piece()
		part.Material, part.Color, part.Size = Enum.Material.Neon, GREEN, Vector3.one * tile.cube
		table.insert(show.flying, { tile = tile, part = part, solid = solid, shape = 0, tint = 0, landed = false })
	end

	table.clear(moving)
	table.clear(frames)
	for i = #show.flying, 1, -1 do
		local one = show.flying[i]
		local tile, solid = one.tile, one.solid
		local target = show.frame:ToObjectSpace(solid.part.CFrame) * tile.offset
		local u = clamp((t - tile.born) / (tile.lands - tile.born))
		if u >= 1 then
			local after = t - tile.lands
			if not one.landed then
				one.landed = true
				if t - show.ticked > TICK then
					show.ticked = t
					show.ticks += 1
					if show.quiet then
						Fx.block(show.frame * target.Position)
					elseif show.own then
						Fx.play("up_cubes", 0.85 + 0.75 * clamp((t - T.first) / BuildShow.Looks[show.id].time), nil, 0.55)
					end
				end
				one.part.CFrame = show.frame * target
				one.part.Material = if solid.neon then Enum.Material.SmoothPlastic else solid.material
				one.part.Color = (if solid.neon then UNLIT else solid.color):Lerp(WHITE, 0.55)
				one.part.Size = tile.size * 1.1
				if solid.whole then
					-- an odd shape: the cube pops into it
					putBack(one.part)
					solid.left, solid.up = 0, true
					pop(show, solid.part, "pop", t)
					table.remove(show.flying, i)
					continue
				end
				table.insert(solid.tiles, one.part)
			end
			if after >= T.land then
				one.part.Size = tile.size
				one.part.Color = if solid.neon then UNLIT else solid.color
				table.remove(show.flying, i)
				solid.left -= 1
				if solid.left <= 0 and not solid.neon and not solid.up then
					reveal(show, solid)
				end
			elseif after >= T.land / 2 and one.shape ~= 99 then
				one.shape = 99
				one.part.Size = tile.size * 1.03
				one.part.Color = (if solid.neon then UNLIT else solid.color):Lerp(WHITE, 0.2)
			end
			continue
		end
		local at, open, tint = BuildShow.flight(tile, show.from, target, u)
		table.insert(moving, one.part)
		table.insert(frames, show.frame * at)
		-- a new size or color costs far more than a new place, so both go in steps
		local shape, hue = math.floor(open * 5), math.floor(tint * 5)
		if shape ~= one.shape then
			one.shape = shape
			local full = if solid.whole then Vector3.one * math.min(tile.size.X, tile.size.Y, tile.size.Z) else tile.size
			one.part.Size = (Vector3.one * tile.cube):Lerp(full, shape / 5)
		end
		if hue ~= one.tint then
			one.tint = hue
			one.part.Color = (if BuildShow.Looks[show.id].coins then GOLD else GREEN):Lerp(if solid.neon then UNLIT else solid.color, hue / 5)
			one.part.Material = if hue < 3 then Enum.Material.Neon elseif solid.neon then Enum.Material.SmoothPlastic else solid.material
		end
	end
	if #moving > 0 then
		Workspace:BulkMoveTo(moving, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	while show.late[1] and show.late[1].at <= t do
		local late = table.remove(show.late, 1) :: any
		if late.how == "stand" then
			Unbuilt.reveal(show.plot, show.id, late.object)
		elseif late.object.Parent then
			pop(show, late.object, late.how, t)
		end
		if show.own and not show.quiet and late.how ~= "glass" and (not show.late[1] or show.late[1].how ~= late.how) then
			Fx.play(if late.how == "lower" then "claw_touch" elseif late.how == "hang" then "reveal_land" else "pickup", 1, nil, 0.6)
		end
	end
	stepPops(show, t)

	-- a line of light runs up over it, then the lamps flicker on
	local last = BuildShow.last(show.id)
	local sweep = (t - last + 0.35) / 0.5
	if sweep > 0 and sweep < 1 and not BuildShow.Looks[show.id].flat then
		local plane = show.plane or piece()
		if not show.plane then
			show.plane = plane
			local size = show.high - show.low
			plane.Size, plane.Material, plane.Color, plane.Transparency = Vector3.new(size.X + 2, 0.08, size.Z + 2), Enum.Material.Neon, GREEN, 0.55
		end
		plane.CFrame = show.frame * CFrame.new((show.low.X + show.high.X) / 2, show.low.Y + (show.high.Y - show.low.Y + 1.5) * sweep, (show.low.Z + show.high.Z) / 2)
	elseif show.plane then
		putBack(show.plane)
		show.plane = nil
	end
	local lit = BuildShow.lit(show.id)
	if not show.lit and t >= lit then
		lightUp(show)
	elseif not show.lit and t >= lit - 0.3 and not Settings.on("calm") then
		local on = math.floor(t * 18) % 3 == 0
		for _, solid in show.solids do
			for _, tile in if solid.neon then solid.tiles else {} do
				tile.Color, tile.Material = if on then solid.color else UNLIT, if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
	return true
end

function BuildButtons.play(plot: Instance, id: string, rate: number?, onLit: (() -> ())?, welcome: { budget: number }?): boolean
	local frame, thing = frameOf(plot), Builds.get(id)
	if not frame or not thing or not BuildShow.Looks[id] then
		return false
	end
	local from = Vector3.new(thing.at[1], 0.7, thing.at[2])
	local own = mine(plot)
	if not own and (Workspace.CurrentCamera.CFrame.Position - frame * from).Magnitude > SEE then
		return false
	end
	local show: Show = {
		plot = plot, id = id, start = os.clock(), rate = rate or 1, own = own, frame = frame, from = from, planned = false, tiles = {}, solids = {}, sent = 0,
		flying = {}, late = {}, pops = {}, lamps = {}, lit = false, low = from, high = from, ticks = 0, ticked = 0, plane = nil, coins = {}, coined = 0, onLit = onLit,
		quiet = welcome ~= nil, budget = welcome and welcome.budget,
	}
	if own and not welcome and not thing.free and not thing.vip then
		for i = 1, 12 do
			local coin = Instance.new("Part")
			coin.Name, coin.Shape, coin.Size = "Coin", Enum.PartType.Cylinder, Vector3.new(0.14, 0.75, 0.75)
			coin.Anchored, coin.CanCollide, coin.CanQuery, coin.CanTouch, coin.CastShadow = true, false, false, false, false
			coin.Color, coin.Material, coin.Transparency = GOLD, Enum.Material.Metal, 1
			coin.Parent = home()
			show.coins[i] = coin
		end
	end
	table.insert(shows, show)
	return true
end

-- the buttons of the own room -------------------------------------------------------------------------------

type Pad = {
	thing: Builds.Build, button: BuildButton.Button, at: CFrame, gui: BillboardGui, scale: UIScale, sign: BuildSign.Sign?, key: string, view: Builds.View,
	due: number, bought: number?, stood: boolean, sunk: number, lift: number, outline: { BasePart },
	far: number, up: number, -- studs from the camera; pixels it is moved up, clear of the one in front
	crowded: boolean, -- there is no room up there
	wants: boolean, size: number, -- in range and not behind a window; its scale, the pop aside
	pop: number, stage: number, peek: number, -- 0 gone to 1 in; how much it shows; until when a click keeps all of it
}
local pads: { [string]: Pad } = {}
local playerGui: Instance? = nil

local OUTLINED = { pad = true, sell = true, claw = true, drop = true, cannon = true, chute = true, zone1 = true, zone2 = true, zone3 = true, zone4 = true,
	bench = true, bags = true, buyer = true, charms = true, keepers = true, rebirth = true }

-- dashes on the floor round where it will stand
local function outline(plot: Instance, id: string, frame: CFrame): { BasePart }
	local out = {}
	if not OUTLINED[id] then
		return out
	end
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for object in Unbuilt.objects(plot, id) do
		if object:IsA("BasePart") and object.Transparency < 0.98 then
			local at = frame:PointToObjectSpace(object.Position)
			if at.Y < 8 then
				local half = frame:VectorToObjectSpace(object.CFrame:VectorToWorldSpace(object.Size / 2))
				half = Vector3.new(math.abs(half.X), 0, math.abs(half.Z))
				low, high = low:Min(at - half), high:Max(at + half)
			end
		end
	end
	if low.X > high.X then
		return out
	end
	local function dash(x: number, z: number, wide: number, deep: number)
		local part = piece()
		part.Size, part.Material, part.Color, part.Transparency = Vector3.new(wide, 0.06, deep), Enum.Material.Neon, Theme.Faces.violet[2], 0.35
		part.CFrame = frame * CFrame.new(x, 0.13, z) -- clear of the neon lines on the floor
		table.insert(out, part)
	end
	local LONG, STEP = 1.1, 2
	for x = low.X + 0.6, high.X - 0.4, STEP do
		dash(x, low.Z, LONG, 0.16)
		dash(x, high.Z, LONG, 0.16)
	end
	for z = low.Z + 0.6, high.Z - 0.4, STEP do
		dash(low.X, z, 0.16, LONG)
		dash(high.X, z, 0.16, LONG)
	end
	return out
end

local chimed = 0

-- the rarity on a billboard: the machine's own, or the one it waits for
local function rarityOf(id: string, view: Builds.View): string?
	local at = if view.state == "locked" then view.needs
		elseif id == "claw" then state.tier
		elseif id == "drop" then state.dropTier
		elseif id == "cannon" then CANNON_RARITY
		else nil
	return at and Rarity.Order[at :: number]
end

-- a click or a tap on a billboard: the server buys it, or it says no and shows why
-- Roblox itself keeps a press from a billboard where something solid covers it (seen in Studio).
local function click(pad: Pad)
	if pad.bought or not pad.view or not pad.sign then
		return
	end
	if pad.view.state == "ready" or pad.view.state == "free" then
		Fx.play("button", 0.8)
		send("build", pad.thing.id)
	else
		Fx.play("news_no", 1, nil, 0.6)
		pad.peek = os.clock() + PEEK
		if pad.sign then
			pad.sign.refuse()
		end
	end
end

local function draw(pad: Pad, view: Builds.View)
	-- drawn again when it changes kind; the coins still missing only move its bar
	local key = `{view.state} {view.price} {pad.bought ~= nil} {rarityOf(pad.thing.id, view)}`
	pad.view = view
	if key == pad.key then
		local sign = pad.sign
		if sign and sign.save then
			sign.save(view)
		end
		return
	end
	if pad.key ~= "" and view.state == "ready" and string.sub(pad.key, 1, 5) == "short" then
		if os.clock() - chimed > 0.8 then -- several at once chime once
			chimed = os.clock()
			Fx.play("prompt") -- it just became affordable
		end
		Particles.play("rung", pad.at.Position + Vector3.new(0, 1.4, 0), { scale = 0.7, color = GREEN })
	end
	pad.key = key
	if pad.sign then
		pad.sign.root:Destroy()
	end
	local sign = BuildSign.draw(pad.scale.Parent :: Instance, pad.thing, view, {
		building = pad.bought ~= nil,
		rarity = rarityOf(pad.thing.id, view),
		press = function()
			click(pad)
		end,
	})
	sign.go(if pad.bought then math.max(2, pad.stage) else pad.stage, true) -- a redraw keeps what was open
	pad.sign = sign
end

local function add(thing: Builds.Build, plot: Instance, frame: CFrame, wait: number)
	local at = frame * CFrame.new(thing.at[1], 0, thing.at[2])
	local gui = Ui.make("BillboardGui", { Name = "BuildSign", Size = UDim2.fromOffset(BuildSign.Wide, TALL), LightInfluence = 0,
		MaxDistance = FAR + SPARE + 20, ResetOnSpawn = false, Active = true, StudsOffsetWorldSpace = Vector3.zero, ClipsDescendants = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false,
		SizeOffset = Vector2.new(0, 0.5) })
	local button = BuildButton.new(home(), thing.cap)
	local marks = outline(plot, thing.id, frame)
	Unbuilt.mark(plot, thing.id, #marks > 0)
	-- the billboard hangs on a part of its own that stands upright. A world offset is applied along the
	-- adornee's own axes (seen in Studio), and the button's collar lies on its side: a lift went sideways
	local hook = Ui.make("Part", { Name = "SignHook", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		CastShadow = false, Transparency = 1, Size = Vector3.one * 0.2, CFrame = at, Parent = home() }) :: BasePart
	gui.Adornee = hook
	playerGui = playerGui or Players.LocalPlayer:WaitForChild("PlayerGui")
	gui.Parent = playerGui :: Instance
	local inner = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(BuildSign.Wide, TALL), Parent = gui })
	local scale = Ui.make("UIScale", { Scale = 1, Parent = inner })
	button.pose(at, 0, 0.01)
	pads[thing.id] = { thing = thing, button = button, at = at, gui = gui, scale = scale, sign = nil, key = "", view = nil :: any, due = os.clock() + wait, bought = nil,
		stood = false, sunk = 0, lift = 0, plot = plot, outline = marks, far = 0, up = 0, crowded = false, wants = false, size = 1, pop = 0, stage = 1, peek = 0 }
end

local function remove(id: string)
	local pad = pads[id]
	pads[id] = nil
	pad.button.destroy()
	local hook = pad.gui.Adornee
	if hook then
		hook:Destroy()
	end
	pad.gui:Destroy()
	if not pad.bought then
		Unbuilt.mark(pad.plot, id, false) -- a bought one is about to stand there
	end
	for _, part in pad.outline do
		putBack(part)
	end
end

local function ownPlot(): Instance?
	local factories = Workspace:FindFirstChild("Factories")
	return state and factories and factories:FindFirstChild(`Plot{state.plot}`)
end

local arriving: string? = nil -- a new player's first visit: "held" until PLAY, "building" until the pad stands
local sellBy: number? = nil -- the sell stand is held back until somebody looks, at the latest until then

local function offers()
	local plot = ownPlot()
	local frame = plot and frameOf(plot)
	if not plot or not frame or not state.built or arriving == "held" or arriving == "building" then
		return
	end
	local wanted, wait = {}, 0
	for _, thing in Builds.offers(state) do
		wanted[thing.id] = true
		if not pads[thing.id] and not Unbuilt.stands(plot, thing.id) then
			-- after the show that opened it
			local free = 0
			for _, show in shows do
				if show.own then
					free = math.max(free, (BuildShow.lit(show.id) + 0.3) / show.rate - (os.clock() - show.start))
				end
			end
			add(thing, plot, frame, free + wait)
			wait += GAP
		end
	end
	for id, pad in pads do
		if not wanted[id] and not pad.bought then
			remove(id)
		elseif not pad.bought then
			draw(pad, Builds.view(state, id, state.vip == true))
		end
	end
end

function BuildButtons.init(sender: (kind: string, payload: any?) -> ())
	send = sender
end

function BuildButtons.setState(new: any)
	state = new
	local plot = ownPlot()
	if arriving == nil and plot and new.built and not new.built.claw and Hud.freshStart() and Panorama.active() and Unbuilt.known(plot) then
		arriving = "held"
		for _, id in { "pad", "sell", "toy" } do
			Unbuilt.hold(plot, id)
		end
		Hud.awaitToy(true)
	end
end

-- The save stopped being a first visit while the title was up (a toy already hit), so no intro is coming:
-- what was held for it stands
local function release()
	local plot = ownPlot()
	if arriving ~= "held" or not plot or not state.toy or Hud.freshStart() then
		return
	end
	arriving = "done"
	for _, id in { "pad", "sell", "toy" } do
		Unbuilt.finish(plot, id)
	end
	Hud.awaitToy(false)
end

-- The first time past the title: the smash zone builds itself and `drop` brings the toy. The sell stand is behind
-- a new player's back, so it waits until they turn to it (`stepSell`).
function BuildButtons.arrive(drop: () -> ())
	local plot = ownPlot()
	if arriving ~= "held" or not plot then
		drop()
		return
	end
	arriving = "building"
	BuildButtons.play(plot, "pad", ARRIVE, function()
		Unbuilt.finish(plot, "toy")
		drop()
		task.delay(Config.Conveyor.Fall, Hud.awaitToy, false)
		arriving, sellBy = "done", os.clock() + PATIENCE
	end)
end

local function stepSell(now: number, body: Vector3?)
	local plot = ownPlot()
	local frame, thing = plot and frameOf(plot), Builds.get("sell") :: Builds.Build
	if not plot or not frame then
		return
	end
	local spot = frame * Vector3.new(thing.at[1], 4, thing.at[2])
	local camera = Workspace.CurrentCamera
	local p = camera.CFrame:PointToObjectSpace(spot)
	local screen = camera.ViewportSize
	local slope = math.tan(math.rad(camera.FieldOfView) / 2) * 0.8 -- well inside the picture, not at its edge
	local seen = p.Z < 0 and p.Magnitude < SIGHT and math.abs(p.Y / p.Z) < slope and math.abs(p.X / p.Z) < slope * screen.X / screen.Y
	if now >= (sellBy :: number) or (Hud.free() and (seen or (body and (body - spot).Magnitude < CLOSE))) then
		sellBy = nil
		BuildButtons.play(plot, "sell", ARRIVE)
	end
end

-- where its billboard is drawn from: the part it hangs on, not where the button was planned
local function anchorOf(pad: Pad): Vector3
	local on = pad.gui.Adornee :: BasePart?
	return (if on then on.Position else pad.at.Position) + Vector3.new(0, pad.lift, 0)
end

local function stepPad(id: string, pad: Pad, now: number, eye: Vector3, body: Vector3?, covered: boolean, phone: number, step: number)
	local age = now - pad.due
	if age < 0 then
		return
	end
	local rise = backOut(age / RISE, 2.2)
	local off = if body then (Vector3.new(body.X, 0, body.Z) - Vector3.new(pad.at.X, 0, pad.at.Z)).Magnitude else math.huge
	local on = off <= Builds.Reach and (body :: Vector3).Y - pad.at.Y < 7
	local press, size = 0, rise
	local bought = pad.bought
	if bought then
		local t = now - bought
		press = math.max(pad.sunk, clamp(t / T.cap)) -- it is already down under the foot
		local gone = (t - BuildShow.last(id)) / 0.35
		size = 1 - smooth(gone)
		if gone >= 1 then
			remove(id)
			return
		end
	else
		-- stepping on one that cannot be bought gives a little, and says so once
		local free = pad.view and (pad.view.state == "ready" or pad.view.state == "free")
		pad.sunk += ((if on then (if free then 1 else 0.35) else 0) - pad.sunk) * (if on and free then 0.6 else 0.25)
		press = pad.sunk
		-- the click is this screen's own, so it does not wait for the server's answer
		if on and not pad.stood and free then
			Fx.play("button", 0.8)
		end
		if on and not pad.stood and not free then
			Fx.play("news_no", 1, nil, 0.6)
		end
		pad.stood = on
	end
	pad.button.pose(pad.at, press, size)
	local hook, collar = pad.gui.Adornee :: BasePart?, pad.button.model:FindFirstChild("Collar") :: BasePart?
	if hook and collar then
		hook.CFrame = CFrame.new(collar.Position) -- the button sinks and grows under it
	end
	local view = pad.view
	if view then
		pad.button.paint(view.face, if bought or (on and view.state ~= "short") then press else press * 0.5, if view.state == "ready" or view.state == "free" or view.state == "vip" then 1 else 0.3, now)
	end
	local far = (pad.at.Position - eye).Magnitude
	pad.far = far
	local sign = pad.sign
	if not sign then
		return
	end
	local calm = Anim.reduced()
	pad.wants = not covered and far < FAR + (if pad.pop > 0 then SPARE else 0) and size > 0.4 and (not bought or now - bought < T.open + 0.9)
		and age > 0.15
	local want = pad.wants and not pad.crowded
	pad.pop = if calm then (if want then 1 else 0) else clamp(pad.pop + (if want then step / APPEAR else -step / LEAVE))
	pad.gui.Enabled = pad.pop > 0
	-- how much it shows goes by the walk there, not by where the camera is
	local walk = if body then off else far
	local stage = BuildSign.stageAt(walk, pad.stage)
	if bought then
		stage = math.max(2, pad.stage)
	elseif now < pad.peek then
		stage = 3
	end
	pad.stage = stage
	if pad.pop <= 0 then
		sign.go(stage, true) -- not seen: nothing to animate
		return
	end
	sign.go(stage)
	local pulse = if on and not bought then 1.04 else 1
	local leave = if bought then 1 - smooth((now - bought - T.open - 0.5) / 0.4) else 1
	-- smaller the farther off, but never too small to read
	local scale = math.clamp(math.sqrt(REF / math.max(1, far)), SMALLEST, 1) * phone
	-- the toy's health bar is up there, and the guide card or road down there: small enough to fit between
	local camera = Workspace.CurrentCamera
	local spot = camera:WorldToViewportPoint(anchorOf(pad))
	local floor, halfHud = Hud.floor()
	local lifted = spot.Y > floor and math.abs(spot.X - camera.ViewportSize.X / 2) < halfHud + BuildSign.Wide * scale / 2
	if Hud.nearPad() or lifted then
		local room = (if lifted then floor else spot.Y) - (if Hud.nearPad() then Hud.barBottom() else 0) - 14
		scale = math.max(math.min(scale, room / sign.height), scale * 0.5)
	end
	pad.size = scale
	-- it bounces in, and dips the other way as it goes
	local popped = if want then backOut(pad.pop, 1.7) else 1 - backOut(1 - pad.pop, 1.7)
	pad.scale.Scale = math.max(0.01, scale * popped * leave * pulse)
	pad.lift += ((if off < NEAR then 5 else 1.7) - pad.lift) * 0.15
	pad.gui.StudsOffsetWorldSpace = Vector3.new(0, pad.lift, 0)
end

-- where the billboards are on screen, as of this frame
type Box = { left: number, right: number, top: number, foot: number }
local onScreen: { Box } = {}

-- whether a box on screen would lie over a billboard: your own name plate steps aside then (PlayerPlates)
function BuildButtons.overlaps(left: number, right: number, top: number, foot: number): boolean
	for _, one in onScreen do
		if left < one.right and right > one.left and top < one.foot and foot > one.top then
			return true
		end
	end
	return false
end

-- One button can stand behind another. The billboard of the nearer one stays where it is, and the other
-- moves up until it is clear of it, or stays away while that would put it under the toy's health bar.
local function stack()
	local camera = Workspace.CurrentCamera
	local order: { Pad } = {}
	for _, pad in pads do
		if pad.wants and pad.sign then
			table.insert(order, pad)
		end
	end
	table.sort(order, function(a, b)
		return a.far < b.far
	end)
	local ceiling = if Hud.nearPad() then Hud.barBottom() else 0
	-- a billboard is drawn under the screen's own buttons, so it keeps over the hotbar and guide card
	local floor, halfHud = Hud.floor()
	local view = camera.ViewportSize
	local taken: { Box } = {}
	for _, pad in order do
		local spot = camera:WorldToViewportPoint(anchorOf(pad))
		if spot.Z <= 0 then
			continue
		end
		local size = pad.size
		local half, tall = BuildSign.Wide * size / 2 + 4, (pad.sign :: BuildSign.Sign).height * size + 6
		local foot = spot.Y
		-- (also with its foot off the bottom, as long as any of it would be on the screen)
		if foot > floor and foot - tall < view.Y and math.abs(spot.X - view.X / 2) < halfHud + half then
			foot = math.min(foot, math.max(floor, ceiling + tall + 8))
		end
		for _ = 1, #taken do -- moved clear of one, it may touch the next
			for _, one in taken do
				if spot.X - half < one.right and spot.X + half > one.left and foot > one.top and foot - tall < one.foot then
					foot = one.top
				end
			end
		end
		-- a little more room to come back than to stay, so it never flickers
		pad.crowded = foot < spot.Y and foot - tall < ceiling + (if pad.crowded then 8 else 0)
		if pad.crowded then
			continue
		end
		table.insert(taken, { left = spot.X - half, right = spot.X + half, top = foot - tall, foot = foot })
		pad.up += (spot.Y - foot - pad.up) * 0.2
		pad.gui.SizeOffset = Vector2.new(0, 0.5 + pad.up / TALL)
	end
	onScreen = taken
end

-- a play begins at a machine that is still being built
function Unbuilt.onPlay(plot: Instance, id: string)
	for _, show in shows do
		if show.plot == plot and show.id == id then
			show.over = true
		end
	end
end

-- a room's list grew while this screen watched
function Unbuilt.onBought(plot: Instance, id: string): boolean
	local pad = if mine(plot) then pads[id] else nil
	local playing = BuildButtons.play(plot, id)
	if pad then
		if playing then
			pad.bought = os.clock()
			if pad.view then
				draw(pad, pad.view)
			end
			if not pad.stood then
				Fx.play("button", 0.8) -- bought without this screen seeing the step
			end
		else
			remove(id)
		end
	end
	return playing
end

-- moving in -------------------------------------------------------------------------------------------------

type Welcome = { plot: Instance, ids: { string }, at: number?, n: number }
local welcomes: { Welcome } = {}
local empty: { [Instance]: boolean } = {} -- rooms this screen has seen with nothing in them
local greeted: { [Instance]: boolean } = {} -- own rooms already moved into: each builds in once

-- A room is furnished when somebody moves in (server/World). One this screen saw empty builds itself in,
-- and so does the player's own the first time they see it: claw first, so there is something to play.
local function moveIn()
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		if not string.match(plot.Name, "^Plot%d+$") then
			continue
		elseif not plot:GetAttribute("Furnished") then
			empty[plot] = true
			continue
		end
		local own = mine(plot)
		-- a new player's smash zone and toy are `arrive`'s
		if not empty[plot] and (not own or greeted[plot]) then
			continue
		elseif not Unbuilt.known(plot) or (own and (arriving ~= nil or not state or not state.built)) then
			continue
		end
		empty[plot] = nil
		if own then
			greeted[plot] = true
		end
		if Anim.reduced() or DevFlags.skip("cutscenes") or DevFlags.skip("movein") or (own and Hud.freshStart() and not state.built.claw) then
			continue
		end
		local ids = {}
		for _, thing in Builds.List do
			if BuildShow.Looks[thing.id] and Unbuilt.stands(plot, thing.id) then
				table.insert(ids, if thing.id == "claw" then 1 else #ids + 1, thing.id)
			end
		end
		for _, id in ids do
			Unbuilt.hold(plot, id)
		end
		table.insert(welcomes, { plot = plot, ids = ids, at = nil, n = 1 })
	end
end

local function stepWelcomes(now: number)
	for i = #welcomes, 1, -1 do
		local one = welcomes[i]
		local own = mine(one.plot)
		if own and Panorama.active() and not Panorama.leaving() then
			continue -- not before they look: it starts as PLAY turns the camera their way
		end
		while one.n <= #one.ids and now >= (one.at or now) do
			local id = one.ids[one.n]
			local light = Pace.light()
			if not BuildButtons.play(one.plot, id, WELCOME_RATE, nil, { budget = if light then WELCOME_BUDGET_LIGHT else WELCOME_BUDGET }) then
				Unbuilt.finish(one.plot, id) -- too far off to watch
			end
			one.n += 1
			one.at = now + WELCOME_GAP
		end
		if one.n > #one.ids then
			table.remove(welcomes, i)
		end
	end
end

function BuildButtons.update()
	Unbuilt.update()
	if state and os.clock() >= nextLook then
		nextLook = os.clock() + LOOK
		release()
		moveIn()
		offers()
	end
	stepWelcomes(os.clock())
	for i = #shows, 1, -1 do
		local show = shows[i]
		if not stepShow(show) then
			table.remove(shows, i)
			if show.onLit and not show.lit then
				show.onLit()
			end
			finish(show)
		end
	end
	if next(pads) == nil and not sellBy then
		table.clear(onScreen)
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if sellBy then
		stepSell(os.clock(), root and root.Position)
	end
	local _, compact, scaler = Hud.stage()
	local covered = Hud.isPanelOpen() or Panorama.active() or not Hud.free()
	local now, eye = os.clock(), Workspace.CurrentCamera.CFrame.Position
	local step = math.clamp(now - lastStep, 0, 0.1)
	lastStep = now
	for id, pad in pads do
		stepPad(id, pad, now, eye, root and root.Position, covered, if compact then math.clamp(scaler.Scale * 0.85, 0.45, 0.62) else 1, step)
	end
	stack()
end

Settings.changed(function(id)
	if id == "glow" then
		for _, pad in pads do
			pad.key = "" -- drawn again, with or without its glow
		end
	end
end)

-- the buttons on the floor now, for the guide
function BuildButtons.spot(id: string): Vector3?
	local pad = pads[id]
	return pad and pad.at.Position
end

function BuildButtons.model(id: string): Model?
	local pad = pads[id]
	return pad and pad.button.model
end

return BuildButtons
