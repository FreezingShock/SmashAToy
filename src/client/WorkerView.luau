-- Draws every Arcade's workers. The server publishes who each one is and where it is going (attributes,
-- see server/Crew); here each one is a Roblox avatar (client/WorkerRig) moved along the way locally, with
-- Roblox's animations (client/WorkerAnim), and client/Attack fights with it as with any player.
-- Workers further than Config.Workers.See from the camera are not there at all.
--
--   WorkerView.model(plot, id)   the avatar of a worker, or nil while it is not drawn
--   WorkerView.hush(model)       puts one worker's name away while its level-up tag says it (client/WorkerSigns)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DiceKinds = require(Shared:WaitForChild("DiceKinds"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Workers = require(Shared:WaitForChild("Workers"))

local Attack = require(script.Parent.Attack)
local Icons = require(script.Parent.Icons)
local NameTags = require(script.Parent.NameTags)
local Particles = require(script.Parent.Particles)
local SellArea = require(script.Parent.SellArea)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local Unbuilt = require(script.Parent.Unbuilt)
local WorkerAnim = require(script.Parent.WorkerAnim)
local WorkerNews = require(script.Parent.WorkerNews)
local WorkerRig = require(script.Parent.WorkerRig)

local K = Config.Workers
local LEAVE = 15 -- studs past See before one is put away, so it does not flicker at the edge
local TURN = 12 -- how fast it turns round
local POP, PRIZE = 1.2, 3 -- seconds a pay or a prize floats up over it
local STATUE = 0.55 -- of a worker's size, on the plinth in its zone
local TOY, LIFT = 3.2, 2.4 -- studs a won toy is across, and how far its middle sits over its name
local INK = Color3.fromRGB(23, 16, 46)

local WorkerView = {}

type View = {
	model: Model,
	root: BasePart,
	anim: any,
	heading: Vector3,
	at: CFrame?, -- where it was last put
	weapon: string, -- what is in its hand
	plate: BillboardGui, name: TextLabel, status: TextLabel,
	watch: RBXScriptConnection?,
	changed: boolean, -- the server said something new about it
	unseen: boolean, -- off the screen: it moves in steps and its fighting is not posed
	paid: number, sold: number, won: number, -- the last PaySeq, SaleSeq and PrizeSeq shown
	level: number, -- and the last Level
	statue: Model?, plinth: Instance?, -- the little figure in its zone, and what it stands on
}
type Pop = {
	on: Attachment, gui: BillboardGui, label: TextLabel?, from: Vector3, born: number, life: number,
	toy: Model?, scale: number?, fit: number?, -- a won toy in blocks over the words, its size now and at full
}

local views: { [Instance]: View } = {}
local hushed: Model? = nil -- the one whose name a tag is saying instead
local pops: { Pop } = {}
local folder: Folder
local statues: Folder -- the little figures in the zones
local anchor: Part -- what the pop-ups hang on
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local last, frame = 0, 0
local SKIP = 8 -- a worker off the screen is moved once in so many frames
local BESIDE = 0.15 -- how far past the edge of the screen still counts as on it, as a share of it
local CLOSE = 14 -- studs from the camera within which one always does: its weapon or shadow may be in view

function WorkerView.init()
	folder = Instance.new("Folder")
	folder.Name = "WorkerViews"
	folder.Parent = Workspace
	statues = Instance.new("Folder")
	statues.Name = "WorkerStatues"
	statues.Parent = Workspace
	anchor = Instance.new("Part")
	anchor.Name = "WorkerPops"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = false, false, false, false
	anchor.Transparency, anchor.Size = 1, Vector3.one
	anchor.Parent = Workspace
end

local function label(parent: Instance, text: string, color: Color3, top: number, height: number, font: Font?): TextLabel
	local out = Instance.new("TextLabel")
	out.BackgroundTransparency = 1
	out.Position = UDim2.fromScale(0, top)
	out.Size = UDim2.fromScale(1, height)
	out.FontFace = font or Theme.Fonts.name
	out.TextScaled = true
	out.Text = text
	out.TextColor3 = color
	out.TextStrokeColor3 = INK
	out.TextStrokeTransparency = 0
	out.Parent = parent
	return out
