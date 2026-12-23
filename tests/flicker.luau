-- Nothing that stands still may have two faces in the same plane where they overlap: Roblox
-- can't tell which is in front, so the two flicker. This builds the arcade and every catalogued
-- model and asks Shared/Flush, which the game runs to push such faces apart, whether any are
-- left. `lune run tests/flicker all` lists every spot.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local listAll = process.args[1] == "all"

local Flush = Arcade.load("Flush")

local function describe(spot: any): string
	local p, q = spot.a.box.part, spot.b.box.part
	local at = spot.at
	return string.format("%s.%s on %s.%s: %.2f studs2 at %.2f, %.2f, %.2f",
		p.Parent.Name, p.Name, q.Parent.Name, q.Name, spot.area, at.X, at.Y, at.Z)
end

local function scan(root: any, loose: boolean?): { string }
	local found = {}
	-- a toy's boxes of voxels never overlap, and toys waiting for the pad share one spot on the
	-- server (each screen walks them into line), so toys are left out. So are the glowing outlines
	-- (client/GlowBars): they are drawn over whatever is lit and move with it
	local parts = {}
	for _, d in root:GetDescendants() do
		if d.Parent.Name ~= "Body" and d.Parent.Name ~= "VoxelGlow" then
			table.insert(parts, d)
		end
	end
	for _, spot in Flush.find(parts, if loose then nil else 0, nil, loose) do
		table.insert(found, describe(spot))
	end
	table.sort(found)
	return found
end

local failures = {}
local function report(where: string, found: { string })
	if #found > 0 then
		table.insert(failures, `{where}: {#found}`)
		for i, line in found do
			if not listAll and i > 8 then
				break
			end
			print(`  {where}: {line}`)
		end
	end
end

