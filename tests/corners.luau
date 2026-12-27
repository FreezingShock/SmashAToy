-- Where two straight pieces of one look meet at a right angle (neon, beams, trims, brick), they
-- have to make one clean corner: one runs to the other's outer edge and the other stops at its
-- inner edge. No gap, no notch, nothing poking past and nothing doubled. A corner that is buried
-- in something solid, such as a column, doesn't count. `lune run tests/corners all` lists them.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local listAll = process.args[1] == "all"
local EXACT = 0.06 -- how true a corner has to be (Flush moves faces by up to 0.035)
local REACH = 0.6 -- ends nearer than this (past half the other's width) were meant to meet

-- pieces that stand close without being a corner
local APART: { [string]: string } = {
	["SignBoard|SignPost"] = "a board held by posts set in from its ends",
	["CartPost|CartSignBoard"] = "the same, on Rusty's cart",
	["NameTagBoard|NameTagBoard"] = "two shop stands' own tags, which don't touch",
	["Moon|Moon"] = "pixel scenery on the claw machines, stepped on purpose",
	["Hills|Hills"] = "pixel scenery",
	["Heaven|Heaven"] = "pixel scenery",
	["Part|Part"] = "the voxels of a toy",
	["Ceiling|RightColumn"] = "inside the unused vending machines",
}

local function axisName(v: any): (number, number)
	for i, c in { v.X, v.Y, v.Z } do
		if math.abs(c) > 0.999 then
			return i, math.sign(c)
		end
	end
	return 0, 0
end

-- anchored blocks square to the world, as lo/hi on each axis
local function boxesUnder(root: any): ({ any }, { any })
	local bars, solid = {}, {}
	for _, part in root:GetDescendants() do
		if not part:IsA("BasePart") or not part.Anchored or part.Transparency >= 0.5 or not part.Color then
			continue
		end
		if part.Shape and part.Shape.Name ~= "Block" then
			continue
		end
		local cf, size = part.CFrame, part.Size
		local ext = { 0, 0, 0 }
		local square = true
		for i, v in { cf.RightVector, cf.UpVector, cf.LookVector } do
			local axis = axisName(v)
			if axis == 0 then
				square = false
				break
			end
			ext[axis] = ({ size.X, size.Y, size.Z })[i]
		end
		if not square then
			continue
		end
		local p = { cf.Position.X, cf.Position.Y, cf.Position.Z }
		local box = {
			part = part,
			lo = { p[1] - ext[1] / 2, p[2] - ext[2] / 2, p[3] - ext[3] / 2 },
			hi = { p[1] + ext[1] / 2, p[2] + ext[2] / 2, p[3] + ext[3] / 2 },
			look = `{part.Color.R},{part.Color.G},{part.Color.B},{if part.Material then part.Material.Name else ""}`,
		}
		table.insert(solid, box)
		table.insert(bars, box)
	end
	return bars, solid
end

-- is this box a strip running along `axis` whose width is measured on `across`?
local function runs(box: any, axis: number, across: number): boolean
	local long, wide = box.hi[axis] - box.lo[axis], box.hi[across] - box.lo[across]
	return wide <= 2.5 and long >= 3 and long >= wide * 3
end

local function corners(root: any): { string }
	local bars, solid = boxesUnder(root)
	local groups: { [string]: { any } } = {}
	for _, box in bars do
		for up = 1, 3 do
			-- pieces that lie in one layer: same look, same place and thickness across it
			local key = `{up}|{box.look}|{math.round(box.lo[up] * 20)}|{math.round(box.hi[up] * 20)}`
			groups[key] = groups[key] or {}
			table.insert(groups[key], { box = box, up = up })
		end
	end
	local function buried(point: { number }, own: any, other: any): boolean
		for _, box in solid do
			if box ~= own and box ~= other and box.look ~= own.look
				and point[1] > box.lo[1] and point[1] < box.hi[1]
				and point[2] > box.lo[2] and point[2] < box.hi[2]
				and point[3] > box.lo[3] and point[3] < box.hi[3] then
				return true
			end
		end
		return false
	end
	local found = {}
	for _, list in groups do
		if #list < 2 then
			continue
		end
		local up = list[1].up
		local u, v = up % 3 + 1, (up + 1) % 3 + 1
		local along, across = {}, {}
		for _, entry in list do
			if runs(entry.box, u, v) then
				table.insert(along, entry.box)
			elseif runs(entry.box, v, u) then
				table.insert(across, entry.box)
			end
		end
		for _, a in along do
			for _, b in across do
				-- which end of each is at the corner
				local au = (b.lo[u] + b.hi[u]) / 2
				local bv = (a.lo[v] + a.hi[v]) / 2
				local sa = if math.abs(a.hi[u] - au) < math.abs(a.lo[u] - au) then 1 else -1
				local sb = if math.abs(b.hi[v] - bv) < math.abs(b.lo[v] - bv) then 1 else -1
				local aEnd = if sa > 0 then a.hi[u] else a.lo[u]
				local bEnd = if sb > 0 then b.hi[v] else b.lo[v]
				if math.abs(aEnd - au) > (b.hi[u] - b.lo[u]) / 2 + REACH or math.abs(bEnd - bv) > (a.hi[v] - a.lo[v]) / 2 + REACH then
					continue
				end
				-- how far each goes past the other's outer and inner edges
				local aOuter = (aEnd - (if sa > 0 then b.hi[u] else b.lo[u])) * sa
				local aInner = (aEnd - (if sa > 0 then b.lo[u] else b.hi[u])) * sa
				local bOuter = (bEnd - (if sb > 0 then a.hi[v] else a.lo[v])) * sb
				local bInner = (bEnd - (if sb > 0 then a.lo[v] else a.hi[v])) * sb
				local clean = (math.abs(aOuter) < EXACT and math.abs(bInner) < EXACT)
					or (math.abs(bOuter) < EXACT and math.abs(aInner) < EXACT)
				local snow = a.part.Material == roblox.Enum.Material.Snow and b.part.Material == roblox.Enum.Material.Snow -- its steps are uneven on purpose
				if clean or snow or APART[`{a.part.Name}|{b.part.Name}`] or APART[`{b.part.Name}|{a.part.Name}`] then
					continue
				end
				local point = { 0, 0, 0 }
				point[u], point[v] = au, bv
				point[up] = (a.lo[up] + a.hi[up]) / 2
				if buried(point, a, b) then
					continue
				end
				table.insert(found, string.format("%s.%s and %s.%s at %.1f, %.1f, %.1f (past outer %.2f / %.2f)",
					a.part.Parent.Name, a.part.Name, b.part.Parent.Name, b.part.Name, point[1], point[2], point[3], aOuter, bOuter))
			end
		end
	end
	-- a pair is met once for each axis it could be layered on
	local seen, unique = {}, {}
	for _, line in found do
		if not seen[line] then
			seen[line] = true
			table.insert(unique, line)
		end
	end
	table.sort(unique)
	return unique
end

local failures = {}
local function report(where: string, found: { string })
	if #found == 0 then
		return
	end
	table.insert(failures, `{where}: {#found}`)
	for i, line in found do
		if not listAll and i > 8 then
			break
		end
		print(`  {where}: {line}`)
	end
end

local game = Arcade.start()
game.enter()
report("arcade", corners(Mock.workspace))

local ModelLoader = Mock.run(Arcade.server:FindFirstChild("ModelLoader"))
local Catalog = Mock.run(Arcade.shared:FindFirstChild("Models"):FindFirstChild("Catalog"))
for _, entry in Catalog.List do
	local holder = Mock.Instance.new("Folder")
	ModelLoader.spawn(holder, entry.id, CF.new())
	report(entry.id, corners(holder))
end

-- the hall's long rails run unbroken from end to end, but for the Arcades' own fronts
do
	local Layout = Arcade.load("MapLayout")
	local face = Layout.hall.concourseHalfWidth - Layout.wall.thickness
	for _, s in { -1, 1 } do
		local runs = {}
		for _, part in Mock.workspace.Factories.Hall:GetChildren() do
			if part.Name == "TopRail" and math.abs(part.Position.Z - s * face) < 1 then
				table.insert(runs, { part.Position.X - part.Size.X / 2, part.Position.X + part.Size.X / 2 })
			end
		end
		for _, room in Layout.rooms do
			if (room.z < 0) == (s < 0) then
				table.insert(runs, { room.x - 20.9, room.x + 20.9 })
			end
		end
		table.sort(runs, function(a, b)
			return a[1] < b[1]
		end)
		local reached = -Layout.hall.maxX
		for _, run in runs do
			Arcade.check(run[1] - reached < EXACT, `the hall's rail has a gap from {reached} to {run[1]}`)
			reached = math.max(reached, run[2])
		end
		Arcade.check(Layout.hall.maxX - reached < EXACT, "the hall's rail reaches the end wall")
	end
end

Arcade.check(#failures == 0, "corners that don't join: " .. table.concat(failures, ", "))
Arcade.done("corner")