end

local function billboard(parent: Instance, width: number, height: number, distance: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width, height)
	gui.MaxDistance = distance
	gui.LightInfluence = 0
	gui.Parent = parent
	return gui
end

-- what floats up from a spot: coins with their picture, or the toy a machine gave
local function pop(at: Vector3, wide: number, high: number, life: number): (BillboardGui, Pop)
	local on = Instance.new("Attachment")
	on.Parent = anchor
	on.WorldPosition = at
	local gui = billboard(on, wide, high, 90)
	local one: Pop = { on = on, gui = gui, label = nil, from = at, born = os.clock(), life = life }
	table.insert(pops, one)
	return gui, one
end

local function coins(amount: number, at: Vector3, big: number)
	local gui, one = pop(at, 7 * big, 1.6 * big, POP * big)
	local icon = Icons.new("coin", 32, gui)
	icon.Size = UDim2.fromScale(0.24, 1)
	icon.ZIndex = 2
	one.label = label(gui, `+{Ui.coinText(amount)}`, Theme.Colors.gold, 0, 1, Theme.Fonts.value)
	local words = one.label :: TextLabel
	words.Position, words.Size = UDim2.fromScale(0.26, 0), UDim2.fromScale(0.74, 1)
	words.TextXAlignment = Enum.TextXAlignment.Left
	Particles.play("coins", at, { scale = 0.7 * big })
end

-- the toy itself, in blocks: a ViewportFrame on a billboard out here draws nothing in Studio
local function prize(state: Instance, at: Vector3)
	local rarity = WorkerNews.rarityColor(state:GetAttribute("PrizeRarity"))
	local gui, one = pop(at, 7, 1.2, PRIZE)
	one.label = label(gui, state:GetAttribute("Prize"), rarity, 0, 1)
	local id = state:GetAttribute("PrizeToy")
	local template = id and ToyPreview.template(id, state:GetAttribute("PrizeTrait"))
	if template then
		local toy = template:Clone()
		for _, d in toy:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = false, false, false, false
			end
		end
		local _, size = toy:GetBoundingBox()
		one.toy, one.fit, one.scale = toy, TOY / math.max(size.X, size.Y, size.Z, 1), 1
		toy.Parent = anchor
	end
	Particles.play("coins", at, { scale = 0.5 })
end

-- grows in, turns a little from side to side facing the camera, and shrinks away
local function turn(one: Pop, age: number, t: number)
	local toy = one.toy :: Model
	local grow = math.min(1, age / 0.25, (1 - t) / 0.2)
	local scale = (one.fit :: number) * math.max(0.05, grow)
	if math.abs(scale - (one.scale :: number)) > 0.001 then
		one.scale = scale
		toy:ScaleTo(scale)
	end
	local middle = one.on.WorldPosition + Vector3.new(0, LIFT, 0)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local flat = Vector3.new(eye.X, middle.Y, eye.Z)
	local face = if (flat - middle).Magnitude > 0.1 then CFrame.lookAt(middle, flat) else CFrame.new(middle)
	toy:PivotTo(face * CFrame.Angles(0, math.sin(age * 3) * 0.6, 0))
end

local function float()
	local now = os.clock()
	for i = #pops, 1, -1 do
		local one = pops[i]
		local t = (now - one.born) / one.life
		if t >= 1 then
			one.on:Destroy()
			if one.toy then
				one.toy:Destroy()
			end
			table.remove(pops, i)
		else
			one.on.WorldPosition = one.from + Vector3.new(0, 3.2 * (1 - (1 - t) ^ 3), 0)
			local clear = math.clamp((t - 0.7) / 0.3, 0, 1)
			if one.label then
				one.label.TextTransparency, one.label.TextStrokeTransparency = clear, clear
			end
			for _, child in one.gui:GetChildren() do
				if child:IsA("ImageLabel") then
					child.ImageTransparency = clear
				end
			end
			if one.toy then
				turn(one, now - one.born, t)
			end
		end
	end
