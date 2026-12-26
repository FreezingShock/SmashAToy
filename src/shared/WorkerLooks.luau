--!strict
-- What every kind of worker wears: a Roblox R6 avatar dressed from the Roblox catalog. Everything here
-- was made by Roblox itself (creator 1) except the winter clothes in SNOW, which players made. All of
-- it is only worn, never sold, and holds no scripts. `look` is the
-- number saved with a worker: it picks the skin, face and hair, so two of a kind are not twins.
--
--   WorkerLooks.outfit(kind, look)      plain data: colors and asset ids (pure)
--   WorkerLooks.describe(outfit, bare)  the HumanoidDescription for it; bare leaves the catalog items out
-- client/WorkerRig turns that into a model.
local Winter = require(script.Parent.Winter)

local WorkerLooks = {}

type Wear = {
	shirt: number?, pants: number?, -- classic clothing
	torso: { number }, arms: { number }?, legs: { number }, skin: { number }?, -- body colors under it; arms default to the skin
	hat: number?, face: { number }?, neck: number?, back: number?, shoulders: number?, -- accessories, by the slot they belong to
	aura: number?, -- a second hat, floating round the first
	hair: boolean?, -- wears hair picked by its look
	smile: number?, -- always this face
}

export type Outfit = {
	skin: Color3, torso: Color3, arms: Color3, legs: Color3,
	shirt: number, pants: number, face: number,
	hat: number, hair: number, faceWear: { number }, neck: number, back: number, shoulders: number, aura: number,
	scarf: number, -- a second thing round the neck, for winter
	drop: number?, -- studs neck items are worn lower (shared/AvatarRig)
}

local SKINS = { { 255, 219, 172 }, { 241, 194, 125 }, { 224, 172, 105 }, { 198, 134, 66 }, { 141, 85, 36 }, { 92, 58, 34 } }
-- Smile, Chill, Silly Fun, Skeptic, Know-It-All Grin, Check It, Freckles, Alright, Heeeeeey, Glee
local FACES = { 144075659, 7074764, 7699174, 31117267, 26424808, 7074786, 12145366, 7131541, 21635565, 7074729 }
-- classic hair only: the newer hair is made for R15 and an R6 head stays bald in it
local HAIR = { 15913837, 376524487, 376527350, 376526888, 80922374, 62743701, 16630147, 62724852, 32278814, 14815761, 376548738, 26658141,
	46302558, 451221329, 20573078, 63690008 }

local WHITE, INK, STEEL = { 242, 243, 243 }, { 27, 42, 53 }, { 163, 162, 165 }
local STITCH, MAN, DARING = 8329679, 86487700, 209994783 -- faces

