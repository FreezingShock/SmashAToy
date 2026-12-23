-- A worker in a show: the Worker Chute's tower and the prize chamber of the reveal. It has what a toy has
-- there (ToyModel): `move`, `paint`, `height`, `cframe`, `model` and `destroy`, so the reveal needs no
-- second way of doing things. `move` takes the middle of its floor, its face looking along +Z.
local WorkerAura = require(script.Parent.WorkerAura)
local WorkerFigure = require(script.Parent.WorkerFigure)

local WorkerActor = {}
WorkerActor.__index = WorkerActor

local TURN = CFrame.Angles(0, math.pi, 0) -- a character looks along -Z

-- `trait` adds what the trait looks like
function WorkerActor.new(parent: Instance, kind: string, look: number, height: number, at: CFrame, trait: string?): any
	local model = WorkerFigure.build(kind, look)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		end
	end
	root.Anchored = true
	-- hats and hair count, so that nobody's head leaves the picture
	local _, size = model:GetBoundingBox()
	model:ScaleTo(model:GetScale() * height / size.Y)
	local low = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			low = math.min(low, part.Position.Y - part.Size.Y / 2)
		end
	end
	local self = setmetatable({
		model = model, height = height, cframe = at,
		-- from the middle of its floor to its pivot
		foot = CFrame.new(0, model:GetPivot().Position.Y - low, 0) * TURN,
		plain = nil :: { [BasePart]: { color: Color3, material: Enum.Material } }?,
		cover = nil :: Highlight?,
		aura = if trait then WorkerAura.add(model, trait) else nil,
	}, WorkerActor)
	self:move(at)
	model.Parent = parent
	return self
end

function WorkerActor.move(self: any, at: CFrame)
	self.cframe = at
	self.model:PivotTo(at * self.foot)
end

-- one color all over, clothes and face too; nil brings them back
function WorkerActor.paint(self: any, color: Color3?)
	if color then
		if not self.plain then
			self.plain = {}
			for _, part in self.model:GetDescendants() do
				if part:IsA("BasePart") then
					self.plain[part] = { color = part.Color, material = part.Material }
				end
			end
			local cover = Instance.new("Highlight")
			cover.FillTransparency, cover.OutlineTransparency = 0, 1
			cover.DepthMode = Enum.HighlightDepthMode.Occluded
			cover.Parent = self.model
			self.cover = cover
		end
		self.cover.FillColor = color
		for part in self.plain do
			part.Color, part.Material = color, Enum.Material.SmoothPlastic
		end
	elseif self.plain then
		for part, was in self.plain do
			part.Color, part.Material = was.color, was.material
		end
		self.cover:Destroy()
		self.plain, self.cover = nil, nil
	end
end

function WorkerActor.destroy(self: any)
	if self.aura then
		self.aura.stop()
	end
	self.model:Destroy()
end

return WorkerActor
