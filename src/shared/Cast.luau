-- Every character in the arcade who is not a player or a worker (buyers, shopkeepers, talkers): their
-- name, what they wear from the Roblox catalog, and how one is stood in the world. The body is the
-- shared Roblox R6 rig (shared/AvatarRig), so client/Actors.luau can animate any of them.
--
--   Cast.build(id, parent, floorCFrame)  -- floorCFrame is the point the character stands on;
--                                        -- it faces the CFrame's LookVector
--
-- Only the HumanoidRootPart is anchored: move a character by setting its CFrame (see Cast.rootAt).
-- Every catalog item here but the winter clothes was made by Roblox itself and is older hair and hats: hair made after about
-- 2020 is not drawn on an R6 head.
local AvatarRig = require(script.Parent.AvatarRig)
local Winter = require(script.Parent.Winter)
local WorkerLooks = require(script.Parent.WorkerLooks)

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
local WHITE = rgb(245, 245, 250)
local INK = rgb(30, 24, 48)
local GOLD = rgb(255, 205, 50)
local PINK = rgb(255, 79, 216)
local LIME = rgb(124, 255, 91)
local CYAN = rgb(53, 217, 255)
local ORANGE = rgb(255, 154, 46)
local VIOLET = rgb(143, 107, 255)
local RED = rgb(230, 66, 82)
local NAVY = rgb(44, 52, 96)
local BROWN = rgb(110, 70, 44)

-- Roblox's faces and clothes, by the names on their catalog pages
local FACE = { smile = 144075659, chill = 7074764, silly = 7699174, freckles = 12145366, glee = 7074729, grin = 26424808, man = 86487700 }

type Wear = {
	skin: Color3, torso: Color3, arms: Color3?, legs: Color3, -- body colors under the clothes; arms default to the skin
	shirt: number?, pants: number?, face: number,
	hat: number?, hair: number?, faceWear: { number }?, neck: number?, back: number?,
	drop: number?, -- studs a neck item is worn lower, so a winter scarf leaves the face clear
}

local function outfit(wear: Wear): WorkerLooks.Outfit
	return {
		skin = wear.skin, torso = wear.torso, arms = wear.arms or wear.skin, legs = wear.legs,
		shirt = wear.shirt or 0, pants = wear.pants or 0, face = wear.face,
		hat = wear.hat or 0, hair = wear.hair or 0, faceWear = wear.faceWear or {},
		neck = wear.neck or 0, back = wear.back or 0, shoulders = 0, aura = 0, scarf = 0, drop = wear.drop,
	}
end

export type Character = {
	name: string,
	title: string,
	job: string?, -- its custom label in client/Tag, shown in place of the title
	role: string, -- "buyer", "keeper" or "talker"
	color: Color3, -- name plate and dialogue accent
	icon: string?, -- the seal on their speech bar
	tall: number?, -- studs their name plate is raised, to clear a tall hat
	look: WorkerLooks.Outfit,
	snow: WorkerLooks.Outfit, -- worn instead while Winter.dressed()
	snowTall: number?, -- `tall` under the winter hat
}

-- Roblox-made winter scarves (neck) and hats. The coats, sweaters and boot trousers under them are
-- players' classic clothing from the catalog, because Roblox makes hardly any: each was looked at for
-- logos, words and other people's characters.
local SCARF = { crimson = 99860652, purple = 323420663, orange = 1149617482, frost = 562257932, red = 1149615697, plaid = 57781259 }