WorkerLooks.Kinds = {
	-- Common
	sweeper = { shirt = 382537702, pants = 129458426, torso = { 18, 238, 212 }, legs = { 40, 60, 110 }, hat = 96678397 },
	intern = { pants = 129459077, torso = WHITE, arms = WHITE, legs = INK, hair = true, face = { 11884330 }, neck = 28554622 },
	popcorn = { shirt = 1451301802, pants = 129459077, torso = { 196, 40, 28 }, legs = INK, hat = 1469832397, smile = 7699174 },
	-- Uncommon
	cashier = { shirt = 667687733, pants = 382537569, torso = WHITE, arms = WHITE, legs = INK, hair = true, hat = 45340093, neck = 3612256037 },
	basher = { shirt = 398635081, pants = 129458426, torso = { 13, 105, 172 }, legs = { 40, 60, 110 }, hat = 11844853, face = { 503941911 } },
	skater = { shirt = 23154004, pants = 398635338, torso = { 99, 95, 98 }, legs = INK, hat = 80275296, smile = 7074764 },
	-- Rare
	stocker = { shirt = 398633584, pants = 398633812, torso = { 110, 153, 202 }, legs = INK, hat = 1028606 },
	mechanic = { shirt = 144076358, pants = 382537569, torso = INK, legs = INK, hair = true, back = 244097060 },
	chef = { pants = 129459077, torso = WHITE, arms = WHITE, legs = INK, hat = 96678446, face = { 2103274031 } },
	-- Epic
	boxer = { pants = 855780360, torso = { 0, 0, 0 }, legs = { 0, 0, 0 }, hat = 113326529, smile = DARING },
	magnet = { shirt = 4047886060, pants = 382538503, torso = { 18, 238, 212 }, legs = INK, hair = true, face = { 1360044055 }, back = 619803766 },
	dj = { shirt = 4047884046, pants = 398635338, torso = INK, legs = INK, hat = 1046312258, face = { 376526673 }, smile = 7074764 },
	-- Legendary
	knight = { shirt = 86632242166585, pants = 124539125942884, torso = STEEL, arms = STEEL, legs = { 99, 95, 98 }, hat = 98450287, shoulders = 483901170, back = 878915975 },
	ninja = { shirt = 7466099341, pants = 7466105822, torso = INK, arms = INK, legs = INK, hat = 1309911, shoulders = 340624049, back = 1180432276, smile = STITCH },
	pirate = { shirt = 424456640, pants = 382537569, torso = WHITE, legs = { 86, 66, 54 }, hat = 1028859, face = { 74970669, 158066137 }, back = 753988285 },
	-- Mythic
	wizard = { torso = { 75, 151, 75 }, arms = { 75, 151, 75 }, legs = { 39, 70, 45 }, hat = 2226790407, face = { 461493477 }, back = 2222347086 },
	astronaut = { shirt = 133387810287001, pants = 127705203247358, torso = WHITE, arms = WHITE, legs = WHITE, hat = 33320804, aura = 15381472359, back = 1340202860 },
	robot = { shirt = 6531997736, pants = 6532001141, torso = STEEL, arms = STEEL, legs = STEEL, skin = STEEL, hat = 218674480, shoulders = 2163554528, back = 1016142422 },
	-- Divine
	king = { shirt = 108957043608881, pants = 84730634337462, torso = { 107, 50, 124 }, arms = { 107, 50, 124 }, legs = { 60, 40, 140 }, hat = 156486131, shoulders = 204490728, smile = MAN },
	captain = { shirt = 123132285080173, pants = 135499526846154, torso = { 245, 205, 48 }, arms = { 107, 50, 124 }, legs = { 245, 160, 48 }, hat = 155670962, shoulders = 1744252212, back = 1340205609, smile = DARING },
	dragon = { shirt = 424457133, pants = 667684668, torso = INK, legs = INK, hat = 58912267, shoulders = 321570172, back = 2998365729, smile = DARING },
} :: { [string]: Wear }

-- Winter (Winter.dressed): a scarf for everyone, a winter cap for bare hair, and a coat or sweater
-- with boot trousers for everyone not in a costume. Armour, suits and robes stay, so a rare kind still
-- reads as itself. The coats and trousers are players' classic clothing (see shared/Cast).
local SCARVES = { crimson = 99860652, purple = 323420663, orange = 1149617482, frost = 562257932, red = 1149615697, plaid = 57781259 }
local CAPS = { blue = 1309918, pink = 1279019, snowflake = 42846005 }
local COATS = {
	green = 14710418052, frostflake = 8001046903, festive = 11780383370, snowflake = 11674616357, fur = 144676339,
	black = 6532642584, tan = 10666557839, yellow = 4532148910, white = 6950710228, maroon = 17525147026,
	teal = 14469689990, purple = 6659665455, trench = 100535356716400,
}
local BOOTS = {
	laced = 13429214787, navy = 9447137660, blue = 2943649019, black = 102902849871463, cargo = 5066706459,
	plain = 335133628, snow = 1088738758,
}

type Snow = { scarf: string, cap: string?, coat: string?, boots: string?, drop: number? }
local SNOW: { [string]: Snow } = {
	sweeper = { scarf = "orange", coat = "green", boots = "navy" },
	intern = { scarf = "red", cap = "blue", coat = "frostflake", boots = "black" },
	popcorn = { scarf = "frost", coat = "festive", boots = "plain" },
	cashier = { scarf = "crimson", coat = "snowflake", boots = "black" },
	basher = { scarf = "plaid", coat = "fur", boots = "cargo" },
	skater = { scarf = "purple", coat = "black", boots = "blue" },
	stocker = { scarf = "red", coat = "tan", boots = "navy" },
	mechanic = { scarf = "orange", cap = "snowflake", coat = "yellow", boots = "snow" },
	chef = { scarf = "crimson", coat = "white", boots = "laced", drop = 0.35 }, -- clear of the moustache
	boxer = { scarf = "frost", coat = "maroon", boots = "snow" },
	magnet = { scarf = "purple", cap = "pink", coat = "teal", boots = "laced" },
	dj = { scarf = "frost", coat = "purple", boots = "cargo" },
	knight = { scarf = "crimson" },
	ninja = { scarf = "red" },
	pirate = { scarf = "plaid", boots = "plain" },
	wizard = { scarf = "purple", coat = "trench", boots = "plain" },
	astronaut = { scarf = "orange" },
	robot = { scarf = "red" },
	king = { scarf = "frost" },
	captain = { scarf = "crimson" },
	dragon = { scarf = "orange" },
}

