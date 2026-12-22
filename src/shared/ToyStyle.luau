-- How a toy's palette entry looks as a part. The smash pad and the claw machine share it, so a
-- toy looks the same in the pit, in the reveal and on the pad.
local ToyStyle = {}

local MATERIALS = {
	Trim = Enum.Material.SmoothPlastic,
	Rubber = Enum.Material.Plastic,
	Glass = Enum.Material.Glass,
	Plastic = Enum.Material.SmoothPlastic,
	Metal = Enum.Material.Metal,
	Gem = Enum.Material.Neon,
	Neon = Enum.Material.Neon,
}

function ToyStyle.of(toy: any, paletteIndex: number): (Color3, Enum.Material, string)
	local entry = toy.palette[paletteIndex]
	local c = entry.color
	return Color3.fromRGB(c[1], c[2], c[3]), MATERIALS[entry.kind] or Enum.Material.SmoothPlastic, entry.kind
end

return ToyStyle
