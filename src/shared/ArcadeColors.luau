-- The one colour each player's Arcade is known by, in room-number order. The entrance, its sign
-- and the accents inside read it here. All are kept apart from the seven rarity colours.
export type ArcadeColor = { name: string, color: Color3 }

local ArcadeColors = {}

ArcadeColors.List = {
	{ name = "Red", color = Color3.fromHex("#FF2D3C") },
	{ name = "Sky", color = Color3.fromHex("#1E96FF") },
	{ name = "Yellow", color = Color3.fromHex("#FFDC1E") },
	{ name = "Lime", color = Color3.fromHex("#A5F514") },
	{ name = "Rose", color = Color3.fromHex("#FF4691") },
	{ name = "Teal", color = Color3.fromHex("#00BE9B") },
} :: { ArcadeColor }

function ArcadeColors.of(room: number): Color3
	return ArcadeColors.List[(room - 1) % #ArcadeColors.List + 1].color
end

return ArcadeColors
