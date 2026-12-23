-- lune run tools/highlights/film <out.jsonl> <new|old|none> [seconds] [claw model] [show=all|toy|npc|machine|pile|fly|rarity|stands|traits|crowd|few]
-- `fly` is parts of every rarity bursting out, landing and flying to a player; `rarity` is a row of machines, `stands` Penny's and Rusty's counters
-- and small toys lit as they are under the claw, `traits` toys of three sizes in the colors of every trait,
-- `crowd` 220 loose Common parts and `few` nine of them.
-- A claw machine, a character, a toy being smashed and loose parts, lit by client/Highlighter ("new"), or
-- by a stand-in for Roblox's Highlight ("old"). Then: node tools/weapons/render.mjs <out.jsonl> <out.mp4>
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local out, mode, long, clawId, show = table.unpack(process.args)
show = show or "all"
local seconds, FPS = tonumber(long) or 5, 30
local V, CF = roblox.Vector3, roblox.CFrame
math.randomseed(3)
local server, client, shared = Mock.loadProject(".")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local function get(parent: any, name: string): any
	return Mock.require(parent:FindFirstChild(name))
end
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Parent = Mock.game:GetService("Players")
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
Mock.Instance.new("PlayerGui", player)

local Highlighter, Voxels, PileGlow = get(client, "Highlighter"), get(client, "Voxels"), get(client, "PileGlow")
local Looks, Config, Cast = get(shared, "TrailLooks"), get(shared, "Config"), get(shared, "Cast")
local world = Mock.Instance.new("Folder", Mock.workspace)

local machine = get(server, "ModelLoader").spawn(world, clawId or "claw_rare_2", CF.new(-13, 0, 3) * CF.Angles(0, math.pi - 0.3, 0))
local npc = Cast.build("rusty", world, CF.new(-3.5, 0, 4.5) * CF.Angles(0, 0.1, 0))
local toy = get(shared:FindFirstChild("Toys"), "burger_frog")
local toyView = get(server, "ToyView").new(world, toy, CF.new(6.5, 0, -1) * CF.Angles(0, -0.25, 0), Config.VoxelSize, true)

-- walking, simply: arms and legs swing
local joints = {}
for _, d in npc:GetDescendants() do
	if d.ClassName == "Motor6D" or d.ClassName == "Weld" then
		table.insert(joints, d)
	end
end
local order, reached = {}, { [npc:FindFirstChild("HumanoidRootPart")] = true }
repeat
	local before = #order
	for _, j in joints do
		if reached[j.Part0] and not reached[j.Part1] then
			reached[j.Part1] = true
			table.insert(order, j)
		end
	end
until #order == before
local SWING = { ["Left Shoulder"] = 1, ["Right Shoulder"] = -1, ["Left Hip"] = -1, ["Right Hip"] = 1 }
local function walk(t: number)
	for _, j in order do
		local s = SWING[j.Name]
		local turn = if s then CF.Angles(math.sin(t * 5) * 0.6 * s, 0, 0) else CF.identity
		j.Part1.CFrame = j.Part0.CFrame * j.C0 * turn * j.C1:Inverse()
	end
end

