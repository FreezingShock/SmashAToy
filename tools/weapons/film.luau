-- lune run tools/weapons/film <out.json> <tool id> [fps=30] [toy=burger_frog] [far=15] [calm] [phone]
-- Draws one shot frame by frame from the code the game plays (shared/Shots), with the toy before and
-- after the break. tools/weapons/render.mjs turns it into a video or pictures.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local args: { [string]: string } = {}
for i = 3, #process.args do
	local key, value = string.match(process.args[i], "^(%w+)=(.+)$")
	args[key or process.args[i]] = value or "yes"
end
local file, id = process.args[1], process.args[2]
local fps = tonumber(args.fps or "30") :: number
local BEFORE, AFTER = 0.35, 0.5 -- seconds of stillness round the shot

local _, _, shared = Mock.loadProject(".")
local function load(name: string, folder: any?)
	return Mock.require((folder or shared):FindFirstChild(name))
end
local shots, models = shared:FindFirstChild("Shots"), shared:FindFirstChild("Models")
local Kit, List = load("Kit", shots), load("List", shots)
local Config, Cuts, Effects, Tools = load("Config"), load("Cuts"), load("Effects"), load("Tools")
local VoxelGrid, ToyStyle = load("VoxelGrid"), load("ToyStyle")
local Parts = load(id, models:FindFirstChild("Tools"))
local V, CF = roblox.Vector3, roblox.CFrame

local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local function put(out: { any }, look: string, cf: any, size: any, color: any, transparency: number?)
	local c = { cf:GetComponents() }
	local row: { any } = { look }
	for i = 1, 12 do
		row[i + 1] = round(c[i])
	end
	for _, n in { size.X, size.Y, size.Z, color.R, color.G, color.B, transparency or 0 } do
		assert(n == n, id .. " drew a piece at no number")
		table.insert(row, round(n))
	end
	table.insert(out, row)
end

local toy = load(args.toy or "burger_frog", shared:FindFirstChild("Toys"))
local scale = Config.VoxelSize
local grid = VoxelGrid.new(toy)
local half = V.new(grid.gx, grid.gy, grid.gz) * scale / 2
local function place(x: number, y: number, z: number): any
	return V.new((x - grid.gx / 2) * scale, y * scale, (z - grid.gz / 2) * scale)
end
local function toyParts(): { any }
	local out = {}
	for _, box in VoxelGrid.shell(grid, toy.palette) do
		put(out, "Plastic", CF.new(place(box.x + box.w / 2, box.y + box.h / 2, box.z + box.d / 2)), V.new(box.w, box.h, box.d) * scale, ToyStyle.of(toy, box, nil).color)
	end
	return out
end

local tool = Tools.get(id)
local far = tonumber(args.far or "15") :: number
-- the shooter stands in front of the toy, which faces -Z
local feet = V.new(0, 0, -half.Z - far)
local held = CF.new(feet + V.new(1.5, 3.4, 1.7)) * CF.Angles(0, math.pi, 0)
local Attack = shared:FindFirstChild("Attacks") and shared:FindFirstChild("Attacks"):FindFirstChild(id)
local muzzle = if Attack then Mock.require(Attack).points.muzzle else { 0, 1, -2.7 }
local from = held * V.new(muzzle[1], muzzle[2], muzzle[3])
local aimY = grid.gy * 0.55
local to = place(grid.gx / 2, aimY, 0)
local before = toyParts()

local bits = {}
for key, v in grid.cells do
	if v.x > 0 and grid.cells[grid:key(v.x - 1, v.y, v.z)] and v.z > 0 and grid.cells[grid:key(v.x, v.y, v.z - 1)] then
		continue -- only blocks that show from the front or the left
	end
	table.insert(bits, { at = place(v.x + 0.5, v.y + 0.5, v.z + 0.5), color = ToyStyle.of(toy, { x = v.x, y = v.y, z = v.z, w = 1, h = 1, d = 1, p = v.p }, nil).color, key = key })
end
table.sort(bits, function(a, b)
	local x, y = (a.at - to).Magnitude, (b.at - to).Magnitude
	return if x == y then a.key < b.key else x < y
end)
local few = {}
for i = 1, 28 do
	few[i] = bits[math.max(1, math.floor((i / 28) ^ 1.5 * #bits * 0.7))]
end
local shot = {
	from = from, to = to, delay = tool.delay, center = V.new(0, half.Y, 0), half = half, floor = 0,
	bits = few, seed = 3, detail = if args.phone then 0.5 else 1, calm = args.calm ~= nil,
}

math.randomseed(2)
local gone = Cuts.pick(grid, tool.cut, { x = grid.gx / 2, y = aimY, z = 0, fromX = grid.gx / 2, fromZ = -30 },
	math.floor(grid.total * 0.3), tool.shape, math.random)
grid:remove(gone)
grid:remove(grid:floating())
local after = toyParts()

local hand = {}
Kit.model(function(_, look, cf, size, color, clear)
	put(hand, look, cf, size, color, clear)
end, "", Parts, nil, V.zero, held, 1)

local module = List[id]
local frames, most = {}, 0
for f = 0, math.floor((BEFORE + module.length(shot) + AFTER) * fps) do
	local t, out, where = f / fps - BEFORE, {}, {}
	if t >= 0 and t <= module.length(shot) then
		local seen = {}
		module.frame(shot, t, function(name, look, cf, size, color, clear)
			assert(not seen[name], `{id} draws {name} twice in one frame`)
			assert(Kit.Looks[look], `{id} uses the unknown look {look}`)
			seen[name] = true
			where[name] = { round(cf.X), round(cf.Y), round(cf.Z) }
			put(out, look, cf, size, color, clear)
		end)
	end
	most = math.max(most, #out)
	frames[f + 1] = { t = round(t), parts = out, where = where }
end
local cues = {}
for _, cue in module.cues(shot) do
	local row = table.clone(cue)
	row.position = cue.position and { cue.position.X, cue.position.Y, cue.position.Z }
	row.color = cue.color and { cue.color.R * 255, cue.color.G * 255, cue.color.B * 255 }
	table.insert(cues, row)
end
fs.writeFile(file, serde.encode("json", {
	id = id, fps = fps, delay = tool.delay, before = before, after = after, hand = hand, frames = frames, cues = cues, calm = shot.calm,
	effects = Effects.List, colors = Effects.Colors, feet = { feet.X, feet.Y, feet.Z }, tall = half.Y * 2, wide = half.X * 2,
}))
print(id, #frames, "frames, at most", most, "pieces")
