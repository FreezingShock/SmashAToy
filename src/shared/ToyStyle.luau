-- How a box of a toy's voxels looks as a part, with its trait applied. The smash pad and the claw
-- machine share it, so a toy looks the same in the pit, in the reveal and on the pad.
local Traits = require(script.Parent.Traits)

local ToyStyle = {}

export type Style = { color: Color3, material: Enum.Material, reflectance: number, transparency: number, kind: string }
type Box = { x: number, y: number, z: number, w: number, h: number, d: number, p: number }

local MATERIALS = {
	Trim = Enum.Material.SmoothPlastic,
	Rubber = Enum.Material.Plastic,
	Glass = Enum.Material.Glass,
	Plastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Gem = Enum.Material.Neon,
	Neon = Enum.Material.Neon,
}

function ToyStyle.of(toy: any, box: Box, look: Traits.Look?): Style
	local entry, grid = toy.palette[box.p], toy.grid
	local color, kind = entry.color, entry.kind
	local material = MATERIALS[kind] or Enum.Material.SmoothPlastic
	local reflectance, transparency = 0, if kind == "Glass" then 0.35 else 0
	if look then
		local paint = Traits.paint(look, color, kind, (box.x + box.w / 2) / grid[1], (box.y + box.h / 2) / grid[2],
			(box.z + box.d / 2) / grid[3], box.w * box.h * box.d)
		color, reflectance = paint.color, paint.reflect
		material = if paint.material then (Enum.Material :: any)[paint.material] else material
		transparency = if paint.clear then transparency else 0
	end
	return {
		color = Color3.fromRGB(color[1], color[2], color[3]),
		material = material,
		reflectance = reflectance,
		transparency = transparency,
		kind = kind,
	}
end

return ToyStyle
