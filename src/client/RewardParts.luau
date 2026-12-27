-- What the REWARDS window is built from: a card with a tooltip's lit header, a prize, and how each reward is
-- written. RewardsWindow puts them together; LootReveal shows prizes too.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rewards = require(Shared:WaitForChild("Rewards"))
local Store = require(Shared:WaitForChild("Store"))

local Art = require(script.Parent.Art)
local BookParts = require(script.Parent.BookParts)
local Icons = require(script.Parent.Icons)
local Pixel = require(script.Parent.Pixel)
local StatRow = require(script.Parent.StatRow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RewardParts = {}

RewardParts.Colors = {
	home = Theme.Faces.mint[1],
	timed = C.gold,
	premium = Theme.hex("4CC8F0"),
	friends = C.green,
}

local BOOST_ICONS = { double = "double", power = "potion_power", luck = "potion_luck" }

-- "4:05", or "1:02:09" from an hour
function RewardParts.clock(seconds: number): string
	local left = math.max(0, math.floor(seconds))
	return if left >= 3600 then string.format("%d:%02d:%02d", left // 3600, left % 3600 // 60, left % 60)
		else string.format("%d:%02d", left // 60, left % 60)
end

-- "3h 20m"
function RewardParts.long(seconds: number): string
	local minutes = math.floor(seconds / 60)
	return if minutes >= 60 then `{minutes // 60}h {minutes % 60}m` else `{minutes}m`
end

-- its rarity's color, or gold for the coins
function RewardParts.color(stage: Rewards.Stage): Color3
	return if stage.rarity then Tag.rarity(stage.rarity).color :: Color3 else C.gold
end

export type Words = {
	id: string, -- names its card
	icon: string,
	name: string,
	value: string,
	color: Color3,
	toy: { id: string, trait: string? }?, -- a toy: it is shown itself, not an icon
	rarity: string?, -- the toy's
	coins: number?, -- how many, when it is coins: they rain into the number
}

function RewardParts.words(row: Rewards.Row): Words
	if row.kind == "coins" then
		return { id = "coins", icon = "coin", name = "Coins", value = "+" .. Ui.coinText(row.amount), color = C.gold, coins = row.amount }
	elseif row.kind == "tickets" then
		return { id = "tickets", icon = "ticket", name = if row.amount == 1 then "Claw ticket" else "Claw tickets", value = "+" .. row.amount, color = C.pink }
	end
	local id = row.boost :: string
	return { id = id, icon = BOOST_ICONS[id], name = Store.Boosts[id].name, value = row.amount .. " min", color = C.orange }
end

-- all of it on one line, for StatRow.flow
function RewardParts.line(rows: { Rewards.Row }): string
	local out = {}
	for _, row in rows do
		local words = RewardParts.words(row)
		table.insert(out, if row.kind == "boost" then `\{{words.icon}}` else `\{{words.icon}} {string.sub(words.value, 2)}`)
	end
	return table.concat(out, " ")
end

export type Card = { root: Frame, body: Frame, head: number, icon: GuiObject }

-- A card in the look of a tooltip: ink outline, lit rim, and a header with a picture in a socket.
-- `body` is what is left under the header, inside the padding.
function RewardParts.card(parent: Instance, name: string, x: number, y: number, w: number, h: number, look: {
	color: Color3, title: string, kicker: string?, icon: string, compact: boolean, pad: number? }): Card
	local compact, color = look.compact, look.color
	local block = if compact then 2 else 3
	local edge, head = block * 2, if compact then 32 else 58
	local light = color:Lerp(C.text, 0.5)
	local root = Ui.clear({ Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Parent = parent })
	local back = Ui.box({ Name = "Back", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2), BackgroundColor3 = C.ink, ZIndex = 0, Parent = root }, 0)
	Theme.glow(back, color, if compact then 12 else 20, 0.55)
	Pixel.box({ Name = "Ink", Size = UDim2.fromScale(1, 1), Parent = root }, C.ink, block)
	Pixel.box({ Name = "Rim", Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), Parent = root }, color:Lerp(C.text, 0.15), block, { 1 })
	local face = Ui.box({ Name = "Face", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2), BackgroundColor3 = C.text, ClipsDescendants = true, ZIndex = 2, Parent = root }, 0)
	Theme.gradient(face, { C.window:Lerp(color, 0.2), C.window, C.dark })
	local header = Ui.box({ Name = "Header", Size = UDim2.new(1, 0, 0, head), BackgroundColor3 = C.text, ClipsDescendants = true, Parent = face }, 0)
	Theme.gradient(header, { color:Lerp(C.ink, 0.25), color:Lerp(C.ink, 0.66) })
	if Art.ready("stripes") then
		Art.tile("stripes", { Position = UDim2.fromOffset(-64, 0), Size = UDim2.new(1, 64, 0, 64), ImageTransparency = 0.6, Parent = header })
	end
	local bit = block * 2
	for column = 1, 12 do -- blocks breaking off its lower edge, thicker toward the right
		for row = 0, 2 do
			if (column * 7 + row * 5) % 13 < column then
				Ui.box({ Name = "Bit", Position = UDim2.new(1, (column - 13) * bit, 1, -(row + 1) * bit - block), Size = UDim2.fromOffset(bit, bit),
					BackgroundColor3 = light, BackgroundTransparency = 0.72 + row * 0.08, Parent = header }, 0)
			end
		end
	end
	Ui.box({ Name = "Shine", Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = light, BackgroundTransparency = 0.35, ZIndex = 2, Parent = header }, 0)
	Ui.box({ Name = "Lip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, block), BackgroundColor3 = color, ZIndex = 2, Parent = header }, 0)

	local socket = head - block * 3
	local well = Pixel.box({ Name = "Socket", Position = UDim2.fromOffset(block * 2, block), Size = UDim2.fromOffset(socket, socket), ZIndex = 3, Parent = header }, C.ink, block, { 1 })
	local fill = Ui.box({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -edge, 1, -edge), BackgroundColor3 = C.text, ZIndex = 3, Parent = well }, 0)
	Theme.gradient(fill, { color:Lerp(C.ink, 0.45), C.well })
	local icon = Icons.new(look.icon, socket - edge, well)
	icon.Position, icon.ZIndex = UDim2.fromOffset(block, block), 4
	local left = socket + block * 5
	local size = if compact then 15 else 25
	if look.kicker and not compact then
		local kicker = Ui.text({ Name = "Kicker", Position = UDim2.fromOffset(left, 6), Size = UDim2.new(1, -left, 0, 16), FontFace = Theme.Fonts.button, TextSize = 15, TextColor3 = light,
			TextWrapped = false, Text = string.upper(look.kicker), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = header })
		Theme.outline(kicker, nil, 0.16)
	end
	local title = Ui.text({ Name = "Title", Position = UDim2.fromOffset(left, if look.kicker and not compact then 21 else 0), Size = UDim2.new(1, -left - 8, 0, if look.kicker and not compact then 30 else head - block),
		FontFace = Theme.Fonts.name, TextSize = size, TextScaled = true, TextWrapped = false, Text = look.title, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4, Parent = header })
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = title })
	Theme.outline(title, nil, 0.13)
	local pad = look.pad or (if compact then 8 else 14)
	local body = Ui.clear({ Name = "Body", Position = UDim2.fromOffset(pad, head + pad), Size = UDim2.new(1, -pad * 2, 1, -head - pad * 2), ZIndex = 3, Parent = face })
	return { root = root, body = body, head = head, icon = icon }
