-- What stands on the claw's screen while a toy is called: one panel for the lit toy (name, what it pays, how likely
-- the light stops on it), a medal over the three toys that pay most, and the stick under a thumb that drags.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local RarityDress = require(script.Parent.RarityDress)
local StatRow = require(script.Parent.StatRow)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ClawPick = {}

-- gold, silver, bronze
local MEDALS = { C.gold, Color3.fromRGB(205, 222, 245), Color3.fromRGB(232, 142, 74) }

export type Info = {
	key: string,
	title: string, -- the toy's own name
	tier: number,
	trait: string?,
	size: string?,
	worth: number,
	place: number, -- 1 for the toy that pays most
	chance: number, -- 0 to 1
	others: { number }, -- the least and the most likely of the other toys
}
export type Mark = { at: Vector2, place: number, picked: boolean, worth: number, tier: number }

local function percent(chance: number): string
	local n = chance * 100
	return if n >= 9.95 then `{math.floor(n + 0.5)}%` else `{math.floor(n * 10 + 0.5) / 10}%`
end

-- the panel at the bottom; returns what fills it
function ClawPick.panel(parent: Instance, compact: boolean, first: boolean?): (Info) -> ()
	local wide, high = if compact then 300 else 560, if compact then 84 else 138
	local root = Ui.clear({
		Name = "Pick",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, if compact then 0 else -20, 1, if compact then -12 else -22),
		Size = UDim2.fromOffset(wide, high),
		Parent = parent,
	})
	local body = Ui.clear({ Name = "Body", Size = UDim2.fromScale(1, 1), Parent = root })
	if not compact and not first then
		-- the keys that move the light stand at the panel's sides; a finger drags instead
		for i, one in
			{ { "A", { Enum.KeyCode.A, Enum.KeyCode.Left } }, { "D", { Enum.KeyCode.D, Enum.KeyCode.Right } } } :: { any }
		do
			local cap = KeyCap.new({
				parent = root,
				text = one[1],
				size = 44,
				position = UDim2.new(if i == 1 then 0 else 1, if i == 1 then -54 else 10, 0.5, -22),
				zIndex = 3,
				accent = Theme.Faces.cyan[1],
			})
			cap.bind(one[2])
			Controls.watch(cap.root, function(device)
				cap.root.Visible = device ~= "touch" and device ~= "pad"
			end)
		end
	end
	local shown = ""
	return function(info)
		local key = `{info.key}:{percent(info.chance)}:{info.worth}`
		if key == shown then
			return
		end
		shown = key
		body:ClearAllChildren()
		local color, ink = RarityDress.color(info.tier), RarityDress.ink(info.tier)
		local face =
			Ui.card({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = body }, color)
		Ui.make(
			"UIGradient",
			{ Rotation = 90, Color = ColorSequence.new(color:Lerp(C.ink, 0.6), C.window), Parent = face }
		)
		local over = Ui.clear({ Name = "Over", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = body })
		local k = if compact then 0.55 else 1
		local split = if first then 1 else 0.68
		local name = Ui.text({
			Name = "Name",
			Position = UDim2.fromOffset(18 * k, 14 * k),
			Size = UDim2.new(split, -28 * k, 0, 36 * k),
			FontFace = Theme.Fonts.name,
			TextScaled = true,
			TextWrapped = false,
			TextXAlignment = if first then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
			TextColor3 = ink:Lerp(C.text, 0.5),
			Text = info.title,
			Parent = over,
		})
		Theme.outline(name, nil, 0.12)
		StatRow.flow(
			over,
			{ Name = "Worth", Position = UDim2.fromOffset(18 * k, 50 * k), Size = UDim2.new(split, -28 * k, 0, 50 * k) },
			math.floor(46 * k),
			Theme.Fonts.button,
			if first then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left,
			0.12
		)(`\{coin} {Ui.number(info.worth)}`, C.gold)
		-- its rarity, trait and size as labels
		local tags = Ui.clear({
			Name = "Tags",
			Position = UDim2.fromOffset(18 * k, 102 * k),
			Size = UDim2.new(split, -28 * k, 0, 26 * k),
			Parent = over,
		})
		Ui.make(
			"UIListLayout",
			{
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 6 * k),
				HorizontalAlignment = if first then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Parent = tags,
			}
		)
		for _, spec in
			{ Tag.rarity(Rarity.All[info.tier]), Tag.trait(info.trait) or false, Tag.size(info.size) or false } :: { any }
		do
			if spec then
				Tag.new(tags, spec, math.floor(15 * k + 1), math.floor(26 * k))
			end
		end
		if first then
			return
		end
		-- the chance, in a slot of its own
		local slot = StatRow.frame(
			{
				Name = "Chance",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14 * k, 0, 14 * k),
				Size = UDim2.new(1 - split, -14 * k, 1, -28 * k),
				Parent = over,
			},
			C.green,
			if compact then 1 else 2
		)
		local top = Ui.clear({ Name = "Top", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = slot })
		local big = Ui.text({
			Name = "Percent",
			Position = UDim2.fromScale(0.05, 0.04),
			Size = UDim2.fromScale(0.9, 0.56),
			FontFace = Theme.Fonts.button,
			TextScaled = true,
			TextWrapped = false,
			TextColor3 = C.green,
			Text = percent(info.chance),
			Parent = top,
		})
		Theme.outline(big, nil, 0.1)
		local low, most = percent(info.others[1]), percent(info.others[2])
		local rest = Ui.text({
			Name = "Rest",
			Position = UDim2.fromScale(0.05, 0.62),
			Size = UDim2.fromScale(0.9, 0.3),
			FontFace = Theme.Fonts.button,
			TextScaled = true,
			TextWrapped = false,
			TextColor3 = C.soft,
			Text = if low == most then `OTHERS {low} EACH` else `OTHERS {low} TO {most}`,
			Parent = top,
		})
		Theme.outline(rest, nil, 0.12)
		Anim.punch(big, 1.15)
	end
