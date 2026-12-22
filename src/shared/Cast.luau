-- Every character in the game (buyers, shopkeepers, talkers and hired workers) and the one builder
-- that turns an entry into a Roblox R6 rig: a Humanoid, HumanoidRootPart, Torso, the classic round
-- Head, two arms and two legs on the standard R6 Motor6Ds, so client/Actors.luau can animate any of
-- them. What each one wears is made in shared/CastWear.
--
--   Cast.build(id, parent, floorCFrame)  -- floorCFrame is the point the character stands on;
--                                        -- it faces the CFrame's LookVector
--
-- Only the HumanoidRootPart is anchored: move a character by setting its CFrame (see Cast.rootAt).
-- Set the model's CastAct attribute to "idle", "walk", "work" or "rest" to change what it does.
local CastWear = require(script.Parent.CastWear)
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

export type Character = {
	name: string,
	title: string,
	job: string?, -- its custom label in client/Tag, shown in place of the title
	role: string, -- "buyer", "keeper", "talker" or "worker"
	color: Color3, -- name plate and dialogue accent
	icon: string?, -- the seal on their speech bar, for the ones you can talk to
	look: CastWear.Look,
}

Cast.List = {
	penny = { name = "Penny", title = "Parts buyer", job = "parts_buyer", role = "buyer", color = LIME, icon = "coin",
		look = { skin = SKIN.warm, shirt = GREEN, pants = NAVY, shoes = INK, hair = BROWN, style = "bun",
			hat = "visor", hatColor = LIME, sleeve = "rolled", accent = GOLD, trim = rgb(232, 178, 62),
			wear = { "collar", "apron", "badge", "coins", "earrings", "watch" } } },
	rusty = { name = "Rusty", title = "Scrap dealer", job = "scrap_dealer", role = "buyer", color = ORANGE, icon = "scrap",
		look = { skin = SKIN.tan, shirt = rgb(204, 104, 40), pants = BROWN, shoes = rgb(86, 58, 40), hair = rgb(180, 180, 190),
			style = "short", hat = "beanie", hatColor = TEAL, feet = "boots", brows = -6, accent = rgb(92, 66, 50),
			wear = { "plaid", "vest", "belt", "tools", "gloves", "patches", "mustache", "goggles" } } },
	keeper_tools = { name = "Max", title = "Tool shop", job = "tool_shop", role = "keeper", color = RED, icon = "hammer",
		look = { skin = SKIN.deep, shirt = RED, pants = INK, shoes = BROWN, hair = INK, style = "short",
			hat = "hardhat", hatColor = GOLD, sleeve = "short", feet = "boots", mouth = "grin", accent = GREY, trim = rgb(150, 98, 56),
			wear = { "apron", "belt", "tools", "wristbands", "beard" } } },
	keeper_bags = { name = "Tilly", title = "Bag shop", job = "bag_shop", role = "keeper", color = CYAN, icon = "bag",
		look = { skin = SKIN.light, shirt = CYAN, pants = VIOLET, shoes = WHITE, hair = PINK, style = "tails",
			mouth = "grin", accent = ORANGE, wear = { "hoodie", "backpack", "bow", "earrings" } } },
	pip = { name = "Pip", title = "Arcade guide", role = "talker", color = PINK, icon = "map",
		look = { skin = SKIN.light, shirt = PINK, pants = NAVY, shoes = WHITE, hair = ORANGE, style = "spiky",
			legs = "shorts", mouth = "grin", accent = CYAN, wear = { "jacket", "headphones", "badge", "satchel", "wristbands" } } },
	nova = { name = "Professor Nova", title = "Toy collector", role = "talker", color = VIOLET, icon = "book",
		look = { skin = SKIN.warm, shirt = VIOLET, pants = INK, shoes = INK, hair = WHITE, style = "long",
			hat = "wizard", hatColor = NAVY, trim = GOLD, accent = GOLD, wear = { "coat", "bowtie", "glasses" } } },
	gus = { name = "Old Gus", title = "Retired champion", role = "talker", color = GOLD, icon = "trophy",
		look = { skin = SKIN.tan, shirt = rgb(228, 214, 182), pants = GREY, shoes = BROWN, hair = WHITE, style = "bald",
			brows = 12, accent = rgb(150, 74, 56), wear = { "collar", "buttons", "suspenders", "medal", "patches", "beard", "glasses", "watch" } } },
	worker_collector = { name = "Dot", title = "Collector", role = "worker", color = CYAN,
		look = { skin = SKIN.light, shirt = WHITE, pants = NAVY, shoes = INK, hair = INK, style = "bob",
			hat = "cap", hatColor = CYAN, sleeve = "short", accent = CYAN, trim = rgb(255, 204, 60),
			wear = { "overalls", "backpack", "gloves" } } },
	worker_seller = { name = "Sol", title = "Seller", role = "worker", color = LIME,
		look = { skin = SKIN.deep, shirt = WHITE, pants = NAVY, shoes = BROWN, hair = INK, style = "curly",
			mouth = "grin", accent = GREEN, wear = { "buttons", "vest", "tie", "badge", "coins", "headset", "watch" } } },
	worker_smasher = { name = "Bo", title = "Smasher", role = "worker", color = ORANGE,
		look = { skin = SKIN.tan, shirt = ORANGE, pants = INK, shoes = BROWN, hair = BROWN, style = "short",
			hat = "hardhat", hatColor = RED, sleeve = "none", feet = "boots", brows = -10, accent = GOLD,
			wear = { "belt", "wristbands", "gloves", "kneepads", "goggles" } } },
	worker_stocker = { name = "Kit", title = "Stocker", role = "worker", color = VIOLET,
		look = { skin = SKIN.warm, shirt = TEAL, pants = BROWN, shoes = INK, hair = RED, style = "spiky",
			sleeve = "short", accent = VIOLET, trim = VIOLET, wear = { "apron", "headphones", "scarf", "patches" } } },
} :: { [string]: Character }