end

-- the words under things
function RewardParts.note(parent: Instance, x: number, y: number, w: number, h: number, size: number, text: string, center: boolean?): TextLabel
	return Ui.text({ Name = "Note", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), FontFace = Theme.Fonts.body, TextSize = size, TextColor3 = C.soft, RichText = true,
		TextXAlignment = if center then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Text = text, ZIndex = 3, Parent = parent })
end

-- one thing that was inside: its picture over its number and name. Returns it and the number's label.
function RewardParts.prize(parent: Instance, x: number, y: number, w: number, h: number, words: Words, compact: boolean): (Frame, TextLabel)
	-- grows from its middle as it lands
	local panel = BookParts.panel({ Name = "Prize_" .. words.id, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x + w / 2, y + h / 2), Size = UDim2.fromOffset(w, h),
		ZIndex = 4, Parent = parent }, words.color, words.color:Lerp(C.ink, 0.72), if compact then 4 else 7, if compact then 2 else 3)
	Theme.glow(panel.root, words.color, if compact then 12 else 20, 0.5)
	local art = h - (if compact then 22 else 30)
	local icon: GuiObject
	if words.toy then
		icon = ToyPreview.new(words.toy.id, panel.root, words.toy.trait)
		icon.Size = UDim2.fromOffset(art, art)
	else
		icon = Icons.new(words.icon, art, panel.root)
	end
	icon.Position, icon.ZIndex = UDim2.fromOffset(if compact then 7 else 12, math.floor((h - art) / 2) - 2), 3
	local left = art + (if compact then 12 else 20)
	local value = Ui.text({ Name = "Value", Position = UDim2.fromOffset(left, h * 0.08), Size = UDim2.new(1, -left - 6, 0, h * 0.5), FontFace = Theme.Fonts.value, TextSize = if compact then 20 else 30,
		TextColor3 = words.color:Lerp(C.text, 0.35), TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = words.value, ZIndex = 3, Parent = panel.root })
	Ui.make("UITextSizeConstraint", { MaxTextSize = Ui.valueSize(if compact then 20 else 30), MinTextSize = 6, Parent = value })
	Theme.outline(value, nil, 0.1)
	local name = Ui.text({ Name = "Name", Position = UDim2.fromOffset(left, h * 0.56), Size = UDim2.new(1, -left - 6, 0, h * 0.28), FontFace = Theme.Fonts.button, TextSize = if compact then 13 else 18,
		TextWrapped = false, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(words.name), ZIndex = 3, Parent = panel.root })
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 13 else 18, MinTextSize = 6, Parent = name })
	Theme.outline(name, nil, 0.14)
	return panel.root, value
end

-- a stack of value rows; returns what writes each
function RewardParts.rows(parent: Instance, x: number, y: number, w: number, count: number, compact: boolean, color: Color3): { StatRow.Line }
	local height, gap = if compact then 22 else 36, if compact then 3 else 6
	local list = {}
	-- the lift is on a holder: a row with a ZIndex of its own paints its frame over its words
	local holder = Ui.clear({ Name = "Rows", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, count * (height + gap)), ZIndex = 3, Parent = parent })
	for i = 1, count do
		list[i] = StatRow.new(holder, { height = height, width = w, color = color,
			props = { Position = UDim2.fromOffset(0, (i - 1) * (height + gap)), Size = UDim2.fromOffset(w, height) } })
	end
	return list
end

return RewardParts