-- loose parts
local colors = { { 80, 200, 90 }, { 230, 170, 90 }, { 200, 60, 60 }, { 250, 220, 120 }, { 90, 140, 80 } }
local lines = {}
for i = 1, 26 do
	local c, core = colors[i % 5 + 1], i == 9
	local size = V.new(0.9 + math.random() * 0.6, 0.8 + math.random() * 0.4, 0.9 + math.random() * 0.6)
	table.insert(lines, { i, V.new(3 + (i % 7) * 2.1 + math.random() * 0.4, size.Y / 2, -7.5 - (i // 7) * 2.1 + math.random() * 0.4), size,
		if core then roblox.Color3.fromRGB(180, 255, 240) else roblox.Color3.fromRGB(c[1], c[2], c[3]), roblox.Enum.Material.SmoothPlastic, 0, 3, 10, core, 1, "", nil })
end
if show == "crowd" or show == "few" then
	-- what a big break leaves behind, all Common: the brightest colors, so the worst case
	table.clear(lines)
	for i = 1, if show == "few" then 9 else 220 do
		local size = V.one * (if i % 17 == 0 then 2.6 else 1.1 + math.random() * 0.5)
		local turn, far = math.random() * math.pi * 2, if show == "few" then 2 + math.random() * 4 else 3 + math.random() * 10
		table.insert(lines, { i, V.new(math.cos(turn) * far, size.Y / 2, math.sin(turn) * far - 8), size,
			roblox.Color3.fromRGB(70 + i % 4 * 45, 50, 190), roblox.Enum.Material.SmoothPlastic, 0, 3, 10, false, 1, "Common", nil })
	end
	world:ClearAllChildren()
	npc = Cast.build("rusty", world, CF.new(0, 0, -20) * CF.Angles(0, math.pi, 0))
end
-- parts of every rarity: they burst out, land, and go to the player
local Rarity = get(shared, "Rarity")
local fly = show == "fly"
local row = {}
if fly then
	table.clear(lines)
	world:ClearAllChildren()
	npc = Cast.build("rusty", world, CF.new(0, 0, 1))
	local character = Mock.Instance.new("Model", Mock.workspace)
	local root = Mock.Instance.new("Part", character)
	root.Name, root.Position, root.Transparency = "HumanoidRootPart", V.new(0, 3, 0.5), 1
	player.Character = character
	for i = 1, 42 do
		local which = (i - 1) % 7
		local size = V.new(0.8 + math.random() * 0.6, 0.7 + math.random() * 0.4, 0.8 + math.random() * 0.6)
		local to = V.new((which - 3) * 3.1 + math.random() * 1.2 - 0.6, size.Y / 2, -4 - (i - 1) // 7 * 1.6 + math.random() * 0.4)
		local c = colors[i % 5 + 1]
		local core = i == 25 -- small, among big ones, as in the game
		size = if core then V.one else size * 1.7
		to = V.new(to.X * 1.35, size.Y / 2, to.Z * 1.35)
		table.insert(lines, { i, to, size, if core then roblox.Color3.fromRGB(255, 220, 255) else roblox.Color3.fromRGB(c[1], c[2], c[3]), roblox.Enum.Material.SmoothPlastic, 0, 3, 10, core, 1, Rarity.Order[which + 1],
			{ from = CF.new(to.X * 0.4, 4 + math.random() * 3, -4), to = to, up = 26 + math.random() * 8, delay = math.random() * 0.25, turns = 1, axis = V.new(0, 0, 1), yaw = math.random() * 6 } })
	end
elseif show == "rarity" then
	table.clear(lines)
	world:ClearAllChildren()
	for i, id in { "claw_common_1", "claw_uncommon_1", "claw_rare_1", "claw_epic_1", "claw_legendary_1" } do
		local model = get(server, "ModelLoader").spawn(world, id, CF.new((3 - i) * 17, 0, 3) * CF.Angles(0, math.pi, 0))
		model:SetAttribute("Rarity", Rarity.Order[i])
		row[i] = model
	end
elseif show == "stands" then
	table.clear(lines)
	world:ClearAllChildren()
	row[1] = get(server, "SellStand").build(world, CF.new(9, 0, 6) * CF.Angles(0, math.pi, 0))
	for i = 1, 3 do
		local small = get(shared:FindFirstChild("Toys"), "burger_frog")
		local glow = get(shared, "GlowLooks").dim(roblox.Color3.fromRGB(table.unpack(Rarity.Info[Rarity.Order[i * 2 + 1]].trim)))
		local view = get(server, "ToyView").new(world, small, CF.new(-4 - i * 3, 0, -9) * CF.Angles(0, -0.25, 0), 0.16, true)
		row[i + 1] = { model = view.body, colors = glow }
	end
elseif show == "traits" then
	-- small, on the pad and colossal, each in the colors of a trait
	table.clear(lines)
	world:ClearAllChildren()
	local Traits, GlowLooks = get(shared, "Traits").List, get(shared, "GlowLooks")
	local toys = { "orrery_dragon", "stormforge_titan", "crab_fort", "geode_dragon", "solar_lion", "moon_whale" }
	for i, trait in Traits do
		local column, back = (i - 1) % 6, (i - 1) // 6
		local size = if back == 0 then 0.35 elseif i % 6 == 0 then 1 else 0.62
		local view = get(server, "ToyView").new(world, get(shared:FindFirstChild("Toys"), toys[column + 1]), CF.new((2.5 - column) * (if back == 0 then 9 else 17), 0, back * 20 - 8) * CF.Angles(0, -0.3, 0), size, true)
		row[i] = { model = view.body, colors = GlowLooks.cycle(trait.look.aura.cycle), strength = 0.6 }
	end
end
Voxels.init()
Voxels.setState({ bagVoxels = 0, capacity = 100, sellRate = 1 })
Voxels.loose({ who = 9, add = lines, grow = {}, blast = 0, at = V.zero })

local cam = if show == "toy" then { at = { 0, 9, -15 }, look = { 6.5, 4.2, -1 }, fov = 42 }
	elseif show == "npc" then { at = { -6, 5, -8 }, look = { -3.5, 2.8, 4.5 }, fov = 36 }
	elseif show == "machine" then { at = { -10, 8, -20 }, look = { -13, 5.5, 3 }, fov = 40 }
	elseif fly then { at = { 0, 11, -23 }, look = { 0, 1.6, -4 }, fov = 46 }
	elseif show == "rarity" then { at = { 0, 12, -56 }, look = { 0, 5.5, 3 }, fov = 44 }
	elseif show == "stands" then { at = { -4, 11, -27 }, look = { 3, 6, 2 }, fov = 56 }
	elseif show == "crowd" or show == "few" then { at = { 0, 13, -31 }, look = { 0, 1, -9 }, fov = 55 }
	elseif show == "traits" then { at = { 0, 22, -58 }, look = { 0, 7, 4 }, fov = 58 }
	elseif show == "pile" then { at = { 6, 8, -21 }, look = { 9, 0, -10 }, fov = 40 }
	else { at = { 0, 13, -33 }, look = { -3, 5, 0 }, fov = 52 }

local function round(n: number): number
	return math.round(n * 1000) / 1000
end
local film = {}
local worst, most = 0, 0
for frame = 0, seconds * FPS - 1 do
	local t = frame / FPS
	local swing = math.sin(t * 0.9) * 5
	local at = V.new(cam.at[1] + swing, cam.at[2], cam.at[3])
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(at, V.new(table.unpack(cam.look)))
	if #row == 0 and not fly then
		walk(t)
	end
	if #row == 0 and not fly and frame > 20 and frame % 18 == 0 then
		-- a bite out of the toy
		local keys, x, y, z = {}, math.random() * toy.grid[1], toy.grid[2] * (1 - t / seconds * 0.6), math.random() * toy.grid[3]
		for key, v in toyView.grid.cells do
			if (V.new(v.x, v.y, v.z) - V.new(x, y, z)).Magnitude < 3.6 then
				table.insert(keys, key)
			end
		end
		toyView:carve(keys)
	end
	if fly and frame == math.floor(seconds * FPS * 0.62) then
		local take = {}
		for i, line in lines do
			take[i] = { line[1], 3, 10, 0, 0 }
		end
		Voxels.taken({ who = 9, list = take })
	end
	if #row > 0 then
		for i, model: any in row do
			Highlighter.set("row" .. i, if show == "traits" or show == "stands" and i > 1 then { model = model.model, colors = model.colors, strength = model.strength or 0.3, priority = if show == "traits" then 4 else 2 }
				else { model = model, colors = Highlighter.rarity(model) or get(shared, "GlowLooks").of(roblox.Color3.fromRGB(255, 196, 50)) })
		end
	elseif mode == "new" and not fly then
		Highlighter.set("claw", { model = machine, colors = Looks.of("win", 1).colors })
		Highlighter.set("npc", { model = npc, colors = Looks.of("sell", 1).colors })
		Highlighter.set("toy", { model = toyView.body, colors = Looks.of("smash", 1).colors })
		Highlighter.pile(if t > seconds / 2 then Looks.of("grab", 1).colors else nil)
	end
	local began = os.clock()
	Mock.step(1 / FPS, 1 / FPS)
	Highlighter.update(1 / FPS)
	worst = math.max(worst, os.clock() - began)
	most = math.max(most, Highlighter.stats().used)

	local parts = {}
	local function put(p, outline)
		if p.Transparency > 0.95 or p.Position.Y > 500 then
			return
		end
		local c = { p.CFrame:GetComponents() }
		local matrix = {}
		for i = 4, 12 do
			matrix[i - 3] = round(c[i])
		end
		local shape = p.Shape and p.Shape.Name
		table.insert(parts, { pos = { round(c[1]), round(c[2]), round(c[3]) }, matrix = matrix, size = { round(p.Size.X), round(p.Size.Y), round(p.Size.Z) },
			color = { math.round(p.Color.R * 255), math.round(p.Color.G * 255), math.round(p.Color.B * 255) }, material = p.Material and p.Material.Name,
			shape = if shape == "Block" then nil else shape, transparency = if p.Transparency > 0 then round(p.Transparency) else nil, outline = outline })
	end
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			put(d, if mode == "old" then { 1, 1, 1 } else nil)
		end
	end
	for _, d in Mock.workspace:FindFirstChild("LooseVoxels"):GetDescendants() do
		if d:IsA("BasePart") then
			put(d, if mode == "old" then { 1, 1, 1 } else nil)
		end
	end
	if mode == "new" then
		local glowing = Mock.workspace:FindFirstChild("VoxelGlow")
		for _, d in if glowing then glowing:GetChildren() else {} do
			put(d)
		end
	end
	table.insert(film, serde.encode("json", { parts = parts, cam = { at = { at.X, at.Y, at.Z }, look = cam.look, fov = cam.fov } }))
end
fs.writeFile(out, table.concat(film, "\n"))
print(`{#film} frames, at most {most} glowing blocks, {PileGlow.stats().slabs} loose parts, slowest step {math.round(worst * 1000)} ms on the mock`)
for _, line in Mock.errors do
	print(line)
end
process.exit(0)
