-- "REBIRTH 3" in letters of its own: tall serifs in a gradient that runs from white gold through pink
-- to deep blue, on a dark block, with a shine that passes over them. The words over the dive and the
-- title of the upgrade tree are both made here, so one can turn into the other.
local Anim = require(script.Parent.Anim)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local RebirthTitle = {}

local STOPS = { Theme.hex("FFFDF0"), Theme.hex("FFE27A"), Theme.hex("FF9A5C"), Theme.hex("FF5CC8"), Theme.hex("9A5CFF"), Theme.hex("4FC3FF") }
local TOP, BOTTOM = 0.26, 0.84 -- where the capitals start and end in their line, so the whole gradient falls on them
local BLOCK, GLOW, EDGE = Theme.hex("3A1070"), Theme.hex("B24DFF"), Theme.hex("12052B")
-- Playfair Display in thousandths of its size: how wide each letter is
local LINE, BASE = 1333, 415.5 -- a line of text, and how far the baseline lies under its middle
local WIDE = { R = 721, E = 650, B = 704, I = 401, T = 699, H = 829 }
-- its figures have different heights and some hang under the line: how wide, how much bigger, how far up
local FIGURES = {
	["0"] = { 675, 1.29, 14 }, ["1"] = { 392, 1.33, 0 }, ["2"] = { 553, 1.33, 5 }, ["3"] = { 512, 1.035, 151 }, ["4"] = { 550, 1.05, 141 },
	["5"] = { 489, 1.016, 148 }, ["6"] = { 591, 0.96, 14 }, ["7"] = { 488, 1.055, 148 }, ["8"] = { 588, 0.96, 14 }, ["9"] = { 582, 1.03, 154 },
}
local SPACE, APART = 300, 46
local MOST = 100 -- the largest text Roblox draws; bigger letters are drawn at this size and scaled up
local SHINE, EVERY = 0.9, 3.4 -- seconds a shine takes to pass, and from one to the next

export type Title = { root: Frame, letters: { Frame }, wide: number, stop: () -> () }

-- other colors than the trip's: the gradient from top to bottom, the block under the letters and its glow
export type Look = { stops: { Color3 }, block: Color3, glow: Color3 }

local function gradient(label: TextLabel, stops: { Color3 })
	local keys = {}
	for i, color in stops do
		table.insert(keys, ColorSequenceKeypoint.new(TOP + (BOTTOM - TOP) * (i - 1) / (#stops - 1), color))
	end
	table.insert(keys, 1, ColorSequenceKeypoint.new(0, stops[1]))
	table.insert(keys, ColorSequenceKeypoint.new(1, stops[#stops]))
	Ui.make("UIGradient", { Color = ColorSequence.new(keys), Rotation = 90, Parent = label })
end

-- `size` is the height of a line in pixels; the capitals are a bit over half of it. The root is a
-- point in the middle of the words.
function RebirthTitle.new(parent: Instance, words: string, size: number, z: number, look: Look?): Title
	local stops = if look then look.stops else STOPS
	local under, halo = if look then look.block else BLOCK, if look then look.glow else GLOW
	local unit = size / LINE
	local root = Ui.clear({ Name = "RebirthTitle", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(1, 1), ZIndex = z, Parent = parent })
	local whole = -APART
	for i = 1, #words do
		local letter = string.sub(words, i, i)
		local figure = FIGURES[letter]
		whole += (if letter == " " then SPACE elseif figure then figure[1] * figure[2] else WIDE[letter]) + APART
	end
	local letters: { Frame }, shines: { UIGradient } = {}, {}
	local x = -whole / 2
	for i = 1, #words do
		local letter = string.sub(words, i, i)
		if letter == " " then
			x += SPACE + APART
			continue
		end
		local figure = FIGURES[letter]
		local grow = if figure then figure[2] else 1
		local wide = if figure then figure[1] * grow else WIDE[letter]
		local lift = if figure then BASE * (1 - grow) - figure[3] * grow else 0
		local holder = Ui.clear({ Name = "Letter", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x + wide / 2) * unit, lift * unit),
			Size = UDim2.fromOffset(wide * unit * 1.2, size * grow), ZIndex = z, Parent = root })
		local zoom = math.max(1, size * grow / MOST)
		local text = size * grow / zoom
		local sheet = Ui.clear({ Name = "Sheet", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1 / zoom, 1 / zoom), ZIndex = z, Parent = holder })
		Ui.make("UIScale", { Scale = zoom, Parent = sheet })
		x += wide + APART
		local function layer(props: { [string]: any }): TextLabel
			props.Size, props.FontFace, props.TextSize, props.Text, props.TextWrapped, props.Parent = UDim2.fromScale(1, 1), Theme.Fonts.grand, text, letter, false, sheet
			return Ui.text(props)
		end
		-- a dark block under it, cut out of the glow
		local block = layer({ Name = "Block", TextColor3 = under, ZIndex = z })
		Theme.outline(block, EDGE, 0.06)
		for step = 1, 3 do
			Theme.shadow(block, under:Lerp(EDGE, step / 4), 0, math.ceil(text / grow * 0.022 * step), -step)
		end
		Theme.shadow(block, halo, text / grow * 0.24, 0, -5)
		gradient(layer({ Name = "Face", TextColor3 = Color3.new(1, 1, 1), ZIndex = z + 1 }), stops)
		local shine = Ui.make("UIGradient", { Rotation = 20, Offset = Vector2.new(-1, 0), Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.36, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(0.64, 1), NumberSequenceKeypoint.new(1, 1),
		}), Parent = layer({ Name = "Shine", TextColor3 = Color3.new(1, 1, 1), ZIndex = z + 2 }) })
		table.insert(shines, shine)
		table.insert(letters, holder)
	end
	local running = true
	if not Anim.reduced() then
		task.spawn(function()
			while running and root.Parent do
				task.wait(EVERY)
				for i, shine in shines do
					task.delay(i * 0.06, function()
						if running and shine.Parent then
							shine.Offset = Vector2.new(-1, 0)
							Anim.tween(shine, SHINE, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine)
						end
					end)
				end
			end
		end)
	end
	return { root = root, letters = letters, wide = whole * unit, stop = function()
		running = false
	end }
end

return RebirthTitle
