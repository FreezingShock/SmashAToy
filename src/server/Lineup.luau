-- Every model in the game, laid out in labelled lines for looking over in Studio. It is not
-- part of play: nothing calls it in a running game, and the server removes any line-up left
-- in the place when the game starts. In Studio, with Play stopped, run in the command bar:
--   require(game.ServerScriptService.Game.Lineup).build()
-- and to take it away again:
--   require(game.ServerScriptService.Game.Lineup).clear()
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Rarity = require(Shared.Rarity)
local Tools = require(Shared.Tools)
local Catalog = require(Shared.Models.Catalog)
local ToolModels = require(Shared.Models.ToolModels)
local Build = require(script.Parent.Build)
local ModelLoader = require(script.Parent.ModelLoader)
local ToolView = require(script.Parent.ToolView)
local ToyView = require(script.Parent.ToyView)

local Lineup = {}

Lineup.Name = "LineUp"

local ORIGIN = Vector3.new(0, 0, -600) -- well clear of the arcade
local GAP = 5 -- studs between neighbours
local TOY_Z, MACHINE_Z, TOOL_Z = 0, -45, 35 -- tall models at the back, small ones in front
local PROP_Z = -95 -- decoration behind the machines

local function tint(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- a floor tile under one model, with its name on the front edge
local function stand(parent: Instance, x: number, z: number, width: number, depth: number, text: string, color: Color3)
	Build.part(parent, {
		Name = "Floor",
		Size = Vector3.new(width + GAP - 0.5, 1, depth),
		CFrame = CFrame.new(ORIGIN + Vector3.new(x, -0.5, z)),
		Color = Color3.fromRGB(38, 40, 54),
	})
	local sign = Build.part(parent, {
		Name = "Sign",
		Size = Vector3.new(width + GAP - 1, 2, 0.4),
		CFrame = CFrame.new(ORIGIN + Vector3.new(x, 1, z + depth / 2 + 0.2)),
		Color = Color3.fromRGB(20, 20, 30),
	})
	Build.label(sign, text, color)
end

-- places items left to right, centred on x = 0; `width` sizes each one, `place` builds it
local function row(items: { any }, width: (any) -> number, place: (any, number, number) -> ())
	local total = 0
	for _, item in items do
		total += width(item) + GAP
	end
	local x = -total / 2
	for _, item in items do
		local w = width(item)
		place(item, x + (w + GAP) / 2, w)
		x += w + GAP
	end
end

local function toys(): { any }
	local list = {}
	for _, module in Shared.Toys:GetChildren() do
		table.insert(list, require(module) :: any)
	end
	table.sort(list, function(a, b)
		local ta, tb = Config.Rarity[a.rarity].tier, Config.Rarity[b.rarity].tier
		if ta ~= tb then
			return ta < tb
		end
		return a.id < b.id
	end)
	return list
end

function Lineup.clear()
	local old = workspace:FindFirstChild(Lineup.Name)
	while old do
		old:Destroy()
		old = workspace:FindFirstChild(Lineup.Name)
	end
end

-- One model by itself where the line-up would stand (StudioKit.render). Returns its size and middle.
function Lineup.one(kind: string, id: string, look: { trait: string?, size: string? }?): (Vector3, Vector3)
	Lineup.clear()
	local root = Instance.new("Folder")
	root.Name = Lineup.Name
	local at = CFrame.new(ORIGIN)
	if kind == "toy" then
		local module = assert(Shared.Toys:FindFirstChild(id), `no toy "{id}"`)
		local toy = require(module) :: any
		ToyView.new(root, toy, at, Config.voxel(toy.grid), false, { trait = look and look.trait, size = look and look.size })
	elseif kind == "tool" then
		local info = Tools.get(id)
		assert(info, `no tool "{id}"`)
		local tool = ToolView.new(info)
		local model = Build.model(root, id)
		for _, part in tool:GetChildren() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CFrame = at * part.CFrame
				part.Parent = model
			end
		end
		tool:Destroy()
	else
		ModelLoader.spawn(root, id, at)
	end
	root.Parent = workspace
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			low = low:Min(part.Position - part.Size / 2)
			high = high:Max(part.Position + part.Size / 2)
		end
	end
	assert(low.X <= high.X, `{kind} {id} has no parts`)
	return high - low, (low + high) / 2
end

function Lineup.build(): Folder
	Lineup.clear()
	local root = Instance.new("Folder")
	root.Name = Lineup.Name

	local function group(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
		return f
	end

	-- toys at the size they have on the smash pad, turned so their fronts face the viewer
	local toyFolder = group("Toys")
	row(toys(), function(toy)
		return math.max(toy.grid[1] * Config.voxel(toy.grid), 8)
	end, function(toy, x, w)
		local at = CFrame.new(ORIGIN + Vector3.new(x, 0, TOY_Z)) * CFrame.Angles(0, math.pi, 0)
		ToyView.new(toyFolder, toy, at, Config.voxel(toy.grid), false)
		stand(toyFolder, x, TOY_Z, w, 14, `{toy.name} ({toy.rarity})`, Config.Rarity[toy.rarity].color)
	end)

	local machineFolder = group("Machines")
	local machines, props = {}, {}
	for _, entry in Catalog.List do
		table.insert(if entry.kind == "prop" then props else machines, entry)
	end
	row(machines, function()
		return 14
	end, function(entry, x, w)
		ModelLoader.spawn(machineFolder, entry.id, CFrame.new(ORIGIN + Vector3.new(x, 0, MACHINE_Z)))
		local color = if entry.rarity then tint(Rarity.Info[entry.rarity].trim) else Color3.new(1, 1, 1)
		local text = if entry.rarity then `{entry.name} ({entry.rarity})` else entry.name
		stand(machineFolder, x, MACHINE_Z, w, 14, text, color)
	end)

	local propFolder = group("Props")
	row(props, function()
		return 24
	end, function(entry, x, w)
		-- hung and wall pieces stand on the floor here, which is enough to look at them
		ModelLoader.spawn(propFolder, entry.id, CFrame.new(ORIGIN + Vector3.new(x, 0, PROP_Z)))
		stand(propFolder, x, PROP_Z, w, 44, entry.name, Color3.new(1, 1, 1))
	end)

	local toolFolder = group("Tools")
	row(Tools.List, function()
		return 6
	end, function(info, x, w)
		-- lift the tool so its lowest piece rests just above the floor
		local low = 0
		for _, spec in ToolModels[info.id] do
			low = math.min(low, spec[2][2] - math.max(spec[1][2], spec[1][3]) / 2)
		end
		local tool = ToolView.new(info)
		local model = Build.model(toolFolder, info.name)
		for _, part in tool:GetChildren() do
			if part:IsA("BasePart") then
				for _, joint in part:GetChildren() do
					if joint:IsA("WeldConstraint") or joint:IsA("Motor6D") then
						joint:Destroy()
					end
				end
				part.Anchored = true
				part.CFrame = CFrame.new(ORIGIN + Vector3.new(x, 0.5 - low, TOOL_Z)) * part.CFrame
				part.Parent = model
			end
		end
		tool:Destroy()
		stand(toolFolder, x, TOOL_Z, w, 6, info.name, Color3.new(1, 1, 1))
	end)

	root.Parent = workspace
	return root
end

return Lineup
