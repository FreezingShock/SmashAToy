-- Pure: the winter season. `Winter.enabled` is the one switch: false gives back the hall and the
-- Arcades exactly as they are the rest of the year. Read it when something is built, never at the top
-- of a file, so a test or a preview can turn it on first.
local Winter = {}

Winter.enabled = true

-- Whether the characters and workers dress for the snow (Nate). Set false and everyone is back in
-- their usual clothes; the rest of the season stays. Read through `Winter.dressed()`.
Winter.outfits = true

function Winter.dressed(): boolean
	return Winter.enabled and Winter.outfits
end

export type RGB = { number }

-- colors as { r, g, b }, the way model specs write them
Winter.SNOW = { { 246, 250, 255 }, { 236, 244, 255 }, { 226, 238, 255 } } -- the top layer, and the ones under it
Winter.ICE = { { 214, 240, 255 }, { 170, 220, 255 } } -- the thick end of an icicle, and its tip
Winter.FROST = { 190, 228, 226 }
Winter.PINE = { { 28, 104, 82 }, { 38, 128, 96 }, { 52, 148, 110 } }
Winter.RED = { 226, 50, 64 }
Winter.GOLD = { 255, 196, 50 }
Winter.CYAN = { 70, 225, 255 }
Winter.WHITE = { 240, 244, 255 }
Winter.WIRE = { 30, 52, 44 }
Winter.BULBS = { { 70, 225, 255 }, { 240, 250, 255 }, { 255, 70, 80 }, { 255, 200, 60 } } -- cyan, ice white, red, gold

function Winter.color(rgb: RGB): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

return Winter
