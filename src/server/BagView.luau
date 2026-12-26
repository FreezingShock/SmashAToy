-- The bag on a player's back, and how full it is. Looks only, no physics. The server builds it, so everyone sees
-- it; the bar and everything that moves are played by each client (client/BagFills), which reads the model's
-- attributes: Bag, its id; Fill, 0 to 1; Words, what the bar says; Scale; Frame, where it sits on the torso; Pieces, how many move.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BagModels = require(Shared.Models.BagModels)
local BagPose = require(Shared.Models.BagPose)
local Flush = require(Shared.Flush)
local Fonts = require(Shared.Fonts)
local Build = require(script.Parent.Build)

local BagView = {}

local NAME = "BagOnBack"
local FILL = Color3.new(1, 1, 1)

-- One of each bag is built and kept: pushing apart the faces that would flicker is slow, and every bag of a kind is the same.
local built: { [string]: Model } = {}

-- the words over the bar, on the invisible pane in front of it
local function words(pane: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Bar"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(math.floor(112 * pane.Size.X / pane.Size.Y), 112)
	gui.LightInfluence = 0
	gui.MaxDistance = 70
	gui.ClipsDescendants = true
	local label = Instance.new("TextLabel")
	label.Name = "Words"
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position, label.Size = UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.94, 0.7)
	label.FontFace = Fonts.value
	label.TextScaled = true
	label.TextColor3 = FILL
	label.Text = ""
	label.ZIndex = 2
	label.Parent = gui
	local line = Instance.new("UIStroke")
	line.Color = Color3.fromRGB(23, 16, 46)
	line.Thickness = 7
	line.LineJoinMode = Enum.LineJoinMode.Round
	line.Parent = label
	gui.Parent = pane
end

local function template(id: string): Model
	if built[id] then
		return built[id]
	end
	local model = Instance.new("Model")
	model.Name = NAME
	local still = {}
	for i, spec in (BagModels.raw(id)) do
		local part = Build.piece(model, spec, CFrame.identity, 1)
		part.Anchored = false
		part.Massless = true
		part.CastShadow = spec[4] ~= "Neon" and not spec.clear
		if spec.anim or spec.part then
			part.Name = "Moves"
			part:SetAttribute("Piece", i) -- its place in BagModels.raw
			if spec.part == "pane" then
				words(part)
			end
		else
			part.Name = "Bag"
			table.insert(still, part)
		end
	end
	Flush.separate(still, nil, true)
	built[id] = model
	return model
end

-- the straps go over the shoulders and down the chest, and fit the body they are on
local function straps(model: Model, torso: BasePart, color: Color3, buckle: Color3)
	local x, y, z = torso.Size.X, torso.Size.Y, torso.Size.Z
	local function strip(size: Vector3, at: Vector3, paint: Color3)
		local part = Build.part(model, { Name = "Strap", Size = size, CFrame = torso.CFrame * CFrame.new(at), Color = paint,
			Anchored = false, CanCollide = false, CanQuery = false, Massless = true, CastShadow = false })
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = torso, part
		weld.Parent = part
	end
	for _, side in { -1, 1 } do
		local at = side * x * 0.31
		strip(Vector3.new(x * 0.14, y * 0.86, 0.08), Vector3.new(at, y * 0.07, -z / 2 - 0.035), color)
		strip(Vector3.new(x * 0.145, 0.09, z + 0.15), Vector3.new(at, y / 2 + 0.04, 0), color)
		strip(Vector3.new(x * 0.19, y * 0.11, 0.12), Vector3.new(at, y * 0.08, -z / 2 - 0.045), buckle)
	end
end

function BagView.wear(character: Model?, bag: any)
	if not character then
		return
	end
	local old = character:FindFirstChild(NAME)
	local fill, said = old and old:GetAttribute("Fill") or 0, old and old:GetAttribute("Words") or ""
	local torso = (character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		if old then
			old:Destroy()
		end
		return
	end
	local list = BagModels.raw(bag.id)
	local model = template(bag.id):Clone()
	-- a little bigger with each bag, and as wide as the body
	local s = (if bag.from then 0.55 else 0.475 + bag.index * 0.004) * math.clamp(torso.Size.X / 2, 0.6, 1.8)
	-- its flat back against the player's, its front to whoever is behind them
	local frame = CFrame.new(0, -2.05 * s, torso.Size.Z / 2) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -0.9 * s)
	model:SetAttribute("Bag", bag.id)
	model:SetAttribute("Scale", s)
	model:SetAttribute("Frame", frame)
	model:SetAttribute("Fill", fill)
	model:SetAttribute("Words", said)
	local pieces = 0
	for _, part in model:GetChildren() :: { any } do
		local rest = part.CFrame
		local at = frame * (CFrame.new(rest.Position * s) * rest.Rotation)
		part.Size *= s
		part.CFrame = torso.CFrame * at
		local piece = part:GetAttribute("Piece")
		if piece then
			pieces += 1
			-- a client moves these about their rest, which for the bar is a full bag
			local joint = Instance.new("Motor6D")
			joint.Name = "Joint"
			joint.Part0, joint.Part1, joint.C0 = torso, part, at
			joint.Parent = part
			local lamp = list[piece].light
			if lamp then
				part:FindFirstChildOfClass("PointLight").Range = lamp[1] * s
			end
		else
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = torso, part
			weld.Parent = part
		end
	end
	local trim, color = bag.trim, bag.color
	straps(model, torso, Color3.fromRGB(color[1] * 0.7, color[2] * 0.7, color[3] * 0.7), Color3.fromRGB(trim[1], trim[2], trim[3]))
	model:SetAttribute("Pieces", pieces)
	-- the old one goes last, so the back is never bare
	model.Parent = character
	if old then
		old:Destroy()
	end
end

local function short(n: number): string
	n = math.floor(n + 1e-6)
	if n < 10000 then
		return tostring(n)
	elseif n < 1e6 then
		return `{math.floor(n / 100) / 10}K`
	end
	return `{math.floor(n / 1e5) / 10}M`
end

-- Shows how full it is. A bag that never fills creeps on and on without getting there.
function BagView.fill(character: Model?, voxels: number, room: number, endless: boolean?)
	local model = character and character:FindFirstChild(NAME)
	if not model then
		return
	end
	local share, said
	if endless then
		share, said = BagPose.endless(voxels), short(voxels) .. " PARTS"
	else
		share = math.clamp(voxels / room, 0, 1)
		said = if voxels >= room - 1e-3 then "FULL!" else `{short(voxels)}/{short(room)}`
	end
	share = math.floor(share * 500 + 0.5) / 500 -- small enough to look smooth, big enough not to send every crumb
	if model:GetAttribute("Fill") ~= share then
		model:SetAttribute("Fill", share)
	end
	local label = model:FindFirstChild("Words", true)
	if label and label.Text == "" then
		label.Text = said -- there from the first frame; from then on each client writes it
	end
	if model:GetAttribute("Words") ~= said then
		model:SetAttribute("Words", said)
	end
end

return BagView
