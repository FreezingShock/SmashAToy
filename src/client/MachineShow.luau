-- The machine you are at, at the top of its ODDS window: the real model turning on a lit stage (drag it, tap it),
-- its name, which of its three stages it is on, and its numbers. OddsWindow puts it on RARITIES.
local BookModels = require(script.Parent.BookModels)
local BookParts = require(script.Parent.BookParts)
local BookStage = require(script.Parent.BookStage)
local CardKit = require(script.Parent.CardKit)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local MachineShow = {}

export type Spec = {
	model: string?, -- its id in Models/Catalog; nil for a rarity this machine is never built in
	icon: string, -- in place of a model
	title: string, -- "RARE CLAW I"
	name: string, -- "Tide Claw"
	color: Color3,
	stage: number,
	stages: number,
	stats: { BookParts.Benefit }, -- two or three, and
	tips: { () -> TooltipCard.Tip? }, -- what each of them means, and last what the stages are
}

local LAYOUT = {
	desktop = { tall = 176, stage = 164, pad = 14, title = 38, titleSize = 34, name = 26, nameSize = 21, chip = Vector2.new(36, 32), chipSize = 19, stat = 58, gap = 6, block = 3 },
	phone = { tall = 104, stage = 96, pad = 8, title = 22, titleSize = 20, name = 17, nameSize = 13, chip = Vector2.new(22, 19), chipSize = 11, stat = 39, gap = 4, block = 2 },
}

-- the stage leaves room for a long tool to turn; a machine stands upright and can come closer
local ZOOM = 1.32

function MachineShow.height(compact: boolean): number
	return (if compact then LAYOUT.phone else LAYOUT.desktop).tall
end

function MachineShow.draw(parent: Frame, width: number, compact: boolean, spec: Spec): ({ BookParts.Benefit }) -> ()
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local color, faces, edge = spec.color, CardKit.faces(spec.color), L.block * 2
	local plate = BookParts.panel({ Name = "MachineShow", Size = UDim2.fromScale(1, 1), Parent = parent }, color, CardKit.body(color), 0, L.block).root
	plate:FindFirstChild("Lip").Visible = false
	local tile = Ui.box({ Name = "Tile", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(0, L.stage, 1, -edge * 2), BackgroundColor3 = C.text, ZIndex = 2, Parent = plate })
	Theme.gradient(tile, { faces[1], faces[3]:Lerp(C.ink, 0.35) })
	local spot = Ui.clear({ Name = "Spot", Position = UDim2.fromOffset(edge, edge), Size = UDim2.new(0, L.stage, 1, -edge * 2), ClipsDescendants = true, ZIndex = 3, Parent = plate })
	-- A machine is many blocks: they are made once the window has come in, and put on the stage a frame later
	task.delay(0.3, function()
		if spec.model and spot.Parent then
			BookModels.machine(spec.model)
			task.wait()
		end
		if spot.Parent and parent.Parent then
			local tall = L.tall - edge * 2 - (if compact then 5 else 8)
			BookStage.new(spot, UDim2.fromOffset(0, 0), L.stage, tall).show(spec.title, { template = if spec.model then BookModels.machine(spec.model) else nil, icon = spec.icon, front = 1, found = true, color = color, scale = ZOOM })
		end
	end)

	local left = edge + L.stage + L.pad
	local room = width - left - L.pad
	local chips = spec.stages * L.chip.X + (spec.stages - 1) * L.gap
	local title = Ui.text({ Name = "Part", Position = UDim2.fromOffset(left, L.pad - 2), Size = UDim2.fromOffset(room - chips - L.pad, L.title), FontFace = Theme.Fonts.heading, TextSize = L.titleSize,
		TextScaled = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Text = spec.title, ZIndex = 4, Parent = plate })
	Ui.make("UITextSizeConstraint", { MaxTextSize = L.titleSize, MinTextSize = 10, Parent = title })
	Theme.gradient(title, { C.text, faces[2] })
	Theme.outline(title)
	-- its stages: the ones reached are lit, the one it is on is white round the edge
	for i = 1, spec.stages do
		local lit = i <= spec.stage
		local chip = Ui.box({ Name = "Stage_" .. i, Position = UDim2.fromOffset(width - L.pad - chips + (i - 1) * (L.chip.X + L.gap), L.pad), Size = UDim2.fromOffset(L.chip.X, L.chip.Y),
			BackgroundColor3 = if lit then color else C.well, ZIndex = 4, Parent = plate })
		Ui.border(chip, 2, if i == spec.stage then C.text elseif lit then color else color:Lerp(C.ink, 0.4))
		local said = Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.heading, TextSize = L.chipSize, TextWrapped = false, Text = string.rep("I", i),
			TextColor3 = if lit then C.text else color:Lerp(C.ink, 0.2), ZIndex = 5, Parent = chip })
		if lit then
			Theme.outline(said, nil, 0.1)
		end
	end
	local steps = Ui.clear({ Name = "Stages", Position = UDim2.fromOffset(width - L.pad - chips, L.pad), Size = UDim2.fromOffset(chips, L.chip.Y), ZIndex = 6, Parent = plate })
	Tooltip.attach(steps, spec.tips[#spec.stats + 1], { tap = true })
	local name = Ui.text({ Name = "MachineName", Position = UDim2.fromOffset(left, L.pad - 2 + L.title), Size = UDim2.fromOffset(room, L.name), FontFace = Theme.Fonts.button, TextSize = L.nameSize,
		TextWrapped = false, TextColor3 = color:Lerp(C.text, 0.6), TextXAlignment = Enum.TextXAlignment.Left, Text = string.upper(spec.name), ZIndex = 4, Parent = plate })
	Theme.outline(name, nil, 0.12)
	local each = math.floor((room - (#spec.stats - 1) * L.gap) / #spec.stats)
	local tiles: { Frame } = {}
	local function state(stats: { BookParts.Benefit })
		for i, stat in stats do
			if tiles[i] then
				tiles[i]:Destroy()
			end
			local tile = BookParts.benefit(plate, UDim2.fromOffset(left + (i - 1) * (each + L.gap), L.tall - L.pad - L.stat), each, L.stat, stat)
			tile.ZIndex = 4
			tiles[i] = tile
			Tooltip.attach(tile, spec.tips[i], { tap = true })
		end
	end
	state(spec.stats)
	return state
end

return MachineShow
