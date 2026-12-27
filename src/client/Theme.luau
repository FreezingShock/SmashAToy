-- The UI design system's colors, fonts and text effects. Every effect lives here so one that
-- misbehaves in Studio can be fixed or switched off in one place.
-- Design: https://claude.ai/artifact/8snJYksyhZADdL6WU3opUi
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = {}

local function hex(value: string): Color3
	return Color3.fromRGB(
		tonumber(string.sub(value, 1, 2), 16) :: number,
		tonumber(string.sub(value, 3, 4), 16) :: number,
		tonumber(string.sub(value, 5, 6), 16) :: number
	)
end
Theme.hex = hex

Theme.Colors = {
	ink = hex("17102E"), -- outlines
	window = hex("1B1538"),
	card = hex("2A2352"),
	well = hex("0F0B22"), -- bar and pill backs
	dark = hex("120D26"),
	edge = hex("5A5388"),
	text = hex("FFFFFF"),
	soft = hex("D8D0FF"),
	muted = hex("C6BCF5"),
	neon = hex("FFF6FF"),
	cream = hex("FFE866"),
	gold = hex("FFD92E"),
	green = hex("7CFF5B"),
	red = hex("FF4D5E"),
	blue = hex("35D9FF"),
	pink = hex("FF4FD8"),
	orange = hex("FF9A2E"),
}

-- button faces: base, light top and dark lip
-- lime play/buy, cyan equip/prizes, yellow coins, pink brand/shop, orange tools,
-- violet menu, mint rewards, red close, grey unavailable
Theme.Faces = {
	lime = { hex("7CFF5B"), hex("C9FFAE"), hex("1C9A38") },
	cyan = { hex("35D9FF"), hex("B0F4FF"), hex("0E7DBE") },
	yellow = { hex("FFD92E"), hex("FFF3A6"), hex("D98200") },
	pink = { hex("FF4FD8"), hex("FFA6EE"), hex("A81592") },
	orange = { hex("FF9A2E"), hex("FFD595"), hex("C24E08") },
	red = { hex("FF4D5E"), hex("FFA0A8"), hex("AD1430") },
	violet = { hex("8F6BFF"), hex("CDBEFF"), hex("4726BD") },
	blue = { hex("4F8DFF"), hex("B5D0FF"), hex("1C48C4") },
	mint = { hex("2EF0B4"), hex("B4FFE6"), hex("0B9470") },
	grey = { hex("68638F"), hex("8A85B0"), hex("37325C") },
}

-- The REBIRTH window's colors, one set for each rebirth: the first, the second, and so on; the last one
-- is for every rebirth after it. `main` paints rims and tabs, `light` words and sparks, `deep` the bands,
-- `face` the big button.
Theme.Rebirths = {
	{ main = hex("FFC02E"), light = hex("FFF0A8"), deep = hex("3A2408"), face = "yellow" }, -- sunrise gold
	{ main = hex("FF4FC8"), light = hex("FFC2EA"), deep = hex("3A0C32"), face = "pink" },
	{ main = hex("A06BFF"), light = hex("DCC8FF"), deep = hex("210E4A"), face = "violet" },
	{ main = hex("35D9FF"), light = hex("C2F6FF"), deep = hex("08304C"), face = "cyan" },
	{ main = hex("2EF0A0"), light = hex("C4FFE4"), deep = hex("063A28"), face = "mint" },
	{ main = hex("FF6A3D"), light = hex("FFD2B0"), deep = hex("42120A"), face = "orange" },
	{ main = hex("FF7AF0"), light = hex("C8F4FF"), deep = hex("1A0A46"), face = "blue" }, -- cosmic
}

-- The color of a line that is about an icon (StatRow.luau). None is the red of bad news. Traits, sizes and
-- shards have their own colors; an icon that is not here takes the color of the card it is on.
Theme.IconHues = {}
for color, icons in {
	FFD92E = { "coin", "coins", "coin_bag", "worth", "trophy", "star", "shiny", "bonus" },
	["7CFF5B"] = { "up", "level", "luck", "unlock", "deal", "friends", "toys", "grade_win", "plus" },
	["35D9FF"] = { "speed", "claw", "brace", "map", "info", "drill", "next" },
	["5B9BFF"] = { "lock", "search", "blueprint", "room" },
	A06BFF = { "core", "odds", "book", "xp", "skill", "gear" },
	FF4FD8 = { "ticket", "machine", "capsule", "gift", "heart", "vending" },
	FF9A2E = { "bag", "hammer", "double", "timer", "fists", "treat", "scrap" },
	FF7A5C = { "power", "dynamite", "nuke", "fuse", "magnet" },
} do
	for _, icon in icons do
		Theme.IconHues[icon] = hex(color)
	end
end

Theme.Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Fonts")) -- which font is for what

-- Roblox fits a font's whole line into TextSize, and Teko's line is tall: its digits come out a
-- quarter smaller than the other fonts' and a little high. `size` and `drop` make up for that.
Theme.Value = { size = 1.5, drop = 0.11 }

Theme.Shadows = true

-- a soft or hard text shadow (Roblox UIShadow in Text mode)
function Theme.shadow(label: GuiObject, color: Color3, blur: number, offsetY: number?, layer: number?)
	if not Theme.Shadows then
		return
	end
	local shadow = Instance.new("UIShadow")
	shadow.Mode = Enum.ApplyShadowMode.Text
	shadow.Color = color
	shadow.BlurRadius = UDim.new(0, blur)
	shadow.Offset = UDim2.fromOffset(0, offsetY or 0)
	shadow.Transparency = 0
	shadow.ZIndex = layer or -1
	shadow.Parent = label
end

-- a glow around a box, for windows and buttons
function Theme.glow(frame: GuiObject, color: Color3, blur: number, transparency: number?): UIShadow?
	if not Theme.Shadows then
		return nil
	end
	local shadow = Instance.new("UIShadow")
	shadow.Color = color
	shadow.BlurRadius = UDim.new(0, blur)
	shadow.Transparency = transparency or 0.45
	shadow.Parent = frame
	return shadow
end

-- the dark arcade outline around letters; thickness scales with the font
function Theme.outline(label: GuiObject, color: Color3?, thickness: number?)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize
	stroke.Thickness = (thickness or 0.11) / (if (label :: any).FontFace == Theme.Fonts.value then Theme.Value.size else 1)
	stroke.Color = color or Theme.Colors.ink
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
end

function Theme.neon(label: TextLabel, color: Color3)
	label.TextColor3 = Theme.Colors.neon
	Theme.shadow(label, color, 4, 0, -1)
	Theme.shadow(label, color, 12, 0, -2)
	Theme.shadow(label, color, 30, 0, -3)
end

function Theme.gradient(target: GuiObject, stops: { Color3 }, rotation: number?): UIGradient
	local keys = {}
	for i, color in stops do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#stops - 1), color))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(keys)
	gradient.Rotation = rotation or 90
	gradient.Parent = target
	return gradient
end

-- the big yellow-to-pink title look
function Theme.marquee(label: TextLabel)
	label.TextColor3 = Theme.Colors.text
	Theme.gradient(label, { hex("FFF6A8"), hex("FFD92E"), hex("FF9A2E"), Theme.Colors.pink })
	Theme.shadow(label, hex("7A0F6A"), 0, 5, -1)
	Theme.shadow(label, Theme.Colors.pink, 18, 0, -2)
end

return Theme
