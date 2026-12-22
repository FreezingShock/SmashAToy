-- The overlay a trait puts around a toy: a tinted glow, particles and a light. It follows the toy's
-- outline by itself, so it works on any toy at any size. Client Auras.luau animates the colors.
local Fonts = require(script.Parent.Fonts)
local Traits = require(script.Parent.Traits)

local Aura = {}

Aura.TAG = "ToyAura"

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

Aura.SIGN = "ToySign"

-- The floating name of a toy's trait and size. The client dresses it in their labels (client/Tag.sign);
-- the words underneath are what shows until it has. `over` puts it on top of everything.
function Aura.sign(anchor: BasePart, traitId: string?, sizeId: string?, distance: number, over: boolean?)
	if not Traits.get(traitId) and not Traits.size(sizeId) then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	-- one label a line, narrow enough that neighbours in the claw machine never overlap
	local words = string.gsub(string.upper(Traits.prefix(traitId, sizeId)), " ", "\n")
	local lines = select(2, string.gsub(words, "\n", "")) + 1
	gui.Size = UDim2.fromScale(2.4, 0.56 * lines)
	gui.ExtentsOffsetWorldSpace = Vector3.new(0, 1, 0)
	gui.StudsOffset = Vector3.new(0, 0.6, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = over == true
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

-- Returns an invisible part the caller keeps sized to the toy. `body` holds only the toy's voxels.
function Aura.new(parent: Instance, body: Model, traitId: string?, sizeId: string?, label: boolean): Part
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

		local glow = Instance.new("Highlight")
		glow.Name = "Glow"
		glow.Adornee = body
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.FillColor = color
		glow.FillTransparency = spec.fill
		glow.OutlineColor = color
		glow.OutlineTransparency = 0.25
		glow:SetAttribute("Trait", trait.id)
		glow:AddTag(Aura.TAG)
		glow.Parent = anchor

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
		Aura.sign(anchor, traitId, sizeId, 60, true)
	end
	return anchor
end

return Aura