end

local function rarityColor(name: any): Color3
	return WorkerNews.rarityColor(name)
end

-- the tool a player would hold, as a plain model welded into the hand the way Roblox welds a tool
local function arm(view: View, id: string, tier: number)
	local old = view.model:FindFirstChild("WorkerTool")
	local hand = view.model:FindFirstChild("Right Arm") :: BasePart
	local grip = hand:FindFirstChild("RightGrip")
	if old then
		old:Destroy()
	end
	if grip then
		grip:Destroy()
	end
	view.weapon = `{id}_{tier}`
	view.anim:hold(id ~= "fists")
	if id == "fists" then
		return
	end
	local stock = ReplicatedStorage:FindFirstChild("WorkerWeapons")
	local from = stock and stock:FindFirstChild(view.weapon)
	if not from then
		view.weapon = "" -- not here yet: looked for again
		return
	end
	local tool = Instance.new("Model")
	tool.Name = "WorkerTool"
	for name, value in from:GetAttributes() do
		tool:SetAttribute(name, value)
	end
	local copy = from:Clone()
	local handle: BasePart? = copy:FindFirstChild("Handle") :: BasePart?
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.CollisionGroup = false, false, false, "Extras"
			d.CastShadow = false -- dozens of little pieces; the body casts the shadow
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "RightGrip"
	weld.Part0, weld.Part1 = hand, handle
	weld.C0 = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	weld.C1 = (copy :: any).Grip
	for _, child in copy:GetChildren() do
		child.Parent = tool
	end
	copy:Destroy()
	weld.Parent = hand
	tool.Parent = view.model
end

local function build(state: Instance): View
	local model = WorkerRig.build(state:GetAttribute("Kind"), state:GetAttribute("Outfit"))
	model.Name = state.Name
	local root = model.PrimaryPart :: BasePart
	root.CFrame = WorkerRig.at(CFrame.new(state:GetAttribute("To")))
	local plate = billboard(model:FindFirstChild("Head") :: BasePart, 7, 1.7, 55)
	plate.Name = "WorkerPlate"
	plate.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
	NameTags.add(plate, model:FindFirstChild("Head") :: BasePart)
	local name = label(plate, "", Color3.new(1, 1, 1), 0, 0.55)
	local status = label(plate, "", Color3.new(1, 1, 1), 0.57, 0.43)
	model.Parent = folder
	Attack.add(model)
	local aura = script.Parent:FindFirstChild("WorkerAura")
	if aura and state:GetAttribute("Trait") then
		(require(aura) :: any).add(model, state:GetAttribute("Trait"))
	end
	return { model = model, root = root, anim = WorkerAnim.new(model), heading = Vector3.zAxis, at = nil, weapon = "", plate = plate, name = name, status = status, changed = true, unseen = false,
		level = state:GetAttribute("Level"),
		paid = state:GetAttribute("PaySeq") or 0, sold = state:GetAttribute("SaleSeq") or 0, won = state:GetAttribute("PrizeSeq") or 0 }
end

-- a little figure of the worker on the plinth in its zone, so anyone sees whose it is
local function stand(view: View, state: Instance, plot: Instance?)
	local zones = plot and plot:FindFirstChild("Stations")
	local zone = zones and zones:FindFirstChild(`Station{state:GetAttribute("Zone")}`)
	local plinth = zone and zone:FindFirstChild("StatuePlinth") :: BasePart?
	if view.plinth == plinth then
		return
	end
	if view.statue then
		view.statue:Destroy()
		view.statue = nil
	end
	view.plinth = plinth
	if not plinth then
		return
	end
	local statue = WorkerRig.build(state:GetAttribute("Kind"), state:GetAttribute("Outfit"))
	statue.Name = "WorkerStatue"
	statue:ScaleTo(STATUE) -- before the clothes arrive, so they are cut to size (AvatarRig)
	local floor = plinth.CFrame * CFrame.new(0, plinth.Size.Y / 2, 0)
	statue:PivotTo(floor * CFrame.new(0, 3 * STATUE, 0) * CFrame.Angles(0, math.pi, 0))
	for _, d in statue:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	statue.Parent = statues
	view.statue = statue
