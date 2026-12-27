-- Leveling workers up where they are, on your own Arcade only. Two things:
--
--   the sign over each worker's smash zone, in the build buttons' three stages (BuildSign.stageAt): from
--   far a small round badge with the level, lit green with an up arrow once the coins reach; closer the
--   name, the level now and next and the price; in reach it goes into the upgrade card (UpgradeCard).
--   Only the nearest zone says more than its badge, and none does while a card or a tag is up.
--
--   a small tag over the nearest worker who is away from its zone: its name, the level now and next, the
--   price and the key. Its overhead name steps aside, so nothing is said twice. It is a prompt of its own (attribute OwnTag, drawn here), and steps aside for any other.
--
-- Both send the same "trainWorker" the WORKERS window does.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Workers = require(Shared:WaitForChild("Workers"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local BuildSign = require(script.Parent.BuildSign)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local Prompts = require(script.Parent.Prompts)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local UpgradeCard = require(script.Parent.UpgradeCard)
local WorkerCard = require(script.Parent.WorkerCard)
local WorkerView = require(script.Parent.WorkerView)
local C = Theme.Colors

local WorkerSigns = {}

local NEAR, NAMED, SEEN = 7, 22, 60 -- studs: the card's reach, the name and price, the badge
local TAG = 9 -- studs within which a walking worker shows its tag
local AWAY = 4 -- studs from its spot in the zone before a worker counts as walking about
local LIFT = 4.2 -- studs the sign hangs over the zone's prompt point
local BADGE, PLATE = Vector2.new(62, 62), Vector2.new(214, 92)
local SMALL = Vector2.new(224, 50)
local MOVE = 0.28

type Sign = { gui: BillboardGui, root: Frame, badge: Frame, plate: Frame, stage: number, shown: boolean, key: string,
	level: TextLabel, arrow: GuiObject, name: TextLabel, step: TextLabel, amount: (string, string?) -> (), price: TextLabel,
	rim: (Color3) -> (), badgeRim: (Color3) -> () }
type Walker = { uid: string, prompt: ProximityPrompt, gui: BillboardGui, root: Frame, key: string, step: TextLabel,
	amount: (string, string?) -> (), price: TextLabel, rim: (Color3) -> () }

local send: (string, any?) -> () = function() end
local state: any = nil
local signs: { [number]: Sign } = {}
local walker: Walker? = nil

local function words(parent: Instance, name: string, at: UDim2, size: UDim2, letters: number, color: Color3, font: Font): TextLabel
	local label = Ui.text({ Name = name, Position = at, Size = size, FontFace = font, TextSize = letters, TextColor3 = color, TextScaled = true,
		TextWrapped = false, ZIndex = 3, Parent = parent })
	Ui.make("UITextSizeConstraint", { MaxTextSize = letters, Parent = label })
	Theme.outline(label, nil, 0.12)
	return label
end

local function billboard(name: string, size: Vector2, lift: number): (BillboardGui, Frame)
	local gui: BillboardGui = Ui.make("BillboardGui", { Name = name, Size = UDim2.fromOffset(size.X, size.Y), StudsOffsetWorldSpace = Vector3.new(0, lift, 0),
		LightInfluence = 0, Active = true, ResetOnSpawn = false, ClipsDescendants = false, MaxDistance = SEEN + 20, Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local root = Ui.clear({ Name = "Root", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Parent = gui })
	return gui, root
end

local function make(at: BasePart): Sign
	local gui, root = billboard("WorkerSign", PLATE, LIFT)
	gui.Adornee = at

	local badge = Ui.box({ Name = "Badge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(BADGE.X, BADGE.Y),
		BackgroundColor3 = C.window, Parent = root }, 14)
	local badgeRim = Ui.rim(badge, C.edge)
	local arrow = Icons.new("up", 30, badge)
	arrow.AnchorPoint, arrow.Position, arrow.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 3), 3
	local level = words(badge, "Level", UDim2.new(0, 3, 0, 32), UDim2.new(1, -6, 0, 26), 22, C.cream, Theme.Fonts.value)

	local plate = Ui.box({ Name = "Plate", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, Visible = false, Parent = root }, 9)
	local rim = Ui.rim(plate, C.edge)
	local name = words(plate, "Name", UDim2.fromOffset(8, 4), UDim2.new(1, -16, 0, 26), 24, C.text, Theme.Fonts.heading)
	local step = words(plate, "Step", UDim2.fromOffset(8, 31), UDim2.new(1, -16, 0, 27), 25, C.cream, Theme.Fonts.value)
	local well = Tag.chip({ Name = "Cost", Position = UDim2.fromOffset(26, 61), Size = UDim2.new(1, -52, 0, 26), Parent = plate }, C.well, { thin = true, edge = C.edge })
	local _, amount, price = Amount.new(well, { unit = "coins", size = 21, icon = 22, align = Enum.HorizontalAlignment.Center, outline = 0.1 })

	return { gui = gui, root = root, badge = badge, plate = plate, stage = 0, shown = false, key = "", level = level, arrow = arrow, name = name, step = step,
		amount = amount, price = price, rim = rim, badgeRim = badgeRim }
end

local function pop(object: GuiObject, from: number)
	local scale = Anim.scale(object)
	if Anim.reduced() then
		scale.Scale = 1
	else
		scale.Scale = from
		Anim.tween(scale, MOVE, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- the badge and the plate trade places by one shrinking into the other's spot
local function go(sign: Sign, stage: number)
	if sign.stage == stage then
		return
	end
	local was = sign.stage
	sign.stage = stage
	sign.badge.Visible, sign.plate.Visible = stage == 1, stage == 2
	if was ~= 0 and stage <= 2 then
		pop(if stage == 1 then sign.badge else sign.plate, if was == 3 then 0.3 else 0.5)
	end
end

local function fill(sign: Sign, worker: Workers.Record)
	local price = Workers.cost(worker.kind, worker.level)
	local ready = price ~= nil and state.coins >= price
	local key = `{worker.name} {worker.level} {price} {ready}`
	if key == sign.key then
		return
	end
	local became = ready and sign.key ~= ""
	sign.key = key
	local color = if ready then C.green else WorkerCard.color(worker.kind)
	sign.rim(color)
	sign.badgeRim(color)
	sign.arrow.Visible = ready
	sign.level.Text = `LV {worker.level}`
	-- without the arrow the level stands in the middle
	sign.level.Position = UDim2.new(0, 3, 0, if ready then 32 else 18)
	sign.name.Text = string.upper(worker.name)
	sign.step.Text = if price then `LV {worker.level} → {worker.level + 1}` else `LV {worker.level} MAX`
	sign.amount(if price then Ui.short(price) else "MAXED", if price then "coins" else "")
	sign.price.TextColor3 = if not price then C.gold elseif ready then C.green else C.red
	if became then
		pop(sign.badge, 1.5)
	end
end

local function zones(): { Instance }
	local factories = Workspace:FindFirstChild("Factories")
	local plot = factories and state and factories:FindFirstChild(`Plot{state.plot}`)
	local folder = plot and plot:FindFirstChild("Stations")
	local out = {}
	for i = 1, Workers.Slots do
		local zone = folder and folder:FindFirstChild("Station" .. i)
		if zone then
			out[i] = zone
		end
	end
	return out
end

local function dropWalker()
	local tag = walker
	if tag then
		walker = nil
		WorkerView.hush(nil)
		tag.prompt:Destroy()
		tag.gui:Destroy()
	end
end

local function upgrade(uid: string)
	local worker = state and Workers.get(state, uid)
	local price = worker and Workers.cost(worker.kind, worker.level)
	if price then
		-- short of coins the server says how much is missing
		send("trainWorker", uid)
	end
end

local function follow(uid: string, root: BasePart): Walker
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "WorkerTag"
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = TAG
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("OwnTag", uid)
	prompt.Parent = root

	local gui, frame = billboard("WorkerTag", SMALL, 5.5)
	gui.Adornee = root
	gui.MaxDistance = 80
	local card = Ui.box({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.window, BackgroundTransparency = 0.1, Parent = frame }, 10)
	local rim = Ui.rim(card, C.edge)
	local step = words(card, "Step", UDim2.fromOffset(8, 4), UDim2.fromOffset(166, 23), 21, C.cream, Theme.Fonts.value)
	local well = Ui.clear({ Name = "Cost", Position = UDim2.fromOffset(8, 27), Size = UDim2.fromOffset(166, 20), Parent = card })
	local _, amount, price = Amount.new(well, { unit = "coins", size = 17, icon = 18, align = Enum.HorizontalAlignment.Center, outline = 0.1 })
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local key = KeyCap.new({ parent = card, text = if touch then "TAP" else "E", kind = if touch then "touch" else "key", size = 36,
		anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -6, 0.5, 0), zIndex = 4 })
	key.root.Name = "Key"
	local press = Ui.make("TextButton", { Name = "Press", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Selectable = false, ZIndex = 9, Parent = frame })
	Anim.button(press, card, { hover = 1.05, press = 0.94 })
	press.Activated:Connect(function()
		upgrade(uid)
	end)
	return { uid = uid, prompt = prompt, gui = gui, root = frame, key = "", step = step, amount = amount, price = price, rim = rim }
end

local function write(tag: Walker, worker: Workers.Record, price: number)
	local ready = state.coins >= price
	local key = `{worker.name} {worker.level} {price} {ready}`
	if key == tag.key then
		return
	end
	tag.key = key
	tag.rim(if ready then C.green else C.edge)
	tag.step.Text = `{string.upper(worker.name)}  LV {worker.level} → {worker.level + 1}`
	tag.amount(Ui.short(price), "coins")
	tag.price.TextColor3 = if ready then C.green else C.red
end

function WorkerSigns.setState(new: any)
	state = new
end

-- called every frame. `quiet` while another screen has the player
function WorkerSigns.update(quiet: boolean)
	local character = Players.LocalPlayer.Character
	local me = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not state or not me then
		return
	end
	local mine = zones()
	local crew = Workers.crew(state)
	local open = UpgradeCard.open()
	local nearest, best: Workers.Record?, uid: string?, price: number? = TAG, nil, nil, nil
	local body: BasePart? = nil
	local closest, named = math.huge, 0 -- the zone the player is nearest
	local distances: { number } = {}

	for i = 1, Workers.Slots do
		local zone = mine[i]
		local member = crew[i]
		local at = zone and zone:FindFirstChild("PromptPoint") :: BasePart?
		local sign = signs[i]
		if not at or not member then
			if sign then
				sign.gui:Destroy()
				signs[i] = nil
			end
			continue
		end
		if sign and sign.gui.Adornee ~= at then
			sign.gui:Destroy()
			sign = nil
		end
		if not sign then
			signs[i] = make(at)
		end
		fill(signs[i], member.worker)
		distances[i] = (me.Position - at.Position).Magnitude
		if distances[i] < closest then
			closest, named = distances[i], i
		end

		-- is this one walking about, and nearer than any other?
		local model = WorkerView.model(state.plot, member.id)
		local root = model and model.PrimaryPart
		local cost = Workers.cost(member.worker.kind, member.worker.level)
		if root and cost then
			local home = at.Position + at.CFrame.LookVector * -1.4 -- where it stands to work
			local flat = Vector3.new(root.Position.X - home.X, 0, root.Position.Z - home.Z)
			local far = (me.Position - root.Position).Magnitude
			if flat.Magnitude > AWAY and far < nearest then
				nearest, best, uid, price, body = far, member.worker, member.id, cost, root
			end
		end
	end

	if quiet or open ~= nil or (body and Prompts.reaching(me.Position)) then
		best = nil
	end

	for i, sign in signs do
		local distance = distances[i]
		-- the card takes over in reach, and only the one it is up for
		local stage = if open == `worker:{i}` then 3
			elseif i == named and open == nil and not best then math.min(2, BuildSign.stageAt(distance, sign.stage, NEAR, NAMED))
			else 1
		go(sign, stage)
		sign.gui.Enabled = not quiet and distance <= SEEN and stage < 3
	end

	local tag = walker
	if not best or not body then
		dropWalker()
		return
	end
	if not tag or tag.uid ~= uid or tag.prompt.Parent ~= body then
		dropWalker()
		tag = follow(uid :: string, body)
		walker = tag
		pop(tag.root, 0.4)
	end
	local now = tag :: Walker
	now.gui.Enabled = true
	WorkerView.hush(body.Parent :: Model)
	write(now, best, price :: number)
end

function WorkerSigns.init(sender: (string, any?) -> ())
	send = sender
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local uid = prompt:GetAttribute("OwnTag")
		if uid then
			upgrade(uid)
		end
	end)
end

return WorkerSigns
