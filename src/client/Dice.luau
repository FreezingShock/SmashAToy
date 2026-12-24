-- The claw's dice as they look: chunky voxel cubes with a glowing picture on every face, built here and
-- moved by client/Drift. What a face does is in Shared/Drift.
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.Theme)

local Dice = {}

local PICTURES = {
	up = { "..#..", ".###.", "#.#.#", "..#..", "..#.." },
	down = { "..#..", "..#..", "#.#.#", ".###.", "..#.." },
	left = { "..#..", ".#...", "#####", ".#...", "..#.." },
	right = { "..#..", "...#.", "#####", "...#.", "..#.." },
	hold = { "#...#", ".#.#.", "..#..", ".#.#.", "#...#" },
	gold = { "..#..", ".###.", "#####", ".###.", "..#.." },
	pull = { ".###.", "#...#", "#.#.#", "#...#", ".###." },
	star = { "..#..", "..#..", "#####", ".###.", "#...#" },
}
-- each face's plate and the picture on it
local FACES: { [string]: { plate: Color3, ink: Color3 } } = {
	up = { plate = Theme.hex("E8365D"), ink = Theme.hex("FFF4F6") },
	down = { plate = Theme.hex("E8365D"), ink = Theme.hex("FFF4F6") },
	left = { plate = Theme.hex("E8365D"), ink = Theme.hex("FFF4F6") },
	right = { plate = Theme.hex("E8365D"), ink = Theme.hex("FFF4F6") },
	hold = { plate = Theme.hex("B9C4EE"), ink = Theme.hex("2B2A55") },
	gold = { plate = Theme.hex("B57A00"), ink = Theme.hex("FFE066") },
	pull = { plate = Theme.hex("0B6E8E"), ink = Theme.hex("7FF0FF") },
	star = { plate = Theme.hex("6A2FC4"), ink = Theme.hex("F1DCFF") },
}
-- the glow along a die's edges, by its kind
Dice.Rims = {
	basic = Theme.hex("DCE4FF"),
	steel = Theme.hex("7FB4E8"),
	gold = Theme.hex("FFC93C"),
	cosmic = Theme.hex("C77BFF"),
}

-- where each of the six faces sits: its way out, and its picture's up
local SIDES = {
	{ Vector3.zAxis, Vector3.yAxis },
	{ Vector3.xAxis, Vector3.yAxis },
	{ -Vector3.zAxis, Vector3.yAxis },
	{ -Vector3.xAxis, Vector3.yAxis },
	{ Vector3.yAxis, -Vector3.zAxis },
	{ -Vector3.yAxis, Vector3.zAxis },
}

local function sideFrame(i: number): CFrame
	local out, up = SIDES[i][1], SIDES[i][2]
	return CFrame.fromMatrix(Vector3.zero, up:Cross(out), up, out)
end

export type Die = {
	model: Model,
	set: (cf: CFrame, size: number) -> (), -- its middle, and its side in studs
	turn: (face: string) -> CFrame, -- the turn that shows this face toward +Z
	glow: (color: Color3, bright: number) -> (),
	destroy: () -> (),
}

-- `faces` are the six names of its kind, `rim` that kind's colour
function Dice.new(faces: { string }, rim: Color3, parent: Instance): Die
	local model = Instance.new("Model")
	model.Name = "Die"
	local parts: { { part: BasePart, at: CFrame, size: Vector3 } } = {}
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name, part.Color, part.Material = name, color, material
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Parent = model
		table.insert(parts, { part = part, at = at, size = size })
		return part
	end
	-- all sizes are shares of the die's side
	local body = add("Body", Vector3.new(0.92, 0.92, 0.92), CFrame.identity, Theme.hex("15122E"), Enum.Material.SmoothPlastic)
	for i = 1, 6 do
		local face = faces[i] or "hold"
		local side, look = sideFrame(i), FACES[face]
		add("Plate", Vector3.new(0.78, 0.78, 0.06), side * CFrame.new(0, 0, 0.45), look.plate, Enum.Material.SmoothPlastic)
		for row, line in PICTURES[face] do
			for column = 1, 5 do
				if string.sub(line, column, column) == "#" then
					add("Pixel", Vector3.new(0.12, 0.12, 0.06), side * CFrame.new((column - 3) * 0.125, (3 - row) * 0.125, 0.49),
						look.ink, Enum.Material.Neon)
				end
			end
		end
	end
	-- twelve lit edges
	for _, a in { -0.46, 0.46 } do
		for _, b in { -0.46, 0.46 } do
			add("Edge", Vector3.new(1, 0.08, 0.08), CFrame.new(0, a, b), rim, Enum.Material.Neon)
			add("Edge", Vector3.new(0.08, 1, 0.08), CFrame.new(a, 0, b), rim, Enum.Material.Neon)
			add("Edge", Vector3.new(0.08, 0.08, 1), CFrame.new(a, b, 0), rim, Enum.Material.Neon)
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = rim, 1, 5, false
	light.Parent = body
	model.PrimaryPart = body
	model.Parent = parent

	return {
		model = model,
		set = function(cf: CFrame, size: number)
			for _, entry in parts do
				entry.part.Size = entry.size * size
				entry.part.CFrame = cf * (entry.at.Rotation + entry.at.Position * size)
			end
			light.Range = size * 6
		end,
		turn = function(face: string): CFrame
			local i = table.find(faces, face) or 1
			return sideFrame(i):Inverse()
		end,
		glow = function(color: Color3, bright: number)
			light.Color, light.Brightness = color, bright
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

-- the colour a face glows with
function Dice.color(face: string): Color3
	local look = FACES[face]
	return if face == "hold" then look.plate else look.plate:Lerp(look.ink, 0.45)
end

-- the place in the world that is drawn at x, y of the screen (pixels), `depth` studs ahead of the camera,
-- and how many studs one pixel covers there
function Dice.at(x: number, y: number, depth: number): (CFrame, number)
	local camera = Workspace.CurrentCamera
	local view = camera.ViewportSize
	local high = 2 * depth * math.tan(math.rad(camera.FieldOfView) / 2)
	local pixel = high / view.Y
	return camera.CFrame * CFrame.new((x - view.X / 2) * pixel, (view.Y / 2 - y) * pixel, -depth), pixel
end

return Dice
