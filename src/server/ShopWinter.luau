-- The walk-in shops at Christmas: snow on the roof with icicles growing out of it, fairy lights,
-- candy-cane columns, a garland and a wreath, snow on the signs, and presents by the door. Built by
-- server/Shops only while Winter.enabled is on. Shapes are WinterKit's where it has one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Winter = require(Shared.Winter)
local Kit = require(Shared.WinterKit)
local WinterShell = require(script.Parent.WinterShell)

local V, at = Vector3.new, CFrame.new

local ShopWinter = {}

local function add(out: { any }, size: Vector3, frame: CFrame, color: Color3, material: string?): any
	local piece = { size = size, at = frame, color = color, material = material or "SmoothPlastic", kind = "trim" }
	table.insert(out, piece)
	return piece
end

-- candy stripes round a square column: thin rings proud of it, red over white
local function cane(out: { any }, frame: CFrame, from: number, to: number)
	local y = from
	local i = 0
	while y < to do
		add(out, V(1.56, 0.7, 1.56), frame * at(0, y + 0.35, 0) * CFrame.Angles(0, 0, 0), Winter.color(if i % 2 == 0 then Winter.RED else Winter.WHITE))
		y += 0.7
		i += 1
	end
end

-- a pine rope along the front, with baubles on it
local function garland(out: { any }, frame: CFrame, a: Vector3, b: Vector3, sag: number, seed: number)
	local dice = Random.new(seed)
	local steps = math.floor((b - a).Magnitude / 0.9)
	for i = 0, steps do
		local t = i / steps
		local spot = a:Lerp(b, t) - V(0, 4 * sag * t * (1 - t), 0)
		add(out, V(1, 0.6 + 0.02 * (i % 3), 0.55 + 0.015 * (i % 2)), frame * at(spot) * CFrame.Angles(dice:NextNumber(-0.25, 0.25), dice:NextNumber(-0.3, 0.3), dice:NextNumber(-0.4, 0.4)),
			Winter.color(Winter.PINE[i % 3 + 1]), "Grass")
		if i % 3 == 1 then
			add(out, V(0.42, 0.42, 0.42), frame * at(spot + V(0, -0.34, 0.36)), Winter.color(if i % 6 == 1 then Winter.RED else Winter.GOLD), "Metal")
		end
	end
end

-- a ring of pine with a red bow, facing +Z
local function wreath(out: { any }, frame: CFrame, radius: number)
	for i = 0, 11 do
		local turn = i / 12 * 2 * math.pi
		add(out, V(radius * 0.62, radius * 0.45, 0.5 + 0.02 * (i % 4)), frame * CFrame.Angles(0, 0, turn) * at(0, radius, 0.012 * i), Winter.color(Winter.PINE[i % 3 + 1]), "Grass")
		if i % 3 == 0 then
			add(out, V(0.28, 0.28, 0.28), frame * CFrame.Angles(0, 0, turn + 0.2) * at(0, radius, 0.42), Winter.color(Winter.GOLD), "Metal")
		end
	end
	local red = Winter.color(Winter.RED)
	add(out, V(0.5, 0.5, 0.4), frame * at(0, -radius, 0.45), red)
	for _, s in { -1, 1 } do
		add(out, V(0.9, 0.5, 0.25), frame * at(s * 0.6, -radius + 0.1, 0.46) * CFrame.Angles(0, 0, s * 0.5), red)
		add(out, V(0.34, 1.1, 0.2), frame * at(s * 0.3, -radius - 0.65, 0.44) * CFrame.Angles(0, 0, s * 0.35), red)
	end
end

local function present(out: { any }, frame: CFrame, size: number, color: Winter.RGB, ribbon: Winter.RGB)
	add(out, V(size, size, size), frame * at(0, size / 2, 0), Winter.color(color))
	add(out, V(size * 0.2, size + 0.04, size + 0.04), frame * at(0, size / 2, 0), Winter.color(ribbon), "Metal")
	add(out, V(size + 0.06, size + 0.06, size * 0.16), frame * at(0, size / 2, 0), Winter.color(ribbon), "Metal")
	for _, s in { -1, 1 } do
		add(out, V(size * 0.34, size * 0.18, size * 0.22), frame * at(s * size * 0.18, size + size * 0.12, 0) * CFrame.Angles(0, 0, s * 0.45), Winter.color(ribbon), "Metal")
	end