end

local function remove(state: Instance, view: View)
	if view.statue then
		view.statue:Destroy()
	end
	if view.watch then
		view.watch:Disconnect()
	end
	NameTags.cover(view.plate, false)
	Attack.remove(view.model)
	view.model:Destroy()
	views[state] = nil
end

-- what is written over its head, and what it holds
local function dress(view: View, state: Instance)
	local tier = Economy.ToyTiers[state:GetAttribute("Rarity") or 1]
	view.name.Text = `{state:GetAttribute("Name")}  Lv {state:GetAttribute("Level")}`
	view.name.TextColor3 = rarityColor(tier.rarity)
	view.status.Text = state:GetAttribute("Status") or ""
	local reached = state:GetAttribute("Level")
	if reached > view.level then
		-- leveled up, at its pad or from WORKERS: a burst where it stands
		local above = view.root.Position + Vector3.new(0, 4, 0)
		local gui, one = pop(above, 9, 1.6, POP * 1.5)
		one.label = label(gui, `LEVEL {reached}!`, Theme.Colors.green, 0, 1, Theme.Fonts.value)
		Particles.play("rung", above, { scale = 1.2, color = Theme.Colors.green })
	end
	view.level = reached
	local weapon, level = state:GetAttribute("Weapon") or "fists", state:GetAttribute("WeaponTier") or 0
	if view.weapon ~= `{weapon}_{level}` then
		arm(view, weapon, level)
	end
	local paid, sold, won = state:GetAttribute("PaySeq") or 0, state:GetAttribute("SaleSeq") or 0, state:GetAttribute("PrizeSeq") or 0
	if paid ~= view.paid then
		view.paid = paid
		coins(state:GetAttribute("Pay"), state:GetAttribute("PayAt") + Vector3.new(0, 2, 0), 1)
	end
	if sold ~= view.sold then
		view.sold = sold
		coins(state:GetAttribute("Sold"), view.root.Position + Vector3.new(0, 5, 0), 1.6)
		SellArea.flash(view.root.Position)
	end
	if won ~= view.won then
		view.won = won
		prize(state, view.root.Position + Vector3.new(0, 5.5, 0))
		local roll = DiceKinds.roll(state:GetAttribute("PrizeRoll") or "")
		if roll then
			-- the player's dice came up rare: a small word of it over the toy's picture, and no scene
			local ink = Color3.fromRGB(table.unpack(DiceKinds.bright(roll)))
			-- clear of the toy, which floats up beside it
			local above = view.root.Position + Vector3.new(0, 5.5 + LIFT + TOY / 2 + 1.6, 0)
			local gui, one = pop(above, 9, 1.2, PRIZE)
			one.label = label(gui, `{roll.title}!`, ink, 0, 1)
			Particles.play("dice_good", above, { color = Color3.fromRGB(roll.color[1], roll.color[2], roll.color[3]), accent = ink, scale = 1.6 })
		end
	end
end

