-- What stands on the claw's screen while a toy is called: one panel for the lit toy (name, what it pays, how likely
-- the light stops on it), a medal over the three toys that pay most, and the stick under a thumb that drags.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local CardKit = require(script.Parent.CardKit)
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local RarityDress = require(script.Parent.RarityDress)
local Ring = require(script.Parent.Ring)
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
}
export type Mark = { at: Vector2, place: number, picked: boolean, worth: number, tier: number, chance: number?, foot: Vector2 }

-- exact, not rounded: Claw.call deals in tenths of a percent
local function percent(chance: number): string
	return `{math.floor(chance * 1000 + 0.5) / 10}%`
end

-- The panel at the bottom, a card like the shop's: the toy's name on a band in its rarity's color, under it what it pays and,
-- in a slot of its own, how likely the light stops on it, with a bar that shows the same without reading. Returns what fills it.
function ClawPick.panel(parent: Instance, compact: boolean, first: boolean?): (Info) -> ()
	local wide, high, band = if compact then 336 else 620, if compact then 98 else 158, if compact then 32 else 52
	local rim = if compact then 1 else 2
	local root = Ui.clear({
		Name = "Pick",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, if compact then -14 else -20, 1, if compact then -12 else -22),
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
	local function line(props: { [string]: any }): TextLabel
		props.TextScaled, props.TextWrapped = true, false
		local label = Ui.text(props)
		Theme.outline(label, nil, 0.12)
		return label
	end
	return function(info)
		local key = `{info.key}:{percent(info.chance)}:{info.worth}`
		if key == shown then
			return
		end
		shown = key
		body:ClearAllChildren()
		local color, ink = RarityDress.color(info.tier), RarityDress.ink(info.tier)
		local face = Ui.card({ Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = body }, color)
		Theme.gradient(face, { color:Lerp(C.ink, 0.72), C.window })
		local over = Ui.clear({ Name = "Over", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = body })
		local inset = if compact then 5 else 8
		-- the band is part of the card: under its rim, and what is written on it stands over both
		CardKit.head(face, inset + band - 4).paint(color:Lerp(C.text, 0.12), color:Lerp(C.ink, 0.35), color:Lerp(C.text, 0.4), color)
		local top = Ui.clear({ Name = "Band", Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 0, band - 4), Parent = over })
		-- its rarity, trait and size as labels at the band's right end; the name has what they leave
		local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, -(if compact then 8 else 12), 1, 0), ZIndex = 2, Parent = top })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, if compact then 4 else 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = tags })
		local plates: { { root: Frame, guess: number } } = {}
		for _, spec in { Tag.trait(info.trait) or false, Tag.size(info.size) or false, Tag.rarity(Rarity.All[info.tier]) } :: { any } do
			if spec then
				local plate = Tag.new(tags, spec, if compact then 11 else 18, if compact then 20 else 32)
				table.insert(plates, { root = plate, guess = (if compact then 26 else 44) + #tostring(spec.text or "RARITY") * (if compact then 8 else 13) })
			end
		end
		local name = line({ Name = "Name", Position = UDim2.fromOffset(if compact then 10 else 16, if compact then 4 else 7),
			FontFace = Theme.Fonts.name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = ink:Lerp(C.text, 0.75), Text = info.title, ZIndex = 2, Parent = top })
		-- a label knows its width only once its words are drawn, so the name follows it; a guess holds until then
		local function room()
			local used = 0
			for _, plate in plates do
				local real = plate.root.Size.X.Offset
				used += (if real > 0 then real else plate.guess) + (if compact then 4 else 6)
			end
			name.Size = UDim2.new(1, -used - (if compact then 24 else 36), 1, if compact then -8 else -14)
		end
		for _, plate in plates do
			plate.root:GetPropertyChangedSignal("Size"):Connect(room)
		end
		room()
		-- what it pays
		local below = Ui.clear({ Name = "Below", Position = UDim2.fromOffset(inset, inset + band), Size = UDim2.new(1, -inset * 2, 1, -inset * 2 - band), Parent = over })
		local split = if first then 1 else 0.54
		StatRow.flow(below, { Name = "Worth", Position = UDim2.fromOffset(if compact then 6 else 12, 0), Size = UDim2.new(split, if compact then -8 else -16, 1, 0) },
			if compact then 34 else 58, Theme.Fonts.button, if first then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left, 0.12)(`\{coin} {Ui.coinText(info.worth)}`, C.gold)
		if first then
			return
		end
		-- the chance, in a slot of its own; its bar fills as far as the chance goes
		local slot = StatRow.frame({ Name = "Chance", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, if compact then -3 else -6, 0.5, 0),
			Size = UDim2.new(1 - split, 0, 1, if compact then -8 else -14), Parent = below }, C.green, rim)
		local within = Ui.clear({ Name = "Top", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = slot })
		local big = line({ Name = "Percent", Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.44, 0.7), FontFace = Theme.Fonts.button, TextColor3 = C.green, Text = percent(info.chance), Parent = within })
		line({ Name = "Rest", Position = UDim2.fromScale(0.51, 0.13), Size = UDim2.fromScale(0.45, 0.46), FontFace = Theme.Fonts.button, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left,
			Text = "TO GRAB IT", Parent = within })
		local bar = Ui.box({ Name = "Bar", Position = UDim2.fromScale(0.06, 0.74), Size = UDim2.fromScale(0.88, 0.15), BackgroundColor3 = C.well, Parent = within }, 0)
		Ui.border(bar, rim)
		local fill = Ui.box({ Name = "Fill", Size = UDim2.fromScale(info.chance, 1), BackgroundColor3 = C.text, ZIndex = 2, Parent = bar }, 0)
		Theme.gradient(fill, { C.green:Lerp(C.text, 0.45), C.green })
		Anim.punch(big, 1.15)
	end