local function color(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- one of a list, the same every time for the same look; `step` keeps the lists from moving together
local function pick<T>(list: { T }, look: number, step: number): T
	return list[look // step % #list + 1]
end

function WorkerLooks.outfit(kind: string, look: number?): Outfit
	local wear = WorkerLooks.Kinds[kind] or WorkerLooks.Kinds.sweeper
	local n = math.max(0, math.floor(look or 1) - 1)
	local skin = color(wear.skin or pick(SKINS, n, 1))
	local bare = wear.torso[1] + wear.torso[2] + wear.torso[3] == 0 -- a boxer's own chest and legs
	local out = {
		skin = skin,
		torso = if bare then skin else color(wear.torso),
		arms = if wear.arms then color(wear.arms) else skin,
		legs = if bare then skin else color(wear.legs),
		shirt = wear.shirt or 0,
		pants = wear.pants or 0,
		face = wear.smile or pick(FACES, n, 2),
		hat = wear.hat or 0,
		hair = if wear.hair then pick(HAIR, n, 3) else 0,
		faceWear = wear.face or {},
		neck = wear.neck or 0,
		back = wear.back or 0,
		shoulders = wear.shoulders or 0,
		aura = wear.aura or 0,
		scarf = 0,
	}
	if Winter.dressed() then
		local snow = SNOW[kind] or SNOW.sweeper
		out.scarf = SCARVES[snow.scarf]
		if snow.cap then
			out.hat, out.hair = CAPS[snow.cap], 0 -- old hair pokes through a cap
		end
		out.shirt = if snow.coat then COATS[snow.coat] else out.shirt
		out.pants = if snow.boots then BOOTS[snow.boots] else out.pants
		out.drop = snow.drop
		if snow.coat then
			out.arms = skin -- bare hands under the sleeves, not the colour of the old clothes
		end
		if bare then -- the boxer pulls the coat on over bare arms and legs
			out.torso, out.legs = color({ 110, 30, 40 }), color({ 40, 42, 52 })
		end
	end
	return out
end

-- looks that are really different: a new worker rolls one of these
WorkerLooks.Count = #SKINS * #FACES * #HAIR

local function list(id: number): string
	return if id > 0 then tostring(id) else ""
end

function WorkerLooks.describe(outfit: Outfit, bare: boolean?): HumanoidDescription
	local out = Instance.new("HumanoidDescription")
	out.HeadColor, out.TorsoColor = outfit.skin, outfit.torso
	out.LeftArmColor, out.RightArmColor = outfit.arms, outfit.arms
	out.LeftLegColor, out.RightLegColor = outfit.legs, outfit.legs
	if bare then
		return out
	end
	out.Shirt, out.Pants, out.Face = outfit.shirt, outfit.pants, outfit.face
	out.HatAccessory = if outfit.aura > 0 then `{outfit.hat},{outfit.aura}` else list(outfit.hat)
	out.HairAccessory, out.ShouldersAccessory = list(outfit.hair), list(outfit.shoulders)
	out.FaceAccessory = table.concat(outfit.faceWear, ",")
	out.NeckAccessory = if outfit.scarf > 0 and outfit.neck > 0 then `{outfit.neck},{outfit.scarf}` else list(math.max(outfit.neck, outfit.scarf))
	out.BackAccessory = list(outfit.back)
	return out
end

-- every catalog item used, for the docs and the tests
function WorkerLooks.assets(): { number }
	local seen, out = {}, {}
	local function add(id: number?)
		if id and id > 0 and not seen[id] then
			seen[id] = true
			table.insert(out, id)
		end
	end
	for _, wear in WorkerLooks.Kinds do
		for _, id in { wear.shirt or 0, wear.pants or 0, wear.hat or 0, wear.neck or 0, wear.back or 0, wear.shoulders or 0, wear.aura or 0, wear.smile or 0 } do
			add(id)
		end
		for _, id in wear.face or {} do
			add(id)
		end
	end
	for _, group in { FACES, HAIR, SCARVES, CAPS, COATS, BOOTS } do
		for _, id in group :: any do
			add(id)
		end
	end
	return out
end

return WorkerLooks
