-- Writes models as plain boxes for tools/winter/bake.py. Any list of parts will do:
--   local pieces = require("./pieces")
--   pieces.write("/tmp/x.json", { { name = "drift_a", parts = { part, ... } } })   -- Parts of the test engine
-- Frames are { x, y, z, then the rotation row by row }, in studs, from the model's own floor centre.
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local function round(n: number): number
	return math.floor(n * 1e4 + 0.5) / 1e4
end

local function shapeOf(part: any): string
	if part.ClassName == "WedgePart" then
		return "Wedge"
	end
	local shape = part.Shape
	return if shape then shape.Name else "Block"
end

local function piece(part: any): any
	local frame = { part.CFrame:GetComponents() }
	for i, n in frame do
		frame[i] = round(n)
	end
	local c = part.Color
	return {
		size = { round(part.Size.X), round(part.Size.Y), round(part.Size.Z) },
		frame = frame,
		color = { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) },
		shape = shapeOf(part),
	}
end

local pieces = {}

function pieces.write(path: string, models: { { name: string, parts: { any } } })
	local out = {}
	for _, model in models do
		local list = {}
		for _, part in model.parts do
			table.insert(list, piece(part))
		end
		table.insert(out, { name = model.name, pieces = list })
	end
	fs.writeFile(path, serde.encode("json", out))
end

return pieces