end

-- Medals over the best three, and an arrow with the price over the lit one. Returns what places them.
function ClawPick.marks(parent: Instance, compact: boolean): ({ Mark }, number) -> ()
	local layer = Ui.clear({ Name = "Marks", Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = parent })
	local made: { [number]: { root: Frame, key: string } } = {}
	-- every toy's own chance stands before it on the floor: large near the called toy, small far off
	local feet: { [number]: { label: TextLabel, said: string } } = {}
	local function chanceAt(i: number, mark: Mark, scale: number)
		local one = feet[i]
		if not one then
			local label = Ui.text({ Name = "Chance" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(90, 30), FontFace = Theme.Fonts.button, TextWrapped = false, ZIndex = 3, Parent = layer })
			Theme.outline(label, nil, 0.16)
			one = { label = label, said = "" }
			feet[i] = one
		end
		one.label.Visible = mark.chance ~= nil
		if mark.chance then
			one.label.Position = UDim2.fromOffset(mark.foot.X / scale, mark.foot.Y / scale)
			local said = percent(mark.chance)
			if said ~= one.said then
				one.said = said
				one.label.Text = said
				one.label.TextColor3 = if mark.picked then C.green else C.soft:Lerp(C.cream, math.clamp(mark.chance * 9, 0, 1))
				one.label.TextSize = (if mark.picked then 30 else 17 + 60 * math.min(mark.chance, 0.12)) * (if compact then 0.9 else 1)
			end
		end
	end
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
			chanceAt(i, mark, scale)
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
					local k = (if mark.picked then 1 else 0.78) * (if compact then 0.7 else 1)
					local color = MEDALS[mark.place] or C.soft
					local high = 40 * k
					local wide = (if mark.place <= 3 then 42 else 8) * k + #Ui.short(mark.worth) * 14 * k + 42 * k
					one.root.Size = UDim2.fromOffset(wide, high + 10 * k)
					local plate, rim = Tag.price({ Name = "Plate", Size = UDim2.new(1, 0, 0, high), Parent = one.root })
					rim(if mark.place == 1 then nil else color)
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
	local cell = 8
	local root = Ui.clear({ Name = "Stick", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(cell * 14, cell * 14), Visible = false, ZIndex = 8, Parent = parent })
	-- the stepped ring of every other gauge; the blocks on the side the thumb pulls to light up
	local ring = Ring.new(root, cell * 14, C.gold)
	local knob = Ui.clear({ Name = "Knob", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(48, 48), ZIndex = 5, Parent = root })
	-- cut corners from two crossed boxes, a dark rim, a lit top and a shaded foot
	for i, box in { { 48, 32, C.ink }, { 32, 48, C.ink }, { 40, 24, C.gold }, { 24, 40, C.gold } } do
		Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(box[1], box[2]), BackgroundColor3 = box[3], ZIndex = if i > 2 then 2 else 1, Parent = knob })
	end
	Ui.box({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(24, 5), BackgroundColor3 = C.gold:Lerp(C.text, 0.6), ZIndex = 3, Parent = knob })
	Ui.box({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(24, 5), BackgroundColor3 = C.gold:Lerp(C.ink, 0.35), ZIndex = 3, Parent = knob })
	return function(at, pull)
		root.Visible = at ~= nil
		if at and pull then
			root.Position = UDim2.fromOffset(at.X, at.Y)
			knob.Position = UDim2.fromScale(0.5 + pull.X * 0.3, 0.5 + pull.Y * 0.3)
			ring.toward(if pull.Magnitude > 0.35 then pull else nil)
		end
	end
end

return ClawPick
