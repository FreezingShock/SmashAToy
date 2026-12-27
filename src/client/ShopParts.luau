-- The Robux shop's own furniture: the tiles that are picked, the section ribbons and the two strips.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarity = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rarity"))
local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))

local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Icons = require(script.Parent.Icons)
local Rich = require(script.Parent.Rich)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ShopParts = {}

export type Tile = {
	button: TextButton,
	body: Frame, -- put what goes on it in here, at ZIndex 3
	light: (on: boolean, dim: boolean?) -> (), -- picked or not; dim when it can't be
}

-- A thing to pick one of: a section, who it is for, a friend. Its edge turns white and it glows while picked.
function ShopParts.tile(props: { [string]: any }, hue: string, lip: number, press: () -> ()): Tile
	local button, body = Anim.tile(props, { hover = 1.03, press = 0.95 })
	body.BackgroundTransparency = 1
	local color = Theme.Faces[hue][1]
	local panel = BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = body }, color, color:Lerp(C.ink, 0.74), lip, 2)
	local glow = Theme.glow(panel.root, color, 14, 1)
	button.Activated:Connect(function()
		Ui.onPress()
		press()
	end)
	return {
		button = button,
		body = body,
		light = function(on, dim)
			panel.paint(if on then C.text elseif dim then color:Lerp(C.card, 0.7) else color, color:Lerp(C.ink, if on then 0.38 elseif dim then 0.88 else 0.74))
			if glow then
				glow.Transparency = if on then 0.3 else 1
			end
		end,
	}
end

-- an icon and one or two lines of words across a tile or a plate
function ShopParts.words(parent: Instance, height: number, icon: string?, title: string, size: number, sub: string?): (TextLabel, TextLabel?)
	local left = 10
	if icon then
		local art = height - (if height < 50 then 8 else 14)
		local picture = Icons.new(icon, art, parent)
		picture.Name = "Icon"
		picture.Position = UDim2.fromOffset(6, math.floor((height - art) / 2))
		picture.ZIndex = 3
		left = art + 12
	end
	local small = math.floor(size * 0.74)
	local top = if sub then math.floor((height - size - small - 4) / 2) else 0
	local name = Ui.text({ Name = "Title", Position = UDim2.fromOffset(left, top), Size = UDim2.new(1, -left - 8, 0, if sub then size + 3 else height),
		FontFace = Theme.Fonts.button, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = title, ZIndex = 3, Parent = parent })
	local line: TextLabel? = nil
	if sub then
		line = Ui.text({ Name = "Sub", Position = UDim2.fromOffset(left, top + size + 3), Size = UDim2.new(1, -left - 8, 0, small + 4), FontFace = Theme.Fonts.body,
			TextSize = small, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd, Text = sub, ZIndex = 3, Parent = parent })
	end
	return name, line
end

function ShopParts.ribbonHeight(compact: boolean): number
	return if compact then 30 else 46
end

-- a section's title across the page: its icon, its name and a short note that may hold Rich colors
function ShopParts.ribbon(parent: Frame, compact: boolean, width: number, section: any, note: string, shine: Shine.Group)
	local height = ShopParts.ribbonHeight(compact)
	local face = Theme.Faces[section.face]
	local panel = BookParts.panel({ Name = "Ribbon", Size = UDim2.fromOffset(width, height), Parent = parent }, face[1], face[3]:Lerp(C.ink, 0.35),
		if compact then 4 else 6, if compact then 2 else 3)
	local art = if compact then 26 else 42
	local icon = Icons.new(section.icon, art, panel.root)
	icon.Position = UDim2.fromOffset(if compact then 8 else 12, math.floor((height - art) / 2) - 1)
	icon.ZIndex = 3
	local title = Ui.text({ Position = UDim2.fromOffset(art + (if compact then 14 else 22), 0), Size = UDim2.new(1, -art - 30, 1, if compact then -3 else -5),
		FontFace = Theme.Fonts.heading, TextSize = if compact then 18 else 28, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = section.title, ZIndex = 3, Parent = panel.root })
	Theme.gradient(title, { C.text, face[2] })
	Theme.outline(title)
	Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if compact then -12 else -18, 0, 0), Size = UDim2.new(0.6, 0, 1, if compact then -3 else -5),
		FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 17, RichText = true, TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false, Text = note, ZIndex = 3, Parent = panel.root })
	shine.glint(panel.root, { every = 7, strength = 0.35, zIndex = 2 })
end

function ShopParts.growthHeight(compact: boolean): number
	return if compact then 58 else 92
end

