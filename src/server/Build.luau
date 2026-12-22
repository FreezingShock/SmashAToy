-- Small helpers for building the world from plain parts.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IconPicture = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("IconPicture"))
local PromptStyles = require(ReplicatedStorage.Shared.PromptStyles)

local Build = {}

function Build.part(parent: Instance, props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

function Build.model(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent
	return model
end

-- a text panel on the +Z face of a part
function Build.label(part: BasePart, text: string, color: Color3?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

-- puts an icon at the left end of a sign made by Build.label, once the icon has a picture
function Build.icon(part: BasePart, label: TextLabel, name: string)
	local picture = IconPicture.new(name)
	if not picture then
		return
	end
	local share = math.min(0.4, part.Size.Y / part.Size.X)
	picture.Size = UDim2.fromScale(share, 1)
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Parent = label.Parent
	label.Position = UDim2.fromScale(share, 0)
	label.Size = UDim2.fromScale(1 - share, 1)
end

-- `style` names a preset in Shared/PromptStyles; `attributes` override it for this one object
function Build.prompt(
	part: BasePart,
	name: string,
	action: string,
	object: string,
	style: string?,
	attributes: { [string]: any }?
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("PromptStyle", style)
	for key, value in attributes or {} do
		prompt:SetAttribute(key, value)
	end
	prompt.Parent = part
	CollectionService:AddTag(prompt, PromptStyles.Tag)
	return prompt
end

return Build
