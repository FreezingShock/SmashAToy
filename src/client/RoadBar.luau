-- The road through the game as one bar (shared/Road): an increment in its own color for each claw
-- rarity, and rebirth as the last one. An increment fills a third for each stage of that machine, and
-- shows faintly what the coins held would already pay. It is updated in place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
local RoadRules = require(Shared:WaitForChild("Road"))

local Anim = require(script.Parent.Anim)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RoadBar = {}

-- how wide each increment is, against a plain one
local HERE, LAST, GAP = 2.4, 2.6, 3

export type Bar = { root: Frame, draw: (road: RoadRules.Road) -> () }

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

local function word(parent: Instance, height: number, size: number): TextLabel
	local label = Ui.text({ Size = UDim2.fromOffset(0, height), FontFace = Theme.Fonts.button, TextSize = size,
		TextColor3 = C.cream, TextScaled = true, ZIndex = 8, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
	Theme.outline(label, nil, 0.16)
	return label
end

-- `width` by `height` in the screen's own units
function RoadBar.new(parent: Instance, position: UDim2, width: number, height: number): Bar
	local root = Ui.clear({ Name = "Road", Position = position, Size = UDim2.fromOffset(width, height), ZIndex = 4, Parent = parent })
	local textSize = math.max(13, math.floor(height * 0.6))

	-- A rim is the box showing round its well, not a stroke: the play screen keeps to a budget of those
	local function increment(name: string, color: Color3)
		local outer = Ui.box({ Name = name, BackgroundColor3 = color:Lerp(C.well, 0.45), ZIndex = 4, Parent = root }, 4)
		local box = Ui.box({ Name = "Well", BackgroundColor3 = C.well, ZIndex = 4, Parent = outer }, 3)
		local function rim(tint: Color3, thick: number)
			outer.BackgroundColor3 = tint
			box.Position, box.Size = UDim2.fromOffset(thick, thick), UDim2.new(1, -thick * 2, 1, -thick * 2)
		end
		rim(outer.BackgroundColor3, 2)
		local ghost = Ui.box({ Name = "Ghost", Size = UDim2.new(), BackgroundColor3 = color, BackgroundTransparency = 0.7,
			BorderSizePixel = 0, ZIndex = 5, Parent = box }, 3)
		local fill = Ui.box({ Name = "Fill", Size = UDim2.new(), BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.28),
			BorderSizePixel = 0, ZIndex = 6, Parent = box }, 3)
		-- the lit lip along its top, as on the block bars
		Ui.box({ Name = "Lip", Size = UDim2.new(1, 0, 0, math.max(2, math.floor(height * 0.18))), BackgroundColor3 = color,
			BorderSizePixel = 0, ZIndex = 6, Parent = fill }, 2)
		return outer, rim, box, fill, ghost
	end

	local steps = {}
	for i, rarity in Rarity.Order do
		local outer, rim, box, fill, ghost = increment(rarity, colorOf(rarity))
		local icon = Icons.new(("shard_" .. string.lower(rarity)), height - 4, box)
		icon.AnchorPoint, icon.ZIndex = Vector2.new(0.5, 0.5), 7
		steps[i] = { box = outer, rim = rim, fill = fill, ghost = ghost, icon = icon, color = colorOf(rarity) }
	end

	local gold = Theme.Faces.yellow[1]
	local last, lastRim, _, lastFill = increment("Rebirth", gold)
	local star = Icons.new("star", height + 2, last)
	star.AnchorPoint, star.Position, star.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0, math.floor(height / 2) + 2, 0.5, 0), 7
	local lastLabel = word(last, height, textSize)
	lastLabel.Text = "REBIRTH"
	local hereLabel = word(root, height, textSize) -- one name, moved to wherever you are

	local shown: { number } = {}
	local wasReady = false

	local function full(frame: Frame, share: number, seconds: number)
		Anim.tween(frame, seconds, { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) })
		frame.Visible = share > 0
	end

	local function draw(road: RoadRules.Road)
		local units = LAST
		for _, step in road.steps do
			units += if step.at == "here" then HERE else 1
		end
		local unit = (width - GAP * #road.steps) / units
		local x = 0
		for i, step in road.steps do
			local piece = steps[i]
			local here = step.at == "here"
			local wide = math.floor(unit * (if here then HERE else 1))
			local rise = if here then 2 else 0 -- where you are stands proud
			piece.box.Position = UDim2.fromOffset(x, -rise)
			piece.box.Size = UDim2.fromOffset(wide, height + rise * 2)
			piece.rim(if here then C.cream else piece.color:Lerp(C.well, 0.45), if here then 3 else 2)
			local art = if here then height else height - 6
			piece.icon.Size = UDim2.fromOffset(art, art)
			piece.icon.Position = UDim2.new(0, if here then math.floor(art / 2) + 1 else math.floor(wide / 2), 0.5, 0)
			if here then
				hereLabel.Text = string.upper(step.rarity)
				hereLabel.Position = UDim2.fromOffset(x + art + 1, 0)
				hereLabel.Size = UDim2.fromOffset(wide - art - 3, height)
			end
			full(piece.fill, step.fill, if shown[i] then 0.5 else 0)
			full(piece.ghost, step.fill + step.ghost, 0)
			if shown[i] and step.fill > shown[i] then
				Anim.punch(piece.box, 1.25)
			end
			shown[i] = step.fill
			x += wide + GAP
		end
		last.Position = UDim2.fromOffset(x, -2)
		last.Size = UDim2.fromOffset(width - x, height + 4)
		lastLabel.Position = UDim2.fromOffset(height + 3, 2)
		lastLabel.Size = UDim2.fromOffset(width - x - height - 6, height)
		lastRim(if road.rebirth.ready then C.cream else gold, if road.rebirth.ready then 3 else 2)
		full(lastFill, road.rebirth.fill, 0.5)
		if road.rebirth.ready ~= wasReady then
			wasReady = road.rebirth.ready
			if wasReady then
				Anim.breathe(star, 1.18, 0.8)
			else
				Anim.stop(star)
			end
		end
	end

	return { root = root, draw = draw }
end

return RoadBar
