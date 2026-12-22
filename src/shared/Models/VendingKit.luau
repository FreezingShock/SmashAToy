-- The shared body of every vending machine. Each rarity file supplies a theme: colours,
-- a marquee name, what sits on top and outside, and how the inside is dressed and stocked.
-- About 8.4 wide, 5.4 deep and 12.6 tall before the crown.
local Spec = require(script.Parent.Spec)

local Kit = {}

-- where stock sits, so themes can line decorations up with it
Kit.Columns = { -2.6, -0.9, 0.8 }
Kit.Shelves = { 4.0, 6.2, 8.4 } -- top surface of each shelf
Kit.Window = { left = -3.6, right = 1.8, bottom = 4.0, top = 10.6 }

local DARK = { 34, 36, 48 }
local STEEL = { 154, 167, 184 }
local GLASS = { 200, 232, 255 }
local GOLD = { 255, 194, 58 }
local PASS = { collide = false }

local function with(extra: { [string]: any }, more: { [string]: any }?): { [string]: any }
	local out = table.clone(extra)
	for key, value in more or {} do
		out[key] = value
	end
	return out
end

export type Theme = {
	title: string,
	body: { number },
	trim: { number },
	accent: { number },
	liner: { number }, -- inside back wall
	bodyMaterial: string?,
	trimMaterial: string?,
	shelf: { [string]: any }?, -- color, material, transparency
	item: (spec: any, x: number, y: number, z: number, index: number) -> (),
	coils: boolean?, -- wire spirals behind the stock
	crown: (spec: any) -> (),
	exterior: ((spec: any) -> ())?,
	interior: ((spec: any) -> ())?,
}

