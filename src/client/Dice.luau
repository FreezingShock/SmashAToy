-- The claw's dice as they look: voxel cubes of nine kinds with a glowing picture on every side, built here
-- and moved by client/Drift and client/RollShow. What they are built from is in Shared/Models/DiceModels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local DiceModels = require(Shared:WaitForChild("Models"):WaitForChild("DiceModels"))
local DiceTextures = require(Shared:WaitForChild("DiceTextures"))

local Anim = require(script.Parent.Anim)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local Dice = {}

local WHITE = Color3.new(1, 1, 1)
local SHARES = 5 -- a die's lights change a fifth at a time, one fifth a frame

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function vector(v: { number }): Vector3
	return Vector3.new(v[1], v[2], v[3])
end

-- where each of the six sides sits, seen from the die's middle
local SIDES = {}
for i, side in DiceModels.Sides do
	local out, up = vector(side[1]), vector(side[2])
	SIDES[i] = CFrame.fromMatrix(Vector3.zero, up:Cross(out), up, out)
end

type Piece = { part: Part, at: CFrame, size: Vector3, spec: any?, color: Color3 }

export type Die = {
	model: Model,
	body: Part,
	set: (cf: CFrame, size: number) -> (), -- its middle, and its side in studs; seen after Dice.flush
	show: (side: number, face: string) -> (), -- puts a roll's picture on a side
	land: (face: string) -> (), -- it rolled this: every side says so, and what circles it goes behind
	turn: (side: number) -> CFrame, -- the turn that shows this side toward +Z
	glow: (color: Color3, bright: number) -> (),
	destroy: () -> (),
}

local moving: { BasePart }, frames: { CFrame } = {}, {}

-- moves every die set since the last call, all at once
function Dice.flush()
	if #moving > 0 then
		Workspace:BulkMoveTo(moving, frames, Enum.BulkMoveMode.FireCFrameChanged)
		moving, frames = {}, {}
	end
end

