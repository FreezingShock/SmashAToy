-- lune run tests/winter_clip     No snow on a floor reaches into anything that stands or lies there: buttons, rugs,
-- arrows, pads, stands, machines, benches, belts, in the hall and in an Arcade as it is built. `all` looks after every
-- build and at every look (five minutes), and lists every spot.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check
local V = roblox.Vector3
local all = process.args[1] == "all"

Mock.require(Arcade.shared:FindFirstChild("Winter")).enabled = true
local Builds = Mock.require(Arcade.shared:FindFirstChild("Builds"))
local game = Arcade.start()
game.enter()
Mock.require(Arcade.client:FindFirstChild("Settings")).set("particles", 1)

local GIVE = 0.02 -- studs: closer than this they touch, they don't clip

-- how deep two boxes reach into each other, 0 when they don't (the separating axis test)
local function depth(a: any, b: any): number
	local fa, fb, sa, sb = a.CFrame, b.CFrame, a.Size / 2, b.Size / 2
	local apart = fb.Position - fa.Position
	local ax, bx = { fa.RightVector, fa.UpVector, fa.LookVector }, { fb.RightVector, fb.UpVector, fb.LookVector }
	local ha, hb = { sa.X, sa.Y, sa.Z }, { sb.X, sb.Y, sb.Z }
	local least = math.huge
	local function try(axis: any): boolean
		if axis.Magnitude < 1e-3 then
			return true
		end
		axis = axis.Unit
		local reach = 0
		for i = 1, 3 do
			reach += ha[i] * math.abs(ax[i]:Dot(axis)) + hb[i] * math.abs(bx[i]:Dot(axis))
		end
		least = math.min(least, reach - math.abs(apart:Dot(axis)))
		return least > 0
	end
	for i = 1, 3 do
		if not try(ax[i]) or not try(bx[i]) then
			return 0
		end
	end
	for i = 1, 3 do
		for j = 1, 3 do
			if not try(ax[i]:Cross(bx[j])) then
				return 0
			end
		end
	end
	return least
end

-- the building itself: snow lies on its floor and banks up against its walls and pillars
local BUILDING = { "^Floor", "^Concourse", "^Border", "^Wall", "^Brick", "^Pilaster", "^Column", "^Skirt", "^Corner", "^Base", "^Rail", "^SideWall", "^BackWall", "^FrontWall", "^Jamb", "^Inlay", "^BrassLine", "^Mosaic", "^ToeGlow", "^EntryPillar", "^EntryDoors", "^PillarGlow" }

local function clips(what: string, snow: { any }, others: { any }, from: any)
	local back = from:Inverse()
	local CELL, squares = 8, {}
	for _, part in others do
		local at, reach = part.Position, part.Size.Magnitude / 2
		if at.Y - reach > 6 then
			continue
		end
		for x = math.floor((at.X - reach) / CELL), math.floor((at.X + reach) / CELL) do
			for z = math.floor((at.Z - reach) / CELL), math.floor((at.Z + reach) / CELL) do
				local key = x * 10000 + z
				squares[key] = squares[key] or {}
				table.insert(squares[key], part)
			end
		end
	end
	local found, spots = {}, 0
	for _, piece in snow do
		local at, half = piece.Position, piece.Size / 2
		local seen = {}
		for x = math.floor((at.X - half.X - 1) / CELL), math.floor((at.X + half.X + 1) / CELL) do
			for z = math.floor((at.Z - half.Z - 1) / CELL), math.floor((at.Z + half.Z + 1) / CELL) do
				for _, part in squares[x * 10000 + z] or {} do
					if not seen[part] then
						seen[part] = true
						local deep = depth(piece, part)
						if deep > GIVE then
							local name = part.Parent.Name .. "." .. part.Name
							spots += 1
							found[name] = found[name] or { n = 0, deep = 0, at = back * part.Position }
							found[name].n += 1
							if deep > found[name].deep then
								found[name].deep, found[name].at = deep, back * part.Position
							end
						end
					end
				end
			end
		end
	end
	local names = {}
	for name in found do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return found[a].n > found[b].n
	end)
	for i, name in names do
		if all or i <= 12 then
			local f = found[name]
			print(string.format("  %s: snow in %s, %d times, %.2f deep at %.1f, %.1f, %.1f", what, name, f.n, f.deep, f.at.X, f.at.Y, f.at.Z))
		end
	end
	return spots
end

-- the floor's own snow comes in whole cells; what lies at the foot of a cane or on a machine does not
local CELL = 1.6445
local function whole(size: number): boolean
	return math.abs(size / CELL - math.round(size / CELL)) < 1e-3
end
local function building(part: any): boolean
	for _, pattern in BUILDING do
		if string.find(part.Name, pattern) then
			return true
		end
	end
	return false
end
local function seenParts(root: any, skip: any?): { any }
	local out = {}
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and not part:IsA("Terrain") and (part.Transparency or 0) < 0.95 and (part.LocalTransparencyModifier or 0) < 0.95
			and not building(part) and not (skip and part:IsDescendantOf(skip)) then
			table.insert(out, part)
		end
	end
	return out
end

local bad = 0
do
	local floor = Mock.workspace.Factories.Hall.Winter.floor
	bad += clips("hall", floor:GetChildren(), seenParts(Mock.workspace, floor), roblox.CFrame.new())
end

local session = Mock.require(Arcade.server.Sessions).all[game.player]
local plot, saved = session.plot.model, session.data
local back = session.plot.origin:Inverse()
local function room(what: string)
	session.dirty = true
	Mock.require(Arcade.server.Room).refresh(session)
	Mock.step(20)
	Mock.workspace.CurrentCamera.CFrame = session.plot.origin * roblox.CFrame.new(0, 14, 30)
	Mock.step(3)
	local folder = Mock.workspace.ArcadeLooks:FindFirstChild(plot.Name)
	local snow, others = {}, seenParts(Mock.workspace, folder)
	for _, part in folder:GetChildren() do
		local at = back * part.CFrame
		if part.Material.Name == "Snow" and at.UpVector.Y > 0.99 and at.Y - part.Size.Y / 2 < 3.7 and whole(part.Size.X) and whole(part.Size.Z) then
			table.insert(snow, part)
		elseif part.Material.Name ~= "Snow" and part.Size.Y > 0.06 then -- light painted on the floor may shine under it
			table.insert(others, part)
		end
	end
	check(#snow > 20, `{what}: there is snow`)
	bad += clips(what, snow, others, session.plot.origin)
end
table.clear(saved.built)
saved.built.pad, saved.built.sell = true, true
room("a new Arcade")
local step = if all then 1 else 8
for i, build in Builds.List do
	saved.built[build.id] = true
	if i % step == 0 or i == #Builds.List then
		room(`an Arcade up to its {build.id}`)
	end
end
-- every look of all the rest, while the floor and the walls keep their snow
local Stages = Mock.require(Arcade.shared:FindFirstChild("ArcadeStages"))
for stage = if all then 2 else 4, if all then Stages.Top else 4 do
	for _, part in Stages.List do
		if part.id ~= "floor" and part.id ~= "walls" then
			saved.arcade[part.id] = stage
		end
	end
	room(`an Arcade with everything at stage {stage}`)
end
check(bad == 0, `snow reaches into {bad} things on the floor`)
Arcade.done("winter clip")