end

function ShopWinter.pieces(frame: CFrame, spec: any, n: number): { any }
	local out = {}
	local w, d, h = spec.w, spec.d, spec.h
	local top = h + 1.2 -- the roof trim's top
	-- the cap stops short of the back, where the other shop's roof begins
	Kit.snowCap(out, frame * at(0, top, 0.5), w + 1.4, d + 0.2, { seed = 40 + n, thick = 0.85, over = 0.3, mounds = 3 })
	local function world(x: number, y: number, z: number): Vector3
		return (frame * at(x, y, z)).Position
	end
	local function icicles(ax: number, az: number, bx: number, bz: number, long: number, seed: number)
		Kit.icicles(out, world(ax, h + 0.8, az), world(bx, h + 0.8, bz), { seed = seed, long = long, gap = 0.95, bunch = 0.4 })
	end
	icicles(-w / 2, d / 2 + 0.82, w / 2, d / 2 + 0.82, 1.6, 60 + n)
	for _, s in { -1, 1 } do
		icicles(s * (w / 2 + 0.62), -d / 2 + 1, s * (w / 2 + 0.62), d / 2, 2.2, 62 + n + s)
		local post = s * (w / 2 - 0.7)
		Kit.lights(out, world(post, h - 1.7, d / 2 + 0.85), world(0, h - 1.7, d / 2 + 0.85), 0.9, { seed = n + s, gap = 1.4, size = 0.36 })
		Kit.lights(out, world(s * (w / 2 + 0.35), h - 0.6, d / 2 - 0.5), world(s * (w / 2 + 0.35), h - 0.6, 0), 1.2, { seed = n * 2 + s, gap = 1.6, size = 0.36 })
		cane(out, frame * at(s * (w / 2 - 0.7), 0, d / 2 - 0.7), 5.8, h - 1.2)
	end
	garland(out, frame, V(-w / 2 + 1.4, h - 6.3, d / 2 + 0.1), V(-12.6, h - 6.3, d / 2 + 0.1), 0.5, n)
	garland(out, frame, V(12.6, h - 6.3, d / 2 + 0.1), V(w / 2 - 1.4, h - 6.3, d / 2 + 0.1), 0.5, n + 5)
	wreath(out, frame * at(-13.8, h - 3.4, d / 2 + 0.4), 1.15)
	wreath(out, frame * at(13.8, h - 3.4, d / 2 + 0.4), 1.15)
	wreath(out, frame * at(0, h - 2.7, d / 2 + 0.75), 0.95)
	-- snow along the name board, either side of the big model on it
	for _, x in { -8, 8 } do
		Kit.snowCap(out, frame * at(x, h + 4.9, d / 2 - 0.2), 5.4, 0.5, { seed = 70 + n + x, thick = 0.4, over = 0.1, mounds = 1 })
	end
	-- presents by both columns
	for _, s in { -1, 1 } do
		local foot = frame * at(s * (w / 2 - 2.4), 0.12, d / 2 - 0.6)
		present(out, foot * CFrame.Angles(0, s * 0.3, 0), 1.5, Winter.RED, Winter.GOLD)
		present(out, foot * at(-s * 1.5, 0, 0.3) * CFrame.Angles(0, -s * 0.4, 0), 1, Winter.CYAN, Winter.WHITE)
	end
	return out
end

function ShopWinter.build(shop: Instance, frame: CFrame, spec: any)
	local folder = Instance.new("Folder")
	folder.Name = "Winter"
	folder.Parent = shop
	WinterShell.place(folder, ShopWinter.pieces(frame, spec, if spec.stock == "tools" then 1 else 2))
end

return ShopWinter
