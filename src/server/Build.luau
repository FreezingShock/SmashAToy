-- Small helpers for building the world from plain parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fonts = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Fonts"))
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

-- one piece of a tool model (see Shared/Models/ToolModels), `scale` times its size
function Build.piece(parent: Instance, spec: any, frame: CFrame, scale: number): Part
	local size, at, color = spec[1], spec[2], spec[3]
	local rot = spec.rot or { 0, 0, 0 }
	local part = Build.part(parent, {
		Name = spec.name or "Piece",
		Transparency = spec.clear or 0,
		Size = Vector3.new(size[1], size[2], size[3]) * scale,
		Color = Color3.fromRGB(color[1], color[2], color[3]),
		Material = (Enum.Material :: any)[spec[4]],
		Shape = if spec[5] then (Enum.PartType :: any)[spec[5]] else nil,
		CanCollide = false,
		CanQuery = false,
		CFrame = frame
			* CFrame.new(at[1] * scale, at[2] * scale, at[3] * scale)
			* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])),
	})
	if spec.light then
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = part.Color, spec.light[1] * scale, spec.light[2], false
		lamp.Parent = part
	end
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
	label.FontFace = Fonts.name
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

-- A price on a sign made by Build.label: the icon and the number side by side, the pair centred
-- across and down. TextScaled can't say how wide a number came out, so the size is picked here.
function Build.price(part: BasePart, label: TextLabel, name: string)
	local width, height = part.Size.X * 40, part.Size.Y * 40 -- Build.label draws 40 pixels to a stud
	local art = math.floor(height * 0.8)
	local size = math.floor(math.min(height * 1.1, (width - art - 16) / (#label.Text * 0.48)))
	label.TextScaled, label.TextSize, label.TextWrapped = false, size, false
	label.AutomaticSize, label.Size = Enum.AutomaticSize.X, UDim2.fromScale(0, 1)
	label.LayoutOrder = 2
	-- Teko's figures sit high in their line (Theme.Value.drop on screens)
	local drop = Instance.new("UIPadding")
	drop.PaddingTop = UDim.new(0, math.floor(size * 0.11 + 0.5))
	drop.Parent = label
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.Padding = UDim.new(0, 8)
	row.Parent = label.Parent
	local picture = IconPicture.new(name)
	if picture then
		picture.Size = UDim2.fromOffset(art, art)
		picture.ScaleType = Enum.ScaleType.Fit
		picture.LayoutOrder = 1
		picture.Parent = label.Parent
	end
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
	if not prompt:GetAttribute("UpgradeCard") then -- UpgradeCard draws those, not Prompts
		prompt:AddTag(PromptStyles.Tag)
	end
	return prompt
end

-- 12500 as 12,500
function Build.commas(n: number): string
	local text = tostring(math.floor(n))
	local count
	repeat
		text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	until count == 0
	return text
end

return Build
