-- The shelves and toys of the collection cabinets (server/Cabinet). This client puts them up itself and
-- only in a room near it: a won toy as a small copy in its best trait and size with its price under it,
-- the rest as a question mark. The arrows in front (client/CollectionArrows) turn the page, which only you see. In your own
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

local Anim = require(script.Parent.Anim)
local CollectionArrows = require(script.Parent.CollectionArrows)
local Particles = require(script.Parent.Particles)
local ToyModel = require(script.Parent.ToyModel)
local Ui = require(script.Parent.Ui)
local Unbuilt = require(script.Parent.Unbuilt)

local Collection = {}

local SHOW_AT, HIDE_AT = 70, 90 -- studs from a cabinet's middle: neighbours' stay empty
local PER_FRAME = 2 -- toys built in one frame, so walking in never stutters
local FRONT = 7 -- how far in front of the shelves their prompts are offered
local REACH = 21 -- enough for the top shelf from the floor
local WIPE = 0.36 -- seconds a bar of light takes across the shelves as the page turns
local WIPE_EACH = 5 -- toys it can put up in one frame; on a slow device the bar waits for them
local HOP = 0.18 -- seconds a toy takes to jump up into place behind the bar
local GOLD = Color3.fromRGB(255, 196, 61)

type Stand = {
	model: Model,
	find: string?,
	prompt: ProximityPrompt?,
	age: number?, -- while it is still hopping into place
	parts: { BasePart }?,
	rest: { CFrame }?,
}
type Room = {
	page: number,
	drawn: string?, -- page and owner the furniture was built for
	furniture: Model?,
	stands: { [string]: Stand },
	controls: CollectionArrows.Controls?,
	label: TextLabel?,
	wipe: { way: number, time: number, bar: BasePart }?,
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
	for tier = 1, #Rarity.All do
		local info = Economy.toy(tier)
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

local function words(part: BasePart, text: string, color: Color3, face: Enum.NormalId): TextLabel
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
	return label
end

-- "COMMON – EPIC": the rarities on a page
local function range(page: any): string
	local first, last = Rarity.All[page[1].tier], Rarity.All[page[#page].tier]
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

local function clearPage(room: Room)
	for _, stand in room.stands do
		stand.model:Destroy()
	end
	table.clear(room.stands)
	if room.furniture then
		room.furniture:Destroy()
		room.furniture = nil
	end
	if room.wipe then
		room.wipe.bar:Destroy()
		room.wipe = nil
	end
	room.drawn = nil
end

local function clear(room: Room)
	clearPage(room)
	if room.controls then
		room.controls.model:Destroy()
		room.controls, room.label = nil, nil
	end
end

-- the shelves of one page, and its name on the plinth
local function furnish(room: Room, middle: CFrame, width: number)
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
			rgb(Rarity.Info[Rarity.All[shelf.tier]].trim)).Material = Enum.Material.Neon
	end
	model.Parent = holder
	room.furniture = model
	if room.label then
		room.label.Text = `{range(page)}   {room.page}/{#pages}`
	end
end

-- the arrows and the page's name between them; only when there is more than one page
local function controls(room: Room, middle: CFrame, mine: boolean)
	if #pages < 2 then
		return
	end
	local made: CollectionArrows.Controls
	made = CollectionArrows.new(holder, middle, mine, function(way: number)
		room.page = (room.page - 1 + way) % #pages + 1
		CollectionArrows.press(made, way)
		-- the old page goes at once, however fast the presses come; the new one follows the bar
		local bars = {}
		for _, stand in room.stands do
			table.insert(bars, stand.model:GetPivot().Position)
		end
		clearPage(room)
		if not Anim.reduced() then
			local bar = block(holder, Vector3.new(0.35, Cabinet.HEIGHT, 0.2),
				middle * CFrame.new(-way * Cabinet.WIDTH / 2, Cabinet.BASE + Cabinet.HEIGHT / 2, 2.7), GOLD)
			bar.Name, bar.Material, bar.Transparency = "Wipe", Enum.Material.Neon, 0.25
			room.wipe = { way = way, time = 0, bar = bar }
			for i = 1, #bars, 6 do
				Particles.play("grab", bars[i], { color = GOLD, scale = 0.7, amount = 0.4 })
			end
		end
	end)
	local sign = block(made.model, Vector3.new(14, 1.3, 0.2), middle * CFrame.new(0, 1.2, 2.55), Color3.fromRGB(20, 16, 40))
	room.label = words(sign, "", GOLD, Enum.NormalId.Back)
	room.controls = made
end

-- one toy, or its question mark, with its price; `shelf` is the shelf's top at its place
local function build(id: string, tier: number, find: string?, shelf: CFrame, side: number, mine: boolean): Stand
	local toy = ToyModel.data(id)
	local info = Rarity.Info[Rarity.All[tier]]
	local model = Instance.new("Model")
	model.Name = "Stand_" .. id
	model:SetAttribute("Rarity", Rarity.All[tier]) -- its highlight wears it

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
	plate.Name = "Price"
	words(plate, if find then `◆ {Ui.coinText(value)}` else "???", if find then tint else Color3.fromRGB(150, 142, 190), Enum.NormalId.Back)

	local made: ProximityPrompt? = nil
	if mine then
		local point = block(model, Vector3.new(0.4, 0.4, 0.4), shelf * CFrame.new(0, 1.4, Cabinet.DEPTH / 2), Color3.new())
		point.Name, point.Transparency = "PromptPoint", 1
		local opens = prompt(point, "Collection", `Book · worth {Ui.coinText(value)}`, if find then toy.name else "Mystery toy")
		opens.MaxActivationDistance = REACH
		opens:SetAttribute("PromptRarity", Rarity.All[tier])
		opens.Triggered:Connect(function()
			open(id)
		end)
		opens:AddTag(PromptStyles.Tag)
		made = opens
	end

	model.Parent = holder
	return { model = model, find = find, prompt = made }
end

-- the toy (not its price) starts just under its place and jumps up into it
local function hop(stand: Stand, dt: number)
	if not stand.age then
		return
	end
	if not stand.parts then
		local parts, rest = {}, {}
		for _, d in stand.model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Price" and d.Name ~= "PromptPoint" then
				table.insert(parts, d)
				table.insert(rest, d.CFrame)
			end
		end
		stand.parts, stand.rest = parts, rest
	end
	stand.age += dt
	local t = math.min(stand.age / HOP, 1)
	local u = t - 1
	local lift = -0.9 * (1 - (1 + u * u * (2.7 * u + 1.7))) -- overshoots a little, then settles
	local frames = {}
	for i, at in stand.rest :: { CFrame } do
		frames[i] = at + Vector3.new(0, lift, 0)
	end
	Workspace:BulkMoveTo(stand.parts :: { BasePart }, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if t >= 1 then
		stand.age, stand.parts, stand.rest = nil, nil, nil
	end
end

-- one room's page: the bar of light, then whatever still has to be put up behind it
local function fill(room: Room, cabinet: Instance, middle: CFrame, mine: boolean, at: Vector3?, budget: number, dt: number): number
	local page = pages[room.page]
	local rows = #page
	local wipe = room.wipe
	local reach, built = math.huge, 0
	if wipe then
		wipe.time += dt
		reach = -Cabinet.WIDTH / 2 + Cabinet.WIDTH * math.min(wipe.time / WIPE, 1) -- measured the way it travels
	end
	local waiting = math.huge -- the first place the bar has passed that has no toy yet
	local wanted = {}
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
			local order = if wipe then x * wipe.way else 0
			if not stand and (not wipe or order <= reach) then
				table.insert(wanted, { id = id, tier = shelf.tier, find = find, order = order, count = shelf.count,
					at = middle * CFrame.new(x, y, z) })
			end
			if stand then
				hop(stand, dt)
				if stand.prompt then
					stand.prompt.Enabled = at ~= nil and math.abs(at.X - x) < math.max(6.5, Cabinet.pitch(shelf.count) * 1.5)
				end
			end
		end
	end
	if wipe then
		table.sort(wanted, function(a, b)
			return a.order < b.order
		end)
	end
	for _, slot in wanted do
		if if wipe then built >= WIPE_EACH else budget <= 0 then
			waiting = slot.order
			break
		end
		if wipe then
			built += 1
		else
			budget -= 1
		end
		local stand = build(slot.id, slot.tier, slot.find, slot.at, Cabinet.side(rows, slot.count), mine)
		if wipe then
			stand.age = 0
			hop(stand, 0)
		end
		room.stands[slot.id] = stand
	end
	if wipe then
		local shown = math.min(reach, waiting)
		wipe.bar.CFrame = middle * CFrame.new(shown * wipe.way, Cabinet.BASE + Cabinet.HEIGHT / 2, 2.7)
		if wipe.time >= WIPE and waiting == math.huge then
			wipe.bar:Destroy()
			room.wipe = nil
		end
	end
	return budget
end

function Collection.update(dt: number)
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
		if not cabinet or not anchor or not Unbuilt.stands(plot, "shelves") then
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
		local key = `{mine}:{middle.Position}`
		if room.controls and room.controls.model:GetAttribute("For") ~= key then
			clear(room)
		end
		if not room.controls then
			controls(room, middle, mine)
			if room.controls then
				room.controls.model:SetAttribute("For", key)
			end
		end
		local drawn = `{room.page}:{key}`
		if room.drawn ~= drawn then
			local wipe = room.wipe
			room.wipe = nil -- it carries on over the new shelves
			clearPage(room)
			room.wipe = wipe
			furnish(room, middle, anchor:GetAttribute("Width") :: number)
			room.drawn = drawn
		end

		-- only from in front, so the top shelf's reach never takes the key at the claw or the bank
		local at = root and middle:PointToObjectSpace(root.Position)
		if at and not (at.Z > 0 and at.Z < FRONT + Cabinet.FRONT + Cabinet.DEPTH / 2) then
			at = nil
		end
		if room.controls then
			CollectionArrows.update(room.controls, dt, at)
		end
		budget = fill(room, cabinet, middle, mine, at, budget, dt)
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