local function place(view: View, state: Instance, now: number, dt: number)
	local from, to = state:GetAttribute("From"), state:GetAttribute("To")
	local act = state:GetAttribute("Act")
	local position, facing = to, nil
	local pace: number? = nil
	if act == "walk" then
		local seconds = math.max(0.05, state:GetAttribute("Time"))
		local alpha = math.clamp((now - state:GetAttribute("Start")) / seconds, 0, 1)
		position = from:Lerp(to, alpha)
		facing = to - from
		pace = (to - from).Magnitude / seconds / WorkerAnim.Walk
		if alpha >= 1 then
			act = "idle"
		end
	else
		local look = state:GetAttribute("LookAt")
		facing = if look then look - to else nil
	end
	if facing then
		local flat = Vector3.new(facing.X, 0, facing.Z)
		if flat.Magnitude > 0.2 then
			-- turns round instead of snapping, the short way
			local turned = view.heading:Lerp(flat.Unit, math.min(1, dt * TURN))
			view.heading = if turned.Magnitude > 0.1 and (view.heading - flat.Unit).Magnitude > 0.02 then turned.Unit else flat.Unit
		end
	end
	view.anim:play(act, pace)
	if act == "sit" then
		position -= Vector3.new(0, 1.5, 0) -- down on the floor
	end
	local at = WorkerRig.at(CFrame.lookAt(position, position + view.heading))
	if view.at ~= at then
		view.at = at
		table.insert(moveParts, view.root)
		table.insert(moveFrames, at)
	end
end

function WorkerView.hush(model: Model?)
	hushed = model
end

function WorkerView.model(plot: number, id: string): Model?
	local states = ReplicatedStorage:FindFirstChild("WorkerState")
	local room = states and states:FindFirstChild("Plot" .. plot)
	local state = room and room:FindFirstChild(id)
	return if state and views[state] then views[state].model else nil
end

local function onScreen(camera: Camera, at: Vector3): boolean
	if (at - camera.CFrame.Position).Magnitude < CLOSE then
		return true
	end
	local spot = camera:WorldToViewportPoint(at + Vector3.new(0, 3, 0))
	local size = camera.ViewportSize
	local x, y = spot.X / math.max(1, size.X), spot.Y / math.max(1, size.Y)
	return spot.Z > 0 and x > -BESIDE and x < 1 + BESIDE and y > -BESIDE * 2 and y < 1 + BESIDE * 2
end

-- `clear` puts the names away: the player is at a machine, and one could hang in front of it
function WorkerView.update(clear: boolean?)
	local root = ReplicatedStorage:FindFirstChild("WorkerState")
	if not root then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local dt = math.clamp(now - last, 0, 0.1)
	last = now
	local camera = Workspace.CurrentCamera
	local eye = camera.CFrame.Position
	frame += 1
	local seen: { [Instance]: boolean } = {}
	local built = false -- one new worker in a frame: a whole crew at once is a long one
	table.clear(moveParts)
	table.clear(moveFrames)
	local factories = Workspace:FindFirstChild("Factories")
	for _, room in root:GetChildren() do
		-- a room that is building itself in (client/Builds): the crew comes with its first station
		local plot = factories and factories:FindFirstChild(room.Name)
		if plot and Unbuilt.arriving(plot, "zone1") then
			continue
		end
		for _, state in room:GetChildren() do
			local view: View? = views[state]
			local far = (state:GetAttribute("To") - eye).Magnitude
			if far > K.See + (if view then LEAVE else 0) or not Workers.kind(state:GetAttribute("Kind")) then
				continue
			end
			if view and view.model:GetAttribute("Look") ~= state:GetAttribute("Outfit") then
				remove(state, view)
				view = nil
			end
			if not view then
				if built then
					continue
				end
				built = true
				local new = build(state)
				new.model:SetAttribute("Look", state:GetAttribute("Outfit"))
				views[state] = new
				view = new
				new.watch = state.AttributeChanged:Connect(function()
					new.changed = true
				end)
			end
			seen[state] = true
			local one = view :: View
			if one.changed or one.weapon == "" then
				one.changed = false
				dress(one, state)
			end
			stand(one, state, plot)
			NameTags.cover(one.plate, clear == true or one.model == hushed)
			local unseen = not onScreen(camera, one.root.Position)
			if unseen ~= one.unseen then
				one.unseen = unseen
				Attack.watched(one.model, not unseen)
			end
			if not unseen or frame % SKIP == 0 then
				place(one, state, now, if unseen then 1 else dt)
			end
		end
	end
	for state, view in views do
		if not seen[state] then
			remove(state, view)
		end
	end
	float()
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return WorkerView