-- the finder itself: two panels laid flat on each other are found, then pushed apart
do
	local holder = Mock.Instance.new("Folder")
	local function slab(w: number, color: Color3): any
		local part = Mock.Instance.new("Part", holder)
		part.Size, part.CFrame, part.Color = V.new(w, 1, w), CF.new(0, 5, 0), color
		part.Transparency, part.Anchored = 0, true
		return part
	end
	local big, small = slab(8, Color3.new(1, 0, 0)), slab(2, Color3.new(0, 0, 1))
	Arcade.check(#Flush.find(holder:GetDescendants()) == 2, "level tops and bottoms are found")
	Flush.separate(holder:GetDescendants())
	Arcade.check(#Flush.find(holder:GetDescendants()) == 0, "and pushed apart")
	Arcade.check(big.Size.Y == 1 and small.Size.Y > 1 and small.Size.Y < 1.1, "the smaller one sits proud, by a hair")
end

local game = Arcade.start()
game.enter()
report("arcade", scan(Mock.workspace))

-- a room as it looks once it is fully decorated
local World = Mock.require(Arcade.server:FindFirstChild("World"))
do
	local folder = game.plot.Decor
	local index = tonumber(string.match(game.plot.Name, "%d+"))
	local plot = { model = game.plot, decor = folder, level = 0, index = index, origin = nil :: any }
	local lot = Arcade.load("MapLayout").rooms[index]
	plot.origin = CF.new(lot.x, 0, lot.z) * CF.Angles(0, math.rad(lot.yaw), 0)
	World.setStage(plot, 4)
	report("decorated room", scan(Mock.workspace))
	-- and no furniture stands inside what the last stages add (lamp posts, the gold arch)
	local function box(part: any): (any, any)
		local cf, size = part.CFrame, part.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local half = V.new(
			math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z,
			math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z,
			math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z
		)
		return cf.Position - half, cf.Position + half
	end
	local inside = {}
	for _, fixture in folder:GetDescendants() do
		if fixture:IsA("BasePart") and math.min(fixture.Size.X, fixture.Size.Y, fixture.Size.Z) >= 0.6 then
			local lo, hi = box(fixture)
			for _, part in game.plot.Dressing:GetDescendants() do
				if part:IsA("BasePart") then
					local a, b = box(part)
					if math.min(hi.X, b.X) - math.max(lo.X, a.X) > 0.05 and math.min(hi.Y, b.Y) - math.max(lo.Y, a.Y) > 0.05
						and math.min(hi.Z, b.Z) - math.max(lo.Z, a.Z) > 0.05 then
						inside[`{part.Parent.Name}.{part.Name} at {a}`] = true
					end
				end
			end
		end
	end
	for what in inside do
		print("  inside a fixture: " .. what)
	end
	Arcade.check(next(inside) == nil, "no dressing stands inside a fixture of a grown room")
end

-- no picture, sign, machine or plant is cut through by a pillar, and no picture by the rail
-- behind it (the wall's own layers run through its pilasters, out of sight)
do
	local function box(part: any): (any, any)
		local cf, size = part.CFrame, part.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local half = V.new(
			math.abs(r.X) * size.X + math.abs(u.X) * size.Y + math.abs(l.X) * size.Z,
			math.abs(r.Y) * size.X + math.abs(u.Y) * size.Y + math.abs(l.Y) * size.Z,
			math.abs(r.Z) * size.X + math.abs(u.Z) * size.Y + math.abs(l.Z) * size.Z
		)
		return cf.Position - half, cf.Position + half
	end
	local pillars, things = {}, {}
	for _, d in Mock.workspace:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.9 then
			local lo, hi = box(d)
			local entry = { part = d, lo = lo, hi = hi }
			if string.match(d.Name, "^Pilaster") or string.match(d.Name, "^Column") or d.Name == "RailBack" then
				table.insert(pillars, entry)
			elseif hi.Y > 0.3 and d.Name ~= "WallTrim" then -- floor and wall layers may run behind a pillar
				table.insert(things, entry)
			end
		end
	end
	local cut = {}
	for _, a in things do
		local picture = a.part.Name == "Canvas" or string.match(a.part.Name, "^Frame") ~= nil
		for _, b in pillars do
			local rail = b.part.Name == "RailBack"
			if a.part.Parent ~= b.part.Parent and (picture or not rail) then
				local give = if rail then 0.03 else 0.1
				if math.min(a.hi.X, b.hi.X) - math.max(a.lo.X, b.lo.X) > give
					and math.min(a.hi.Y, b.hi.Y) - math.max(a.lo.Y, b.lo.Y) > give
					and math.min(a.hi.Z, b.hi.Z) - math.max(a.lo.Z, b.lo.Z) > give then
					local at = (a.lo + a.hi) / 2
					cut[string.format("%s.%s by %s at %.0f, %.0f, %.0f", a.part.Parent.Name, a.part.Name, b.part.Name, at.X, at.Y, at.Z)] = true
				end
			end
		end
	end
	local n = 0
	for what in cut do
		n += 1
		if listAll or n <= 30 then
			print("  cut through: " .. what)
		end
	end
	Arcade.check(n == 0, `{n} parts are cut through by a pillar or rail`)
end

local ModelLoader = Mock.run(Arcade.server:FindFirstChild("ModelLoader"))
local Catalog = Mock.run(Arcade.shared:FindFirstChild("Models"):FindFirstChild("Catalog"))
for _, entry in Catalog.List do
	local holder = Mock.Instance.new("Folder")
	ModelLoader.spawn(holder, entry.id, CF.new())
	report(entry.id, scan(holder))
end

-- the cast, and the workers in what each tier wears (their parts hang on motors)
local Cast, Outfit, Tiers = Arcade.load("Cast"), Arcade.load("Outfit"), Arcade.load("Tiers")
for id, info in Cast.List do
	report(id, scan(Cast.build(id, nil, CF.new()), true))
	if info.role == "worker" then
		for tier = 0, Tiers.Top do
			report(`{id} tier {tier}`, scan(Outfit.build(id, tier, CF.new()), true))
		end
	end
end

-- every weapon at every tier
local ToolView = Mock.require(Arcade.server:FindFirstChild("ToolView"))
for _, info in Arcade.load("Tools").List do
	for tier = 0, Tiers.Top do
		report(`{info.id} tier {tier}`, scan(ToolView.new(info, tier), true))
	end
end

Arcade.check(#failures == 0, "faces that would flicker: " .. table.concat(failures, ", "))
Arcade.done("flicker")
