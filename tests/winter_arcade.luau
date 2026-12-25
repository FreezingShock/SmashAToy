-- lune run tests/winter_arcade [all]     A Classic Arcade with the season on: every part has its winter, nothing
-- flickers or lies in the way, an upgraded part loses it, and with the season off nothing is different.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

local function load(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local Winter, Looks, Stages, Motion, Builds, Flush, Kit = load("Winter"), load("ArcadeLooks"), load("ArcadeStages"), load("ArcadeMotion"), load("Builds"), load("Flush"), load("WinterKit")
local Snow = Mock.require(Arcade.shared.ArcadePieces:FindFirstChild("Winter"))

-- off is off -------------------------------------------------------------------------------------------------
Winter.enabled = false
local function none()
	return {}
end
local function all()
	return true
end
local usual = {}
for _, part in Stages.List do
	usual[part.id] = #Looks.pieces(part.id, 1, none, all)
	check(part.id == "decor" or usual[part.id] == 0, `{part.id}: a Classic Arcade is as it was built`)
	for _, piece in Looks.pieces(part.id, 1, none, all) do
		check(piece.kind == nil, "no winter while the season is off")
	end
end
local brick = { name = "Brickwork", at = roblox.CFrame.new(), size = roblox.Vector3.one, color = roblox.Color3.new(1, 0, 0), material = "Brick" }
check(Looks.paint("walls", 1, brick, 1) == nil, "nor any paint")
Winter.enabled = true
check(Looks.paint("walls", 1, brick, 1).color ~= nil and Looks.paint("walls", 1, brick, 1).material == nil, "in winter the bricks turn blue and stay bricks")
for _, part in Stages.List do
	for stage = 2, Stages.Top do
		for _, piece in Looks.pieces(part.id, stage, none, all) do
			check(piece.kind == nil, `{part.id}: no winter left at stage {stage}`)
		end
	end
end

-- how it melts
for _, kind in { "snow", "ice", "bulb", "flake", "prop" } do
	local piece = { size = roblox.Vector3.new(4, 1, 2), at = roblox.CFrame.new(0, 5, 0), color = roblox.Color3.new(1, 1, 1), material = "Snow", kind = kind }
	local size, at, color, clear = Motion.melt(piece, 0)
	check((size - piece.size).Magnitude < 1e-3 and (at.Position - piece.at.Position).Magnitude < 1e-3 and color == piece.color and clear == 0, `{kind} starts as it was`)
	local last, _, _, gone = Motion.melt(piece, 1)
	check(gone >= 0.99 or last.Magnitude < 1e-3, `{kind} is gone at the end`)
end
local _, puddle = Motion.melt({ size = roblox.Vector3.new(4, 1, 2), at = roblox.CFrame.new(0, 5, 0), color = roblox.Color3.new(1, 1, 1), material = "Snow", kind = "snow" }, 0.8)
check(puddle.Y < 5, "snow sinks to what it lies on")

-- in the game --------------------------------------------------------------------------------------------------
local game = Arcade.start()
game.enter()
local Settings = Mock.require(Arcade.client:FindFirstChild("Settings"))
Settings.set("particles", 1) -- off, as the suites have it, leaves out the small pieces
local session = Mock.require(Arcade.server.Sessions).all[game.player]
local plot, saved = session.plot.model, session.data
local origin = session.plot.origin
local back = origin:Inverse()
local function stand()
	Mock.workspace.CurrentCamera.CFrame = origin * roblox.CFrame.new(0, 14, 30)
end

-- the snow by every button leaves it free
local function buttonsClear(folder: any)
	for _, part in folder:GetChildren() do
		local at = back * part.CFrame
		if part.Material.Name == "Snow" and at.Y - part.Size.Y / 2 < 3.1 and at.UpVector.Y > 0.99 then
			for _, build in Builds.List do
				local gx, gz = math.max(math.abs(at.X - build.at[1]) - part.Size.X / 2, 0), math.max(math.abs(at.Z - build.at[2]) - part.Size.Z / 2, 0)
				for _, half in { { 2.85, 1.85 }, { 2.55, 2.35 }, { 2.35, 2.55 }, { 1.85, 2.85 } } do -- the four boxes of a button's edge
					check(gx >= half[1] or gz >= half[2], `snow over the {build.id} button`)
				end
			end
		end
	end
end
-- A new player's room: every piece of winter lies on, hangs from or stands by something that is there.
do
	table.clear(saved.built)
	saved.built.pad, saved.built.sell = true, true
	session.dirty = true
	Mock.require(Arcade.server.Room).refresh(session)
	Mock.step(10)
	stand()
	Mock.step(3)
	local folder = Mock.workspace.ArcadeLooks:FindFirstChild(plot.Name)
	local there = {}
	for _, d in plot:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 and (d.LocalTransparencyModifier or 0) < 0.5 then
			table.insert(there, d)
		end
	end
	for _, d in folder:GetChildren() do
		table.insert(there, d)
	end
	local loose = 0
	for _, part in folder:GetChildren() do
		local held = false
		local p, r = part.Position, part.Size.Magnitude / 2
		for _, other in there do
			if other ~= part then
				-- the nearest point of the other box to this piece's middle
				local at, half = other.CFrame:PointToObjectSpace(p), other.Size / 2
				local near = roblox.Vector3.new(math.clamp(at.X, -half.X, half.X), math.clamp(at.Y, -half.Y, half.Y), math.clamp(at.Z, -half.Z, half.Z))
				if (near - at).Magnitude < r + 0.1 and (other.Parent ~= folder or other.Material.Name ~= "Snow" or part.Material.Name ~= "Snow" or other.Position.Y < p.Y - 0.05) then
					held = true
					break
				end
			end
		end
		if not held then
			loose += 1
			local at = back * p
			print(string.format("  %s in the air at %.1f %.1f %.1f", part.Material.Name, at.X, at.Y, at.Z))
		end
	end
	print("winter pieces in a new player's room", #folder:GetChildren())
	check(loose == 0, `{loose} pieces hang on something that is not built yet`)
	buttonsClear(folder)
	local function new(id)
		return id == "pad" or id == "sell"
	end
	local lies, spots = 0, 0
	for x = -47, 47 do
		for z = -47, 47 do
			spots += 1
			lies += if Snow.ground(x, z, new) > 0.2 then 1 else 0
		end
	end
	print("snow on", math.round(lies / spots * 100), "% of a new player's floor")
	check(lies / spots > 0.15 and lies / spots < 0.35, "banks by the walls and loose patches; most of the floor shows")
	check(Snow.ground(-45, 4, new) > 0 and Snow.ground(-45, 4, all) == 0, "snow lies by the wall until the machine is built")
end
for _, build in Builds.List do
	saved.built[build.id] = true
end
session.dirty = true
local Room = Mock.require(Arcade.server.Room)
Room.refresh(session)
Mock.step(20) -- the shows of everything being built
stand()
Mock.step(3)
local folder = Mock.workspace.ArcadeLooks:FindFirstChild(plot.Name)
local function count(): (number, { [string]: number })
	local by = {}
	for _, part in folder:GetChildren() do
		by[part.Material.Name] = (by[part.Material.Name] or 0) + 1
	end
	return #folder:GetChildren(), by
end
local total, by = count()
print("winter pieces in a room", total, "of them snow", by.Snow)
check(total > 900 and total <= 1850, "about as many pieces as a Cosmic room at most")
check(plot.Shell:FindFirstChild("Floor").Color:ToHex() == "57539a", "a cold floor")

-- what must stay bare: the way in, the pad, every button
local tall = 0
for _, part in folder:GetChildren() do
	local at = back * part.CFrame
	local x, y, z = at.X, at.Y - part.Size.Y / 2, at.Z
	if part.Material.Name == "Snow" and y < 3.1 and at.UpVector.Y > 0.99 then
		tall = math.max(tall, at.Y + part.Size.Y / 2)
		local w, d = part.Size.X / 2, part.Size.Z / 2
		check(not (x + w > -7.9 and x - w < 7.9 and z + d > 18), `snow on the way in at {x}, {z}`)
		check(not (math.abs(x) - w < 13.9 and math.abs(z) - d < 13.9), `snow on the smash pad at {x}, {z}`)
		for _, build in Builds.List do
			local bx, bz = build.at[1], build.at[2]
			local gx, gz = math.max(math.abs(x - bx) - w, 0), math.max(math.abs(z - bz) - d, 0)
			for _, half in { { 2.85, 1.85 }, { 2.55, 2.35 }, { 2.35, 2.55 }, { 1.85, 2.85 } } do -- the four boxes of a button's edge
					check(gx >= half[1] or gz >= half[2], `snow over the {build.id} button`)
				end
		end
	end
	check(math.abs(x) < 48 and math.abs(z) < 48, `a piece goes through a wall at {at.Position}`)
	check(not part.CanCollide and not part.CanQuery, "nothing is solid")
end
check(tall > 2.8, `drifts {tall} studs deep along the walls`)

-- how much of the open floor is snowy
local snowy, open = 0, 0
for x = -47, 47, 2 do
	for z = -47, 47, 2 do
		open += 1
		snowy += if Snow.ground(x, z, all) > 0.2 then 1 else 0
	end
end
print("snow on", math.round(snowy / open * 100), "% of the whole floor")
check(snowy / open > 0.05 and snowy / open < 0.3, "some snow; most of the floor shows")

-- nothing flickers, with the room and with itself
do
	local parts, ours = {}, {}
	for _, d in plot:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 and d.Parent.Name ~= "Body" and d.Parent.Name ~= "VoxelGlow" then
			table.insert(parts, d)
		end
	end
	for _, d in folder:GetChildren() do
		table.insert(parts, d)
		ours[d] = true
	end
	local found = 0
	for _, spot in Flush.find(parts, 0, ours) do
		local p, q = spot.a.box.part, spot.b.box.part
		found += 1
		if process.args[1] == "all" then
			local at = back * spot.at
			print(string.format("  %s %s on %s %s: %.2f at %.1f %.1f %.1f", p.Name, p.Material and p.Material.Name or "?", q.Name, q.Material and q.Material.Name or "?", spot.area, at.X, at.Y, at.Z))
		end
	end
	check(found == 0, `{found} faces flicker`)
end

-- every machine at every rarity and stage: snow lies on it, nothing sticks through and it keeps under the ceiling
do
	local World, V = Mock.require(Arcade.server.World), roblox.Vector3
	local pipes = Looks.whole(plot.Conveyor, back)
	local function box(source: any): (any, any)
		local r, s = source.at, source.size
		local x, y, z = r.XVector * s.X, r.YVector * s.Y, r.ZVector * s.Z
		local half = V.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y), math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)) / 2
		return r.Position - half, r.Position + half
	end
	local was = {}
	for name, kind in { ClawMachine = { "ClawMachines", World.skinClaw }, DropMachine = { "DropMachines", World.skinDrop }, CannonMachine = { "CannonMachines", World.skinCannon } } :: any do
		was[name] = { plot[name]:GetAttribute("Rarity"), plot[name]:GetAttribute("Stage"), kind[2] }
		local least, most, looks = math.huge, 0, 0
		for _, rarity in Mock.require(Arcade.shared.Models:FindFirstChild(kind[1])).Order or load("Rarity").Order do
			for stage = 1, 3 do
				kind[2](session.plot, rarity, stage)
				looks += 1
				local solid = {}
				for _, group in { Looks.whole(plot[name], back), pipes } do
					for _, source in group do
						local a, b = box(source)
						table.insert(solid, { a, b, source.name })
					end
				end
				local pen = Mock.require(Arcade.shared.ArcadePieces.Kit).pen(1)
				Snow.tops(pen, Looks.whole(plot[name], back), pipes, 10)
				local area = 0
				for _, piece in pen.out do
					local low, high = piece.at.Position - piece.size / 2, piece.at.Position + piece.size / 2
					check(high.Y < 23.9, `{rarity} {stage} {name}: snow in the ceiling`)
					local held = false
					for _, one in solid do
						local a, b = one[1], one[2]
						if a.X < high.X - 0.01 and b.X > low.X + 0.01 and a.Z < high.Z - 0.01 and b.Z > low.Z + 0.01 then
							held = held or b.Y > low.Y and b.Y < low.Y + 0.05
							check(not (b.Y > low.Y + 0.06 and a.Y < high.Y - 0.01), `{rarity} {stage} {name}: {one[3]} sticks through its snow`)
						end
					end
					for _, other in pen.out do -- the second layer lies on the first
						held = held or math.abs(other.at.Position.Y + other.size.Y / 2 - low.Y) < 0.02
					end
					check(held, `{rarity} {stage} {name}: snow in the air`)
					area += if piece.size.Y > 0.5 then piece.size.X * piece.size.Z else 0
				end
				least, most = math.min(least, area), math.max(most, #pen.out)
				if area < 6 then
					print("  little snow:", name, rarity, stage, area)
				end
			end
		end
		print(name, looks, "looks, at least", math.round(least), "square studs of snow, at most", most, "pieces")
		check(least > 1, `{name} has snow at every look`) -- the Mythic cannon keeps the least: clouds stand on its top
	end
	for _, one in was do
		one[3](session.plot, one[1], one[2])
	end
	Mock.step(1)
end

-- the way in, with the hall round it
do
	local WinterEntrance = Mock.require(Arcade.server.WinterEntrance)
	for seed = 1, 6 do
		local n = #WinterEntrance.pieces(seed)
		check(n <= 200, `{n} pieces on an entrance`)
		for _, piece in WinterEntrance.pieces(seed) do
			local at = piece.at.Position
			check(math.abs(at.X) - piece.size.X / 2 > 7 or at.Y - piece.size.Y / 2 > 12, "nothing in the doorway")
		end
	end
	local front = plot:FindFirstChild("Front")
	local ours, parts = {}, {}
	for _, d in front.Winter:GetChildren() do
		ours[d] = true
	end
	print("on an entrance", #front.Winter:GetChildren())
	for _, root in { front, Mock.workspace.Factories.Hall } do
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and (d.Transparency or 0) < 0.98 and (d.Position - front.Winter:GetChildren()[1].Position).Magnitude < 45 + d.Size.Magnitude / 2 then
				table.insert(parts, d)
			end
		end
	end
	local found = Flush.find(parts, 0, ours)
	for i, spot in found do
		if i <= 20 then
			local p, q, at = spot.a.box.part, spot.b.box.part, back * spot.at
			print(string.format("  %s on %s: %.2f at %.1f %.1f %.1f", p.Name, q.Name, spot.area, at.X, at.Y, at.Z))
		end
	end
	check(#found == 0, `{#found} faces flicker at the entrance`)
end

-- the snow on the claw machine hides with its roof
do
	local function hidden(): number
		local n = 0
		for _, part in folder:GetChildren() do
			n += if (part.LocalTransparencyModifier or 0) > 0.5 then 1 else 0
		end
		return n
	end
	check(hidden() == 0, "the machines' snow shows")
	for _, part in plot.ClawMachine.Top:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
		end
	end
	Mock.step(0.5)
	check(hidden() > 0, "and hides with the roof while you play")
	for _, part in plot.ClawMachine.Top:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 0
		end
	end
	Mock.step(0.5)
	check(hidden() == 0, "and is back after")
end

-- an upgrade melts that part's winter and no other's
local function near(low: number, high: number, edge: boolean): number
	local n = 0
	for _, part in folder:GetChildren() do
		local at = back * part.CFrame
		if part.Material.Name == "Snow" and at.Y > low and at.Y < high and (math.max(math.abs(at.X), math.abs(at.Z)) > 37) == edge and math.max(math.abs(at.X), math.abs(at.Z)) > 19.5 then
			n += 1
		end
	end
	return n
end
local inside, band = near(0.1, 0.9, false), near(0.1, 0.9, true)
check(inside > 30 and band > 8, `{inside} slabs of snow on the floor, {band} by the walls`)
saved.coins = 1e6
game.toServer:FireServer("upgradeArcade", "floor")
Mock.step(0.3)
stand()
Mock.step(5)
check(Stages.of(saved, "floor") == 2, "bought")
check(near(0.1, 0.9, false) < inside / 4 and near(0.1, 0.9, true) >= band, `the floor's snow is gone ({near(0.1, 0.9, false)} of {inside}), the drifts are not ({near(0.1, 0.9, true)} of {band})`)
check(plot.Shell:FindFirstChild("Floor").Color:ToHex() ~= "57539a", "and the floor is Neon")
for _, part in Stages.List do
	saved.arcade[part.id] = 2
end
session.dirty = true
Room.refresh(session)
Mock.step(8)
local _, left = count()
check(not left.Snow, `{left.Snow} pieces of snow in a Neon Arcade`)
check(#Mock.errors == 0, tostring(Mock.errors[1]))

-- the imported meshes stand for whole bunches
for _, id in Kit.meshes() do
	Kit.imported[id] = true
end
local n = 0
for _, part in Stages.List do
	n += #Looks.pieces(part.id, 1, none, all)
end
print("without what hangs on the room's own parts, with the meshes", n)
Arcade.done("winter Arcade")
