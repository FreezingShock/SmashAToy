-- The overlay a trait puts around a toy: a tinted glow, particles and a light. It follows the toy's
-- outline by itself, so it works on any toy at any size. Client Auras.luau animates the colors.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Traits = require(ReplicatedStorage.Shared.Traits)
local Build = require(script.Parent.Build)

local Aura = {}

Aura.TAG = "ToyAura"

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- 20000 -> "20,000"
local function commas(n: number): string
	local text = string.format("%d", n)
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

-- Returns an invisible part the caller keeps sized to the toy. `body` holds only the toy's voxels.
function Aura.new(parent: Instance, body: Model, traitId: string?, sizeId: string?, label: boolean): Part
	local anchor = Build.part(parent, {
		Name = "Aura",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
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
		local gui = Instance.new("BillboardGui")
		gui.Name = "Label"
		gui.Size = UDim2.fromScale(2.7, 0.9)
		gui.ExtentsOffsetWorldSpace = Vector3.new(0, 1, 0)
		gui.StudsOffset = Vector3.new(0, 0.6, 0)
		gui.LightInfluence = 0
		gui.AlwaysOnTop = true
		gui.MaxDistance = 60
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.TextScaled = true
		text.TextColor3 = rgb(Traits.color(traitId, sizeId) :: { number })
		text.TextStrokeTransparency = 0
		text.Text = `{string.upper(Traits.prefix(traitId, sizeId))}\n1 in {commas(Traits.oneIn(traitId, sizeId))}`
		text.Parent = gui
		gui.Parent = anchor
	end
	return anchor
end

return Aura
