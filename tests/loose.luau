-- Loose voxels: how a piece flies, where it lies, that nothing it holds is lost or paid twice, and
-- that what the client draws stays within its limits.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local check = Arcade.check
local function get(where: any, name: string): any
	return Mock.require(where:FindFirstChild(name))
end
local Flight, Config = get(Arcade.shared, "VoxelFlight"), get(Arcade.shared, "Config")
local Loose = get(Arcade.server, "Loose")
local D = Config.Debris
local MANY = D.MaxPerPlayer + 28 -- drops, more than the limit
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-3
end

local players = Mock.game:GetService("Players")
local function join(id: number, at: any): any
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = id
	local character = Mock.Instance.new("Model", Mock.workspace)
	local root = Mock.Instance.new("Part", character)
	root.Name, root.Position = "HumanoidRootPart", at
	player.Character = character
	player.Parent = players
	return player
end
local me = join(1, V.new(0, 3, 14))
Mock.localPlayer = me
rawget(players, "_props").LocalPlayer = me
local gui = Mock.Instance.new("PlayerGui", me)
local area = { middle = V.zero, plate = 11, floor = 15, step = 1, toyX = 4, toyZ = 3 }

-- the flight ------------------------------------------------------------------
do
	local path = { from = CF.new(2, 7, 1), to = V.new(9, 0.5, 4), up = 25, delay = 0.1, turns = 2, axis = V.new(0, 0, 1), yaw = 0.4 }
	local touch, rests = Flight.times(path)
	check((Flight.at(path, 0)).Position == path.from.Position, "a piece starts where it sat in the toy")
	check(select(4, Flight.at(path, 0.1 + Flight.Crack * 0.9)) > 0.8, "it flashes as it cracks loose")
	local last, highest = (Flight.at(path, 0)).Position, 0
	for t = 0, rests + 0.2, 1 / 240 do
		local frame, wide, tall = Flight.at(path, t)
		local p = frame.Position
		check((p - last).Magnitude < 1, `no jumps on the way, at {t}`)
		check(p.Y >= path.to.Y - 1e-3, "never under the ground")
		check(wide > 0.5 and wide < 1.6 and tall > 0.5 and tall < 1.6, "squash and stretch stay small")
		last, highest = p, math.max(highest, p.Y)
	end
	check(highest > 8 and (last - path.to).Magnitude < 1e-3, "it goes up, then lies exactly where the server said")
	check(near((Flight.at(path, touch)).Position.Y, path.to.Y), "it touches down when the server says so")

	local from, to = V.new(0, 0, 0), V.new(10, 3, 0)
	local first, last_ = Flight.pull(from, to, 1, 0), Flight.pull(from, to, 1, 1)
	check((first - from).Magnitude < 1e-3 and (last_ - to).Magnitude < 1e-3, "a pull goes from the floor to the chest")
	check(select(2, Flight.pull(from, to, 1, 1)) < 0.4, "and shrinks into it")
end

