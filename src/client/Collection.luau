-- The toys on the collection cabinets (server/Cabinet). This client stands them there itself and only
-- in a room near it: a won toy as a small copy in its best trait and size with its price under it,
-- the rest as a question mark. In your own room each one has a prompt that opens its page in the BOOK.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cabinet = require(Shared:WaitForChild("Collection"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local ToyModel = require(script.Parent.ToyModel)
local Ui = require(script.Parent.Ui)

local Collection = {}

local SHOW_AT, HIDE_AT = 70, 90 -- studs from a cabinet's middle: neighbours' stay empty
local PER_FRAME = 2 -- toys built in one frame, so walking in never stutters
local TOY, TOY_MAX = 2.5, 2.8 -- studs, the longest side of a toy on a shelf, plain and at its biggest
local FRONT = 7 -- how far in front of the shelves their prompts are offered
local REACH = 17 -- enough for the top shelf from the floor

type Stand = { model: Model, find: string?, prompt: ProximityPrompt? }

local stands: { [BasePart]: Stand } = {}
local open: (id: string) -> () = function() end
local holder: Folder

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function block(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Size, part.CFrame, part.Color = size, cframe, color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function words(part: BasePart, text: string, color: Color3, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Fonts.name
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function drop(place: BasePart)
	local stand = stands[place]
	if stand then
		stand.model:Destroy()
		stands[place] = nil
	end
end

local function build(place: BasePart, mine: boolean)
	local id = place:GetAttribute("Toy") :: string
	local tier = place:GetAttribute("Tier") :: number
	local find = place:GetAttribute("Find") :: string?
	local toy = ToyModel.data(id)
	local info = Rarity.Info[Rarity.Order[tier]]
	local shelf = place.CFrame * CFrame.new(0, -0.2, 0) -- the shelf's top
	local model = Instance.new("Model")
	model.Name = "Stand_" .. id
	model:SetAttribute("Rarity", Rarity.Order[tier]) -- its highlight wears it

	local value, tint = Cabinet.value(tier), rgb(info.trim)
	if find then
		local trait, size = Traits.parseKey(find)
		local sizeInfo = Traits.size(size)
		local grid = toy.grid
		local scale = Traits.scale(grid, TOY / math.max(grid[1], grid[2], grid[3]),
			if sizeInfo then sizeInfo.shelf else 1, TOY_MAX, TOY_MAX)
		ToyModel.new(model, id, scale, shelf, trait, size)
		value = Cabinet.value(tier, trait, size)
		if Traits.get(trait) then
			tint = rgb(Traits.color(trait, size) :: { number })
		end
	else
		local box = block(model, Vector3.new(1.7, 1.7, 1.7), shelf * CFrame.new(0, 0.95, 0), Color3.fromRGB(58, 50, 96))
		box.Transparency = 0.25
		words(box, "?", rgb(info.trim), Enum.NormalId.Back)
	end

	-- the price, on the shelf's front lip
	local plate = block(model, Vector3.new(3.5, 0.62, 0.12),
		shelf * CFrame.new(0, -0.5, Cabinet.DEPTH / 2 + 0.08), Color3.fromRGB(20, 16, 40))
	words(plate, if find then `◆ {Ui.number(value)}` else "???", if find then tint else Color3.fromRGB(150, 142, 190), Enum.NormalId.Back)

	local prompt: ProximityPrompt? = nil
	if mine then
		local point = block(model, Vector3.new(0.4, 0.4, 0.4), shelf * CFrame.new(0, 1.4, Cabinet.DEPTH / 2), Color3.new())
		point.Name, point.Transparency = "PromptPoint", 1
		local made = Instance.new("ProximityPrompt")
		made.Name = "Collection"
		made.ObjectText = if find then toy.name else "Mystery toy"
		made.ActionText = `Book · worth {Ui.number(value)}`
		made.HoldDuration = 0
		made.MaxActivationDistance = REACH
		made.RequiresLineOfSight = false
		made.Style = Enum.ProximityPromptStyle.Custom
		made.Enabled = false -- until you stand in front of the shelves
		made:SetAttribute("PromptStyle", "collection")
		made:SetAttribute("PromptRarity", Rarity.Order[tier])
		made.Triggered:Connect(function()
			open(id)
		end)
		made.Parent = point
		made:AddTag(PromptStyles.Tag)
		prompt = made
	end

	model.Parent = holder
	stands[place] = { model = model, find = find, prompt = prompt }
end

-- every place of the cabinet in one room that has streamed in
local function places(plot: Instance): { BasePart }
	local found = {}
	local cabinet = plot:FindFirstChild("Shelves")
	for _, child in if cabinet then cabinet:GetChildren() else {} do
		if child:GetAttribute("Toy") then
			table.insert(found, child :: BasePart)
		end
	end
	return found
end

function Collection.update()
	local factories = Workspace:FindFirstChild("Factories")
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if not factories or not camera then
		return
	end
	local eye = if root then root.Position else camera.CFrame.Position
	local seen: { [BasePart]: boolean } = {}
	local budget = PER_FRAME
	for _, plot in factories:GetChildren() do
		local list = places(plot)
		if #list == 0 then
			continue
		end
		local mine = plot:GetAttribute("Owner") == Players.LocalPlayer.UserId
		local middle = list[math.ceil(#list / 2)].Position
		local away = (Vector3.new(middle.X, eye.Y, middle.Z) - eye).Magnitude
		for _, place in list do
			local stand = stands[place]
			if away > HIDE_AT then
				continue
			end
			seen[place] = true
			if stand and (stand.find ~= place:GetAttribute("Find") or (stand.prompt ~= nil) ~= mine) then
				drop(place)
				stand = nil
			end
			if not stand and budget > 0 and away <= SHOW_AT then
				budget -= 1
				build(place, mine)
				stand = stands[place]
			end
			if stand and stand.prompt and root then
				-- only from in front, so the top shelf's reach never takes the key at the claw or the bank
				local at = place.CFrame:PointToObjectSpace(root.Position)
				stand.prompt.Enabled = at.Z > 0 and at.Z < FRONT and math.abs(at.X) < Cabinet.PITCH * 1.5
			end
		end
	end
	for place in stands do
		if not seen[place] then
			drop(place)
		end
	end
end

-- `show` opens the BOOK on a toy
function Collection.init(show: (id: string) -> ())
	open = show
	holder = Instance.new("Folder")
	holder.Name = "CollectionView"
	holder.Parent = Workspace
end

return Collection