-- the root's centre is this far above the floor; the hips are at 2 studs, the head top near 5.1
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

-- the standard R6 joint frames: the turn of each pair, then where it sits seen from each part
local DOWN = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0) -- spine and neck
local RIGHT = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LEFT = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)

local function joint(name: string, parent: BasePart, child: BasePart, turn: CFrame, at0: Vector3, at1: Vector3)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = parent
	motor.Part1 = child
	motor.C0 = CFrame.new(at0) * turn
	motor.C1 = CFrame.new(at1) * turn
	motor.Parent = parent
	child.CFrame = parent.CFrame * motor.C0 * motor.C1:Inverse()
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- Only for looks and Roblox's R6 layout: it never walks, falls, dies or shows a name of its own.
local function humanoid(model: Model)
	local out = Instance.new("Humanoid")
	out.RigType = Enum.HumanoidRigType.R6
	out.EvaluateStateMachine = false
	out.RequiresNeck = false
	out.BreakJointsOnDeath = false
	out.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	out.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	out.Parent = model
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
	joint("RootJoint", root, torso, DOWN, V(0, 0, 0), V(0, 0, 0))
	local head = part(model, "Head", V(2, 1, 1), look.skin, solid)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Head
	round.Scale = V(1.25, 1.25, 1.25)
	round.Parent = head
	joint("Neck", torso, head, DOWN, V(0, 1, 0), V(0, -0.5, 0))

	local limbs = { Torso = torso, Head = head }
	for _, side in { { "Left", -1, LEFT }, { "Right", 1, RIGHT } } do
		local word, s, turn = side[1] :: string, side[2] :: number, side[3] :: CFrame
		local arm = part(model, word .. " Arm", V(1, 2, 1), look.skin, false)
		joint(word .. " Shoulder", torso, arm, turn, V(s, 0.5, 0), V(-0.5 * s, 0.5, 0))
		local leg = part(model, word .. " Leg", V(1, 2, 1), if look.legs == "shorts" then look.skin else look.pants, false)
		joint(word .. " Hip", torso, leg, turn, V(s, -1, 0), V(0.5 * s, 1, 0))
		limbs[word .. " Arm"] = arm
		limbs[word .. " Leg"] = leg
	end
	humanoid(model)
	CastWear.dress(model, limbs, look)
	if not solid then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.CollisionGroup = "Extras"
			end
		end
	end

	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("CastId", id)
	Flush.character(model)
	model.Parent = parent
	return model
end

return Cast
