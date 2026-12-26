-- The rarity ladder, lowest first. Names and text colours follow Hypixel SkyBlock's tiers.
-- SkyBlock's Common is white; `trim` is the colour to use where pure white would not read.
local Rarity = {}

Rarity.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine" }

-- Past Divine (Nate): no machine of their own. They drop from a Divine machine once a player has rebirthed
-- often enough (Economy.Beyond). `Order` stays the seven machine rarities; `All` is every rarity a toy can be.
Rarity.Beyond = { "Astral", "Primal", "Abyssal", "Eternal", "Paradox", "Infinite", "Cosmic", "Singularity" }
Rarity.All = table.clone(Rarity.Order)
for _, name in Rarity.Beyond do
	table.insert(Rarity.All, name)
end

Rarity.Info = {
	Common = { color = { 255, 255, 255 }, trim = { 190, 196, 204 } },
	Uncommon = { color = { 85, 255, 85 }, trim = { 85, 255, 85 } },
	Rare = { color = { 85, 85, 255 }, trim = { 85, 85, 255 } },
	Epic = { color = { 170, 0, 170 }, trim = { 170, 0, 170 } },
	Legendary = { color = { 255, 170, 0 }, trim = { 255, 170, 0 } },
	Mythic = { color = { 255, 85, 255 }, trim = { 255, 85, 255 } },
	Divine = { color = { 85, 255, 255 }, trim = { 85, 255, 255 } },
	Astral = { color = { 255, 242, 168 }, trim = { 255, 232, 140 } },
	Primal = { color = { 255, 59, 48 }, trim = { 255, 70, 48 } },
	Abyssal = { color = { 0, 214, 178 }, trim = { 0, 214, 178 } },
	Eternal = { color = { 255, 128, 168 }, trim = { 255, 128, 168 } },
	Paradox = { color = { 240, 240, 255 }, trim = { 232, 230, 250 } },
	Infinite = { color = { 255, 94, 122 }, trim = { 170, 120, 255 } },
	Cosmic = { color = { 127, 168, 255 }, trim = { 127, 168, 255 } },
	Singularity = { color = { 255, 176, 46 }, trim = { 255, 150, 24 } },
}

return Rarity
