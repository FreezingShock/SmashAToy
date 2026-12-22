-- Every character in the game (buyers, shopkeepers, talkers and hired workers) and the one builder
-- that turns an entry into a blocky Roblox-style avatar. An R6 rig: HumanoidRootPart, Torso, Head,
-- two arms and two legs joined by Motor6Ds, so client/Actors.luau can animate any of them.
--
--   Cast.build(id, parent, floorCFrame)  -- floorCFrame is the point the character stands on;
--                                        -- it faces the CFrame's LookVector
--
-- Only the HumanoidRootPart is anchored: move a character by setting its CFrame (see Cast.rootAt).
-- Set the model's CastAct attribute to "idle", "walk", "work" or "rest" to change what it does.
local Flush = require(script.Parent.Flush)

local Cast = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local SKIN = {
	light = rgb(255, 219, 172),
	warm = rgb(241, 194, 125),
	tan = rgb(198, 134, 66),
	deep = rgb(141, 85, 36),
}
local INK = rgb(30, 24, 48)
local WHITE = rgb(245, 245, 250)
local GOLD = rgb(255, 205, 50)
local PINK = rgb(255, 79, 216)
local LIME = rgb(124, 255, 91)
local CYAN = rgb(53, 217, 255)
local ORANGE = rgb(255, 154, 46)
local VIOLET = rgb(143, 107, 255)
local RED = rgb(230, 66, 82)
local BLUE = rgb(58, 110, 214)
local TEAL = rgb(38, 150, 140)
local GREEN = rgb(70, 160, 100)
local NAVY = rgb(44, 52, 96)
local BROWN = rgb(110, 70, 44)
local GREY = rgb(120, 126, 148)

export type Look = {
	skin: Color3,
	shirt: Color3,
	sleeves: Color3?, -- defaults to the shirt
	pants: Color3,
	shoes: Color3,
	hair: Color3?,
	style: string?, -- "short", "spiky", "bun", "long", "bald"
	hat: string?, -- "cap", "hardhat", "beanie", "wizard"
	hatColor: Color3?,
	extras: { string }?, -- "apron", "tie", "badge", "glasses", "headphones", "beard", "mustache", "backpack", "belt", "vest"
	accent: Color3?,
}

export type Character = {
	name: string,
	title: string,
	job: string?, -- its custom label in client/Tag, shown in place of the title
	role: string, -- "buyer", "keeper", "talker" or "worker"
	color: Color3, -- name plate and dialogue accent
	icon: string?, -- the seal on their speech bar, for the ones you can talk to
	look: Look,
}

Cast.List = {
	penny = { name = "Penny", title = "Parts buyer", job = "parts_buyer", role = "buyer", color = LIME, icon = "coin",
		look = { skin = SKIN.warm, shirt = GREEN, pants = NAVY, shoes = INK, hair = BROWN, style = "bun",
			hat = "cap", hatColor = LIME, extras = { "apron", "badge" }, accent = GOLD } },
	rusty = { name = "Rusty", title = "Scrap dealer", role = "buyer", color = ORANGE, icon = "scrap",
		look = { skin = SKIN.tan, shirt = rgb(190, 100, 40), pants = BROWN, shoes = INK, hair = rgb(180, 180, 190),
			style = "short", hat = "beanie", hatColor = TEAL, extras = { "mustache", "vest", "belt" }, accent = NAVY } },
	keeper_tools = { name = "Max", title = "Tool shop", role = "keeper", color = RED, icon = "hammer",
		look = { skin = SKIN.deep, shirt = RED, sleeves = SKIN.deep, pants = INK, shoes = BROWN, hair = INK, style = "short",
			hat = "hardhat", hatColor = GOLD, extras = { "apron", "belt", "beard" }, accent = GREY } },
	keeper_bags = { name = "Tilly", title = "Bag shop", role = "keeper", color = CYAN, icon = "bag",
		look = { skin = SKIN.light, shirt = CYAN, pants = VIOLET, shoes = WHITE, hair = PINK, style = "long",
			extras = { "backpack", "badge" }, accent = ORANGE } },
	pip = { name = "Pip", title = "Arcade guide", role = "talker", color = PINK, icon = "map",
		look = { skin = SKIN.light, shirt = PINK, pants = NAVY, shoes = WHITE, hair = ORANGE, style = "spiky",
			extras = { "headphones", "badge" }, accent = CYAN } },
	nova = { name = "Professor Nova", title = "Toy collector", role = "talker", color = VIOLET, icon = "book",
		look = { skin = SKIN.warm, shirt = VIOLET, pants = INK, shoes = INK, hair = WHITE, style = "long",
			hat = "wizard", hatColor = NAVY, extras = { "glasses", "tie" }, accent = GOLD } },
	gus = { name = "Old Gus", title = "Retired champion", role = "talker", color = GOLD, icon = "trophy",
		look = { skin = SKIN.tan, shirt = rgb(150, 120, 90), pants = GREY, shoes = BROWN, hair = WHITE, style = "bald",
			extras = { "beard", "glasses", "vest" }, accent = BROWN } },
	worker_collector = { name = "Dot", title = "Collector", role = "worker", color = CYAN,
		look = { skin = SKIN.light, shirt = BLUE, pants = NAVY, shoes = INK, hair = INK, style = "short",
			hat = "cap", hatColor = CYAN, extras = { "backpack", "belt" }, accent = CYAN } },
	worker_seller = { name = "Sol", title = "Seller", role = "worker", color = LIME,
		look = { skin = SKIN.deep, shirt = WHITE, pants = NAVY, shoes = INK, hair = INK, style = "bun",
			extras = { "tie", "vest", "badge" }, accent = GREEN } },
	worker_smasher = { name = "Bo", title = "Smasher", role = "worker", color = ORANGE,
		look = { skin = SKIN.tan, shirt = ORANGE, sleeves = SKIN.tan, pants = INK, shoes = BROWN, hair = BROWN,
			style = "short", hat = "hardhat", hatColor = RED, extras = { "vest", "belt" }, accent = GOLD } },
	worker_stocker = { name = "Kit", title = "Stocker", role = "worker", color = VIOLET,
		look = { skin = SKIN.warm, shirt = TEAL, pants = BROWN, shoes = INK, hair = RED, style = "spiky",
			extras = { "apron", "headphones" }, accent = VIOLET } },
} :: { [string]: Character }

