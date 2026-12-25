-- What a VIP's two golden buttons build (shared/Builds "arch" and "stand"): the Golden Arch round the
-- door of an Arcade, on both sides of the wall, and the gilding round the owner's statue across the belt.
-- Each is one model in the room's Decor, so the build show and `Unbuilt` take it as one thing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Layout = require(Shared.MapLayout)
local Build = require(script.Parent.Build)
local Lights = require(script.Parent.Lights)
local PixelSign = require(script.Parent.PixelSign)

local Gold = {}

local GOLD = Color3.fromRGB(255, 200, 60)
local DEEP = Color3.fromRGB(198, 132, 28)
local SHINE = Color3.fromRGB(255, 214, 72) -- the neon
local PALE = Color3.fromRGB(255, 242, 190)
local BLACK = Color3.fromRGB(14, 13, 24)
local FOIL, METAL, NEON = Enum.Material.Foil, Enum.Material.Metal, Enum.Material.Neon

local HALF = Layout.roomSize / 2
local THICK = Layout.wall.thickness
local DOOR_TOP = Layout.door.height

-- pixel pictures, top row first: "#" gold, "o" pale, "." nothing
local CROWN = {
	"o....o....o",
	"##..###..##",
	"###########",
	"#o#o#o#o#o#",
	"###########",
}

type Kit = {
	model: Model,
	part: (name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?) -> Part,
	bulb: (x: number, y: number, z: number, size: number?) -> (),
	crown: (x: number, y: number, z: number, pixel: number) -> (),
	glow: (effect: string, size: Vector3, x: number, y: number, z: number, thing: string) -> Part,
	light: (on: BasePart, range: number, brightness: number) -> (),
}

