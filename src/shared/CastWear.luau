-- Everything a character wears on its R6 body: face, hair, hats, clothes and accessories, all made
-- of parts hung on the limbs, so they move with them. Cast.build is the only caller.
--
-- Sizes to build against (studs, from each limb's centre, -Z is the front): the torso is 2x2x1,
-- arms and legs are 1x2x1, and the head is the classic round Roblox head, 1.25 across and tall.
local CastWear = {}

export type Look = {
	skin: Color3,
	shirt: Color3,
	pants: Color3,
	shoes: Color3,
	hair: Color3?,
	accent: Color3?,
	trim: Color3?,
	style: string?, -- hair: "short", "spiky", "bun", "long", "bob", "tails", "curly", "bald"
	hat: string?, -- "cap", "visor", "hardhat", "beanie", "wizard"
	hatColor: Color3?,
	sleeve: string?, -- "long" (default), "short", "rolled", "none"
	legs: string?, -- "long" (default), "shorts"
	feet: string?, -- "sneakers" (default), "boots"
	brows: number?, -- degrees the outer ends lift; below 0 is stern
	mouth: string?, -- "smile" (default), "grin"
	wear: { string }?, -- the clothes and accessories, by name (the `WEAR` table below)
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local INK = rgb(30, 24, 48)
local WHITE = rgb(245, 245, 250)
local GOLD = rgb(255, 205, 50)
local STEEL = rgb(150, 158, 178)
local LEATHER = rgb(128, 80, 46)
local WOOD = rgb(170, 116, 72)
local DENIM = rgb(62, 100, 176)

local HEAD = 0.625 -- the head's radius

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

local function roll(degrees: number): CFrame
	return CFrame.Angles(0, 0, math.rad(degrees))
end

local function pitch(degrees: number): CFrame
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

local function darker(color: Color3, by: number?): Color3
	return color:Lerp(Color3.new(0, 0, 0), by or 0.22)
end

local function lighter(color: Color3, by: number?): Color3
	return color:Lerp(Color3.new(1, 1, 1), by or 0.3)
end

local model: Model
local limbs: { [string]: BasePart }

-- One piece fixed to a limb. `where` is from the limb's centre. `extra` sets Part properties, and
-- `mesh = "oval"` squashes a ball to the given size.
local function piece(on: string, name: string, size: Vector3, where: CFrame, color: Color3, extra: any?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = math.max(size.X, size.Y, size.Z) >= 1
	for key, value in extra or {} do
		if key ~= "mesh" then
			(p :: any)[key] = value
		end
	end
	if extra and extra.mesh == "oval" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = model
	local limb = limbs[on]
	local motor = Instance.new("Motor6D")
	motor.Name = name .. "Joint"
	motor.Part0 = limb
	motor.Part1 = p
	motor.C0 = where
	motor.C1 = CFrame.identity
	motor.Parent = limb
	p.CFrame = limb.CFrame * where
	return p
end

local function box(on: string, name: string, size: Vector3, where: CFrame, color: Color3, extra: any?): Part
	return piece(on, name, size, where, color, extra)
end

local function oval(on: string, name: string, size: Vector3, where: CFrame, color: Color3, extra: any?): Part
	local with = table.clone(extra or {})
	with.mesh = "oval"
	return piece(on, name, size, where, color, with)
end

-- a round slab `across` wide and `deep` thick, lying flat (`axis` "y") or facing front ("z")
local function disc(on: string, name: string, across: number, deep: number, where: CFrame, color: Color3, axis: string?, extra: any?): Part
	local with = table.clone(extra or {})
	with.Shape = Enum.PartType.Cylinder
	local turn = if axis == "z" then CFrame.Angles(0, math.rad(90), 0) else roll(90)
	return piece(on, name, V(deep, across, across), where * turn, color, with)
end

local function neon(): any
	return { Material = Enum.Material.Neon }
end

-- the face ---------------------------------------------------------------------

-- a spot on the front of the round head, `out` studs proud of it, turned to face outward
local function onFace(x: number, y: number, out: number): CFrame
	local angle = math.asin(math.clamp(x / HEAD, -0.95, 0.95))
	return CFrame.Angles(0, -angle, 0) * at(0, y, -(HEAD + out))
end

local function face(look: Look)
	local brow = look.hair or INK
	for _, s in { -1, 1 } do
		oval("Head", "Eye", V(0.17, 0.25, 0.08), onFace(0.23 * s, 0.09, -0.01), INK)
		oval("Head", "Glint", V(0.07, 0.08, 0.04), onFace(0.23 * s + 0.03, 0.15, 0.03), WHITE)
		box("Head", "Brow", V(0.26, 0.065, 0.06), onFace(0.24 * s, 0.31, -0.005) * roll((look.brows or 6) * s), brow)
		oval("Head", "Blush", V(0.19, 0.1, 0.04), onFace(0.38 * s, -0.11, -0.012), rgb(255, 128, 128), { Transparency = 0.45 })
	end
	oval("Head", "Nose", V(0.13, 0.11, 0.11), onFace(0, -0.07, -0.01), darker(look.skin, 0.1))
	local lip = rgb(122, 36, 52)
	if look.mouth == "grin" then
		box("Head", "Mouth", V(0.34, 0.13, 0.06), onFace(0, -0.29, 0), lip)
		box("Head", "Teeth", V(0.28, 0.045, 0.02), onFace(0, -0.25, 0.04), WHITE)
	else
		box("Head", "Mouth", V(0.22, 0.065, 0.06), onFace(0, -0.3, 0), lip)
		for _, s in { -1, 1 } do
			box("Head", "Smile", V(0.11, 0.06, 0.05), onFace(0.145 * s, -0.27, -0.002) * roll(32 * s), lip)
		end
	end
end

-- hair -------------------------------------------------------------------------

local function hair(look: Look)
	local color, style = look.hair or INK, look.style or "short"
	local shine = lighter(color, 0.12)
	local function lock(size: Vector3, where: CFrame, c: Color3?)
		oval("Head", "Hair", size, where, c or color)
	end
	if style == "bald" then
		for _, s in { -1, 1 } do
			lock(V(0.3, 0.55, 0.8), at(0.55 * s, 0.02, 0.12))
			lock(V(0.26, 0.3, 0.4), at(0.55 * s, 0.26, 0.18), shine)
		end
		lock(V(1.14, 0.55, 0.5), at(0, -0.02, 0.42))
		return
	end
	local covered = look.hat == "hardhat" or look.hat == "beanie"
	if not covered then
		lock(V(1.4, 0.66, 1.38), at(0, 0.47, 0.07)) -- the crown
		lock(V(0.8, 0.3, 0.4), at(-0.2, 0.52, -0.46) * roll(14), shine) -- a swept fringe
		lock(V(0.56, 0.24, 0.34), at(0.3, 0.52, -0.47) * roll(-20))
	end
	lock(V(1.34, 1.0, 0.7), at(0, 0.08, 0.34)) -- the back
	for _, s in { -1, 1 } do
		lock(V(0.3, 0.74, 0.7), at(0.56 * s, 0.14, 0.14))
	end
	if style == "spiky" then
		for i, spike in { { -0.45, 0.72, -0.12, 34 }, { -0.18, 0.86, -0.22, 14 }, { 0.14, 0.9, -0.1, -8 }, { 0.44, 0.76, 0, -34 }, { 0, 0.8, 0.3, 8 } } do
			local turn = roll(spike[4]) * pitch(if i == 5 then 30 else -18)
			local root = at(spike[1], spike[2] - 0.06, spike[3]) * turn
			lock(V(0.42, 0.56, 0.42), root)
			lock(V(0.24, 0.46, 0.24), root * at(0, 0.22, 0), shine)
		end
	elseif style == "bun" then
		lock(V(0.74, 0.66, 0.66), at(0, 0.7, 0.5))
		disc("Head", "Scrunchie", 0.5, 0.12, at(0, 0.54, 0.42) * pitch(40), look.accent or GOLD)
		box("Head", "Pencil", V(0.07, 0.07, 1.1), at(0.1, 0.78, 0.5) * CFrame.Angles(0, math.rad(62), 0), GOLD)
	elseif style == "long" then
		lock(V(1.36, 1.4, 0.56), at(0, -0.42, 0.44))
		for _, x in { -0.34, 0, 0.34 } do -- strands down the back
			lock(V(0.3, 1.16 - math.abs(x), 0.2), at(x, -0.5, 0.66), shine)
		end
		for _, s in { -1, 1 } do
			lock(V(0.32, 1.2, 0.44), at(0.6 * s, -0.36, 0.18) * roll(5 * s))
			lock(V(0.26, 0.5, 0.3), at(0.66 * s, -0.86, 0.16) * roll(18 * s), shine)
		end
	elseif style == "bob" then
		lock(V(1.44, 0.84, 0.8), at(0, -0.16, 0.34))
		for _, s in { -1, 1 } do
			lock(V(0.38, 0.86, 0.72), at(0.58 * s, -0.14, 0.04))
		end
	elseif style == "tails" then
		for _, s in { -1, 1 } do
			oval("Head", "HairTie", V(0.26, 0.26, 0.26), at(0.7 * s, 0.34, 0.22), look.accent or GOLD)
			lock(V(0.46, 0.62, 0.46), at(0.84 * s, 0.12, 0.26) * roll(24 * s))
			lock(V(0.42, 0.66, 0.42), at(0.94 * s, -0.34, 0.28) * roll(6 * s), shine)
			lock(V(0.26, 0.42, 0.28), at(0.9 * s, -0.74, 0.28) * roll(-22 * s))
		end
	elseif style == "curly" then
		for ring, spec in { { 0.62, 0.42, 9 }, { 0.42, 0.72, 6 }, { 0.62, 0.05, 9 } } do
			for i = 1, spec[3] do
				local turn = (i - 0.5) / spec[3] * math.pi * 2
				local x, z = math.sin(turn) * spec[1], math.cos(turn) * spec[1]
				if z > -0.35 or ring == 2 then -- the face stays clear
					oval("Head", "Curl", V(0.44, 0.42, 0.44), at(x, spec[2], z + 0.04), if i % 2 == 0 then shine else color)
				end
			end
		end
		oval("Head", "Curl", V(0.7, 0.5, 0.7), at(0, 0.84, 0.06), color)
	end
end

local function beard(look: Look, full: boolean)
	local color = look.hair or INK
	if full then
		oval("Head", "Beard", V(0.9, 0.56, 0.52), at(0, -0.66, -0.36), color)
		oval("Head", "Beard", V(0.5, 0.36, 0.36), at(0, -0.9, -0.38), lighter(color, 0.08))
		for _, s in { -1, 1 } do
			oval("Head", "Beard", V(0.3, 0.66, 0.46), at(0.47 * s, -0.36, -0.28) * roll(24 * s), color)
		end
	end
	for _, s in { -1, 1 } do
		oval("Head", "Mustache", V(0.34, 0.15, 0.16), onFace(0.15 * s, -0.2, 0.025) * roll(-18 * s), color)
	end
end

-- hats -------------------------------------------------------------------------

local HATS: { [string]: (Color3, Look) -> () } = {}

function HATS.cap(color, look)
	oval("Head", "Hat", V(1.42, 0.7, 1.42), at(0, 0.62, 0.02), color)
	disc("Head", "HatBand", 1.36, 0.12, at(0, 0.55, 0.02), darker(color))
	oval("Head", "Brim", V(0.98, 0.14, 0.8), at(0, 0.55, -0.76) * pitch(-8), darker(color))
	oval("Head", "HatButton", V(0.2, 0.12, 0.2), at(0, 0.97, 0.02), darker(color))
	disc("Head", "HatPin", 0.28, 0.06, at(0, 0.75, -0.64) * pitch(24), look.trim or WHITE, "z")
end

function HATS.visor(color, look)
	disc("Head", "HatBand", 1.46, 0.18, at(0, 0.46, 0.04), color)
	oval("Head", "Brim", V(1.02, 0.09, 0.84), at(0, 0.4, -0.76) * pitch(-6), color)
	disc("Head", "HatPin", 0.18, 0.05, at(0, 0.46, -0.7), look.trim or GOLD, "z")
end

function HATS.hardhat(color)
	oval("Head", "Hat", V(1.5, 0.96, 1.5), at(0, 0.66, 0.02), color)
	disc("Head", "Brim", 1.74, 0.1, at(0, 0.53, -0.02), darker(color, 0.1))
	oval("Head", "Ridge", V(0.28, 1.02, 1.54), at(0, 0.68, 0.02), lighter(color, 0.22))
	disc("Head", "Lamp", 0.34, 0.14, at(0, 0.8, -0.74), STEEL, "z")
	disc("Head", "LampGlass", 0.24, 0.05, at(0, 0.8, -0.83), rgb(255, 245, 190), "z", neon())
end

function HATS.beanie(color)
	oval("Head", "Hat", V(1.4, 1.02, 1.4), at(0, 0.6, 0.04), color)
	disc("Head", "HatBand", 1.4, 0.26, at(0, 0.5, 0.02), darker(color))
	for _, x in { -0.36, 0, 0.36 } do
		box("Head", "Rib", V(0.08, 0.22, 0.04), onFace(x, 0.5, 0.08), lighter(color, 0.2))
	end
	oval("Head", "PomPom", V(0.4, 0.38, 0.4), at(0, 1.18, 0.06), lighter(color, 0.55))
end

function HATS.wizard(color, look)
	disc("Head", "Brim", 2.1, 0.12, at(0, 0.58, 0), color)
	disc("Head", "HatBand", 1.34, 0.22, at(0, 0.74, 0), look.trim or GOLD)
	local tip = at(0, 0.62, 0)
	for i, spec in { { 1.24, 0.42, 0 }, { 0.96, 0.4, -5 }, { 0.68, 0.38, -9 }, { 0.42, 0.36, -13 }, { 0.22, 0.3, -20 } } do
		tip *= roll(spec[3]) * at(0, spec[2] * 0.82, 0)
		disc("Head", "Hat", spec[1], spec[2], tip, if i % 2 == 0 then lighter(color, 0.05) else color)
	end
	oval("Head", "HatTip", V(0.24, 0.24, 0.24), tip * at(0, 0.24, 0), look.trim or GOLD, neon())
	for _, star in { { 0, 1.1, 0.26 }, { 0.3, 1.48, 0.13 }, { -0.32, 1.42, 0.11 } } do
		local where = at(star[1], star[2], -(0.66 - (star[2] - 1) * 0.38))
		for _, turn in { 0, 45 } do
			box("Head", "HatStar", V(star[3], star[3], 0.05), where * at(0, 0, -turn / 2000) * roll(turn), GOLD, neon())
		end
	end
end

-- clothes ----------------------------------------------------------------------

local SIDES = { { "Left", -1 }, { "Right", 1 } }

local function sleeves(look: Look, color: Color3)
	local kind = look.sleeve or "long"
	for _, side in SIDES do
		local arm = side[1] :: string .. " Arm"
		if kind == "long" then
			box(arm, "Sleeve", V(1.06, 1.56, 1.06), at(0, 0.25, 0), color)
			box(arm, "Cuff", V(1.11, 0.18, 1.11), at(0, -0.53, 0), darker(color))
		elseif kind == "short" then
			box(arm, "Sleeve", V(1.06, 0.86, 1.06), at(0, 0.6, 0), color)
			box(arm, "Cuff", V(1.11, 0.12, 1.11), at(0, 0.18, 0), darker(color))
		elseif kind == "rolled" then
			box(arm, "Sleeve", V(1.06, 1.0, 1.06), at(0, 0.53, 0), color)
			box(arm, "Cuff", V(1.14, 0.24, 1.14), at(0, 0.02, 0), lighter(color, 0.2))
		end
		box(arm, "Thumb", V(0.2, 0.3, 0.24), at(-0.5 * side[2], -0.76, -0.4), look.skin)
	end
end

local function legs(look: Look)
	local boots = look.feet == "boots"
	for _, side in SIDES do
		local leg = side[1] :: string .. " Leg"
		if look.legs == "shorts" then
			box(leg, "Shorts", V(1.05, 1.05, 1.05), at(0, 0.48, 0), look.pants)
			box(leg, "Hem", V(1.1, 0.14, 1.1), at(0, -0.06, 0), darker(look.pants))
			box(leg, "Sock", V(1.04, 0.56, 1.04), at(0, -0.46, 0), WHITE)
			box(leg, "Stripe", V(1.08, 0.1, 1.08), at(0, -0.27, 0), look.accent or GOLD)
		else
			box(leg, "Trouser", V(1.03, 1.62, 1.03), at(0, 0.19, 0), look.pants)
			box(leg, "Crease", V(0.07, 1.3, 0.04), at(0, 0.1, -0.53), darker(look.pants, 0.14))
		end
		if boots then
			box(leg, "Boot", V(1.11, 0.62, 1.12), at(0, -0.63, -0.02), look.shoes)
			box(leg, "BootCap", V(1.09, 0.34, 0.3), at(0, -0.77, -0.64), darker(look.shoes, 0.12))
			box(leg, "BootTop", V(1.17, 0.14, 1.18), at(0, -0.32, -0.02), lighter(look.shoes, 0.18))
			box(leg, "Sole", V(1.18, 0.16, 1.5), at(0, -0.94, -0.19), INK)
		else
			box(leg, "Shoe", V(1.09, 0.42, 1.1), at(0, -0.71, -0.02), look.shoes)
			oval(leg, "Toe", V(1.09, 0.5, 0.62), at(0, -0.77, -0.52), look.shoes)
			box(leg, "Sole", V(1.14, 0.14, 1.46), at(0, -0.95, -0.17), if look.shoes == WHITE then rgb(160, 166, 190) else WHITE)
			for i = 0, 1 do
				box(leg, "Lace", V(0.5, 0.06, 0.06), at(0, -0.56 - i * 0.02, -0.62 - i * 0.14), if look.shoes == WHITE then INK else WHITE)
			end
		end
	end
end

local WEAR: { [string]: (Look) -> () } = {}

local function accentOf(look: Look): Color3
	return look.accent or GOLD
end

function WEAR.collar(look)
	for _, s in { -1, 1 } do
		box("Torso", "Collar", V(0.5, 0.2, 0.08), at(0.27 * s, 0.9, -0.54) * roll(24 * s), lighter(look.shirt, 0.45))
	end
end

function WEAR.buttons(look)
	box("Torso", "Placket", V(0.16, 1.7, 0.05), at(0, -0.1, -0.52), lighter(look.shirt, 0.16))
	for i = 0, 2 do
		disc("Torso", "Button", 0.13, 0.05, at(0, 0.45 - i * 0.5, -0.56), WHITE, "z")
	end
end

function WEAR.plaid(look)
	local line = darker(look.shirt, 0.38)
	for _, y in { -0.55, 0.05, 0.65 } do
		box("Torso", "Plaid", V(2.04, 0.1, 1.04), at(0, y, 0), line)
	end
	for _, x in { -0.62, 0.62 } do
		box("Torso", "Plaid", V(0.1, 2.02, 1.07), at(x, 0, 0), line)
	end
	for _, side in SIDES do
		for _, y in { 0.45, -0.1 } do
			box(side[1] .. " Arm", "Plaid", V(1.09, 0.09, 1.09), at(0, y, 0), line)
		end
	end
end

function WEAR.hoodie(look)
	local shade = darker(look.shirt, 0.14)
	oval("Torso", "Hood", V(1.5, 0.66, 0.66), at(0, 0.86, 0.52), shade)
	box("Torso", "Pocket", V(1.3, 0.55, 0.08), at(0, -0.48, -0.54), shade)
	box("Torso", "Waistband", V(2.08, 0.22, 1.08), at(0, -0.85, 0), shade)
	for _, s in { -1, 1 } do
		box("Torso", "Drawstring", V(0.07, 0.6, 0.06), at(0.2 * s, 0.6, -0.56) * roll(5 * s), WHITE)
		oval("Torso", "Toggle", V(0.14, 0.16, 0.14), at(0.23 * s, 0.26, -0.57), accentOf(look))
	end
end

function WEAR.jacket(look)
	box("Torso", "Tee", V(0.74, 1.8, 0.05), at(0, 0.05, -0.52), WHITE)
	for _, s in { -1, 1 } do
		box("Torso", "Lapel", V(0.26, 0.85, 0.09), at(0.42 * s, 0.54, -0.56) * roll(-14 * s), lighter(look.shirt, 0.28))
		box("Torso", "Zip", V(0.07, 1.8, 0.07), at(0.38 * s, -0.06, -0.55), accentOf(look))
		box("Torso", "PocketFlap", V(0.42, 0.1, 0.06), at(0.68 * s, -0.4, -0.54), darker(look.shirt))
	end
	box("Torso", "Waistband", V(2.08, 0.2, 1.08), at(0, -0.86, 0), darker(look.shirt))
end

function WEAR.vest(look)
	local color = accentOf(look)
	for _, s in { -1, 1 } do
		box("Torso", "Vest", V(0.68, 1.86, 1.12), at(0.68 * s, 0.06, 0), color)
		box("Torso", "VestPocket", V(0.42, 0.34, 0.06), at(0.66 * s, -0.42, -0.6), darker(color))
	end
	box("Torso", "VestBack", V(0.7, 1.86, 0.1), at(0, 0.06, 0.56), color)
end

function WEAR.apron(look)
	local color = look.trim or accentOf(look)
	box("Torso", "Apron", V(1.34, 1.36, 0.1), at(0, -0.34, -0.6), color)
	box("Torso", "ApronBib", V(0.84, 0.46, 0.1), at(0, 0.56, -0.6), color)
	box("Torso", "ApronPocket", V(0.82, 0.44, 0.06), at(0, -0.54, -0.68), darker(color, 0.18))
	for _, s in { -1, 1 } do
		box("Torso", "ApronStrap", V(0.13, 0.36, 0.08), at(0.36 * s, 0.9, -0.56) * roll(-14 * s), darker(color))
		box("Torso", "ApronTie", V(0.36, 0.14, 1.14), at(0.84 * s, -0.5, 0), darker(color))
		box(if s < 0 then "Left Leg" else "Right Leg", "ApronSkirt", V(0.68, 0.5, 0.09), at(-0.17 * s, 0.73, -0.62), color)
	end
end

function WEAR.overalls(look)
	local color = DENIM
	box("Torso", "Bib", V(1.2, 0.95, 0.1), at(0, -0.1, -0.56), color)
	box("Torso", "BibPocket", V(0.6, 0.38, 0.06), at(0, -0.14, -0.63), darker(color))
	box("Torso", "Waist", V(2.07, 0.62, 1.07), at(0, -0.66, 0), color)
	for _, s in { -1, 1 } do
		box("Torso", "OverallStrap", V(0.22, 0.82, 0.08), at(0.48 * s, 0.62, -0.55), color)
		box("Torso", "OverallStrapBack", V(0.22, 1.4, 0.08), at(0.48 * s, 0.34, 0.54), color)
		disc("Torso", "Button", 0.18, 0.06, at(0.48 * s, 0.3, -0.62), GOLD, "z")
		box(if s < 0 then "Left Leg" else "Right Leg", "Denim", V(1.07, 1.62, 1.07), at(0, 0.19, 0), color)
	end
end

function WEAR.coat(look)
	local color = look.shirt
	local gold = look.trim or GOLD
	for _, s in { -1, 1 } do
		box("Torso", "Lapel", V(0.3, 1.0, 0.09), at(0.34 * s, 0.46, -0.54) * roll(-14 * s), gold)
		disc("Torso", "Button", 0.17, 0.06, at(0.2 * s, -0.36, -0.55), gold, "z")
		-- the tails ride on the legs, so they swing and fold with them
		local leg = if s < 0 then "Left Leg" else "Right Leg"
		box(leg, "Tail", V(1.1, 1.24, 0.14), at(0, 0.36, 0.58) * pitch(-5), color)
		box(leg, "Tail", V(0.14, 1.24, 1.12), at(0.56 * s, 0.36, 0.04), color)
		box(leg, "TailTrim", V(0.18, 0.14, 1.18), at(0.56 * s, -0.3, 0.05), gold)
		box(leg, "TailTrim", V(1.16, 0.14, 0.18), at(0, -0.3, 0.65), gold)
		box(if s < 0 then "Left Arm" else "Right Arm", "CuffTrim", V(1.15, 0.1, 1.15), at(0, -0.4, 0), gold)
	end
	box("Torso", "CoatBelt", V(2.08, 0.2, 1.08), at(0, -0.85, 0), darker(color, 0.3))
	box("Torso", "Buckle", V(0.34, 0.28, 0.08), at(0, -0.88, -0.58), gold)
end

function WEAR.tie(look)
	local color = accentOf(look)
	box("Torso", "Knot", V(0.26, 0.2, 0.12), at(0, 0.8, -0.62), color)
	box("Torso", "Tie", V(0.22, 0.86, 0.08), at(0, 0.28, -0.62), color)
	box("Torso", "TieTip", V(0.2, 0.2, 0.08), at(0, -0.15, -0.622) * roll(45), color)
end

function WEAR.bowtie(look)
	local color = accentOf(look)
	for _, s in { -1, 1 } do
		box("Torso", "Bow", V(0.3, 0.24, 0.1), at(0.2 * s, 0.82, -0.6) * roll(16 * s), color)
	end
	oval("Torso", "BowKnot", V(0.18, 0.18, 0.16), at(0, 0.82, -0.63), darker(color))
end

function WEAR.suspenders(look)
	for _, s in { -1, 1 } do
		box("Torso", "Suspender", V(0.16, 1.86, 1.1), at(0.5 * s, 0.08, 0), accentOf(look))
		disc("Torso", "Button", 0.2, 0.05, at(0.5 * s, -0.66, -0.58), GOLD, "z")
	end
end

function WEAR.medal(look)
	for _, s in { -1, 1 } do
		box("Torso", "Ribbon", V(0.16, 0.66, 0.05), at(0.17 * s, 0.68, -0.64) * roll(26 * s), rgb(230, 66, 82))
	end
	disc("Torso", "Medal", 0.46, 0.1, at(0, 0.28, -0.66), GOLD, "z")
	disc("Torso", "MedalCore", 0.24, 0.05, at(0, 0.28, -0.73), lighter(GOLD, 0.5), "z", neon())
end

function WEAR.badge(look)
	disc("Torso", "Badge", 0.38, 0.08, at(0.58, 0.42, -0.66), WHITE, "z")
	disc("Torso", "BadgeCore", 0.24, 0.05, at(0.58, 0.42, -0.72), accentOf(look), "z", neon())
end

function WEAR.belt(look)
	box("Torso", "Belt", V(2.09, 0.24, 1.14), at(0, -0.84, 0), LEATHER)
	box("Torso", "Buckle", V(0.4, 0.3, 0.07), at(0, -0.87, -0.6), GOLD)
	box("Torso", "BuckleHole", V(0.2, 0.13, 0.04), at(0, -0.87, -0.65), LEATHER)
	box("Torso", "Pouch", V(0.44, 0.46, 0.24), at(-0.66, -0.98, -0.66), darker(LEATHER))
	box("Torso", "PouchFlap", V(0.48, 0.14, 0.28), at(-0.66, -0.78, -0.67), lighter(LEATHER, 0.14))
end

function WEAR.tools()
	-- a wrench and a screwdriver tucked in at the hip
	box("Torso", "Wrench", V(0.14, 0.7, 0.1), at(0.6, -0.62, -0.68) * roll(-10), STEEL)
	box("Torso", "WrenchHead", V(0.34, 0.2, 0.1), at(0.66, -0.24, -0.68) * roll(-10), STEEL)
	box("Torso", "Driver", V(0.09, 0.42, 0.09), at(0.84, -0.5, -0.69), STEEL)
	box("Torso", "DriverGrip", V(0.18, 0.34, 0.18), at(0.84, -0.86, -0.69), rgb(230, 66, 82))
end

function WEAR.coins(look)
	box("Torso", "CoinPouch", V(0.52, 0.46, 0.28), at(0.68, -0.86, -0.7), LEATHER)
	box("Torso", "PouchNeck", V(0.3, 0.14, 0.2), at(0.68, -0.58, -0.7), darker(LEATHER))
	disc("Torso", "Coin", 0.28, 0.07, at(0.68, -0.88, -0.87), GOLD, "z")
end

function WEAR.backpack(look)
	local color = accentOf(look)
	box("Torso", "Backpack", V(1.42, 1.36, 0.64), at(0, -0.04, 0.86), color)
	oval("Torso", "BackpackTop", V(1.42, 0.66, 0.66), at(0, 0.62, 0.86), darker(color, 0.12))
	box("Torso", "BackpackPocket", V(0.94, 0.62, 0.16), at(0, -0.3, 1.24), darker(color))
	box("Torso", "BackpackZip", V(0.6, 0.07, 0.04), at(0, -0.08, 1.34), WHITE)
	for _, s in { -1, 1 } do
		box("Torso", "Strap", V(0.2, 1.62, 0.09), at(0.64 * s, 0.18, -0.55), darker(color, 0.4))
		box("Torso", "StrapTop", V(0.2, 0.09, 1.1), at(0.64 * s, 1.03, 0), darker(color, 0.4))
		disc("Torso", "Clip", 0.18, 0.05, at(0.64 * s, -0.3, -0.62), STEEL, "z")
	end
end

function WEAR.satchel(look)
	box("Torso", "SatchelStrap", V(0.18, 2.5, 0.07), at(0, 0, -0.58) * roll(-40), LEATHER)
	box("Torso", "SatchelStrapBack", V(0.18, 2.5, 0.07), at(0, 0, 0.56) * roll(40), LEATHER)
	box("Torso", "Satchel", V(0.4, 0.72, 0.9), at(1.14, -0.82, -0.1), LEATHER)
	box("Torso", "SatchelFlap", V(0.46, 0.3, 0.94), at(1.15, -0.54, -0.1), darker(LEATHER))
	box("Torso", "Map", V(0.14, 0.34, 0.6), at(1.14, -0.3, -0.1), rgb(250, 236, 190))
end

function WEAR.scarf(look)
	local color = accentOf(look)
	disc("Torso", "Scarf", 1.3, 0.28, at(0, 1.04, 0), color)
	box("Torso", "ScarfEnd", V(0.34, 0.9, 0.12), at(-0.42, 0.56, -0.64) * roll(-6), color)
	box("Torso", "ScarfFringe", V(0.36, 0.12, 0.14), at(-0.46, 0.14, -0.64) * roll(-6), WHITE)
end

function WEAR.gloves(look)
	local color = look.trim or LEATHER
	for _, side in SIDES do
		local arm = side[1] .. " Arm"
		box(arm, "Glove", V(1.09, 0.46, 1.09), at(0, -0.81, 0), color)
		box(arm, "GloveCuff", V(1.14, 0.14, 1.14), at(0, -0.52, 0), darker(color))
		box(arm, "GloveThumb", V(0.23, 0.33, 0.27), at(-0.5 * side[2], -0.76, -0.41), color)
	end
end

function WEAR.wristbands(look)
	for _, side in SIDES do
		box(side[1] .. " Arm", "Wristband", V(1.08, 0.24, 1.08), at(0, -0.48, 0), accentOf(look))
	end
end

function WEAR.watch()
	box("Left Arm", "WatchStrap", V(1.13, 0.14, 1.13), at(0, -0.54, 0), INK)
	disc("Left Arm", "Watch", 0.34, 0.08, at(0, -0.54, -0.6), GOLD, "z")
	disc("Left Arm", "WatchFace", 0.22, 0.04, at(0, -0.54, -0.66), WHITE, "z")
end

function WEAR.kneepads(look)
	for _, side in SIDES do
		local leg = side[1] .. " Leg"
		box(leg, "PadStrap", V(1.08, 0.12, 1.08), at(0, -0.02, 0), INK)
		oval(leg, "KneePad", V(0.72, 0.56, 0.3), at(0, -0.02, -0.55), STEEL)
	end
end

function WEAR.patches(look)
	box("Left Leg", "Patch", V(0.46, 0.4, 0.05), at(0, -0.02, -0.56) * roll(7), lighter(look.pants, 0.24))
	box("Right Leg", "CargoPocket", V(0.14, 0.52, 0.64), at(0.57, 0.14, 0), darker(look.pants))
end

function WEAR.glasses()
	for _, s in { -1, 1 } do
		local eye = onFace(0.25 * s, 0.09, 0.09)
		disc("Head", "Lens", 0.34, 0.02, eye, rgb(160, 225, 255), "z", { Transparency = 0.7 })
		for i = 0, 7 do
			box("Head", "Rim", V(0.16, 0.05, 0.05), eye * roll(i * 45) * at(0, 0.19, -0.002 * (i % 2)), INK)
		end
		box("Head", "Temple", V(0.05, 0.05, 0.6), at(0.66 * s, 0.13, -0.3), INK)
	end
	box("Head", "Bridge", V(0.14, 0.05, 0.05), onFace(0, 0.13, 0.1), INK)
end

function WEAR.goggles(look)
	-- pushed up onto the hat
	local y = if look.hat == "hardhat" then 0.72 elseif look.hat == "beanie" then 0.66 else 0.42
	local out = if look.hat == "hardhat" then 0.14 else 0.09
	disc("Head", "GoggleStrap", (HEAD + out - 0.04) * 2, 0.12, at(0, y, 0.01), darker(LEATHER))
	for _, s in { -1, 1 } do
		disc("Head", "GoggleRim", 0.36, 0.14, onFace(0.24 * s, y, out + 0.03), STEEL, "z")
		disc("Head", "GoggleGlass", 0.24, 0.04, onFace(0.24 * s, y, out + 0.12), rgb(120, 230, 255), "z", neon())
	end
end

function WEAR.headphones(look)
	for i = -3, 3 do
		local angle = i * 24
		box("Head", "Band", V(0.38, 0.13, 0.24), roll(-angle) * at(0, 0.91, 0.06 + math.abs(i) * 0.002), INK)
	end
	for _, s in { -1, 1 } do
		disc("Head", "Cup", 0.58, 0.26, at(0.73 * s, 0, 0.06) * CFrame.Angles(0, math.rad(90), 0), accentOf(look), "z")
		disc("Head", "CupPad", 0.36, 0.05, at(0.88 * s, 0, 0.06) * CFrame.Angles(0, math.rad(90), 0), INK, "z")
	end
end

function WEAR.headset(look)
	for i = -3, 3 do
		box("Head", "Band", V(0.34, 0.08, 0.12), roll(-i * 24) * at(0, 0.89, 0.2 + math.abs(i) * 0.002), INK)
	end
	disc("Head", "Cup", 0.4, 0.2, at(-0.7, 0, 0.1), accentOf(look), "y")
	box("Head", "Boom", V(0.06, 0.06, 0.6), at(-0.62, -0.18, -0.28) * CFrame.Angles(math.rad(-20), math.rad(-22), 0), INK)
	oval("Head", "Mic", V(0.17, 0.15, 0.15), at(-0.48, -0.29, -0.56), INK)
end

function WEAR.earrings()
	for _, s in { -1, 1 } do
		oval("Head", "Earring", V(0.13, 0.2, 0.13), at(0.66 * s, -0.22, -0.08), GOLD)
	end
end

function WEAR.bow(look)
	local color = accentOf(look)
	for _, s in { -1, 1 } do
		oval("Head", "HairBow", V(0.42, 0.34, 0.22), at(0.34 + 0.2 * s, 0.78, -0.22) * roll(22 * s), color)
	end
	oval("Head", "HairBowKnot", V(0.18, 0.2, 0.2), at(0.34, 0.77, -0.28), darker(color))
end

function WEAR.beard(look)
	beard(look, true)
end

function WEAR.mustache(look)
	beard(look, false)
end

CastWear.Names = WEAR

-- dresses a character: `parts` are its six body parts by name
function CastWear.dress(on: Model, parts: { [string]: BasePart }, look: Look)
	model, limbs = on, parts
	face(look)
	hair(look)
	if look.hat then
		HATS[look.hat](look.hatColor or rgb(230, 66, 82), look)
	end
	sleeves(look, look.shirt)
	legs(look)
	for _, name in look.wear or {} do
		assert(WEAR[name], "nothing to wear called " .. name)(look)
	end
end

return CastWear