-- the root's centre is this far above the floor; the hips are at 2 studs, the head top near 5.3
Cast.RootHeight = 3

function Cast.rootAt(floor: CFrame): CFrame
	return floor * CFrame.new(0, Cast.RootHeight, 0)
end

local function part(model: Model, name: string, size: Vector3, color: Color3, solid: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = solid
	p.CanQuery = false -- never in the way of the player's aim or clicks
	p.CanTouch = false
	p.Massless = true
	p.Parent = model
	return p
end

-- joins `child` to `parent`; both offsets are where the joint sits, seen from each part
local function joint(name: string, parent: BasePart, child: BasePart, c0: CFrame, c1: CFrame)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = parent
	motor.Part1 = child
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = parent
	child.CFrame = parent.CFrame * c0 * c1:Inverse()
end

-- a detail fixed to a limb: `at` is relative to that limb's centre. -Z is the front.
local function detail(model: Model, on: BasePart, name: string, size: Vector3, at: Vector3, color: Color3, extra: any?): Part
	local p = part(model, name, size, color, false)
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 1
	for key, value in extra or {} do
		if key ~= "turn" then
			(p :: any)[key] = value
		end
	end
	local offset = CFrame.new(at)
	if extra and extra.turn then
		offset *= extra.turn
	end
	joint(name .. "Joint", on, p, offset, CFrame.new())
	return p
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function hair(model: Model, head: BasePart, look: Look)
	local color, style = look.hair or INK, look.style or "short"
	local function add(size: Vector3, at: Vector3)
		detail(model, head, "Hair", size, at, color)
	end
	if style == "bald" then
		add(V(0.14, 0.5, 0.9), V(-0.7, 0, 0.15))
		add(V(0.14, 0.5, 0.9), V(0.7, 0, 0.15))
		add(V(1.3, 0.5, 0.14), V(0, 0, 0.7))
		return
	end
	add(V(1.42, 0.28, 1.36), V(0, 0.72, 0.02))
	add(V(1.42, 0.95, 0.2), V(0, 0.2, 0.7))
	add(V(0.16, 0.6, 0.9), V(-0.71, 0.35, 0.2))
	add(V(0.16, 0.6, 0.9), V(0.71, 0.35, 0.2))
	add(V(1.42, 0.24, 0.16), V(0, 0.6, -0.66)) -- fringe
	if style == "spiky" then
		for i, x in { -0.45, 0, 0.45 } do
			add(V(0.36, 0.4, 0.5), V(x, 1.0 + (if i == 2 then 0.14 else 0), -0.15))
		end
		add(V(0.5, 0.36, 0.4), V(0.2, 0.95, 0.4))
	elseif style == "bun" then
		add(V(0.7, 0.55, 0.6), V(0, 0.75, 0.85))
	elseif style == "long" then
		add(V(1.42, 1.0, 0.24), V(0, -0.55, 0.68))
		add(V(0.2, 1.1, 0.5), V(-0.72, -0.35, 0.4))
		add(V(0.2, 1.1, 0.5), V(0.72, -0.35, 0.4))
	end
end

local function hat(model: Model, head: BasePart, look: Look)
	local color = look.hatColor or RED
	local function add(size: Vector3, at: Vector3, extra: any?)
		detail(model, head, "Hat", size, at, color, extra)
	end
	if look.hat == "cap" then
		add(V(1.5, 0.36, 1.44), V(0, 0.92, 0.02))
		add(V(1.1, 0.14, 0.6), V(0, 0.8, -0.92))
		detail(model, head, "HatPin", V(0.3, 0.2, 0.05), V(0, 0.93, -0.72), WHITE)
	elseif look.hat == "hardhat" then
		add(V(1.46, 0.5, 1.4), V(0, 0.98, 0))
		add(V(1.72, 0.14, 1.72), V(0, 0.76, -0.04))
		add(V(0.3, 0.2, 1.42), V(0, 1.28, 0))
	elseif look.hat == "beanie" then
		add(V(1.48, 0.5, 1.42), V(0, 0.94, 0.02))
		detail(model, head, "HatBand", V(1.52, 0.2, 1.46), V(0, 0.76, 0.02), WHITE)
		add(V(0.36, 0.3, 0.36), V(0, 1.32, 0.02))
	elseif look.hat == "wizard" then
		add(V(2.1, 0.16, 2.1), V(0, 0.82, 0))
		add(V(1.3, 0.5, 1.3), V(0, 1.14, 0))
		add(V(0.9, 0.5, 0.9), V(0.08, 1.6, 0.06))
		add(V(0.46, 0.5, 0.46), V(0.22, 2.04, 0.14))
		detail(model, head, "HatStar", V(0.34, 0.34, 0.05), V(0, 1.16, -0.68), GOLD,
			{ Material = Enum.Material.Neon, turn = CFrame.Angles(0, 0, math.rad(45)) })
	end
end

local function extras(model: Model, limbs: { [string]: BasePart }, look: Look)
	local torso, head = limbs.Torso, limbs.Head
	local accent = look.accent or GOLD
	local wants = {}
	for _, name in look.extras or {} do
		wants[name] = true
	end
	if wants.vest then
		for _, x in { -0.64, 0.64 } do
			detail(model, torso, "Vest", V(0.74, 1.9, 1.08), V(x, 0.04, 0), accent)
		end
	end
	if wants.apron then
		detail(model, torso, "Apron", V(1.4, 1.5, 0.1), V(0, -0.3, -0.54), accent)
		detail(model, torso, "ApronPocket", V(0.7, 0.4, 0.06), V(0, -0.55, -0.6), WHITE)
		detail(model, torso, "ApronStrap", V(0.14, 0.55, 0.08), V(-0.5, 0.7, -0.53), accent)
		detail(model, torso, "ApronStrap", V(0.14, 0.55, 0.08), V(0.5, 0.7, -0.53), accent)
	end
	if wants.tie then
		detail(model, torso, "Collar", V(0.8, 0.18, 0.08), V(0, 0.9, -0.52), WHITE)
		detail(model, torso, "Tie", V(0.26, 1.0, 0.08), V(0, 0.35, -0.55), accent)
	end
	if wants.badge then
		detail(model, torso, "Badge", V(0.32, 0.32, 0.08), V(0.55, 0.4, -0.62), accent,
			{ Material = Enum.Material.Neon, turn = CFrame.Angles(0, 0, math.rad(45)) })
	end
	if wants.belt then
		detail(model, torso, "Belt", V(2.06, 0.24, 1.14), V(0, -0.86, 0), INK)
		detail(model, torso, "Buckle", V(0.36, 0.28, 0.06), V(0, -0.86, -0.6), GOLD)
	end
	if wants.backpack then
		detail(model, torso, "Backpack", V(1.5, 1.5, 0.7), V(0, 0.05, 0.86), accent)
		detail(model, torso, "BackpackFlap", V(1.54, 0.4, 0.74), V(0, 0.75, 0.86), INK)
		for _, x in { -0.6, 0.6 } do
			detail(model, torso, "Strap", V(0.2, 1.7, 0.08), V(x, 0.1, -0.53), INK)
		end
	end
	if wants.glasses then
		for _, x in { -0.3, 0.3 } do
			detail(model, head, "Lens", V(0.44, 0.36, 0.04), V(x, 0.12, -0.72), CYAN, { Transparency = 0.55 })
			detail(model, head, "Frame", V(0.5, 0.06, 0.06), V(x, 0.33, -0.72), INK)
			detail(model, head, "Frame", V(0.5, 0.06, 0.06), V(x, -0.09, -0.72), INK)
		end
		detail(model, head, "Bridge", V(0.16, 0.05, 0.05), V(0, 0.16, -0.72), INK)
	end
	if wants.headphones then
		detail(model, head, "Band", V(1.6, 0.14, 0.24), V(0, 0.98, 0.1), INK)
		for _, x in { -0.76, 0.76 } do
			detail(model, head, "Arm", V(0.12, 0.8, 0.2), V(x, 0.6, 0.1), INK)
			detail(model, head, "Cup", V(0.26, 0.6, 0.56), V(x, 0.08, 0.1), accent)
		end
	end
	if wants.beard then
		local color = look.hair or INK
		detail(model, head, "Beard", V(1.2, 0.42, 0.18), V(0, -0.55, -0.62), color)
		detail(model, head, "Beard", V(0.8, 0.3, 0.16), V(0, -0.86, -0.58), color)
		for _, x in { -0.66, 0.66 } do
			detail(model, head, "Sideburn", V(0.1, 0.7, 0.3), V(x, -0.3, -0.45), color)
		end
	end
	if wants.mustache or wants.beard then
		detail(model, head, "Mustache", V(0.7, 0.14, 0.1), V(0, -0.18, -0.73), look.hair or INK)
	end
end

-- builds a character standing on `floor`; `options.solid` makes the torso and head collide
function Cast.build(id: string, parent: Instance?, floor: CFrame, options: { solid: boolean? }?): Model
	local info = assert(Cast.List[id], "unknown character " .. tostring(id))
	local look = info.look
	local solid = options ~= nil and options.solid == true
	local model = Instance.new("Model")
	model.Name = "Character_" .. id

	local root = part(model, "HumanoidRootPart", V(2, 2, 1), INK, false)
	root.Transparency = 1
	root.Anchored = true
	root.CFrame = Cast.rootAt(floor)

	local torso = part(model, "Torso", V(2, 2, 1), look.shirt, solid)
	joint("RootJoint", root, torso, CFrame.new(), CFrame.new())
	local head = part(model, "Head", V(1.3, 1.3, 1.3), look.skin, solid)
	joint("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.65, 0))

	local limbs = { Torso = torso, Head = head }
	local sleeves = look.sleeves or look.shirt
	for _, side in { { "Left", -1 }, { "Right", 1 } } do
		local word, s = side[1] :: string, side[2] :: number
		local arm = part(model, word .. " Arm", V(0.92, 2, 0.92), look.skin, false)
		joint(word .. " Shoulder", torso, arm, CFrame.new(1.0 * s, 0.6, 0), CFrame.new(-0.46 * s, 0.6, 0))
		detail(model, arm, "Sleeve", V(1, 1.2, 1), V(0, 0.42, 0), sleeves)
		local leg = part(model, word .. " Leg", V(0.96, 2, 0.98), look.pants, false)
		joint(word .. " Hip", torso, leg, CFrame.new(0.5 * s, -1, 0), CFrame.new(0, 1, 0))
		detail(model, leg, "Shoe", V(1, 0.45, 1.24), V(0, -0.78, -0.12), look.shoes)
		limbs[word .. " Arm"] = arm
		limbs[word .. " Leg"] = leg
	end

	-- the face
	for _, x in { -0.28, 0.28 } do
		detail(model, head, "Eye", V(0.17, 0.27, 0.06), V(x, 0.12, -0.66), INK)
		detail(model, head, "Glint", V(0.06, 0.08, 0.03), V(x + 0.03, 0.2, -0.7), WHITE)
		detail(model, head, "Brow", V(0.3, 0.07, 0.05), V(x, 0.4, -0.66), look.hair or INK)
		detail(model, head, "Blush", V(0.2, 0.1, 0.03), V(x * 1.7, -0.14, -0.655), rgb(255, 140, 140), { Transparency = 0.35 })
	end
	detail(model, head, "Mouth", V(0.42, 0.09, 0.05), V(0, -0.33, -0.66), rgb(120, 40, 50))

	hair(model, head, look)
	hat(model, head, look)
	extras(model, limbs, look)

	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("CastId", id)
	Flush.character(model)
	model.Parent = parent
	return model
end

return Cast