local function kit(parent: Instance, name: string, at: CFrame): Kit
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	local waves, bulbs = 0, 0
	local function part(partName: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
		local made = Build.part(model, {
			Name = partName,
			Size = size,
			CFrame = at * CFrame.new(x, y, z),
			Color = color,
			Material = material or FOIL,
			CastShadow = material ~= NEON and math.max(size.X, size.Y) >= 3,
		})
		if material == NEON then -- the slow wave of light (client/NeonFlow)
			waves += 1
			made:SetAttribute("Phase", waves % 12)
			made:AddTag("NeonChase")
		end
		return made
	end
	-- running bulbs, the marquee's own (client/Marquee)
	local function bulb(x: number, y: number, z: number, size: number?)
		local made = part("Bulb", Vector3.one * (size or 0.55), x, y, z, SHINE, NEON)
		made:RemoveTag("NeonChase")
		made.Shape = Enum.PartType.Ball
		made.CanCollide = false
		made:SetAttribute("Step", bulbs % 3)
		made:SetAttribute("Accent", SHINE)
		made:AddTag("MarqueeBulb")
		bulbs += 1
	end
	local function crown(x: number, y: number, z: number, pixel: number)
		for r, row in CROWN do
			for c = 1, #row do
				local mark = string.sub(row, c, c)
				if mark ~= "." then
					local made = part("Crown", Vector3.new(pixel, pixel, pixel * 0.7), x + (c - (#row + 1) / 2) * pixel,
						y + (#CROWN - r + 0.5) * pixel, z, if mark == "o" then PALE else SHINE, NEON)
					made:RemoveTag("NeonChase")
					made.CanCollide = false
				end
			end
		end
	end
	-- where sparkles come from: nothing to see, client/GoldGlow loops the effect on it
	local function glow(effect: string, size: Vector3, x: number, y: number, z: number, thing: string): Part
		local made = Build.part(model, { Name = "Sparkle", Size = size, CFrame = at * CFrame.new(x, y, z), Transparency = 1,
			CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		made:SetAttribute("Effect", effect)
		made:SetAttribute("Thing", thing)
		made:AddTag("GoldGlow")
		return made
	end
	local function light(on: BasePart, range: number, brightness: number)
		local made = Instance.new("PointLight")
		made.Range, made.Brightness, made.Color, made.Shadows = range, brightness * Lights.LAMPS, GOLD, false
		made:AddTag("MoodLight")
		made.Parent = on
	end
	return { model = model, part = part, bulb = bulb, crown = crown, glow = glow, light = light }
end

-- the Golden Arch ---------------------------------------------------------------------------------

-- Inside, built onto the door wall: two posts in front of the door's jambs, a stepped arch up to a
-- keystone, the name over it and a crown. `z` runs from the wall (HALF) into the room.
local function inside(k: Kit, origin: CFrame)
	local back = HALF
	local front = HALF - 2.4
	local mid, deep = (front + back) / 2, back - front
	-- the stepped arch, one side: from x0 to x1, y0 to y1
	local steps = { { 8, 9.6, 0, 13 }, { 7, 9.6, 13, 14.6 }, { 5.8, 8.8, 14.6, 15.8 } }
	for _, sx in { -1, 1 } do
		for i, s in steps do
			local x, w, h = sx * (s[1] + s[2]) / 2, s[2] - s[1], s[4] - s[3]
			k.part(if i == 1 then "Post" else "Step", Vector3.new(w, h, deep), x, s[3] + h / 2, mid, GOLD)
			-- the line of light along its inner edge
			local low = if i == 1 then 1.3 else s[3]
			k.part("Edge", Vector3.new(0.3, s[4] - low, 0.3), sx * (s[1] + 0.3), (low + s[4]) / 2, front - 0.08, SHINE, NEON)
			k.part("Ledge", Vector3.new(w - 0.4, 0.22, 0.2), x + sx * 0.2, s[4] - 0.2, front - 0.05, PALE, NEON)
		end
		local x = sx * 8.8
		k.part("Base", Vector3.new(1.5, 0.9, 2.8), x, 0.45, back - 1.4, BLACK, METAL)
		k.part("BaseTrim", Vector3.new(1.55, 0.3, 2.9), x, 1.05, back - 1.45, DEEP, METAL)
		for _, y in { 4.4, 8.4 } do
			k.part("Band", Vector3.new(1.55, 0.45, 2.5), x, y, mid - 0.05, DEEP, METAL)
		end
		for i = 0, 6 do
			k.bulb(sx * 9.2, 2.2 + i * 1.6, front - 0.1)
		end
		k.bulb(sx * 9.1, 13.9, front - 0.1)
		k.bulb(sx * 8.1, 15.3, front - 0.1)
		k.glow("gold_glint", Vector3.new(2, 12, 1), x, 6.5, front - 0.8, "arch")
		k.light(k.part("Lamp", Vector3.new(1.2, 0.5, 1.2), sx * 8.8, 13.25 + 1.6, front - 0.6, PALE, NEON), 13, 1.1)
	end
	k.part("Keystone", Vector3.new(11.6, 0.9, deep), 0, 16.25, mid, GOLD)
	k.part("KeyLight", Vector3.new(11.2, 0.28, 0.3), 0, 16, front - 0.08, SHINE, NEON)
	k.part("SignBack", Vector3.new(12.4, 3.2, 1.6), 0, 18.3, back - 0.8, DEEP, METAL)
	PixelSign.new(k.model, { name = "Name", at = origin * CFrame.new(0, 18.3, back - 1.95) * CFrame.Angles(0, math.pi, 0),
		size = Vector3.new(12, 3, 0.6), title = "SMASH A TOY", rim = GOLD, color = PALE, step = 0.25 })
	for i = 0, 7 do
		k.bulb(-5.6 + i * 1.6, 20.25, back - 1.9)
	end
	k.crown(0, 20.7, back - 1.9, 0.4)
	k.part("Sill", Vector3.new(16.2, 0.06, 1), 0, 0.12, back - 2.9, GOLD, METAL)
	k.glow("gold_dust", Vector3.new(16, 2, 3), 0, 18, front - 1.5, "arch")
	k.glow("gold_glint", Vector3.new(12, 4, 1), 0, 20.5, front - 1.2, "arch")
end

-- Outside, over the hall: tall gold columns framing the whole front, and a stepped crown of an arch
-- climbing from them to the arcade machine on the marquee. `face` is the wall's hall side.
local function outside(k: Kit)
	local face = HALF + THICK
	local door = Layout.door.width
	for _, sx in { -1, 1 } do
		local x = sx * 19.45
		k.part("Column", Vector3.new(1.6, 18.4, 2.2), x, 9.2, face + 2, GOLD)
		k.part("ColumnBase", Vector3.new(2.2, 1, 2.7), x, 0.5, face + 2.2, BLACK, METAL)
		k.part("ColumnFoot", Vector3.new(2, 0.4, 2.5), x, 1.2, face + 2.15, DEEP, METAL)
		for _, dx in { -0.55, 0.55 } do
			k.part("ColumnLight", Vector3.new(0.22, 15.6, 0.22), x + dx, 9.4, face + 3.05, SHINE, NEON)
		end
		for i = 0, 9 do
			k.bulb(x, 2.2 + i * 1.6, face + 3.15)
		end
		-- the climb: from x0 to x1 (mirrored), y0 to y1, z0 to z1 out from the wall
		for i, s in { { 16, 20.25, 18.4, 19.8, 0.9, 3 }, { 12.5, 17, 19.8, 21.2, 0.9, 3 }, { 4.2, 13.5, 21.2, 22.6, 1.4, 2.4 } } do
			local w, h, d = s[2] - s[1], s[4] - s[3], s[6] - s[5]
			local cx = sx * (s[1] + s[2]) / 2
			k.part("Climb", Vector3.new(w, h, d), cx, s[3] + h / 2, face + s[5] + d / 2, GOLD)
			k.part("ClimbLight", Vector3.new(w - 0.6, 0.24, 0.2), cx, s[3] + 0.25, face + s[6] + 0.05, SHINE, NEON)
			for j = 1, math.floor(w / 1.7) do
				k.bulb(sx * (s[1] + (j - 0.5) * w / math.floor(w / 1.7)), s[3] + h - 0.35, face + s[6] + 0.1, 0.45)
			end
			if i == 2 then
				k.crown(sx * 14.75, 21.2, face + 2, 0.34)
			end
		end
		-- gold over the marquee and collars on the cabinet's pillars
		k.part("Crest", Vector3.new(14.4, 0.4, 2.9), sx * 11.2, DOOR_TOP + 5.15, face + 1.45, GOLD, METAL)
		local pillar = sx * (door / 2 + 1.9)
		k.part("Collar", Vector3.new(3.2, 0.55, 3), pillar, 11.3, face + 1.5, GOLD, METAL)
		k.part("Collar", Vector3.new(3.6, 0.45, 3.2), pillar, 1.25, face + 1.6, GOLD, METAL)
		k.light(k.part("ColumnCap", Vector3.new(2.1, 0.6, 2.1), sx * 19.45, 20.1, face + 2.05, PALE, NEON), 20, 1.6)
		k.glow("gold_glint", Vector3.new(2, 16, 2), x, 9.5, face + 3.6, "arch")
	end
	k.part("Sill", Vector3.new(door, 0.04, 0.9), 0, 0.15, face + 0.45, GOLD, METAL)
	k.glow("gold_dust", Vector3.new(38, 3, 3), 0, 20, face + 3.5, "arch")
end

function Gold.arch(parent: Instance, origin: CFrame)
	local k = kit(parent, "Arch", origin)
	inside(k, origin)
	outside(k)
end

-- the Golden Stand --------------------------------------------------------------------------------

-- Round the statue's pedestal (server/Statues gilds the pedestal itself). `at` is its middle on the
-- floor, +Z toward the Arcade, so the arch behind the statue is at -Z.
function Gold.stand(parent: Instance, at: CFrame)
	local k = kit(parent, "GoldStand", at)
	local w = Layout.statuePedestals.size
	local edge = w / 2 + 0.5
	for _, s in { -1, 1 } do
		k.part("Ring", Vector3.new(w + 2, 0.35, 0.95), 0, 0.175, s * edge, GOLD, METAL)
		k.part("Ring", Vector3.new(0.95, 0.35, w), s * edge, 0.175, 0, GOLD, METAL)
		k.part("RingLight", Vector3.new(w + 2, 0.12, 0.2), 0, 0.42, s * (edge + 0.3), SHINE, NEON)
		k.part("RingLight", Vector3.new(0.2, 0.12, w), s * (edge + 0.3), 0.42, 0, SHINE, NEON)
		for _, z in { -1, 1 } do
			-- gold round the column's corners
			k.part("Cladding", Vector3.new(0.8, 1.9, 0.8), s * (w / 2 - 1), 2.34, z * (w / 2 - 1), GOLD)
		end
		-- the lamp posts at the front
		local x = s * edge
		k.part("PostFoot", Vector3.new(0.95, 0.4, 0.95), x, 0.55, edge, BLACK, METAL)
		k.part("Post", Vector3.new(0.55, 4.6, 0.55), x, 3.05, edge, GOLD)
		k.part("PostCollar", Vector3.new(0.85, 0.3, 0.85), x, 5.45, edge, DEEP, METAL)
		k.bulb(x, 6.1, edge, 1.1)
		k.light(k.part("PostLamp", Vector3.new(0.3, 0.3, 0.3), x, 6.9, edge, PALE, NEON), 16, 1.4)
		-- the arch behind the statue: a tall column and three steps in to the middle
		k.part("Spire", Vector3.new(1.1, 13, 1.1), x, 6.85, -edge, GOLD)
		for _, front in { -1, 1 } do
			k.part("SpireLight", Vector3.new(0.26, 12, 0.26), x, 7, -edge + front * 0.6, SHINE, NEON)
		end
		for i, step in { { 3.6, 6.05, 13.35, 14.75 }, { 1.8, 4.6, 14.75, 16.15 } } do
			local cx, wide = s * (step[1] + step[2]) / 2, step[2] - step[1]
			k.part("Halo", Vector3.new(wide, step[4] - step[3], 1.1), cx, (step[3] + step[4]) / 2, -edge, if i == 1 then DEEP else GOLD, if i == 1 then METAL else FOIL)
			for _, front in { -1, 1 } do
				k.bulb(cx, step[3] + 0.7, -edge + front * 0.65, 0.6)
			end
		end
		-- gold frame round the name
		k.part("Frame", Vector3.new(6.2, 0.18, 0.2), 0, 2.34 + s * 0.86, w / 2 - 0.75, SHINE, NEON)
		k.part("Frame", Vector3.new(0.18, 1.54, 0.2), s * 3.01, 2.34, w / 2 - 0.75, SHINE, NEON)
	end
	k.part("HaloTop", Vector3.new(3.6, 1.2, 1.1), 0, 16.75, -edge, GOLD)
	k.crown(0, 17.4, -edge, 0.4)
	k.glow("gold_dust", Vector3.new(w + 1, 1, w + 1), 0, 1.5, 0, "stand")
	k.glow("gold_glint", Vector3.new(w, 12, w), 0, 10, 0, "stand")
end

return Gold
