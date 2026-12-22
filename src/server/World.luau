-- Builds the factory street: one plot per player, each with a claw machine, smash pad,
-- sell counter, upgrade board and trophy shelf.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)

local World = {}

export type Plot = {
	index: number,
	origin: CFrame,
	model: Model,
	owner: Player?,
	padCFrame: CFrame,
	padPosition: Vector3,
	spawnCFrame: CFrame,
	machine: Model,
	prizes: Folder,
	toy: Folder,
	loose: Folder,
	trophies: Folder,
	decor: Folder,
	sign: TextLabel,
	prompts: { claw: ProximityPrompt, sell: ProximityPrompt, shop: ProximityPrompt },
}

local PAD_TOP = 1.2
local PLOT_COLORS = {
	Color3.fromRGB(255, 111, 97),
	Color3.fromRGB(88, 170, 255),
	Color3.fromRGB(255, 196, 61),
	Color3.fromRGB(120, 214, 130),
	Color3.fromRGB(190, 130, 255),
	Color3.fromRGB(80, 214, 210),
}
local DARK = Color3.fromRGB(44, 46, 60)
local FLOOR = Color3.fromRGB(214, 208, 196)

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function buildMachine(parent: Model, at: CFrame, accent: Color3): (Model, ProximityPrompt)
	local machine = Build.model(parent, "ClawMachine")
	local function part(name: string, size: Vector3, offset: Vector3, color: Color3, extra: { [string]: any }?): Part
		local props: { [string]: any } = { Name = name, Size = size, CFrame = at * CFrame.new(offset), Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(machine, props)
	end
	local base = part("Base", Vector3.new(12, 4, 8), Vector3.new(0, 2, 0), accent)
	part("Chute", Vector3.new(3, 2, 0.4), Vector3.new(-3.5, 1.6, 4.1), DARK)
	part("Panel", Vector3.new(5, 0.6, 1.4), Vector3.new(2, 4.1, 4.6), DARK)
	part("Button", Vector3.new(0.9, 0.5, 0.9), Vector3.new(3, 4.6, 4.7), Color3.fromRGB(255, 70, 70))
	part("Stick", Vector3.new(0.3, 1.4, 0.3), Vector3.new(1, 5, 4.7), Color3.fromRGB(230, 230, 230))
	part("Knob", Vector3.new(0.8, 0.8, 0.8), Vector3.new(1, 5.9, 4.7), accent, { Shape = Enum.PartType.Ball })
	for _, x in { -5.8, 5.8 } do
		for _, z in { -3.8, 3.8 } do
			part("Post", Vector3.new(0.4, 9, 0.4), Vector3.new(x, 8.5, z), DARK)
		end
	end
	local glass = { Transparency = 0.82, Material = Enum.Material.Glass, CanQuery = false, CastShadow = false }
	part("GlassFront", Vector3.new(11.2, 9, 0.1), Vector3.new(0, 8.5, 3.8), Color3.fromRGB(190, 230, 255), glass)
	part("GlassLeft", Vector3.new(0.1, 9, 7.2), Vector3.new(-5.8, 8.5, 0), Color3.fromRGB(190, 230, 255), glass)
	part("GlassRight", Vector3.new(0.1, 9, 7.2), Vector3.new(5.8, 8.5, 0), Color3.fromRGB(190, 230, 255), glass)
	part("Back", Vector3.new(11.2, 9, 0.2), Vector3.new(0, 8.5, -3.9), Color3.fromRGB(60, 52, 96))
	part("Roof", Vector3.new(12.4, 1, 8.4), Vector3.new(0, 13.5, 0), accent)
	part("Rail", Vector3.new(11.2, 0.3, 0.3), Vector3.new(0, 12.8, 0), Color3.fromRGB(200, 204, 214))
	local marquee = part("Marquee", Vector3.new(12, 2.2, 0.5), Vector3.new(0, 15.1, 3.9), DARK)
	Build.label(marquee, "TOY CLAW", accent)
	for i = -5, 5, 2 do
		part("Bulb", Vector3.new(0.5, 0.5, 0.5), Vector3.new(i, 16.45, 3.9), Color3.fromRGB(255, 240, 170), {
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
		})
	end
	-- the claw itself; the owner's client animates these three kinds of part
	local claw = Build.model(machine, "Claw")
	local function clawPart(name: string, size: Vector3, offset: Vector3): Part
		return Build.part(claw, {
			Name = name,
			Size = size,
			CFrame = at * CFrame.new(offset),
			Color = Color3.fromRGB(215, 220, 232),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
		})
	end
	claw.PrimaryPart = clawPart("Hub", Vector3.new(1.4, 0.8, 1.4), Vector3.new(0, 11.8, 0))
	clawPart("Cable", Vector3.new(0.2, 1, 0.2), Vector3.new(0, 12.5, 0))
	clawPart("FingerL", Vector3.new(0.3, 1.6, 0.6), Vector3.new(-0.7, 10.8, 0))
	clawPart("FingerR", Vector3.new(0.3, 1.6, 0.6), Vector3.new(0.7, 10.8, 0))
	machine.PrimaryPart = base
	machine:SetAttribute("Origin", at)
	local prompt = Build.prompt(part("PromptPoint", Vector3.new(1, 1, 1), Vector3.new(0, 3, 4.8), DARK, {
		Transparency = 1,
		CanCollide = false,
	}), "Claw", "Play", "Claw machine")
	return machine, prompt
end

local function buildPlot(root: Folder, index: number): Plot
	local x = (index - (Config.Plots + 1) / 2) * Config.PlotSpacing
	local origin = CFrame.new(x, 0, 0)
	local accent = PLOT_COLORS[(index - 1) % #PLOT_COLORS + 1]
	local model = Build.model(root, "Plot" .. index)
	local size = Config.PlotSize

	local function at(px: number, py: number, pz: number): CFrame
		return origin * CFrame.new(px, py, pz)
	end
	local function block(name: string, s: Vector3, cf: CFrame, color: Color3, extra: { [string]: any }?): Part
		local props: { [string]: any } = { Name = name, Size = s, CFrame = cf, Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(model, props)
	end

	block("Floor", Vector3.new(size, 1, size), at(0, -0.5, 0), FLOOR)
	block("Path", Vector3.new(10, 0.1, 30), at(0, 0.05, 16), Color3.fromRGB(176, 170, 162))
	block("BackWall", Vector3.new(size, 16, 1), at(0, 8, -size / 2 + 0.5), Color3.fromRGB(236, 229, 214))
	block("Stripe", Vector3.new(size, 1.4, 0.2), at(0, 12.5, -size / 2 + 1.1), accent)
	for _, sx in { -1, 1 } do
		block("SideWall", Vector3.new(1, 3, size), at(sx * (size / 2 - 0.5), 1.5, 0), accent)
	end

	local signBoard = block("Sign", Vector3.new(30, 4, 0.4), at(0, 18.2, -size / 2 + 0.7), DARK)
	local sign = Build.label(signBoard, "OPEN FACTORY", accent)

	local machine, clawPrompt = buildMachine(model, at(-21, 0, -10), accent)

	-- smash pad
	block("PadBase", Vector3.new(16.6, 1, 16.6), at(0, 0.5, -10), DARK)
	block("PadTop", Vector3.new(15.6, 0.2, 15.6), at(0, PAD_TOP - 0.1, -10), Color3.fromRGB(110, 114, 132), {
		Material = Enum.Material.DiamondPlate,
	})
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block("Hazard", Vector3.new(1.4, 1.1, 1.4), at(sx * 6.4, 0.6, -10 + sz * 6.4), Color3.fromRGB(255, 196, 61))
		end
	end
	-- keeps loose parts on the plot; players walk through (collision groups)
	for _, spec in {
		{ Vector3.new(34, 6, 1), Vector3.new(0, 3, -27) },
		{ Vector3.new(34, 6, 1), Vector3.new(0, 3, 7) },
		{ Vector3.new(1, 6, 34), Vector3.new(-13.5, 3, -10) },
		{ Vector3.new(1, 6, 34), Vector3.new(13.5, 3, -10) },
	} do
		local p = spec[2] :: Vector3
		block("DebrisFence", spec[1] :: Vector3, at(p.X, p.Y, p.Z), accent, {
			Transparency = 1,
			CanQuery = false,
			CollisionGroup = "Fence",
		})
	end

	-- sell counter and buyer
	block("Counter", Vector3.new(10, 3.4, 4), at(21, 1.7, -10), Color3.fromRGB(150, 104, 70), {
		Material = Enum.Material.WoodPlanks,
	})
	block("CounterTop", Vector3.new(10.6, 0.4, 4.6), at(21, 3.6, -10), DARK)
	block("BuyerBody", Vector3.new(2.6, 3, 1.4), at(21, 4.4, -13.4), Color3.fromRGB(70, 150, 110))
	block("BuyerHead", Vector3.new(1.8, 1.8, 1.8), at(21, 6.8, -13.4), Color3.fromRGB(245, 205, 160))
	block("BuyerCap", Vector3.new(2.1, 0.5, 2.1), at(21, 7.9, -13.4), accent)
	for _, sx in { -0.4, 0.4 } do
		block("Eye", Vector3.new(0.25, 0.25, 0.1), at(21 + sx, 7, -12.5), DARK)
	end
	local sellSign = block("SellSign", Vector3.new(9, 2.2, 0.4), at(21, 10.5, -14), DARK)
	Build.label(sellSign, "SELL PARTS", Color3.fromRGB(120, 230, 140))
	local sellPoint = block("SellPoint", Vector3.new(1, 1, 1), at(21, 3, -7.4), DARK, { Transparency = 1, CanCollide = false })
	local sellPrompt = Build.prompt(sellPoint, "Sell", "Sell bag", "Parts buyer")

	-- upgrade board
	local board = block("UpgradeBoard", Vector3.new(10, 7, 0.6), at(21, 5.5, 12), DARK)
	Build.label(board, "UPGRADES", accent)
	for _, sx in { -4, 4 } do
		block("BoardLeg", Vector3.new(0.6, 2, 0.6), at(21 + sx, 1, 12), DARK)
	end
	local shopPoint = block("ShopPoint", Vector3.new(1, 1, 1), at(21, 3, 13.6), DARK, { Transparency = 1, CanCollide = false })
	local shopPrompt = Build.prompt(shopPoint, "Shop", "Browse", "Upgrades")

	-- trophy shelf on the back wall
	for _, height in { 2.4, 6.4 } do
		block("Shelf", Vector3.new(20, 0.4, 3), at(21, height, -size / 2 + 2.4), Color3.fromRGB(150, 104, 70), {
			Material = Enum.Material.WoodPlanks,
		})
	end

	local spawnPad = block("SpawnPad", Vector3.new(8, 0.2, 8), at(0, 0.15, 25), accent)
	spawnPad.CanCollide = false

	return {
		index = index,
		origin = origin,
		model = model,
		owner = nil,
		-- toys face -Z in their data, so the pad is turned to face the player
		padCFrame = at(0, PAD_TOP, -10) * CFrame.Angles(0, math.pi, 0),
		padPosition = at(0, PAD_TOP, -10).Position,
		spawnCFrame = at(0, 3.5, 25),
		machine = machine,
		prizes = folder(model, "Prizes"),
		toy = folder(model, "Toy"),
		loose = folder(model, "Loose"),
		trophies = folder(model, "Trophies"),
		decor = folder(model, "Decor"),
		sign = sign,
		prompts = { claw = clawPrompt, sell = sellPrompt, shop = shopPrompt },
	}
end

-- decorations added as the factory grows (stage 0 to 4)
function World.setStage(plot: Plot, stage: number)
	if plot.decor:GetAttribute("Stage") == stage then
		return
	end
	plot.decor:SetAttribute("Stage", stage)
	plot.decor:ClearAllChildren()
	local accent = PLOT_COLORS[(plot.index - 1) % #PLOT_COLORS + 1]
	local function piece(size: Vector3, x: number, y: number, z: number, color: Color3, extra: { [string]: any }?): Part
		local props: { [string]: any } = { Size = size, CFrame = plot.origin * CFrame.new(x, y, z), Color = color }
		for key, value in extra or {} do
			props[key] = value
		end
		return Build.part(plot.decor, props)
	end
	local neon = { Material = Enum.Material.Neon }
	if stage >= 1 then -- lamp posts
		for _, x in { -31, 31 } do
			for _, z in { -20, 20 } do
				piece(Vector3.new(0.6, 10, 0.6), x, 5, z, DARK)
				local bulb = piece(Vector3.new(1.8, 1.8, 1.8), x, 10.6, z, Color3.fromRGB(255, 236, 170), {
					Shape = Enum.PartType.Ball,
					Material = Enum.Material.Neon,
				})
				local light = Instance.new("PointLight")
				light.Range = 18
				light.Color = bulb.Color
				light.Parent = bulb
			end
		end
	end
	if stage >= 2 then -- conveyor from the pad to the counter, with crates
		piece(Vector3.new(9, 0.6, 2.4), 11, 1.6, -18, DARK)
		for x = 7, 15, 2 do
			piece(Vector3.new(0.3, 0.2, 2.4), x, 2, -18, Color3.fromRGB(150, 154, 170), neon)
		end
		for i, x in { 8, 11.5, 14.5 } do
			piece(Vector3.new(1.4, 1.4, 1.4), x, 2.7, -18, if i == 2 then accent else Color3.fromRGB(176, 130, 80))
		end
	end
	if stage >= 3 then -- neon trim
		piece(Vector3.new(68, 0.5, 0.3), 0, 15.4, -33.8, accent, neon)
		for _, x in { -33.9, 33.9 } do
			piece(Vector3.new(0.3, 0.4, 68), x, 3.2, 0, accent, neon)
		end
		for _, x in { -6, 6 } do
			piece(Vector3.new(0.4, 0.15, 26), x, 0.15, 14, accent, neon)
		end
	end
	if stage >= 4 then -- golden arch over the entrance
		local gold = { Material = Enum.Material.Foil }
		for _, x in { -12, 12 } do
			piece(Vector3.new(2, 16, 2), x, 8, 33, Color3.fromRGB(255, 200, 60), gold)
		end
		local top = piece(Vector3.new(26, 3, 2), 0, 17.5, 33, Color3.fromRGB(255, 200, 60), gold)
		Build.label(top, "SMASH A TOY", DARK)
	end
end

function World.build(): { Plot }
	PhysicsService:RegisterCollisionGroup("Debris")
	PhysicsService:RegisterCollisionGroup("Players")
	PhysicsService:RegisterCollisionGroup("Fence")
	PhysicsService:RegisterCollisionGroup("Toy")
	-- loose parts fall through the toy, so none can come to rest out of reach on top of it
	PhysicsService:CollisionGroupSetCollidable("Debris", "Toy", false)
	PhysicsService:CollisionGroupSetCollidable("Debris", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("Fence", "Players", false)
	PhysicsService:CollisionGroupSetCollidable("Fence", "Default", false)

	-- the Studio baseplate would z-fight with the plot floors
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local default = Workspace:FindFirstChildOfClass("SpawnLocation")
	if default then
		default:Destroy()
	end

	local root = folder(Workspace, "Factories")
	local length = Config.Plots * Config.PlotSpacing
	Build.part(root, {
		Name = "Street",
		Size = Vector3.new(length, 1, 24),
		CFrame = CFrame.new(0, -0.6, Config.PlotSize / 2 + 12),
		Color = Color3.fromRGB(90, 92, 104),
		Material = Enum.Material.Asphalt,
	})
	local welcome = Build.part(root, {
		Name = "Welcome",
		Size = Vector3.new(34, 6, 0.6),
		CFrame = CFrame.new(0, 7, Config.PlotSize / 2 + 23),
		Color = DARK,
	})
	welcome.CFrame *= CFrame.Angles(0, math.pi, 0)
	Build.label(welcome, "SMASH A TOY", Color3.fromRGB(255, 196, 61))
	for _, x in { -16, 16 } do
		Build.part(root, {
			Name = "WelcomePost",
			Size = Vector3.new(1, 4, 1),
			CFrame = CFrame.new(x, 2, Config.PlotSize / 2 + 23),
			Color = DARK,
		})
	end
	Build.part(root, {
		Name = "Ground",
		Size = Vector3.new(length + 80, 1, Config.PlotSize + 90),
		CFrame = CFrame.new(0, -1.4, 10),
		Color = Color3.fromRGB(110, 170, 96),
		Material = Enum.Material.Grass,
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(0, 0, Config.PlotSize / 2 + 12)
	spawn.Color = Color3.fromRGB(255, 255, 255)
	spawn.Neutral = true
	spawn.Parent = root

	local plots = {}
	for i = 1, Config.Plots do
		plots[i] = buildPlot(root, i)
	end
	return plots
end

return World
