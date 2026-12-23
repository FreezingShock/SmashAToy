-- What a trait puts around a toy: particles, a light and a voxel outline in its colors. The outline is
-- drawn on each screen (client/Auras asks client/Highlighter), round the model named Body beside it.
local Fonts = require(script.Parent.Fonts)
local Traits = require(script.Parent.Traits)

local Aura = {}

Aura.TAG = "ToyAura"

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

Aura.SIGN = "ToySign"

-- The floating name of a toy's trait and size. The client dresses it in their labels (client/Tag.sign);
-- the words underneath are what shows until it has.
-- It stands in the world like the toy: walls and the goal arrow cover it.
-- `wide` is the room it has, in studs: a shelf of small toys needs small labels. It sits right on top of
-- the anchor however many lines it has, so it is plain whose it is.
function Aura.sign(anchor: BasePart, traitId: string?, sizeId: string?, distance: number, wide: number?)
	if not Traits.get(traitId) and not Traits.size(sizeId) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	-- one label a line, narrow enough that neighbours in the claw machine never overlap
	local words = string.gsub(string.upper(Traits.prefix(traitId, sizeId)), " ", "\n")
	local lines = select(2, string.gsub(words, "\n", "")) + 1
	local across = wide or 2.4
	local tall = across * 0.233 * lines
	gui.Size = UDim2.fromScale(across, tall)
	gui.ExtentsOffsetWorldSpace = Vector3.new(0, 1, 0)
	gui.StudsOffset = Vector3.new(0, if wide then tall / 2 + 0.08 else 0.6, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = distance
	gui:SetAttribute("Trait", traitId)
	gui:SetAttribute("Size", sizeId)
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.FontFace = Fonts.name
	text.TextScaled = true
	text.TextColor3 = rgb(Traits.color(traitId, sizeId) :: { number })
	text.TextStrokeTransparency = 0
	text.Text = words
	text.Parent = gui
	gui:AddTag(Aura.SIGN)
	gui.Parent = anchor
end

-- Returns an invisible part the caller keeps sized to the toy. `body` holds only the toy's voxels
-- and is what gets the outline.
function Aura.new(parent: Instance, body: Model, traitId: string?, sizeId: string?, label: boolean, wide: number?): Part
	local anchor = Instance.new("Part")
	anchor.Name = "Aura"
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery, anchor.CastShadow = false, false, false, false
	anchor.Parent = parent
	local trait = Traits.get(traitId)
	if trait then
		local spec = trait.look.aura
		local color = rgb(trait.color)

		anchor:SetAttribute("Trait", trait.id)
		anchor:AddTag(Aura.TAG)

		local emitter = Instance.new("ParticleEmitter")
		if spec.texture then
			emitter.Texture = spec.texture
		end
		emitter.Color = ColorSequence.new(rgb(spec.cycle[1]), rgb(spec.cycle[2]))
		emitter.LightEmission = 0.7
		-- shelf toys are small, so their particles are too
		local scale = if label then 0.4 else 1
		emitter.Rate = spec.rate * (if label then 0.5 else 1)
		emitter.Size = NumberSequence.new(spec.size * scale, 0)
		emitter.Transparency = NumberSequence.new(0.35, 1)
		emitter.Lifetime = NumberRange.new(0.8, 1.6)
		emitter.Speed = NumberRange.new(0.2, 0.6)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, spec.rise * scale, 0)
		emitter.RotSpeed = NumberRange.new(-60, 60)
		emitter.Parent = anchor

		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = if label then 3 else 12
		light.Brightness = 0.35 -- it sits inside the toy, so more than this bleaches it
		light.Parent = anchor
	end
	if label then
		Aura.sign(anchor, traitId, sizeId, 60, wide)
	end
	return anchor
end

return Aura
