-- Colored words inside a sentence, for labels with RichText on. The colors follow what a word means:
-- docs/reference/ui.md. Keep them on the shop's own texts; never pass in a player's name.
local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local Rich = {}

function Rich.paint(text: string, color: Color3): string
	return string.format('<font color="#%02X%02X%02X">%s</font>', math.round(color.R * 255), math.round(color.G * 255),
		math.round(color.B * 255), text)
end

-- a face's color, light enough for letters on a dark card
function Rich.tone(hue: string): Color3
	local face = Theme.Faces[hue]
	return if hue == "grey" then C.soft else face[1]:Lerp(face[2], if hue == "red" or hue == "violet" then 0.7 else 0.45)
end

local STRONG = { "three times", "twice as much", "twice as often", "in half the time", "double", "Double", "never", "forever", "gold" }

-- the part of a sentence that says how much: numbers and words like "double"
function Rich.marks(text: string, color: Color3): string
	for _, word in STRONG do
		local from, to = string.find(text, "%f[%a]" .. word .. "%f[%A]")
		if from and to then
			return string.sub(text, 1, from - 1) .. Rich.paint(word, color) .. string.sub(text, to + 1)
		end
	end
	return (string.gsub(text, "%+?%d[%d,%.]*%%?", function(number)
		return Rich.paint(number, color)
	end))
end

return Rich
