-- Every catalogued model, saved assets swapped in, and the Studio line-up.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local server, shared, check, load = Arcade.server, Arcade.shared, Arcade.check, Arcade.load

local game = Arcade.start()
game.enter()

local toyCount = #shared:FindFirstChild("Toys"):GetChildren()

-- every catalogued model ---------------------------------------------------
local models = shared:FindFirstChild("Models")
local Catalog = Mock.run(models:FindFirstChild("Catalog"))
local Rarity = load("Rarity")
do
	local ids = {}
	for _, entry in Catalog.List do
		check(not ids[entry.id], entry.id .. " is listed once")
		ids[entry.id] = true
		check(#entry.parts > 0 and #entry.parts <= (if entry.id == "winter_great_tree" then 700 elseif entry.kind == "clawstage" then 480 else 400), entry.id .. " part count")
		for _, part in entry.parts do
			check(part.size[1] > 0 and part.size[2] > 0 and part.size[3] > 0, entry.id .. " has a flat part")
		end
	end
	for _, rarity in Rarity.Order do
		check(#Catalog.vending(rarity) >= 1, rarity .. " has a vending machine")
		for _, entry in Catalog.vending(rarity) do
			-- fits the 12 x 8 x 18 stud bay the rooms reserve for it
			for _, part in entry.parts do
				local rot = part.rot or { 0, 0, 0 }
				local turn = CF.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
				local r, u, l = turn.RightVector, turn.UpVector, turn.LookVector
				local s = part.size
				local half = {
					(math.abs(r.X) * s[1] + math.abs(u.X) * s[2] + math.abs(l.X) * s[3]) / 2,
					(math.abs(r.Y) * s[1] + math.abs(u.Y) * s[2] + math.abs(l.Y) * s[3]) / 2,
					(math.abs(r.Z) * s[1] + math.abs(u.Z) * s[2] + math.abs(l.Z) * s[3]) / 2,
				}
				-- cylinders and balls are round, so their box corners stick out less
				local p = part.pos
				check(
					math.abs(p[1]) + half[1] <= 6.3 and p[2] - half[2] >= -0.35 and p[2] + half[2] <= 18
						and math.abs(p[3]) + half[3] <= 4.2,
					`{entry.id}: {part.name} at {p[1]}, {p[2]}, {p[3]} leaves the bay`
				)
			end
		end
	end
end

-- a saved asset replaces the parts version
do
	local ModelLoader = Mock.run(server:FindFirstChild("ModelLoader"))
	local assets = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
		or Mock.Instance.new("Folder", Mock.game:GetService("ReplicatedStorage"))
	assets.Name = "Assets"
	local mesh = Mock.Instance.new("Model", assets)
	mesh.Name = "vend_common_drop"
	local body = Mock.Instance.new("Part", mesh)
	body.Name = "Swapped"
	body.Size = V.new(2, 6, 2)
	body.CFrame = CF.new(100, 50, 100)
	local placed = ModelLoader.spawn(Mock.workspace, "vend_common_drop", CF.new(0, 0, 0))
	check(placed:FindFirstChild("Swapped"), "asset is swapped in")
	check((placed:FindFirstChild("Swapped").Position - V.new(0, 3, 0)).Magnitude < 0.01, "asset stands on the floor")
	mesh.Name = "claw_machine"
	local claw_ = ModelLoader.spawn(Mock.workspace, "claw_machine", CF.new())
	check(claw_:FindFirstChild("Claw"), "a claw asset without its moving parts is refused")
end

-- models uploaded from GitHub land where a Studio-saved one would be
do
	local Uploads = Mock.run(server:FindFirstChild("Uploads"))
	local ModelIds, Winter = Mock.require(shared:FindFirstChild("ModelIds")), Mock.require(shared:FindFirstChild("Winter"))
	local storage = Mock.game:GetService("ReplicatedStorage")
	local assets = storage:FindFirstChild("Assets")
	local kept, asked = table.clone(ModelIds), {}
	rawget(Mock.game:GetService("InsertService"), "_props").LoadAsset = function(_, id)
		table.insert(asked, id)
		if id == 13 then
			error("Roblox is having a bad day")
		end
		local wrapper = Mock.Instance.new("Model")
		local model = Mock.Instance.new("Model", wrapper)
		model.Name = "upload"
		Mock.Instance.new("MeshPart", model).Name = "Ice"
		return wrapper
	end
	for name in ModelIds do
		ModelIds[name] = 0
	end
	local season = Winter.enabled
	Winter.enabled = false
	ModelIds.winter_flake, ModelIds.test_crate, ModelIds.test_broken = 11, 12, 13
	Uploads.load()
	check(assets:FindFirstChild("test_crate") and assets.test_crate:FindFirstChild("Ice"), "an uploaded model is there under its own name")
	check(not assets:FindFirstChild("test_broken"), "one that does not load is left out")
	check(not table.find(asked, 11), "winter models are not fetched while winter is off")
	Winter.enabled = true
	Uploads.load()
	check(assets:FindFirstChild("winter_flake"), "and are once it is on")
	check(#asked == 4, `each model is fetched once, and a failed one again ({#asked})`)
	Winter.enabled = season
	for name in ModelIds do
		ModelIds[name] = kept[name]
	end
	assets.winter_flake:Destroy()
	assets.test_crate:Destroy()
end

-- the model line-up built for looking over in Studio -------------------------
do
	local Lineup = Mock.run(server:FindFirstChild("Lineup"))
	local built = Lineup.build()
	local toys, machines, tools = built:FindFirstChild("Toys"), built:FindFirstChild("Machines"), built:FindFirstChild("Tools")
	local function count(folder, class)
		local n = 0
		for _, child in folder:GetChildren() do
			if child.ClassName == class then
				n += 1
			end
		end
		return n
	end
	check(count(toys, "Model") == toyCount, "every toy is in the line-up")
	local props = built:FindFirstChild("Props")
	check(count(machines, "Model") + count(props, "Model") == #Catalog.List, "every machine and prop is in the line-up")
	check(count(tools, "Model") == #load("Tools").List, "every tool is in the line-up")
	local parts = 0
	for _, d in built:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			check(d.Anchored, "line-up parts stay put")
		end
	end
	print(`line-up: {toyCount} toys, {#Catalog.List} models, {count(tools, "Model")} tools, {parts} parts`)
	for _, folder in { toys, machines, props, tools } do
		local edges = {}
		for _, child in folder:GetChildren() do
			if child.Name == "Floor" then
				table.insert(edges, { child.Position.X - child.Size.X / 2, child.Position.X + child.Size.X / 2 })
			end
		end
		table.sort(edges, function(a, b)
			return a[1] < b[1]
		end)
		for i = 2, #edges do
			check(edges[i][1] > edges[i - 1][2], "line-up neighbours do not overlap")
		end
	end
	Lineup.build()
	Lineup.clear()
	check(not Mock.workspace:FindFirstChild("LineUp"), "line-up clears")
end

Arcade.done("model")