Cast.List = {
	-- lime visor, amber bun, green team jersey
	penny = { name = "Penny", title = "Parts buyer", job = "parts_buyer", role = "buyer", color = LIME, icon = "coin",
		look = outfit({ skin = SKIN.warm, torso = rgb(40, 100, 60), arms = rgb(40, 100, 60), legs = NAVY,
			shirt = 382538059, pants = 382537569, face = FACE.smile, hat = 115301502, hair = 25308317 }),
		snow = outfit({ skin = SKIN.warm, torso = rgb(225, 235, 250), arms = rgb(110, 153, 202), legs = INK,
			shirt = 137005415355416, pants = 5649486264, face = FACE.smile, hat = 67250836, hair = 25308317, neck = SCARF.crimson }) },
	-- beanie, goggles, moustache, denim jacket
	rusty = { name = "Rusty", title = "Scrap dealer", job = "scrap_dealer", role = "buyer", color = ORANGE, icon = "scrap",
		look = outfit({ skin = SKIN.tan, torso = ORANGE, arms = ORANGE, legs = BROWN,
			shirt = 144076436, pants = 144076760, face = FACE.man, hat = 100930416, faceWear = { 81708919, 987022351 } }),
		snow = outfit({ skin = SKIN.tan, torso = INK, arms = INK, legs = BROWN,
			shirt = 98321380313725, pants = 9447137660, face = FACE.man, hat = 63689493, faceWear = { 81708919, 987022351 },
			neck = SCARF.orange }) },
	-- builder's hard hat, big beard, leather jacket
	keeper_tools = { name = "Max", title = "Tool shop", job = "tool_shop", role = "keeper", color = RED, icon = "hammer",
		look = outfit({ skin = SKIN.deep, torso = RED, arms = RED, legs = INK,
			shirt = 382538295, pants = 129458426, face = FACE.grin, hat = 17408283, faceWear = { 158066137 } }),
		snow = outfit({ skin = SKIN.deep, torso = RED, arms = RED, legs = INK,
			shirt = 138817113902303, pants = 102902849871463, face = FACE.grin, hat = 1098277, faceWear = { 158066137 }, neck = SCARF.plaid, drop = 0.45 }), snowTall = 0.6 },
	-- pink pigtails, backpack, purple and teal top
	keeper_bags = { name = "Tilly", title = "Bag shop", job = "bag_shop", role = "keeper", color = CYAN, icon = "bag",
		look = outfit({ skin = SKIN.light, torso = CYAN, legs = VIOLET,
			shirt = 4047886060, pants = 398634487, face = FACE.glee, hair = 321357970, back = 1744222336 }),
		snow = outfit({ skin = SKIN.light, torso = CYAN, legs = VIOLET,
			shirt = 6225439637, pants = 6309235634, face = FACE.glee, hat = 105345331, hair = 321357970, back = 1744222336,
			neck = SCARF.frost, drop = 0.35 }) },
	-- red spikes, pink headphones, shorts and a guide's pack
	pip = { name = "Pip", title = "Arcade guide", role = "talker", color = PINK, icon = "map",
		look = outfit({ skin = SKIN.light, torso = PINK, legs = SKIN.light,
			shirt = 4047884939, pants = 382537806, face = FACE.freckles, hair = 376806770, hat = 64038980, back = 2042023834 }),
		snow = outfit({ skin = SKIN.light, torso = PINK, arms = PINK, legs = INK,
			shirt = 113929275703678, pants = 2943649019, face = FACE.freckles, hair = 376806770, hat = 101081303, back = 2042023834,
			neck = SCARF.red }) },
	-- wizard hat, wild grey hair, purple glasses and bow tie
	nova = { name = "Professor Nova", title = "Toy collector", role = "talker", color = VIOLET, icon = "book", tall = 0.9,
		look = outfit({ skin = SKIN.warm, torso = VIOLET, arms = VIOLET, legs = INK,
			shirt = 398634295, pants = 129459077, face = FACE.smile, hat = 461493088, hair = 2316755277, faceWear = { 22151904 },
			neck = 56856817 }),
		snow = outfit({ skin = SKIN.warm, torso = VIOLET, arms = VIOLET, legs = INK,
			shirt = 18722040703, pants = 1088738758, face = FACE.smile, hat = 461493088, hair = 2316755277, faceWear = { 22151904 },
			neck = SCARF.purple, drop = 0.35 }) },
	-- bald, long white beard, old glasses
	gus = { name = "Old Gus", title = "Retired champion", role = "talker", color = GOLD, icon = "trophy",
		look = outfit({ skin = SKIN.tan, torso = WHITE, arms = WHITE, legs = rgb(120, 126, 148),
			shirt = 398635081, pants = 382537950, face = FACE.chill, faceWear = { 461493477, 11884330 } }),
		snow = outfit({ skin = SKIN.tan, torso = WHITE, arms = WHITE, legs = rgb(120, 126, 148),
			shirt = 5998073553, pants = 109497836108276, face = FACE.chill, hat = 105354517, faceWear = { 461493477, 11884330 },
			neck = SCARF.crimson }), snowTall = 0.4 },
} :: { [string]: Character }

-- the root's centre is this far above the floor; the hips are at 2 studs, the head top near 5.1
Cast.RootHeight = 3

function Cast.rootAt(floor: CFrame): CFrame
	return floor * CFrame.new(0, Cast.RootHeight, 0)
end

-- what a character has on today, and how far their name plate is raised for it
function Cast.lookOf(id: string): (WorkerLooks.Outfit, number)
	local info = Cast.List[id]
	if Winter.dressed() then
		return info.snow, info.snowTall or info.tall or 0
	end
	return info.look, info.tall or 0
end

-- builds a character standing on `floor`; `options.solid` makes the torso and head collide
function Cast.build(id: string, parent: Instance?, floor: CFrame, options: { solid: boolean? }?): Model
	local info = assert(Cast.List[id], "unknown character " .. tostring(id))
	local look = Cast.lookOf(id)
	local solid = options ~= nil and options.solid == true
	local model = AvatarRig.build(look)
	model.Name = "Character_" .. id
	local root = model.PrimaryPart :: BasePart
	-- the whole body goes with its root; clothes that arrive later are already in place on it
	model:PivotTo(Cast.rootAt(floor))
	if solid then
		for _, name in { "Torso", "Head" } do
			local part = model:FindFirstChild(name) :: BasePart
			part.CanCollide, part.CollisionGroup = true, "Default"
		end
	end

	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("CastId", id)
	model.Parent = parent
	return model
end

return Cast
