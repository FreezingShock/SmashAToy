-- lune run tests/winter_decor: the hall with winter on, as the server really builds it. Nothing flickers,
-- lights and parts keep to a budget, the characters are dressed for it, and it can all be switched off.
local Arcade = require("./arcade")
local Mock = require("./mock")
local CFrame_ = require("@lune/roblox").CFrame
local check = Arcade.check

local function module(folder: any, name: string): any
	return Mock.require(folder:FindFirstChild(name))
end
local shared = Arcade.shared
local Winter, DecorLayout, Tour = module(shared, "Winter"), module(shared, "DecorLayout"), module(shared, "Tour")

-- off: the hall of the rest of the year ------------------------------------------------------
Winter.enabled = false
local function ids(): { [string]: boolean }
	local out = {}
	for _, place in DecorLayout.hall() do
		out[place.id] = true
	end
	return out
end
for id in ids() do
	check(not string.find(id, "winter"), `{id} is only for winter`)
end
check(DecorLayout.center().x == DecorLayout.Center.x and #DecorLayout.hallItems() == #module(shared, "MapLayout").hallItems, "nothing has moved")
for _, spot in Tour.spots(1, 0) do
	check(spot.name ~= "THE GREAT TREE", "and the title screen shows the Big Smash")
end

-- on ------------------------------------------------------------------------------------------
Winter.enabled = true
local names = ids()
for _, id in { "winter_great_tree", "winter_pond", "winter_cocoa_cart", "winter_spawn_step", "winter_gate_shops", "winter_gate_tree", "centerpiece_smash_winter" } do
	check(names[id], `{id} stands in the hall`)
end
local toured = false
for _, spot in Tour.spots(1, 0) do
	toured = toured or spot.name == "THE GREAT TREE"
end
check(toured, "the title screen flies past the tree")

local game_ = Arcade.start()
local hall = Mock.workspace.Factories.Hall
local decor = hall.Decor

-- the same finder as tests/flicker, for the hall (the Arcades are that suite's); it needs
-- the whole map to know what is hidden behind what
local Flush = Arcade.load("Flush")
local near = {}
for _, d in Mock.workspace:GetDescendants() do
	if d.Parent.Name ~= "Body" and d.Parent.Name ~= "VoxelGlow" then
		table.insert(near, d)
	end
end
local spots = {}
for _, spot in Flush.find(near, 0) do
	if spot.a.box.part:IsDescendantOf(hall) or spot.b.box.part:IsDescendantOf(hall) then
		table.insert(spots, spot)
	end
end
for i = 1, math.min(#spots, 12) do
	local p, q, at = spots[i].a.box.part, spots[i].b.box.part, spots[i].at
	print(`  {p.Parent.Name}.{p.Name} on {q.Parent.Name}.{q.Name} at {at.X}, {at.Y}, {at.Z}`)
end
check(#spots == 0, `{#spots} places would flicker`)

local bulbs, lights, parts = 0, 0, 0
for _, model in decor:GetChildren() do
	local winter = string.find(model.Name, "^winter_")
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:HasTag("WinterTwinkle") then
				bulbs += 1
				local phase = d:GetAttribute("Phase")
				check(phase and phase >= 0 and phase < 1, "every bulb has its moment")
			end
			check(not winter or not d.CastShadow, `{model.Name} casts no shadow`)
		elseif d:IsA("PointLight") and winter then
			lights += 1
			check(d:HasTag("MoodLight"), "its lights follow the hall's mood")
		end
	end
end
check(bulbs > 100, "the string lights are there to twinkle")
check(lights <= 12, `{lights} new lights, a phone can carry 12`)
check(parts < 7500, `the hall's dressing is {parts} parts`)

for id, hat in { gus = true, rusty = false, pip = false, nova = false } do
	local model = hall:FindFirstChild("Character_" .. id, true)
	local worn = model and model:FindFirstChild("WinterWear")
	check(worn and worn:FindFirstChild("Scarf"), `{id} has a scarf`)
	check((worn:FindFirstChild("Pompom") ~= nil) == hat, `{id}'s hat`)
	for _, piece in worn:GetChildren() do
		check(not piece.Anchored and piece.Massless and not piece.CanCollide, `{id}'s {piece.Name} rides along`)
	end
end

-- with the meshes in: each prop is its meshes, one box to bump into and whatever glows -----------
do
	local Meshes = Mock.require(shared.Models:FindFirstChild("WinterMeshes"))
	local WinterProps = Mock.require(shared.Models:FindFirstChild("WinterProps"))
	local ModelLoader = module(Arcade.server, "ModelLoader")
	local assets = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	if not assets then
		assets = Mock.Instance.new("Folder", Mock.game:GetService("ReplicatedStorage"))
		assets.Name = "Assets"
	end
	local store = Mock.Instance.new("Model", assets)
	store.Name = "winter_meshes"
	for _, rows in Meshes do
		for _, row in rows do
			local mesh = Mock.Instance.new("MeshPart", store)
			mesh.Name = row.name
		end
	end
	local light = 0
	for _, prop in WinterProps.list(false) do
		check(Meshes[prop.id], `{prop.id} has a mesh; run tools/winter/bake.py`)
		local at = CFrame_.new(0, 0, 500)
		local model = ModelLoader.spawn(Mock.workspace, prop.id, at)
		local size, solid = 0, 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				size += 1
				if d.CanCollide then
					solid += 1
				end
			end
		end
		check(solid <= 14, `{prop.id} stops players with {solid} boxes`)
		local places = 0
		for _, place in DecorLayout.hall() do
			places += if place.id == prop.id then 1 else 0
		end
		light += size * places
		model:Destroy()
	end
	check(light < 2600, `with the meshes in, the dressing is {light} parts`)
	print(`with the meshes in: {light} parts`)
	store:Destroy()
end

print(`winter hall: {parts} dressing parts, {bulbs} bulbs, {lights} lights`)
Arcade.done("winter hall")
