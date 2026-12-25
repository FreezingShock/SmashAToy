-- The prize-ticket look that the pop-ups (Popups.luau) and the toy's health bar (ToyHud.luau) share:
-- a tinted ticket with sliding stripes, the badge behind an icon, the tear line and the loud numbers.
-- A `face` is { base, light, dark }, as in Theme.Faces.
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Ticket = {}

-- a face from any one color
function Ticket.face(color: Color3): { Color3 }
	return { color, color:Lerp(C.text, 0.5), color:Lerp(C.ink, 0.35) }
end

local function deep(face: { Color3 }): { Color3 }
	return { face[1]:Lerp(face[3], 0.55), face[3] }
end

-- the deep color a ticket, sign or seal is filled with, behind its drawn frame
function Ticket.fill(parent: Instance, face: { Color3 }, props: { [string]: any }): UIGradient
	props.Name, props.BackgroundColor3, props.ZIndex, props.Parent = "Fill", C.text, 0, parent
	return Theme.gradient(Ui.box(props), deep(face))
end

local function sequence(from: Color3, middle: Color3, to: Color3): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, from), ColorSequenceKeypoint.new(0.5, middle), ColorSequenceKeypoint.new(1, to) })
end

-- The ticket itself, filling `parent`. Returns the clipped layer inside its rim, for glints, and a
-- setter for its color.
function Ticket.body(parent: Frame, width: number, height: number, face: { Color3 }): (Frame, ({ Color3 }) -> ())
	local recolor: ({ Color3 }) -> ()
	if Art.ready("notice") then
		local art = Art.new("notice", { Size = UDim2.fromScale(1, 1), Parent = parent }, height / 64)
		local rimColor = Theme.gradient(art, { face[2], face[1], face[1] })
		-- a little under the drawn border (0.133 of the height), so no seam shows between them. `height` must be
		-- the size `parent` really is: built taller and shrunk, the game shows through above and below
		local rim = math.floor(height * 0.11)
		local fillColor = Ticket.fill(parent, face, { Position = UDim2.fromOffset(rim, rim), Size = UDim2.new(1, -rim * 2, 1, -rim * 2) })
		recolor = function(new)
			rimColor.Color = sequence(new[2], new[1], new[1])
			fillColor.Color = ColorSequence.new(deep(new)[1], new[3])
		end
	else
		local plate, setRim = Ui.card({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = face[3]:Lerp(face[1], 0.2), Parent = parent }, face[1])
		local glow = Theme.glow(plate, face[1], 14, 0.5)
		recolor = function(new)
			plate.BackgroundColor3 = new[3]:Lerp(new[1], 0.2)
			setRim(new[1])
			if glow then
				glow.Color = new[1]
			end
		end
	end
	local edge = math.ceil(height * 0.15)
	local shine = Ui.clear({ Name = "Shine", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(1, -edge * 2, 1, -edge * 2),
		ClipsDescendants = true, Parent = parent })
	if Art.ready("stripes") then
		local tile = Art.tile("stripes", { Position = UDim2.fromOffset(-64, 0), Size = UDim2.fromOffset(width + 64, height), Parent = shine })
		Anim.drift(tile, 6, { Position = UDim2.new() })
	end
	return shine, recolor
end

-- The empty badge, `size` across, and a setter for its color and, if it changes, its shape. Put the
-- picture in it at ZIndex 3. Badges.of (shared/Badges.luau) picks the shape; without one it is a star,
-- as they all are until the badge sheets are uploaded.
function Ticket.seal(parent: Instance, face: { Color3 }, size: number, shape: string?): (Frame, ({ Color3 }, string?) -> ())
	local medal = Ui.clear({ Name = "Seal", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = 4, Parent = parent })
	if shape and Art.ready("badges") and Art.ready("badges_face") then
		local back = Art.badge("badges_face", shape, { Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = medal })
		local backColor = Theme.gradient(back, deep(face))
		local front = Art.badge("badges", shape, { Size = UDim2.fromScale(1, 1), ImageColor3 = face[1], Parent = medal })
		return medal, function(new, newShape)
			backColor.Color = ColorSequence.new(deep(new)[1], new[3])
			front.ImageColor3 = new[1]
			if newShape then
				Art.setBadge(back, "badges_face", newShape)
				Art.setBadge(front, "badges", newShape)
			end
		end
	end
	if Art.ready("seal") then
		local fillColor = Ticket.fill(medal, face, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.5, 0.5) })
		local art = Art.new("seal", { Size = UDim2.fromScale(1, 1), ImageColor3 = face[1], Parent = medal })
		return medal, function(new)
			fillColor.Color = ColorSequence.new(deep(new)[1], new[3])
			art.ImageColor3 = new[1]
		end
	end
	local back = math.floor(size * 0.74)
	local card, setRim = Ui.card({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(back, back),
		BackgroundColor3 = face[3], Parent = medal }, face[1])
	return medal, function(new)
		card.BackgroundColor3 = new[3]
		setRim(new[1])
	end
end

-- numbers and big words: chunky letters lit from above, with a hard edge under them
function Ticket.loud(label: TextLabel, face: { Color3 }, drop: number)
	label.TextColor3 = C.text
	Theme.gradient(label, { C.text, face[2], face[1] })
	Theme.outline(label, nil, 0.13)
	Theme.shadow(label, face[3], 0, drop, -1)
end

-- the dashed line a ticket's stub tears along, down the left edge of `parent`
function Ticket.tear(parent: Instance, height: number, compact: boolean)
	local dash = if compact then 4 else 5
	for y = height * 0.2, height * 0.78, dash * 2 do
		Ui.box({ Name = "Dash", Position = UDim2.fromOffset(0, math.floor(y)), Size = UDim2.fromOffset(if compact then 2 else 3, dash),
			BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, Parent = parent })
	end
end

return Ticket
