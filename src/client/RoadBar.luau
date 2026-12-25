-- The road through the game as one bar (shared/Road): an equal increment for each claw rarity and
-- rebirth as the last one, each with its picture in the middle over its name, so both read at a glance.
-- Under the name a block lights for each stage of that machine, and the next one shows faintly what the
-- coins held would already pay. Where you are stands proud in a cream rim. It is updated in place.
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

local GAP = 3

export type Bar = { root: Frame, draw: (road: RoadRules.Road) -> () }

local function colorOf(rarity: string): Color3
	local trim = Rarity.Info[rarity].trim
	return Color3.fromRGB(trim[1], trim[2], trim[3])
end

-- `width` by `height` in the screen's own units. 44 or more tall, so the names can be read
function RoadBar.new(parent: Instance, position: UDim2, width: number, height: number): Bar
	local root = Ui.clear({ Name = "Road", Position = position, Size = UDim2.fromOffset(width, height), ZIndex = 4, Parent = parent })
	local pipHeight = math.max(5, math.floor(height * 0.11))
	local nameHeight = math.clamp(math.floor(height * 0.28), 13, 18)
	local art = height - nameHeight - pipHeight - 7
	local segments = #Rarity.Order + 1
	local wide = math.floor((width - GAP * (segments - 1)) / segments)
	local left = math.floor((width - wide * segments - GAP * (segments - 1)) / 2)

	-- A rim is the box showing round its well, not a stroke: the play screen keeps to a budget of those
	local function increment(place: number, name: string, color: Color3, icon: string)
		local outer = Ui.box({ Name = name, Position = UDim2.fromOffset(left + (place - 1) * (wide + GAP), 0),
			Size = UDim2.fromOffset(wide, height), ZIndex = 4, Parent = root }, 6)
		local box = Ui.box({ Name = "Well", BackgroundColor3 = C.text, ZIndex = 4, Parent = outer }, 5)
		local shade = Theme.gradient(box, { C.well, C.well })
		local picture = Icons.new(icon, art, box)
		picture.AnchorPoint, picture.Position, picture.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 1), 7
		local label = Ui.text({ Name = "Rarity", Position = UDim2.fromOffset(1, art + 1), Size = UDim2.new(1, -2, 0, nameHeight),
			FontFace = Theme.Fonts.button, TextSize = nameHeight, TextScaled = true, ZIndex = 8, Parent = box })
		label.Text = string.upper(name)
		Ui.make("UITextSizeConstraint", { MaxTextSize = nameHeight, Parent = label })
		local track = Ui.clear({ Name = "Stages", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.new(1, -6, 0, pipHeight), ZIndex = 6, Parent = box })
		local function paint(state: string)
			local here = state == "here"
			local rim = if here then C.cream elseif state == "done" then color else color:Lerp(C.well, 0.45)
			local thick = if here then 3 else 2
			outer.BackgroundColor3 = rim
			box.Position, box.Size = UDim2.fromOffset(thick, thick), UDim2.new(1, -thick * 2, 1, -thick * 2)
			local mix = if state == "later" then 0.82 else 0.5
			shade.Color = ColorSequence.new(color:Lerp(C.well, mix), color:Lerp(C.well, math.min(1, mix + 0.3)))
			label.TextColor3 = if here then C.cream elseif state == "done" then color:Lerp(C.text, 0.55) else color:Lerp(C.text, 0.25)
			outer.Position = UDim2.fromOffset(left + (place - 1) * (wide + GAP), if here then -3 else 0)
			outer.Size = UDim2.fromOffset(wide, height + (if here then 6 else 0))
		end
		paint("later")
		return outer, paint, track, picture
	end

	-- a block of a track, lit from the left as far as `share`
	local function block(track: Frame, x: UDim, size: UDim, color: Color3)
		local back = Ui.box({ Position = UDim2.new(x.Scale, x.Offset, 0, 0), Size = UDim2.new(size.Scale, size.Offset, 1, 0),
			BackgroundColor3 = C.ink, BorderSizePixel = 0, ZIndex = 6, Parent = track }, 2)
		local ghost = Ui.box({ Name = "Ghost", Size = UDim2.new(), BackgroundColor3 = color, BackgroundTransparency = 0.55,
			BorderSizePixel = 0, ZIndex = 6, Parent = back }, 2)
		local fill = Ui.box({ Name = "Fill", Size = UDim2.new(), BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 7, Parent = back }, 2)
		return fill, ghost
	end

	local function full(frame: Frame, share: number, seconds: number)
		Anim.tween(frame, seconds, { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) })
		frame.Visible = share > 0
	end

	local steps = {}
	for i, rarity in Rarity.Order do
		local color = colorOf(rarity)
		local outer, paint, track, picture = increment(i, rarity, color, "shard_" .. string.lower(rarity))
		local blocks = {}
		for stage = 1, RoadRules.Stages do
			local share = 1 / RoadRules.Stages
			local fill, ghost = block(track, UDim.new((stage - 1) * share, if stage > 1 then 1 else 0), UDim.new(share, -1), color)
			blocks[stage] = { fill = fill, ghost = ghost }
		end
		steps[i] = { box = outer, paint = paint, picture = picture, blocks = blocks }
	end

	local gold = Theme.Faces.yellow[1]
	local last, paintLast, lastTrack, star = increment(segments, "Rebirth", gold, "star")
	local lastFill = block(lastTrack, UDim.new(), UDim.new(1, 0), gold)

	local shown: { number } = {}
	local wasReady = false

	local function draw(road: RoadRules.Road)
		for i, step in road.steps do
			local piece = steps[i]
			piece.paint(step.at)
			local owned = step.fill * RoadRules.Stages
			for stage, one in piece.blocks do
				full(one.fill, owned - (stage - 1), if shown[i] then 0.5 else 0)
				-- the coins held, on the first block not yet owned
				local next = stage > owned and stage - 1 <= owned
				full(one.ghost, if next then step.ghost * RoadRules.Stages else 0, 0)
			end
			if shown[i] and step.fill > shown[i] then
				Anim.punch(piece.box, 1.2)
			end
			shown[i] = step.fill
		end
		paintLast(if road.rebirth.ready then "here" else "done")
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
