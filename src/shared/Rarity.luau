-- The rarity ladder, lowest first. Names and text colours follow Hypixel SkyBlock's tiers.
-- SkyBlock's Common is white; `trim` is the colour to use where pure white would not read.
local Rarity = {}

Rarity.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine" }

Rarity.Info = {
	Common = { color = { 255, 255, 255 }, trim = { 190, 196, 204 } },
	Uncommon = { color = { 85, 255, 85 }, trim = { 85, 255, 85 } },
	Rare = { color = { 85, 85, 255 }, trim = { 85, 85, 255 } },
	Epic = { color = { 170, 0, 170 }, trim = { 170, 0, 170 } },
	Legendary = { color = { 255, 170, 0 }, trim = { 255, 170, 0 } },
	Mythic = { color = { 255, 85, 255 }, trim = { 255, 85, 255 } },
	Divine = { color = { 85, 255, 255 }, trim = { 85, 255, 255 } },
}

return Rarity
