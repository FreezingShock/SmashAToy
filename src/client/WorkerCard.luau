-- The pieces that every screen about workers draws the same way: their portrait, their stars, their color
-- and a hover card. Used by the WORKERS window and by the Worker Chute's reveal.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))
local Workers = require(Shared:WaitForChild("Workers"))

local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local TooltipCard = require(script.Parent.TooltipCard)
local Ui = require(script.Parent.Ui)
local WorkerAnim = require(script.Parent.WorkerAnim)
local WorkerRig = require(script.Parent.WorkerRig)
local C = Theme.Colors

local WorkerCard = {}

function WorkerCard.rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

function WorkerCard.color(kindId: string): Color3
	local kind = Workers.kind(kindId)
	local info = kind and Rarity.Info[Workers.rarityName(kind)]
	return if info then WorkerCard.rgb(info.trim) else C.edge
end

-- "x1.45"
function WorkerCard.times(value: number): string
	return `x{math.floor(value * 100 + 0.5) / 100}`
end

-- a trait with a picture among the toy traits uses it
function WorkerCard.traitSpec(id: string?): any
	local trait = Workers.trait(id)
	return if trait then { tag = "trait", text = trait.name, color = WorkerCard.rgb(trait.color), icon = "shiny" } else nil
end

-- The worker in a viewport: `whole` shows them head to toe, otherwise head and shoulders.
function WorkerCard.portrait(parent: Instance, worker: Workers.Record, whole: boolean): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Portrait"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Ambient = Color3.fromRGB(170, 166, 190)
	frame.LightColor = Color3.fromRGB(255, 248, 236)
	frame.LightDirection = Vector3.new(0.4, -1, 0.8)
	local model = WorkerRig.build(worker.kind, worker.look)
	local world = Instance.new("WorldModel") -- a rig keeps its clothes and its pose in one
	model.Parent = world
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	-- its root is at the origin and its feet 3 studs under that; hats and hair arrive later, so they get their room now
	local look = if whole then Vector3.new(0, -0.1, 0) else Vector3.new(0, 1.65, 0)
	local far = if whole then 16 else 9.8
	-- a character looks toward -Z
	camera.CFrame = CFrame.lookAt(look + Vector3.new(0.38, 0.12, -1).Unit * far, look)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	if whole then
		WorkerAnim.new(model):play("idle")
	end
	return frame
end

-- five stars, the ones a worker has lit; they fill `props` from the left
function WorkerCard.stars(parent: Instance, props: { [string]: any }, size: number, count: number, centered: boolean?): Frame
	local line = Ui.clear(props)
	line.Name, line.Parent = "Stars", parent
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = if centered then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left,
		Padding = UDim.new(0, math.max(1, math.floor(size / 12))), Parent = line })
	for i = 1, Workers.MaxStars do
		local star = Icons.new("star", size, line)
		star.LayoutOrder = i
		if i > count then
			(star :: any).ImageColor3 = Color3.fromRGB(62, 54, 104)
			;(star :: any).ImageTransparency = 0.35
		end
	end
	return line
end

function WorkerCard.tip(worker: Workers.Record, working: boolean): TooltipCard.Tip
	local kind = Workers.kind(worker.kind) :: any
	local stats: any = Workers.stats(worker)
	local rows: { TooltipCard.Row } = {}
	for _, stat in Workers.StatOrder do
		local info = Workers.StatInfo[stat]
		table.insert(rows, { icon = info.icon, name = info.name, value = WorkerCard.times(stats[stat]) })
	end
	local trait = Workers.trait(worker.trait)
	return { title = `{worker.name} the {kind.name}`, kicker = Workers.rarityName(kind), icon = kind.icon, color = WorkerCard.color(worker.kind), glow = kind.rarity,
		count = `LV{worker.level}`, text = if trait then `{trait.name}: {trait.about}` else kind.about, rows = rows,
		hint = if working then "AT WORK" else nil }
end

return WorkerCard