-- a plain part that nothing touches
function Dice.part(name: string, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name, part.Color, part.Material = name, color, material
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = parent
	return part
end

-- moves one more part with the dice, in the same call
function Dice.move(part: BasePart, cf: CFrame)
	table.insert(moving, part)
	table.insert(frames, cf)
end

-- `kind` is its place in DiceKinds.List. `faces` are the rolls on its sides to begin with.
function Dice.new(kind: number, faces: { string }, parent: Instance): Die
	local look = DiceKinds.get(kind)
	local lite = Particles.phone()
	local model = Instance.new("Model")
	model.Name = "Die"
	local pieces: { Piece } = {}
	local function add(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Piece
		local piece: Piece = { part = Dice.part(name, color, material, model), at = at, size = size, color = color }
		table.insert(pieces, piece)
		return piece
	end

	local alive: { Piece } = {} -- those with lights that change
	local body: Part
	for _, spec in DiceModels.parts(look.id) do
		if spec.extra and lite then
			continue
		end
		local rot = spec.rot or { 0, 0, 0 }
		local piece = add(spec.name or "Trim", vector(spec.size), CFrame.new(vector(spec.pos)) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])),
			rgb(spec.color), (Enum.Material :: any)[spec.material])
		piece.part.Transparency = spec.clear or 0
		if spec.shape then
			piece.part.Shape = (Enum.PartType :: any)[spec.shape]
		end
		if spec.turn or spec.bob or spec.hue or spec.pulse then
			piece.spec = spec
			if spec.hue or spec.pulse then
				table.insert(alive, piece)
			end
		end
		if spec.name == "Body" then
			body = piece.part
		end
	end

	local surface = DiceTextures[look.id]
	local skins: { Texture } = {}
	local function skin(part: Part, face: Enum.NormalId, clear: number)
		local texture = Instance.new("Texture")
		texture.Texture, texture.Face, texture.Transparency = surface.id, face, clear
		texture.Parent = part
		table.insert(skins, texture)
	end
	if surface.id ~= "" then
		for _, face in Enum.NormalId:GetEnumItems() do
			skin(body, face, 0)
		end
	end

	-- the sides: a plate and enough boxes for the busiest picture
	local sides = {}
	for i = 1, 6 do
		local plate = add("Plate", Vector3.new(DiceModels.Plate, DiceModels.Plate, 0.05), SIDES[i] * CFrame.new(0, 0, DiceModels.PlateAt), WHITE, Enum.Material.SmoothPlastic)
		if surface.id ~= "" then
			skin(plate.part, Enum.NormalId.Back, 0.72) -- a side's way out is its plate's back
		end
		sides[i] = { plate = plate, ink = {} :: { Piece } }
	end

	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = rgb(look.glow), 1.4, 5, false
	light.Parent = body
	model.PrimaryPart = body
	model.Parent = parent

	local sized = 0
	local function fit(piece: Piece)
		piece.part.Size = piece.size * sized
	end
	local share = 0
	local landed: number? = nil -- since when what circles it moves back, off its front
	local die: Die = {
		model = model,
		body = body,
		set = function(cf: CFrame, size: number)
			-- parts only change size when it can be seen: that costs far more than moving them
			if math.abs(size - sized) > sized * 0.015 then
				sized = size
				for _, piece in pieces do
					fit(piece)
				end
				for _, texture in skins do
					texture.StudsPerTileU, texture.StudsPerTileV = size, size
				end
				light.Range = math.min(60, size * 6)
			end
			local clock = os.clock()
			local still = Anim.reduced()
			local behind = if landed then math.min(1, (clock - landed) / 0.3) * -0.72 else 0
			for _, piece in pieces do
				local at, spec = piece.at, piece.spec
				if spec and not still then
					if spec.turn then
						at = CFrame.fromAxisAngle(vector(spec.turn), clock * spec.speed) * at
					end
					if spec.bob then
						local out = at.Position
						at += out.Unit * (spec.bob * math.sin(clock * 5 + (spec.pulse or 0)))
					end
				end
				if spec and spec.turn then
					at += Vector3.new(0, 0, behind)
				end
				table.insert(moving, piece.part)
				table.insert(frames, cf * (at.Rotation + at.Position * size))
			end
			share = share % SHARES + 1
			local calm = Settings.on("calm")
			for i = share, #alive, SHARES do
				local piece = alive[i]
				local spec = piece.spec
				if spec.hue then
					piece.part.Color = Color3.fromHSV((spec.hue + clock * 0.25) % 1, 0.72, 1)
				elseif not calm then
					piece.part.Color = piece.color:Lerp(WHITE, 0.3 + 0.3 * math.sin(clock * 6 + spec.pulse))
				end
			end
			if surface.flow and #skins > 0 and not still then
				for i = share, #skins, SHARES do
					skins[i].OffsetStudsU, skins[i].OffsetStudsV = clock * surface.flow[1] % 1 * size, clock * surface.flow[2] % 1 * size
				end
			end
		end,
		show = function(side: number, face: string)
			local place = sides[side]
			local roll = DiceKinds.roll(face) :: DiceKinds.Roll
			place.plate.part.Color = rgb(roll.color)
			place.plate.part.Material = if roll.lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			local cell = DiceModels.Cell
			local boxes = DiceModels.Boxes[face]
			for i = 1, math.max(#boxes, #place.ink) do
				local rect, piece = boxes[i], place.ink[i]
				if not rect then
					piece.part.Transparency = 1
					continue
				end
				piece = piece or add("Pixel", Vector3.one, CFrame.identity, WHITE, Enum.Material.Neon)
				place.ink[i] = piece
				piece.part.Transparency = 0
				piece.part.Color = rgb(DiceModels.ink(roll, rect.bright))
				piece.size = Vector3.new(rect.w * cell, rect.h * cell, 0.05)
				piece.at = SIDES[side] * CFrame.new(rect.x * cell, rect.y * cell, DiceModels.InkAt)
				fit(piece)
			end
		end,
		land = function() end,
		turn = function(side: number): CFrame
			return SIDES[side]:Inverse()
		end,
		glow = function(color: Color3, bright: number)
			light.Color, light.Brightness = color, bright
		end,
		destroy = function()
			model:Destroy()
		end,
	}
	die.land = function(face: string)
		landed = os.clock()
		for _, side in sides do -- a clean plate under the picture
			local over = side.plate.part:FindFirstChildOfClass("Texture")
			if over then
				over.Transparency = 1
			end
		end
		for i = 1, if lite then 3 else 6 do
			die.show(i, face)
		end
	end
	for i = 1, 6 do
		-- a phone draws three pictures, on the sides a resting die shows
		die.show(i, if lite and i > 3 then "hold" else faces[i] or "hold")
	end
	return die
end

-- the color a roll glows with
function Dice.color(face: string): Color3
	local roll = DiceKinds.roll(face) :: DiceKinds.Roll
	return if face == "hold" or face == "divine" then rgb(roll.color) else rgb(roll.color):Lerp(rgb(roll.ink), 0.45)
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