end

-- Medals over the best three, and an arrow with the price over the lit one. Returns what places them.
function ClawPick.marks(parent: Instance, compact: boolean): ({ Mark }, number) -> ()
	local layer = Ui.clear({ Name = "Marks", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = parent })
	local made: { [number]: { root: Frame, key: string } } = {}
	return function(marks, scale)
		for i, mark in marks do
			local one = made[i]
			if not one then
				one = {
					root = Ui.clear({ Name = "Mark" .. i, AnchorPoint = Vector2.new(0.5, 1), Parent = layer }),
					key = "",
				}
				made[i] = one
			end
			local see = mark.picked or mark.place <= 3
			one.root.Visible = see
			if see then
				one.root.Position = UDim2.fromOffset(
					mark.at.X / scale,
					mark.at.Y / scale - (if mark.picked then 4 + 5 * math.abs(math.sin(os.clock() * 4)) else 0)
				)
				one.root.ZIndex = if mark.picked then 100 else 4 - math.min(mark.place, 3)
				local key = `{mark.place}{mark.picked}{mark.worth}`
				if key ~= one.key then
					one.key = key
					one.root:ClearAllChildren()
					local k = (if mark.picked then 1 else 0.74) * (if compact then 0.62 else 1)
					local color = MEDALS[mark.place] or C.soft
					local high = 40 * k
					local wide = (if mark.place <= 3 then 42 else 8) * k + #Ui.short(mark.worth) * 14 * k + 42 * k
					one.root.Size = UDim2.fromOffset(wide, high + 10 * k)
					local plate = StatRow.frame(
						{ Name = "Plate", Size = UDim2.new(1, 0, 0, high), Parent = one.root },
						color,
						if compact then 1 else 2
					)
					local top =
						Ui.clear({ Name = "Top", Size = UDim2.new(1, 0, 0, high), ZIndex = 3, Parent = one.root })
					if mark.place <= 3 then
						local badge = Ui.box(
							{
								Name = "Medal",
								Position = UDim2.fromOffset(-8 * k, -6 * k),
								Size = UDim2.fromOffset(high + 8 * k, high + 8 * k),
								BackgroundColor3 = color,
								Rotation = -8,
								Parent = top,
							},
							0
						)
						Theme.gradient(badge, { color:Lerp(C.text, 0.4), color:Lerp(C.ink, 0.25) })
						Ui.border(badge, if compact then 1 else 3)
						if mark.place == 1 then
							local crown = Icons.new("trophy", math.floor(high * 0.9), badge)
							crown.AnchorPoint, crown.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
						else
							local digit = Ui.text({
								Size = UDim2.fromScale(1, 1),
								FontFace = Theme.Fonts.button,
								TextSize = math.floor(32 * k),
								TextColor3 = C.text,
								Text = tostring(mark.place),
								Parent = badge,
							})
							Theme.outline(digit, nil, 0.14)
						end
					end
					local left = if mark.place <= 3 then high + 2 * k else 4 * k
					StatRow.flow(
						top,
						{
							Name = "Worth",
							Position = UDim2.fromOffset(left, 0),
							Size = UDim2.new(1, -left - 4 * k, 1, 0),
						},
						math.floor(26 * k),
						Theme.Fonts.button,
						Enum.HorizontalAlignment.Center,
						0.14
					)(`\{coin} {Ui.short(mark.worth)}`, if mark.place == 1 then C.gold else C.cream)
					for n = 0, 2 do -- the pointer
						Ui.box(
							{
								Name = "Pointer",
								AnchorPoint = Vector2.new(0.5, 0),
								Position = UDim2.new(0.5, 0, 0, high + n * 3 * k),
								Size = UDim2.fromOffset((18 - n * 6) * k, 3 * k + 1),
								BackgroundColor3 = color,
								Parent = one.root,
							},
							0
						)
					end
					plate.ZIndex = 1
				end
			end
		end
	end
end

-- The stick a dragging thumb leaves on the screen, like the one that walks. `at` is where the thumb went down, `pull` how
-- far it is from there, as a share of the stick's reach; nil puts it away.
function ClawPick.stick(parent: Instance): (at: Vector2?, pull: Vector2?) -> ()
	local size = 104
	local ring = Ui.clear({
		Name = "Stick",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		Visible = false,
		ZIndex = 8,
		Parent = parent,
	})
	local function round(name: string, wide: number, color: Color3, clear: number): Frame
		local disc = Ui.make(
			"Frame",
			{
				Name = name,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(wide, wide),
				BackgroundColor3 = color,
				BackgroundTransparency = clear,
				BorderSizePixel = 0,
				Parent = ring,
			}
		)
		Ui.make("UICorner", { CornerRadius = UDim.new(0, 999), Parent = disc })
		Ui.make("UIStroke", { Thickness = 3, Color = C.text, Transparency = 0.25, Parent = disc })
		return disc
	end
	round("Base", size, C.ink, 0.55)
	local knob = round("Knob", size * 0.46, C.text, 0.15)
	knob.ZIndex = 2
	return function(at, pull)
		ring.Visible = at ~= nil
		if at and pull then
			ring.Position = UDim2.fromOffset(at.X, at.Y)
			knob.Position = UDim2.fromScale(0.5 + pull.X * 0.36, 0.5 + pull.Y * 0.36)
		end
	end
end

return ClawPick
