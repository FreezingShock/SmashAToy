-- lune run tests/winter_kit     Winter's shapes: the same every time, nothing flickers, few parts, and the
-- switch is off until the season's build is whole.
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local V, CF = roblox.Vector3, roblox.CFrame

local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local server, _, shared = Mock.loadProject(".")
local Kit = Mock.require(shared:FindFirstChild("WinterKit"))
local Flush = Mock.require(shared:FindFirstChild("Flush"))
local Shell = Mock.require(server:FindFirstChild("WinterShell"))

local DRAW = {
	cap = function(out, seed)
		Kit.snowCap(out, CF.new(0, 5, 0), 12, 4, { seed = seed })
	end,
	thin = function(out, seed)
		Kit.snowCap(out, CF.new(0, 5, 0), 30, 0.6, { seed = seed, thick = 0.3 })
	end,
	drift = function(out, seed)
		Kit.drift(out, CF.new(), 20, 3, { seed = seed })
	end,
	icicles = function(out, seed)
		Kit.icicles(out, V.new(0, 20, 0), V.new(30, 20, 0), { seed = seed, roof = true })
	end,
	lights = function(out, seed)
		Kit.lights(out, V.new(0, 20, 0), V.new(30, 18, 9), 3, { seed = seed })
	end,
	lantern = function(out, seed)
		Kit.lantern(out, CF.new(0, 16, 0), { seed = seed, hang = 4 })
	end,
}
local MOST = { cap = 48, thin = 60, drift = 90, icicles = 120, lights = 45, lantern = 40 }

local function text(list): string
	local lines = {}
	for _, p in list do
		table.insert(lines, `{p.size} {p.at} {p.color} {p.kind}`)
	end
	return table.concat(lines, "\n")
end

for name, draw in DRAW do
	for seed = 1, 12 do
		local one, two = {}, {}
		draw(one, seed)
		draw(two, seed)
		check(text(one) == text(two), `{name}: the same seed gives the same shape`)
		check(#one > 0 and #one <= MOST[name], `{name}: {#one} pieces, at most {MOST[name]}`)
		for _, p in one do
			check(math.min(p.size.X, p.size.Y, p.size.Z) >= 0.05, `{name}: no piece too thin for Roblox`)
		end
		local folder = Mock.Instance.new("Folder")
		Shell.place(folder, one)
		local spots = Flush.find(folder:GetChildren())
		check(#spots == 0, `{name} seed {seed}: {#spots} faces in one plane, first {if spots[1] then `{spots[1].at} {spots[1].a.box.part.Name}` else ""}`)
		for _, part in folder:GetChildren() do
			check(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch and not part.CastShadow, `{name}: only scenery`)
			check(name ~= "icicles" or part:HasTag("Roof"), "overhead pieces hide with the roof")
		end
	end
end

-- no icicle hangs from a bare edge: each touches the underside of a lip of snow
for seed = 1, 12 do
	local out = {}
	DRAW.icicles(out, seed)
	for _, p in out do
		if p.kind == "ice" and p.at.Position.Y + p.size.Y / 2 > 19.99 then
			local held = false
			for _, q in out do
				held = held or (q.kind == "snow" and math.abs(q.at.Position.X - p.at.Position.X) < q.size.Z / 2 and q.at.Position.Y - q.size.Y / 2 < 20)
			end
			check(held, `seed {seed}: an icicle without snow over it`)
		end
	end
end

-- the snow keeps every cell it was asked for, once
local filled = 0
for _, r in Kit.cover(9, 7, function(x, z)
	return (x * z) % 4 ~= 0
end) do
	filled += (r[3] - r[1] + 1) * (r[4] - r[2] + 1)
end
local wanted = 0
for x = 1, 9 do
	for z = 1, 7 do
		wanted += if (x * z) % 4 ~= 0 then 1 else 0
	end
end
check(filled == wanted, "the slabs cover the cells exactly")

-- once the meshes are imported, one part stands for a whole bunch or flake, over the same stretch
local assets = Mock.Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = Mock.game:GetService("ReplicatedStorage")
for _, id in Kit.meshes() do
	local model, mesh = Mock.Instance.new("Model"), Mock.Instance.new("MeshPart")
	model.Name = id
	mesh.Parent = model
	model.Parent = assets
	Kit.imported[id] = true
end
for seed = 1, 12 do
	local ice, flake = {}, {}
	DRAW.icicles(ice, seed)
	DRAW.lantern(flake, seed)
	check(#ice >= 8 and #ice <= 18, `{#ice / 2} bunches of icicles on 30 studs, each with its snow`)
	for _, p in ice do
		check(p.at.Position.X - p.size.X / 2 > -0.1 and p.at.Position.X + p.size.X / 2 < 30.1, "a bunch stays on its edge")
		check(p.at.Position.Y + p.size.Y / 2 < 20.4 and p.size.Y < 2.6, "a bunch hangs from its edge")
	end
	check(#flake == 4, `{#flake} parts in a flake: the mesh, its heart, cord and snow`)
	local folder = Mock.Instance.new("Folder")
	Shell.place(folder, ice)
	check(folder:GetChildren()[1].ClassName == "MeshPart", "the imported mesh is used")
end
