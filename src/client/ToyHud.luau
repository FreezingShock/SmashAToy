-- The health bar of the toy on the smash pad, at the top of the screen: its picture, name, rarity,
-- health, the smash meter and its trait. Positions and sizes come from shared/HudLayout.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ToyHud = {}

-- health colors, at the same points where the toy gets scared and panics
local SCARED, PANIC = 0.55, 0.25
local function faceFor(share: number): { Color3 }
	return Theme.Faces[if share > SCARED then "lime" elseif share > PANIC then "yellow" else "red"]
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

export type ToyHud = {
	root: Frame,
	draw: (toy: any?) -> (),
	-- the smash meter's row: `share` 0 to 1, or nil to put it away
	meter: (share: number?, text: string?, color: Color3?) -> (),
	-- the y just under everything showing, for pop-ups
	bottom: () -> number,
}

function ToyHud.new(parent: Instance, layout: HudLayout.Layout, moved: (() -> ())?): ToyHud
	local size = layout.toy
	local phone = layout.compact
	local pad = if phone then 7 else 10
	local tile = size.height - pad * 2
	local left = pad + tile + (if phone then 8 else 14)
	local column = size.width - left - pad - 2
	local nameSize = if phone then 17 else 28
	local barHeight = if phone then 21 else 34
	local barTop = size.height - pad - barHeight
	local percentSize = if phone then 17 else 25

	local root = Ui.clear({ Name = "ToyHealth", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size.top),
		Size = UDim2.fromOffset(size.width, size.height), Visible = false, Parent = parent })
	local card, setRim = Ui.card({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window,
		Parent = root }, C.edge)

	-- the toy's picture
	local well, setWellRim = Ui.card({ Name = "Portrait", Position = UDim2.fromOffset(pad, pad),
		Size = UDim2.fromOffset(tile, tile), BackgroundColor3 = C.well, ClipsDescendants = false, Parent = card }, C.edge)
	local picture = Ui.clear({ Name = "Picture", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.94, 0.94), Parent = well })

	local plateWidth = if phone then 96 else 140
	local name = Ui.text({ Name = "ToyName", Position = UDim2.fromOffset(left, pad - (if phone then 1 else 0)),
		Size = UDim2.fromOffset(column - plateWidth - 6, barTop - pad), TextSize = nameSize, TextScaled = true,
		TextWrapped = false, -- long names shrink to fit on one line, clear of the bar below
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = card })
	Ui.make("UITextSizeConstraint", { MaxTextSize = nameSize, Parent = name })
	Theme.outline(name, nil, 0.12)
	local plateHolder = Ui.clear({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(left + column, pad),
		Size = UDim2.fromOffset(plateWidth, barTop - pad), Parent = card })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center, Parent = plateHolder })
	local setRarity = Ui.plate(plateHolder, if phone then 10 else 14)

	-- how hard the toy is to break (`toy.power`): a badge along the foot of the picture, which
	-- leaves the top row to the name. Hidden until a toy has one.
	local powerSize = if phone then 13 else 19
	local power = Ui.box({ Name = "Power", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(pad + tile / 2, pad + tile),
		Size = UDim2.fromOffset(tile + 4, powerSize + 5), BackgroundColor3 = C.dark, ZIndex = 5, Visible = false,
		Parent = card }, 3)
	local powerArt = 0
	if Icons.ready("power") then
		powerArt = powerSize + 4
		Icons.new("power", powerArt, power).Position = UDim2.fromOffset(2, 0)
	end
	local powerText = Ui.text({ Position = UDim2.fromOffset(powerArt + 2, 0), Size = UDim2.new(1, -powerArt - 4, 1, 0),
		FontFace = Theme.Fonts.button, TextSize = powerSize, TextColor3 = C.cream, TextWrapped = false, Text = "",
		Parent = power })
	Theme.outline(powerText, nil, 0.14)

	-- health: a well, a white chip that trails behind a hit, then the colored fill
	local drawn = Art.ready("bar")
	local corner = if drawn then 2 else 6
	-- the drawn frame and blocks every bar in the game wears (see Ui.bar), or a plain border
	local function frame(bar: GuiObject, notched: boolean)
		if drawn then
			if notched then
				Art.tile("notch", { Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = bar })
			end
			Art.new("bar", { Position = UDim2.fromOffset(-5, -5), Size = UDim2.new(1, 10, 1, 10), ZIndex = 3, Parent = bar })
		else
			Ui.border(bar, 3)
		end
	end
	local back = Ui.box({ Name = "Health", Position = UDim2.fromOffset(left, barTop),
		Size = UDim2.fromOffset(column, barHeight), BackgroundColor3 = C.well, Parent = card }, corner)
	local ghost = Ui.box({ Name = "Ghost", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = back }, corner)
	local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, ZIndex = 2,
		Parent = back }, corner)
	local gradient = Theme.gradient(fill, { C.text, C.text })
	frame(back, true)
	local percent = Ui.text({ Name = "Percent", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(column, barHeight), FontFace = Theme.Fonts.button, TextSize = percentSize, Text = "",
		ZIndex = 4, Parent = back })
	Theme.outline(percent, nil, 0.14)

	-- the smash meter, a second row in the same card
	local meterHeight = if phone then 10 else 16
	local meterRow = Ui.clear({ Name = "Meter", Position = UDim2.fromOffset(pad, size.height - 3),
		Size = UDim2.new(1, -pad * 2, 0, size.meter - 3), Visible = false, Parent = card })
	local meterText = Ui.text({ Size = UDim2.new(0, tile + (if phone then 30 else 40), 1, 0), FontFace = Theme.Fonts.button,
		TextSize = if phone then 12 else 17, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false, Text = "", Parent = meterRow })
	Theme.outline(meterText, nil, 0.14)
	local meterLeft = math.max(left - pad, tile + (if phone then 34 else 46))
	local meterBack = Ui.box({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, meterLeft, 0.5, 0),
		Size = UDim2.new(1, -meterLeft, 0, meterHeight), BackgroundColor3 = C.well, Parent = meterRow }, corner)
	frame(meterBack, false)
	local meterFill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.gold,
		Parent = meterBack }, corner)

	-- trait and size, hanging under the card
	local tag = Ui.clear({ Name = "Variant", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 7),
		Size = UDim2.new(1, 0, 0, size.tag - 8), Visible = false, ZIndex = 3, Parent = root })
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = tag })
	local setTag = Ui.plate(tag, if phone then 10 else 14)

	local shown: string? = nil -- which toy is drawn
	local share = 1
	local closing = 0
	local meterOn = false
	local leaving = false -- the card is fading out

	local function height(): number
		return size.height + (if meterOn then size.meter else 0)
	end

	local function changed()
		if moved then
			moved()
		end
	end

	local function paintHealth(to: number)
		local face = faceFor(to)
		gradient.Color = ColorSequence.new(face[2], face[1])
		percent.Text = if to <= 0 then "SMASHED!" else `{math.max(1, math.ceil(to * 100 - 1e-6))}%`
		fill.Visible = to > 0
		if to > 0 and to <= PANIC then
			Anim.breathe(percent, 1.12, 0.7)
		else
			Anim.stop(percent)
		end
	end

	-- "-7%" at the right end of the health bar. It stays inside the bar, so it never covers the
	-- name above it, and the percent in the middle stays readable.
	local function pop(lost: number)
		local number = math.floor(lost * 100 + 0.5)
		if number < 1 or Anim.reduced() then
			return
		end
		local word = Ui.text({ Name = "Damage", AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(if phone then 22 else 34), 0.5, 0),
			Size = UDim2.fromOffset(if phone then 56 else 80, barHeight), FontFace = Theme.Fonts.button,
			TextSize = if phone then 16 else 26, TextColor3 = C.cream, TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Right, Text = `-{number}%`, ZIndex = 6, Parent = back })
		Theme.outline(word, nil, 0.16)
		-- the outline does not fade with the letters by itself
		Anim.tween(word:FindFirstChildOfClass("UIStroke") :: UIStroke, 0.55, { Transparency = 1 }, Enum.EasingStyle.Quad,
			Enum.EasingDirection.In)
		Anim.punch(word, 1.15)
		Anim.tween(word, 0.55, { Position = UDim2.new(1, -6, 0.5, 0), TextTransparency = 1 },
			Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.55, function()
			word:Destroy()
		end)
	end

	local function setHealth(to: number, hit: boolean)
		local from = share
		share = to
		paintHealth(to)
		local goal = UDim2.fromScale(to, 1)
		if hit and not Anim.reduced() then
			Anim.tween(fill, 0.12, { Size = goal })
			task.delay(0.22, function()
				if share == to then
					Anim.tween(ghost, 0.35, { Size = goal })
				end
			end)
			Anim.punch(root, 1.04)
			Anim.punch(well, 1.12)
			pop(from - to)
		else
			fill.Size = goal
			ghost.Size = goal
		end
	end

	local function look(toy: any)
		local info = Rarity.Info[toy.rarity]
		local color = if info then rgb(info.trim) else C.edge
		name.Text = toy.name
		setRim(color)
		setWellRim(color)
		setRarity(toy.rarity, color)
		local strength: number? = toy.power
		power.Visible = strength ~= nil
		-- it runs into the hundreds of thousands, so big ones are shortened
		powerText.Text = if not strength
			then ""
			elseif strength >= 10000 then `{math.floor(strength / 1000 + 0.5)}k`
			else Ui.number(strength)

		for _, child in picture:GetChildren() do
			child:Destroy()
		end
		ToyPreview.new(toy.id, picture, toy.trait).Size = UDim2.fromScale(1, 1)

		for _, child in tag:GetChildren() do
			if child:GetAttribute("VariantIcon") then
				child:Destroy()
			end
		end
		local special = Traits.color(toy.trait, toy.size)
		tag.Visible = special ~= nil
		if special then
			for i, icon in { `size_{toy.size or ""}`, `trait_{toy.trait or ""}` } do
				if Icons.ready(icon) then
					local art = Icons.new(icon, size.tag - 8, tag)
					art.LayoutOrder = i - 3 -- before the words
					art:SetAttribute("VariantIcon", true)
				end
			end
			local worth = Traits.value(toy.trait, toy.size)
			local bonus = if worth ~= 1 then `  x{math.round(worth * 100) / 100}` else ""
			setTag(Traits.prefix(toy.trait, toy.size) .. bonus, rgb(special))
		end
	end

	local function draw(toy: any?)
		if toy then
			closing += 1
			local key = `{toy.id}:{toy.trait or ""}:{toy.size or ""}`
			local to = math.clamp(toy.left / toy.total, 0, 1)
			-- a toy put down while the last card is still fading out brings the card back
			local arriving = not root.Visible or leaving
			leaving = false
			-- a different toy, or a fresh one of the same kind: nothing was lost
			if arriving or key ~= shown or to > share + 1e-6 then
				shown = key
				look(toy)
				setHealth(to, false)
				if arriving then
					Anim.show(root, { rise = -40 })
					changed()
				else
					Anim.punch(root, 1.08)
					changed()
				end
			elseif to < share - 1e-6 then
				setHealth(to, true)
			end
		elseif root.Visible and shown then
			shown = nil
			closing += 1
			local token = closing
			-- nearly gone means it was smashed, not put away: let the bar empty first
			local smashed = share <= PANIC
			if smashed then
				setHealth(0, true)
			end
			task.delay(if smashed then 0.6 else 0, function()
				if closing == token then
					leaving = true
					Anim.hide(root)
					changed()
				end
			end)
		end
	end

	return {
		root = root,
		draw = draw,
		meter = function(amount: number?, text: string?, color: Color3?)
			local on = amount ~= nil
			if on then
				meterFill.Size = UDim2.fromScale(math.clamp(amount :: number, 0, 1), 1)
				meterFill.Visible = amount :: number > 0
				meterText.Text = text or "SMASH METER"
				meterText.TextColor3 = color or C.cream
				meterFill.BackgroundColor3 = color or C.gold
			end
			if on ~= meterOn then
				meterOn = on
				meterRow.Visible = on
				root.Size = UDim2.fromOffset(size.width, height())
				changed()
			end
		end,
		bottom = function(): number
			if not root.Visible or shown == nil then
				return size.top
			end
			return size.top + height() + (if tag.Visible then size.tag else 0)
		end,
	}
end

return ToyHud