-- How much the coins in the shop have grown with this player, and what the next claw machine brings. Returns what updates it.
function ShopParts.growth(parent: Frame, compact: boolean, width: number, store: any, shine: Shine.Group): (store: any) -> ()
	local height = ShopParts.growthHeight(compact)
	local panel = BookParts.panel({ Name = "Growth", Size = UDim2.fromOffset(width, height), Parent = parent }, C.gold, C.gold:Lerp(C.ink, 0.8),
		if compact then 5 else 8, if compact then 2 else 3)
	local art = if compact then 40 else 66
	local icon = Icons.new("coin_bag", art, panel.root)
	icon.Position, icon.ZIndex = UDim2.fromOffset(if compact then 8 else 14, math.floor((height - art) / 2) - 2), 3
	shine.sparkles(icon, { count = 2, color = C.cream, size = if compact then 12 else 18 })
	shine.glint(panel.root, { every = 6, strength = 0.35, zIndex = 2 })
	local left = art + (if compact then 18 else 28)
	-- how many times more, big on the right
	local times = Ui.text({ Name = "Times", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if compact then -12 else -22, 0, 0),
		Size = UDim2.new(0, if compact then 64 else 120, 1, if compact then -6 else -10), FontFace = Theme.Fonts.value, TextSize = if compact then 30 else 50,
		TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = panel.root })
	Theme.outline(times)
	local room = width - left - (if compact then 84 else 150)
	local title = Ui.text({ Position = UDim2.fromOffset(left, if compact then 6 else 10), Size = UDim2.fromOffset(room, if compact then 18 else 28),
		TextSize = if compact then 14 else 22, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 3, Parent = panel.root })
	local about = Ui.text({ Position = UDim2.fromOffset(left, if compact then 23 else 38), Size = UDim2.fromOffset(room, if compact then 14 else 20),
		FontFace = Theme.Fonts.body, TextSize = if compact then 10.5 else 15, TextColor3 = C.soft, RichText = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false, ZIndex = 3, Parent = panel.root })
	local bar, fill = Ui.bar(panel.root, UDim2.fromOffset(left, if compact then 40 else 62), UDim2.fromOffset(room, if compact then 7 else 12), "yellow")
	bar.ZIndex = 3
	local function update(now: any)
		local tier = now.tier
		local times_ = Store.growth(tier)
		times.Text = "x" .. times_
		title.Text = if tier > 1 then "Your deals hold more coins" else "Deals grow with you"
		if tier < #Rarity.Order then
			local following = Rich.paint(Rarity.Order[tier + 1], Color3.fromRGB(table.unpack(Rarity.Info[Rarity.Order[tier + 1]].trim)):Lerp(C.text, 0.45))
			about.Text = `Unlock the {following} claw machine and coin deals hold {Rich.paint("x" .. Store.growth(tier + 1), C.gold)}.`
		else
			about.Text = `This is as big as deals get!`
		end
		fill(tier / #Rarity.Order)
	end
	update(store)
	return update
end

function ShopParts.memberHeight(compact: boolean): number
	return if compact then 70 else 118
end

-- What Roblox Plus takes off. lower: Roblox says this player gets it, which the older Premium may not.
function ShopParts.member(parent: Frame, compact: boolean, width: number, lower: boolean, shine: Shine.Group)
	local height = ShopParts.memberHeight(compact)
	local block = if compact then 2 else 3
	local panel = BookParts.panel({ Name = "Member", Size = UDim2.fromOffset(width, height), Parent = parent }, C.blue, C.blue:Lerp(C.ink, 0.78),
		if compact then 5 else 8, block)
	local edge = block * 2
	local artWidth = math.floor((height - edge * 2) * 1.5)
	local art = DealCard.art("member", "violet", "plus", artWidth, height - edge * 2, panel.root)
	art.Position, art.ZIndex = UDim2.fromOffset(edge, edge), 2
	shine.glint(art, { every = 6 })
	shine.sparkles(art, { count = 3, color = C.blue })
	local left = artWidth + (if compact then 16 else 26)
	Ui.text({ Position = UDim2.fromOffset(left, if compact then 8 else 18), Size = UDim2.new(1, -left - 10, 0, if compact then 20 else 32),
		TextSize = if compact then 16 else 26, TextColor3 = C.blue, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		Text = if lower then "You have Roblox Plus prices" else "Roblox Plus pays less", ZIndex = 3, Parent = panel.root })
	Ui.text({ Position = UDim2.fromOffset(left, if compact then 29 else 52), Size = UDim2.new(1, -left - 10, 0, if compact then 30 else 46),
		FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 16, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, RichText = true, ZIndex = 3, Parent = panel.root,
		Text = if lower
			then `Roblox takes {Rich.paint("some off", C.green)} everything here for you. The prices you see already count it.`
			else `Roblox takes {Rich.paint("10% off", C.green)} everything here with {Rich.paint("Roblox Plus", C.blue)}, and {Rich.paint("20%", C.green)} from the third month.` })
end

return ShopParts