function Kit.build(theme: Theme)
	local spec = Spec.new()
	local box, cyl, ball = spec.box, spec.cyl, spec.ball
	local body, trim, accent = theme.body, theme.trim, theme.accent
	local bm = { material = theme.bodyMaterial or "SmoothPlastic" }
	local tm = { material = theme.trimMaterial or "SmoothPlastic" }

	-- feet and the lower body, built round the delivery bin so the bin is a real hollow
	for _, x in { -3.5, 3.5 } do
		for _, z in { -2, 2 } do
			box("Foot", x, 0.25, z, 1, 0.5, 1, DARK)
		end
	end
	box("BaseBack", 0, 2.1, -1.1, 8, 3.2, 2.8, body, bm)
	box("BaseLeft", -3.5, 2.1, 1.4, 1, 3.2, 2.2, body, bm)
	box("BaseRight", 2.4, 2.1, 1.4, 3.2, 3.2, 2.2, body, bm)
	box("BaseSill", -1.1, 0.85, 1.4, 3.8, 0.7, 2.2, body, bm)
	box("BaseLintel", -1.1, 3.25, 1.4, 3.8, 0.9, 2.2, body, bm)
	box("BinBack", -1.1, 2.0, 0.35, 3.8, 1.6, 0.1, DARK)
	box("BinFloor", -1.1, 1.25, 1.4, 3.8, 0.1, 2.1, STEEL, { material = "Metal" })
	box("BinFlap", -1.1, 2.55, 2.55, 3.6, 0.5, 0.12, GLASS, { material = "Glass", transparency = 0.5 })
	box("BinLip", -1.1, 1.25, 2.6, 4, 0.2, 0.3, trim, tm)
	box("BinLight", -1.1, 2.75, 1.2, 1.6, 0.08, 0.5, accent, { material = "Neon", light = 4 })
	box("BaseBand", 0, 3.85, 0.05, 8.3, 0.3, 5.3, trim, tm)

	-- cabinet walls
	box("Back", 0, 7.5, -2.3, 8, 7, 0.4, body, bm)
	box("LeftWall", -3.8, 7.5, 0.05, 0.4, 7, 4.3, body, bm)
	box("RightColumn", 2.9, 7.5, 0.1, 2.2, 7, 4.8, body, bm)
	box("Ceiling", -0.9, 10.8, 0.1, 5.8, 0.4, 4.8, body, bm)
	for _, x in { -4.05, 4.05 } do
		box("CornerTrim", x, 7.2, 2.4, 0.3, 7.6, 0.4, trim, tm)
		box("CornerTrim", x, 7.2, -2.4, 0.3, 7.6, 0.4, trim, tm)
	end

	-- service side: vent slats, a hatch and the power cable round the back
	for i = 0, 4 do
		box("Vent", 1.6, 1.4 + i * 0.35, -2.55, 3, 0.15, 0.1, DARK)
	end
	box("Hatch", -1.8, 7, -2.55, 3.2, 4.4, 0.1, STEEL, { material = "Metal" })
	ball("HatchLock", -0.5, 7, -2.65, 0.3, GOLD, { material = "Metal" })
	cyl("PowerCable", "y", 3.2, 1.3, -2.65, 2.4, 0.2, DARK, PASS)

	-- display window
	box("Liner", -0.9, 7.3, -2.05, 5.4, 6.6, 0.1, theme.liner)
	box("DisplayFloor", -0.9, 3.9, 0.1, 5.4, 0.2, 4.4, theme.liner)
	box("Window", -0.9, 7.3, 2.4, 5.4, 6.6, 0.1, GLASS, { material = "Glass", transparency = 0.85 })
	box("FrameLeft", -3.75, 7.3, 2.45, 0.3, 6.8, 0.3, trim, tm)
	box("FrameRight", 1.95, 7.3, 2.45, 0.3, 6.8, 0.3, trim, tm)
	box("FrameTop", -0.9, 10.75, 2.55, 6, 0.3, 0.3, trim, tm)
	box("FrameBottom", -0.9, 3.95, 2.55, 6, 0.3, 0.3, trim, tm)
	box("CeilingLight", -0.9, 10.55, 1.4, 4.6, 0.1, 0.5, accent, { material = "Neon", light = 9 })

	-- motor housings for the stock, hidden behind the shelves
	for _, y in Kit.Shelves do
		for _, x in Kit.Columns do
			box("Motor", x, y + 0.45, -1.75, 0.8, 0.7, 0.5, DARK)
		end
	end
	local shelf = theme.shelf or { color = STEEL, material = "Metal" }
	local index = 0
	for row, y in Kit.Shelves do
		if row > 1 then
			box("Shelf", -0.9, y - 0.1, -0.2, 5.4, 0.2, 3.6, shelf.color, {
				material = shelf.material or "SmoothPlastic",
				transparency = shelf.transparency or 0,
			})
		end
		box("PriceRail", -0.9, y - 0.12, 1.66, 5.4, 0.34, 0.1, DARK)
		for _, x in Kit.Columns do
			index += 1
			box("PriceTag", x, y - 0.12, 1.74, 0.7, 0.24, 0.06, accent, { material = "Neon" })
			if theme.coils then
				-- a ring of short wires reads as a spiral from the front
				for turn = 0, 2 do
					local z = -1.3 + turn * 0.55
					box("Coil", x - 0.55, y + 0.55, z, 0.08, 1.1, 0.08, STEEL, { material = "Metal", collide = false })
					box("Coil", x + 0.55, y + 0.55, z, 0.08, 1.1, 0.08, STEEL, { material = "Metal", collide = false })
					box("Coil", x, y + 1.1, z + 0.27, 1.18, 0.08, 0.08, STEEL, { material = "Metal", collide = false })
				end
			end
			theme.item(spec, x, y, 0.7, index)
		end
	end

	-- control column: screen, keypad, coin slot, card reader, change cup
	box("ScreenBezel", 2.9, 9.4, 2.55, 1.8, 1.4, 0.15, DARK)
	box("Screen", 2.9, 9.4, 2.65, 1.5, 1.1, 0.08, accent, { material = "Neon", text = "PICK ME", textColor = DARK })
	box("KeypadPlate", 2.9, 7.6, 2.55, 1.6, 1.8, 0.15, DARK)
	for row = 0, 3 do
		for col = 0, 2 do
			box("Key", 2.45 + col * 0.45, 8.2 - row * 0.4, 2.68, 0.3, 0.28, 0.12, if row == 3 and col == 2 then accent else STEEL)
		end
	end
	box("CoinPlate", 2.45, 6.0, 2.55, 0.6, 0.8, 0.12, GOLD, { material = "Metal" })
	box("CoinSlot", 2.45, 6.0, 2.63, 0.1, 0.5, 0.05, DARK)
	box("CardReader", 3.35, 6.0, 2.6, 0.7, 0.8, 0.25, DARK)
	box("CardLight", 3.35, 6.3, 2.75, 0.4, 0.1, 0.05, { 85, 255, 120 }, { material = "Neon" })
	box("ChangeCup", 2.9, 4.8, 2.6, 1.2, 0.7, 0.3, STEEL, { material = "Metal" })
	box("ChangeHole", 2.9, 4.9, 2.77, 0.9, 0.4, 0.06, DARK)

	-- marquee
	box("Marquee", 0, 11.8, 0.1, 8.4, 1.6, 5, body, bm)
	box("MarqueeFace", 0, 11.8, 2.65, 7.6, 1.3, 0.12, DARK, { text = theme.title, textColor = accent })
	box("TopCap", 0, 12.75, 0.1, 8.7, 0.3, 5.3, trim, tm)
	for i = -3, 3 do
		ball("Bulb", i * 1.15, 11.0, 2.75, 0.24, accent, { material = "Neon", collide = false })
	end

	if theme.exterior then
		theme.exterior(spec)
	end
	if theme.interior then
		theme.interior(spec)
	end
	theme.crown(spec)
	return spec.parts
end

Kit.pass = PASS
Kit.with = with

return Kit
