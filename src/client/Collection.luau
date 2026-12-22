-- The shelves and toys of the collection cabinets (server/Cabinet). This client puts them up itself and
-- only in a room near it: a won toy as a small copy in its best trait and size with its price under it,
-- the rest as a question mark. The arrows on the plinth turn the page, which only you see. In your own
-- room each toy has a prompt that opens its page in the BOOK.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cabinet = require(Shared:WaitForChild("Collection"))
local Economy = require(Shared:WaitForChild("Economy"))
local Fonts = require(Shared:WaitForChild("Fonts"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local ToyModel = require(script.Parent.ToyModel)
local Ui = require(script.Parent.Ui)

local Collection = {}

local SHOW_AT, HIDE_AT = 70, 90 -- studs from a cabinet's middle: neighbours' stay empty
local PER_FRAME = 2 -- toys built in one frame, so walking in never stutters
local FRONT = 7 -- how far in front of the shelves their prompts are offered
local REACH = 21 -- enough for the top shelf from the floor
local CLICK = 60 -- the page arrows answer a click or a tap from this far
local NEXT_KEY, NEXT_PAD = Enum.KeyCode.R, Enum.KeyCode.ButtonY -- the toys' own prompts keep E

type Stand = { model: Model, find: string?, prompt: ProximityPrompt? }
type Room = {
	page: number,
	drawn: string?, -- page and owner the furniture was built for
	furniture: Model?,
	stands: { [string]: Stand },
	turn: ProximityPrompt?,
}

local rooms: { [Instance]: Room } = {}
local open: (id: string) -> () = function() end
local holder: Folder
local byTier: { { string } } = {}
local pages: { any } = {}

-- every toy by rarity, in the same order everywhere
local function sortToys()
	if #pages > 0 then
		return
	end
	local counts = {}
	for tier, info in Economy.ToyTiers do
		local list = {}
		for _, module in Shared:WaitForChild("Toys"):GetChildren() do
			if ToyModel.data(module.Name).rarity == info.rarity then
				table.insert(list, module.Name)
			end
		end
		table.sort(list)
		byTier[tier], counts[tier] = list, #list
	end
	pages = Cabinet.pages(counts)
end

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

-- "COMMON – EPIC": the rarities on a page
local function range(page: any): string
	local first, last = Rarity.Order[page[1].tier], Rarity.Order[page[#page].tier]
	return string.upper(if first == last then first else `{first} – {last}`)
end

local function prompt(parent: BasePart, name: string, action: string, object: string): ProximityPrompt
	local made = Instance.new("ProximityPrompt")
	made.Name = name
	made.ObjectText, made.ActionText = object, action
	made.HoldDuration = 0
	made.RequiresLineOfSight = false
	made.Style = Enum.ProximityPromptStyle.Custom
	made.Enabled = false -- until you stand in front of the shelves
	made:SetAttribute("PromptStyle", "collection")
	made.Parent = parent
	return made
end

local function clear(room: Room)
	for _, stand in room.stands do
		stand.model:Destroy()
	end
	table.clear(room.stands)
	if room.furniture then
		room.furniture:Destroy()
		room.furniture = nil
	end
	room.drawn, room.turn = nil, nil
end

-- the shelves of one page and the arrows that turn it
local function furnish(room: Room, middle: CFrame, width: number, mine: boolean)
	local page = pages[room.page]
	local rows = #page
	local model = Instance.new("Model")
	model.Name = "Page"
	for row, shelf in page do
		local _, y, z = Cabinet.slot(row, rows, 1, shelf.count)
		block(model, Vector3.new(width, 0.4, Cabinet.DEPTH), middle * CFrame.new(0, y - 0.2, z), Color3.fromRGB(40, 32, 70))
			.Material = Enum.Material.Metal
		-- the front lip in the rarity's colour
		block(model, Vector3.new(width - 0.2, 0.12, 0.1), middle * CFrame.new(0, y - 0.06, z + Cabinet.DEPTH / 2 + 0.05),
			rgb(Rarity.Info[Rarity.Order[shelf.tier]].trim)).Material = Enum.Material.Neon
	end

	if #pages > 1 then
		local bar = middle * CFrame.new(0, 1, 2.55)
		local sign = block(model, Vector3.new(17, 1.3, 0.2), bar, Color3.fromRGB(20, 16, 40))
		words(sign, `{range(page)}   {room.page}/{#pages}`, Color3.fromRGB(255, 196, 61), Enum.NormalId.Back)
		local function turn(by: number)
			room.page = (room.page - 1 + by) % #pages + 1
		end
		for _, side in { -1, 1 } do
			local arrow = block(model, Vector3.new(3, 1.3, 0.3), bar * CFrame.new(side * 10.3, 0, 0), Color3.fromRGB(255, 196, 61))
			arrow.Name = if side < 0 then "Back" else "Next"
			arrow.CanQuery = true
			words(arrow, if side < 0 then "◀" else "▶", Color3.fromRGB(34, 22, 60), Enum.NormalId.Back)
			local click = Instance.new("ClickDetector")
			click.MaxActivationDistance = CLICK
			click.MouseClick:Connect(function()
				turn(side)
			end)
			click.Parent = arrow
		end
		if mine then -- keys and gamepads turn pages too
			local nextPage = room.page % #pages + 1
			local made = prompt(sign, "CollectionPage", "Next page", range(pages[nextPage]))
			made.KeyboardKeyCode, made.GamepadKeyCode = NEXT_KEY, NEXT_PAD
			made.MaxActivationDistance = 10
			made.Triggered:Connect(function()
				turn(1)
			end)
			made:AddTag(PromptStyles.Tag)
			room.turn = made
		end
	end
	model.Parent = holder
	room.furniture = model
end

-- one toy, or its question mark, with its price; `shelf` is the shelf's top at its place
local function build(id: string, tier: number, find: string?, shelf: CFrame, side: number, mine: boolean): Stand
	local toy = ToyModel.data(id)
	local info = Rarity.Info[Rarity.Order[tier]]
	local model = Instance.new("Model")
	model.Name = "Stand_" .. id
	model:SetAttribute("Rarity", Rarity.Order[tier]) -- its highlight wears it

	local value, tint = Cabinet.value(tier), rgb(info.trim)
	if find then
		local trait, size = Traits.parseKey(find)
		local sizeInfo = Traits.size(size)
		local grid = toy.grid
		local scale = Traits.scale(grid, side / math.max(grid[1], grid[2], grid[3]),
			if sizeInfo then sizeInfo.shelf else 1, side * 1.12, side * 1.12)
		ToyModel.new(model, id, scale, shelf, trait, size)
		value = Cabinet.value(tier, trait, size)
		if Traits.get(trait) then
			tint = rgb(Traits.color(trait, size) :: { number })
		end
	else
		local cube = side * 0.68
		local box = block(model, Vector3.new(cube, cube, cube), shelf * CFrame.new(0, cube / 2 + 0.1, 0), Color3.fromRGB(58, 50, 96))
		box.Transparency = 0.25
		words(box, "?", rgb(info.trim), Enum.NormalId.Back)
	end

	-- the price, on the shelf's front lip
	local plate = block(model, Vector3.new(3.5, 0.62, 0.12),
		shelf * CFrame.new(0, -0.5, Cabinet.DEPTH / 2 + 0.08), Color3.fromRGB(20, 16, 40))
	words(plate, if find then `◆ {Ui.number(value)}` else "???", if find then tint else Color3.fromRGB(150, 142, 190), Enum.NormalId.Back)

	local made: ProximityPrompt? = nil
	if mine then
		local point = block(model, Vector3.new(0.4, 0.4, 0.4), shelf * CFrame.new(0, 1.4, Cabinet.DEPTH / 2), Color3.new())
		point.Name, point.Transparency = "PromptPoint", 1
		local opens = prompt(point, "Collection", `Book · worth {Ui.number(value)}`, if find then toy.name else "Mystery toy")
		opens.MaxActivationDistance = REACH
		opens:SetAttribute("PromptRarity", Rarity.Order[tier])
		opens.Triggered:Connect(function()
			open(id)
		end)
		opens:AddTag(PromptStyles.Tag)
		made = opens
	end

	model.Parent = holder
	return { model = model, find = find, prompt = made }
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
	local budget = PER_FRAME
	for _, plot in factories:GetChildren() do
		local cabinet = plot:FindFirstChild("Shelves")
		local anchor = cabinet and cabinet:FindFirstChild("Middle") :: BasePart?
		local room = rooms[plot]
		if not cabinet or not anchor then
			if room then
				clear(room)
			end
			continue
		end
		local away = (Vector3.new(anchor.Position.X, eye.Y, anchor.Position.Z) - eye).Magnitude
		if away > HIDE_AT then
			if room then
				clear(room)
			end
			continue
		elseif not room then
			if away > SHOW_AT then
				continue
			end
			sortToys()
			room = { page = 1, stands = {} } :: Room
			rooms[plot] = room
		end
		local room = room :: Room
		if #pages == 0 then
			continue
		end
		local mine = plot:GetAttribute("Owner") == Players.LocalPlayer.UserId
		local middle = anchor.CFrame
		local drawn = `{room.page}:{mine}:{middle.Position}`
		if room.drawn ~= drawn then
			clear(room)
			furnish(room, middle, anchor:GetAttribute("Width") :: number, mine)
			room.drawn = drawn
		end

		-- only from in front, so the top shelf's reach never takes the key at the claw or the bank
		local at = root and middle:PointToObjectSpace(root.Position)
		local before = at ~= nil and at.Z > 0 and at.Z < FRONT + Cabinet.FRONT + Cabinet.DEPTH / 2
		if room.turn then
			room.turn.Enabled = before and math.abs((at :: Vector3).X) < 13
		end

		local page = pages[room.page]
		local rows = #page
		for row, shelf in page do
			for i = 1, shelf.count do
				local id = byTier[shelf.tier][shelf.first + i - 1]
				local x, y, z = Cabinet.slot(row, rows, i, shelf.count)
				local find = cabinet:GetAttribute("Find_" .. id) :: string?
				local stand = room.stands[id]
				if stand and stand.find ~= find then
					stand.model:Destroy()
					room.stands[id], stand = nil, nil
				end
				if not stand and budget > 0 then
					budget -= 1
					stand = build(id, shelf.tier, find, middle * CFrame.new(x, y, z), Cabinet.side(rows, shelf.count), mine)
					room.stands[id] = stand
				end
				if stand and stand.prompt then
					stand.prompt.Enabled = before and math.abs((at :: Vector3).X - x) < math.max(6.5, Cabinet.pitch(shelf.count) * 1.5)
				end
			end
		end
	end
	for plot, room in rooms do
		if plot.Parent ~= factories then
			clear(room)
			rooms[plot] = nil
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
