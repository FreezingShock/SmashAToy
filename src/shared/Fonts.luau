-- Every font in the game, by what the text is for. Screens read it as Theme.Fonts, signs in the world
-- read it here, so changing a line changes the whole game. All are free fonts published by Roblox.
-- Nate picked the font for each use on 2026-12-22.
local function asset(id: string, weight: Enum.FontWeight?): Font
	return Font.new("rbxassetid://" .. id, weight or Enum.FontWeight.Regular)
end
local function family(name: string, weight: Enum.FontWeight?): Font
	return Font.new("rbxasset://fonts/families/" .. name .. ".json", weight or Enum.FontWeight.Regular)
end

return {
	sign = asset("12187374098"), -- Monoton: window titles, one or two words, 34 px and up
	grand = asset("12187374765", Enum.FontWeight.Heavy), -- Playfair Display Black: only the words of a rebirth, through RebirthTitle
	heading = asset("12187370000"), -- Bungee Inline: headers
	button = asset("113086061264643", Enum.FontWeight.Heavy), -- Londrina Solid: buttons, side labels, small capitals
	value = asset("12187376174", Enum.FontWeight.Bold), -- Teko, through Ui.text or Ui.value, which fit its size: coins, prices, counts, percentages, seconds
	hit = family("Bangers"), -- hits and damage pop-ups
	name = family("FredokaOne"), -- toy, tool and character names, plates, signs in the world
	hint = asset("12187371840"), -- Silkscreen: small hints. Never for values: its 4 looks like a 9
	body = family("Nunito", Enum.FontWeight.Bold), -- full sentences
	chat = family("BuilderSans", Enum.FontWeight.SemiBold), -- what players write: Roblox's own interface font
	talk = asset("12187366657", Enum.FontWeight.SemiBold), -- Lora: what a character says
}