-- where pieces lie ----------------------------------------------------------------
do
	local size, taken = V.new(1.5, 1.2, 1.5), {}
	for _ = 1, D.MaxPerPlayer do
		local spot = Flight.spot(area, V.new(5, 0, 1), size, taken, D.TagRoom)
		check(math.abs(spot.X) >= area.toyX + 0.75 or math.abs(spot.Z) >= area.toyZ + 0.75, "no piece lies in the toy")
		check(math.max(math.abs(spot.X), math.abs(spot.Z)) <= area.floor, "or off the pad")
		for i, other in taken do
			check(i > 30 or #taken > 30 or (other - spot).Magnitude >= D.TagRoom - 1e-3, "the first pieces keep room for their tags")
		end
		table.insert(taken, spot)
	end
end

-- the server's list ------------------------------------------------------------------
local sent = {}
Loose.init(function(player, kind, payload)
	table.insert(sent, { to = player, kind = kind, data = payload })
end)
local function inbox(player: any, kind: string): { any }
	local found = {}
	for _, message in sent do
		if message.to == player and message.kind == kind then
			table.insert(found, message.data)
		end
	end
	return found
end
local function drop(voxels: number, value: number, more: { [string]: any }?)
	local spec: { [string]: any } = { cframe = CF.new(math.random() * 4 - 2, 2 + math.random() * 4, 3), size = V.one * 1.2, color = roblox.Color3.new(1, 0, 0),
		material = roblox.Enum.Material.SmoothPlastic, voxels = voxels, value = value, from = V.new(0, 3, 0), fling = 1, area = area }
	for key, one in more or {} do
		spec[key] = one
	end
	Loose.add(me, spec)
end
local function held(): (number, number)
	local voxels, value = 0, 0
	for _, piece in Loose.list(me) do
		voxels += piece.voxels
		value += piece.value
	end
	return voxels, value
end
do
	for _ = 1, MANY do
		drop(3, 5)
	end
	drop(1, 40, { core = true })
	local function sentPieces(): number
		local n = 0
		for _, message in inbox(me, "loose") do
			n += #message.add
		end
		return n
	end
	local all = held()
	check(near(all, 3 * MANY + 1), "a piece counts from the moment it breaks off")
	for _ = 1, 10 do
		Mock.step(0.02)
	end
	check(sentPieces() == D.MaxPerPlayer + 1, "a big break reaches the screen over a few frames, every piece once")
	check(#inbox(me, "loose")[1].add <= D.PerFrame + 1, "and no frame places more than its share")
	check(Loose.count(me) == D.MaxPerPlayer + 1, "pieces stay within the limit, and a Core always gets its own")
	local voxels, value = held()
	check(near(voxels, 3 * MANY + 1) and near(value, 5 * MANY + 40), "past the limit nothing is lost")
	local most = 0
	for _, piece in Loose.list(me) do
		most = math.max(most, piece.voxels)
	end
	check(most <= 6, "the extra is spread out, not put in one piece")

	check(Loose.step(me, V.zero, function(a, b)
		return a, b
	end, 50) == 0, "nothing can be picked up while it is still in the air")
	Mock.step(2.5)

	-- a bag with room for 10
	local room, got, worth = 10, 0, 0
	Loose.step(me, V.new(5, 1, 0), function(a, b)
		local take = math.min(a, room)
		room -= take
		got += take
		worth += b * take / a
		return take, b * take / a
	end, 50)
	check(near(got, 10), "a bag takes what fits")
	local left, leftValue = held()
	check(near(left + got, 3 * MANY + 1) and near(leftValue + worth, 5 * MANY + 40), "and the rest stays on the floor")
	local lines, partial = inbox(me, "taken")[1].list, 0
	for _, line in lines do
		partial += if line[4] > 0 then 1 else 0
	end
	check(partial == 1, "only the last piece is split")

	-- another player walks up, then away
	local other = join(2, V.new(500, 3, 0))
	Loose.step(me, nil, function() return 0, 0 end)
	check(#inbox(other, "loose") == 0, "a player far off is told nothing")
	other.Character.HumanoidRootPart.Position = V.new(20, 3, 0)
	Mock.step(0.6)
	Loose.step(me, nil, function() return 0, 0 end)
	local pile = inbox(other, "loose")
	check(#pile == 1 and #pile[1].add == Loose.count(me) and pile[1].who == 1, "one who comes close sees the whole pile")
	other.Character.HumanoidRootPart.Position = V.new(500, 3, 0)
	Mock.step(0.6)
	Loose.step(me, nil, function() return 0, 0 end)
	check(#inbox(other, "clear") == 1, "and stops hearing about it once gone")

	local before = Loose.list(me)[1].position
	Loose.shift(me, V.new(0, 0, 7))
	check((Loose.list(me)[1].position - before - V.new(0, 0, 7)).Magnitude < 1e-3, "pieces move with the pad")
	local v, w = Loose.drain(me)
	check(near(v, left) and near(w, leftValue) and Loose.count(me) == 0, "leaving hands back all of it")
end

-- big breaks ----------------------------------------------------------------------
do
	local VoxelGrid = get(Arcade.shared, "VoxelGrid")
	local voxels = {}
	for x = 0, 11 do
		for y = 0, 13 do
			for z = 0, 9 do
				table.insert(voxels, { x = x, y = y, z = z, p = 1, core = false })
			end
		end
	end
	local chunks = VoxelGrid.chunk(voxels, 200)
	local sum, least, most = 0, math.huge, 0
	for _, chunk in chunks do
		sum += chunk.voxels
		least, most = math.min(least, chunk.voxels), math.max(most, chunk.voxels)
	end
	check(#chunks == 200 and sum == #voxels and most - least <= 1, "a big break makes as many pieces as asked, losing nothing")
end

-- old pieces join up ------------------------------------------------------------------
do
	sent = {}
	for i = 1, 12 do
		drop(2, 3, { cframe = CF.new(i % 3, 2, 3) })
	end
	drop(1, 40, { core = true })
	local function idle()
		return 0, 0
	end
	Mock.step(3)
	Loose.step(me, nil, idle)
	check(Loose.count(me) == 13, "fresh pieces stay as they fell")
	Mock.step(D.GroupAfter)
	-- a few piles at a time, until there is nothing left to join
	for _ = 1, 10 do
		Loose.step(me, nil, idle)
		Mock.step(D.PilePace + 0.02)
	end
	for _, message in inbox(me, "merge") do
		check(#message.list <= D.PilesAtOnce, "no frame makes more than a few piles")
	end
	local voxels, value = held()
	check(Loose.count(me) < 13 and near(voxels, 25) and near(value, 76), "old pieces join up and hold what they held")
	local count, cores = 0, 0
	for _, piece in Loose.list(me) do
		count += if piece.core then 0 else piece.count
		cores += if piece.core then 1 else 0
		check(piece.core or piece.size.X <= D.GroupEdge + 1e-6, "a pile is not a boulder")
	end
	check(count == 12 and cores == 1 and #inbox(me, "merge") >= 1, "a pile counts its pieces, and the Core is left alone")
	Loose.drain(me)
end

-- off the standing toy --------------------------------------------------------------
do
	local Bounce = get(Arcade.shared, "VoxelBounce")
	-- a block of toy 8 by 10 by 8 studs in the middle of the pad
	local function solid(p: any): boolean
		return math.abs(p.X) < 4 and p.Y >= 0 and p.Y < 10 and math.abs(p.Z) < 4
	end
	local round = table.clone(area)
	round.toyX, round.toyZ, round.solid = 4, 4, solid
	local thrown = Bounce.run(round, V.new(8, 3, 0), V.new(-20, 10, 0), 0.6)
	check(thrown.points and thrown.settled, "a piece thrown at the toy bounces off and comes to rest")
	for _, point in thrown.points :: any do
		check(not solid(point.at), "without ever turning inside it")
	end
	local dropped = Bounce.run(round, V.new(1, 14, 0), V.new(0, 0, 0), 0.6)
	local rest = (dropped.points :: any)[#(dropped.points :: any)].at
	check(dropped.settled and rest.Y < 4.5 and math.max(math.abs(rest.X), math.abs(rest.Z)) > 1, "one on a high top tumbles down where it can be collected")
	check(Bounce.run(round, V.new(8, 3, 0), V.new(5, 10, 0), 0.6).points == nil, "a clear flight is left alone")
	local low = table.clone(round)
	low.solid = function(p: any): boolean
		return solid(p) and p.Y < 2
	end
	local on = Bounce.run(low, V.new(3, 6, 0), V.new(0, 0, 0), 0.6)
	check(on.perched and math.abs((on.points :: any)[#(on.points :: any)].at.Y - 2.6) < 0.4, "a low ledge holds it")

	-- and it falls once that ledge is gone
	sent = {}
	Loose.add(me, { cframe = CF.new(3, 6, 0), size = V.one * 1.2, color = roblox.Color3.new(1, 0, 0), material = roblox.Enum.Material.SmoothPlastic,
		voxels = 1, value = 1, from = V.new(3, 6, 0), fling = 0, falls = true, area = low })
	Mock.step(4)
	local piece = Loose.list(me)[1]
	check(piece.perched, "it rests on the toy")
	Loose.settle(low.middle, low)
	check(#inbox(me, "toss") == 0, "and stays while that holds")
	Loose.settle(low.middle)
	check(not piece.perched and piece.position.Y < 1 and #inbox(me, "toss") == 1, "then drops to the floor")
	Loose.drain(me)
end

-- what is drawn -------------------------------------------------------------------------
do
	local Voxels, Gains, Hotbar = get(Arcade.client, "Voxels"), get(Arcade.client, "Gains"), get(Arcade.client, "Hotbar")
	local HudLayout, PriceTag = get(Arcade.shared, "HudLayout"), get(Arcade.client, "PriceTag")
	Mock.workspace.CurrentCamera.CFrame = CF.new(0, 8, 16)
	Gains.make(gui, HudLayout.get(1280, 720, false))
	local meter = { 0, 0 }
	local hold = Hotbar.hold
	Hotbar.hold = function(a, b)
		meter = { a, b }
	end
	Voxels.init()
	Voxels.setState({ sold = true, bagVoxels = 0, capacity = 3 * MANY, sellRate = 2 })
	-- through the client's own table, so a message with no handler fails here
	local handlers = Mock.require(Arcade.client:FindFirstChild("Messages"):FindFirstChild("Smash"))
	Loose.init(function(player, kind, payload)
		if player == me then
			assert(handlers[kind], `the client does nothing with "{kind}"`)
			handlers[kind](payload)
		end
	end)
	local folder = Mock.workspace:FindFirstChild("LooseVoxels")
	local function count(class: string, on: boolean?): number
		local n = 0
		for _, d in folder:GetDescendants() do
			n += if d.ClassName == class and (not on or d.Enabled) then 1 else 0
		end
		return n
	end
	for _ = 1, 8 do
		drop(3, 5, { blast = 1 })
	end
	Mock.step(2.5, 1 / 60)
	check(Voxels.stats().outlines == 8, `every piece of a few wears an outline, got {Voxels.stats().outlines}`)
	for _ = 9, MANY do
		drop(3, 5, { blast = 1 })
	end
	local crumbs = 0
	for _ = 1, 150 do
		Mock.step(1 / 60, 1 / 60)
		local now = Voxels.stats()
		crumbs = math.max(crumbs, now.crumbs)
		check(now.crumbs <= D.Crumbs and now.ribbons <= D.Trails and now.tags <= D.Labels, "blocks, ribbons and tags stay within their limits")
	end
	local stats = Voxels.stats()
	check(crumbs > 0, "breaking off throws crumbs")
	check(stats.pieces == D.MaxPerPlayer and stats.moving == 0 and stats.crumbs == 0, `pieces that lie still cost nothing, got {stats.moving} moving`)
	check(count("Highlight") == 0 and stats.outlines >= 8 and stats.outlines <= D.Outlines / 2, `in a big pile only the nearest pieces wear an outline, got {stats.outlines}`)
	local function glow(red: boolean): number
		local n = 0
		for _, p in Mock.workspace:FindFirstChild("VoxelGlow"):GetChildren() do
			n += if p.Position.Y < 1000 and (not red or p.Color.R > p.Color.G + 0.2) then 1 else 0
		end
		return n
	end
	get(Arcade.client, "GlowBars").flush()
	check(glow(false) >= D.MaxPerPlayer, "every piece has its glowing slab")
	check(glow(false) >= D.MaxPerPlayer + stats.outlines * 4, `and the outlines are really there, {glow(false)} blocks`)
	check(stats.tags == D.Labels, "the nearest pieces have a price tag")
	local folderParts = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			folderParts += 1
			check(d.Anchored and not d.CanCollide and not d.CanTouch and not d.CanQuery, "nothing loose is simulated or in the way")
		end
	end
	for _, d in folder:GetDescendants() do
		if d.ClassName == "BillboardGui" and d.Enabled then
			local value = nil
			for _, label in d:GetDescendants() do
				value = value or (label.ClassName == "TextLabel" and label.Text or nil)
			end
			check(value and tonumber(value) and tonumber(value) >= 10, `a tag shows what the piece sells for, got {value}`)
		end
	end
	Voxels.setState({ sold = true, bagVoxels = 3 * MANY, capacity = 3 * MANY, sellRate = 2 })
	Mock.step(0.2, 1 / 60)
	check(glow(true) == glow(false), "the glow turns red when the bag is full")

	-- into the bag
	Loose.step(me, V.new(0, 1, 0), function(a, b)
		return a, b
	end, 50)
	check(near(meter[1], 3 * MANY) and near(meter[2], 5 * MANY), "the meter waits for the parts in the air")
	check(Voxels.stats().pieces == 0 and Voxels.stats().tags == 0, "taken pieces lose their tags at once")
	local seen = 0
	for _ = 1, 90 do
		Mock.step(1 / 60, 1 / 60)
		Gains.update()
		local flying_, lit = Voxels.stats().pulls, get(Arcade.client, "PileGlow").stats()
		check(lit.riding == flying_ and lit.slabs == 0, `each piece stays lit until it is in the bag, {lit.riding} of {flying_}`)
		check(lit.cages <= D.Outlines + 6, "and only so many wear an outline on the way")
		local _, voxels = Gains.shown()
		check(voxels >= seen, "the +N only counts up")
		seen = voxels
	end
	local showing, voxels, value, flying = Gains.shown()
	check(near(voxels, 3 * MANY) and near(value, 5 * MANY) and flying == 0 and meter[1] == 0, "the +N ends on exactly what was picked up")
	check(Voxels.stats().pulls == 0, "everything has landed")
	for _ = 1, 90 do
		Mock.step(1 / 60, 1 / 60)
		Gains.update()
	end
	showing = Gains.shown()
	check(not showing, "and then it goes away")

	-- the same again uses the same parts
	for _ = 1, MANY do
		drop(3, 5, { blast = 1 })
	end
	Mock.step(3)
	local again = 0
	for _, d in folder:GetDescendants() do
		again += if d:IsA("BasePart") then 1 else 0
	end
	check(again <= folderParts + 40, `parts are used again, had {folderParts}, now {again}`)
	check(count("BillboardGui") <= D.Labels + 1, "and so are tags")
	-- left lying, they join up on screen too
	for _ = 1, 40 do
		drop(3, 5)
	end
	Mock.step(3)
	local lying = Voxels.stats().pieces
	Mock.step(D.GroupAfter)
	for _ = 1, 30 do
		Loose.step(me, nil, function() return 0, 0 end)
		Mock.step(D.PilePace + 0.02)
	end
	for _ = 1, 90 do
		Mock.step(1 / 60, 1 / 60)
	end
	local joined = Voxels.stats()
	check(joined.pieces == Loose.count(me) and joined.pieces < lying and joined.pulls == 0 and joined.moving == 0, `piles replace the pieces, {lying} to {joined.pieces}`)
	Loose.drain(me)
	check(Voxels.stats().pieces == 0, "a cleared pad is empty on screen too")
	check(PriceTag.short(0.52) == "0.5" and PriceTag.short(3) == "3" and PriceTag.short(12) == "12" and PriceTag.short(1250) == "1,250"
		and PriceTag.short(12500) == "12.5K" and PriceTag.short(3.2e6) == "3.2M", "short numbers read well")
	Hotbar.hold = hold
end

-- a Core shows past everything round it
do
	local PileGlow, GlowBars = get(Arcade.client, "PileGlow"), get(Arcade.client, "GlowBars")
	local part = Mock.Instance.new("Part")
	part.Size, part.CFrame = V.one, CF.new(3, 0.5, 3)
	local core: any = { id = 1, part = part, core = true, rarity = "Common", size = V.one, at = part.Position }
	local before, used = PileGlow.stats().beacons, GlowBars.stats().used
	PileGlow.update({ core }, {}, V.new(0, 5, 20), 1e6)
	check(PileGlow.stats().beacons == before + 1, "a Core at rest has a beam")
	core.path = {}
	PileGlow.update({ core }, {}, V.new(0, 5, 20), 1e6 + 1)
	check(PileGlow.stats().beacons == before, "which goes when it flies off")
	core.path = nil
	PileGlow.update({ core }, {}, V.new(0, 5, 20), 1e6 + 2)
	PileGlow.forget(core)
	check(PileGlow.stats().beacons == before and GlowBars.stats().used <= used, "and nothing of it is left behind")
end

-- and its price tag is never covered
do
	local PriceTag, Voxels = get(Arcade.client, "PriceTag"), get(Arcade.client, "Voxels")
	local view = CF.lookAt(V.new(0, 5, 14), V.new(0, 1, 0))
	Mock.workspace.CurrentCamera.CFrame = view
	local function line(id: number, at: any, core: boolean): { any }
		return { id, at, V.one, roblox.Color3.new(1, 1, 1), roblox.Enum.Material.SmoothPlastic, 0, 3, 10, core, 1, "Common", nil }
	end
	-- in front of the Core, behind it, and well to the side
	local at = { V.new(0, 0.5, 0), V.new(0.4, 0.5, 2.6), V.new(-0.4, 0.5, -3), V.new(7, 0.5, 0) }
	check(PriceTag.touches(view, { size = V.one }, at[2], { size = V.one, core = true }, at[1]), "a part in front would cover it")
	Voxels.clear({ who = 1 })
	local lines = {}
	for i, spot in at do
		lines[i] = line(9000 + i, spot, i == 1)
	end
	Voxels.loose({ who = 1, add = lines, grow = {}, blast = 0, at = V.zero })
	Mock.step(0.5)
	Voxels.update(1 / 60)
	local ahead, tags = 0, 0
	for _, d in Mock.workspace:FindFirstChild("LooseVoxels"):GetDescendants() do
		if d.ClassName == "BillboardGui" and d.Enabled then
			tags += 1
			ahead += if d.StudsOffset.Z > 0 then 1 else 0
		end
	end
	check(ahead == 1 and tags == 2, `the Core's tag is in front and the two over it give way, got {ahead} and {tags}`)
	Voxels.clear({ who = 1 })
	-- however far the camera is, the nearest cards are whole: the magnet takes what lies close by
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(V.new(0, 16, D.LabelRange - 8), V.new(0, 0, 0))
	Voxels.loose({ who = 1, add = { line(9100, V.new(-4, 0.5, 0), false), line(9101, V.new(4, 0.5, 0), false) }, grow = {}, blast = 0, at = V.zero })
	Mock.step(0.5)
	Voxels.update(1 / 60)
	local whole = 0
	for _, d in Mock.workspace:FindFirstChild("LooseVoxels"):GetDescendants() do
		if d.ClassName == "BillboardGui" and d.Enabled then
			whole += if d:FindFirstChild("Space").Visible then 1 else 0
		end
	end
	check(whole == 2, `cards far off still show the bag space, got {whole} of 2`)
	Voxels.clear({ who = 1 })

	-- the fight camera sees past what is right in front of it
	local CombatCam = get(Arcade.client, "CombatCam")
	local active, fighting = CombatCam.active, true
	CombatCam.active = function()
		return fighting
	end
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(V.new(0, 3, 10), V.new(0, 2, 0))
	local spots = { V.new(0, 0.5, 6), V.new(8, 0.5, -12) }
	Voxels.loose({ who = 1, add = { line(9200, spots[1], false), line(9201, spots[2], false) }, grow = {}, blast = 0, at = V.zero })
	local function look(): ({ [number]: number }, number)
		Mock.step(0.5)
		Voxels.update(1 / 60)
		local gone, tags_ = {}, 0
		for _, d in Mock.workspace:FindFirstChild("LooseVoxels"):GetDescendants() do
			if d.ClassName == "BillboardGui" and d.Enabled then
				tags_ += 1
			elseif d.ClassName == "Part" then
				for i, spot in spots do
					if (d.Position - spot).Magnitude < 0.1 then
						gone[i] = d.LocalTransparencyModifier
					end
				end
			end
		end
		return gone, tags_
	end
	local gone, shownTags = look()
	check(gone[1] == 1 and gone[2] == 0, `a part by the fight camera is gone, one far off is not: {gone[1]}, {gone[2]}`)
	check(shownTags == 1, `and its price tag with it, got {shownTags} tags`)
	fighting = false
	gone, shownTags = look()
	check(gone[1] == 0 and gone[2] == 0 and shownTags == 2, "all of it is back once the camera is the player's again")
	CombatCam.active = active
	Voxels.clear({ who = 1 })
end
Arcade.done("loose voxel")
