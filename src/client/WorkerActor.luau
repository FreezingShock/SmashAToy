-- A worker in a show: the Worker Chute's tower and the prize chamber of the reveal. It has what a toy has
-- there (ToyModel): `move`, `paint`, `height`, `cframe`, `model` and `destroy`, so the reveal needs no
-- second way of doing things. `move` takes the middle of its floor, its face looking along +Z.
local WorkerAnim = require(script.Parent.WorkerAnim)
local WorkerAura = require(script.Parent.WorkerAura)
local WorkerRig = require(script.Parent.WorkerRig)

local WorkerActor = {}
WorkerActor.__index = WorkerActor

local TALL = 5 -- an R6 character, without its hat
local TURN = CFrame.Angles(0, math.pi, 0) -- a character looks along -Z

-- without a `kind` it is a plain body; `trait` adds what the trait looks like
function WorkerActor.new(parent: Instance, kind: string?, look: number, height: number, at: CFrame, trait: string?): any
	local model = if kind then WorkerRig.build(kind, look) else WorkerRig.bare()
	model:ScaleTo(height / TALL)
	local self = setmetatable({
		model = model, height = height, cframe = at,
		-- from the middle of its floor to its root
		foot = CFrame.new(0, height * 0.6, 0) * TURN,
		plain = nil :: { [BasePart]: { color: Color3, material: Enum.Material } }?,
		cover = nil :: Highlight?,
		anim = nil :: any,
		aura = if trait then WorkerAura.add(model, trait) else nil,
	}, WorkerActor)
	self:move(at)
	model.Parent = parent
	self.anim = WorkerAnim.new(model)
	return self
end

-- one of WorkerAnim's: "fall" in the air, "idle", "cheer"
function WorkerActor.play(self: any, act: string)
	self.anim:play(act)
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
