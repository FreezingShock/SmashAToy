-- Puts the characters in the arcade and runs conversations. The server decides what is said and
-- what an answer does; the client only sends the number it picked.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cast = require(Shared.Cast)
local Dialogue = require(Shared.Dialogue)
local Fonts = require(Shared.Fonts)
local Layout = require(Shared.MapLayout)

local Build = require(script.Parent.Build)
local PixelSign = require(script.Parent.PixelSign)
local SellStand = require(script.Parent.SellStand)
local WinterWear = require(script.Parent.WinterWear)
local World = require(script.Parent.World)

local Npcs = {}

-- the server ends a conversation when the player is this far from the character
Npcs.LeaveRange = 16

export type Host = {
	context: (Player) -> Dialogue.Context?, -- nil when this player cannot talk right now
	position: (Player) -> Vector3?,
	send: (Player, string, any?) -> (),
	sell: (Player, Vector3) -> (), -- and where the parts go
	actions: { [string]: (Player) -> () },
}

type Talk = { id: string, model: Model, node: string, serial: number }

local host: Host
local talking: { [Player]: Talk } = {}
local serial = 0

function Npcs.stop(player: Player)
	if talking[player] then
		talking[player] = nil
		host.send(player, "talkEnd")
	end
end

local function show(player: Player, talk: Talk, nodeId: string)
	local context = host.context(player)
	local text, choices = nil, {}
	if context then
		text, choices = Dialogue.view(talk.id, nodeId, context)
	end
	if not context or not text then
		Npcs.stop(player)
		return
	end
	serial += 1
	talk.node, talk.serial = nodeId, serial
	local info = Cast.List[talk.id]
	local shown = {}
	for i, choice in choices do
		shown[i] = { label = choice.label, icon = choice.icon, face = choice.face, hint = if choice.hint then choice.hint(context) else nil }
	end
	host.send(player, "talk", {
		id = talk.id,
		model = talk.model,
		name = info.name,
		title = info.title,
		job = info.job,
		color = info.color,
		icon = info.icon,
		text = text,
		shot = Dialogue.shot(talk.id, nodeId),
		choices = shown,
		serial = serial,
		range = Npcs.LeaveRange,
	})
end

local function standing(model: Model): Vector3
	return (model.PrimaryPart :: BasePart).Position
end

local function inRange(player: Player, model: Model): boolean
	local at = host.position(player)
	return at ~= nil and model.Parent ~= nil and (at - standing(model)).Magnitude <= Npcs.LeaveRange
end

function Npcs.start(player: Player, model: Model)
	local id = model:GetAttribute("CastId") :: string
	if not Dialogue.Trees[id] or not inRange(player, model) or not host.context(player) then
		return
	end
	local talk = { id = id, model = model, node = "hello", serial = 0 }
	talking[player] = talk
	show(player, talk, "hello")
end

-- the answer number `index` to the line numbered `lineSerial`
function Npcs.choose(player: Player, payload: any)
	local talk = talking[player]
	if not talk or type(payload) ~= "table" or payload.serial ~= talk.serial then
		return
	end
	local context = host.context(player)
	if not context or not inRange(player, talk.model) then
		Npcs.stop(player)
		return
	end
	local _, choices = Dialogue.view(talk.id, talk.node, context)
	local choice = if type(payload.index) == "number" then choices[payload.index] else nil
	if not choice then
		return
	end
	if choice.action == "sell" then
		host.sell(player, talk.model:GetPivot().Position)
	elseif choice.action then
		local act = host.actions[choice.action]
		if act then
			-- a screen or a trip somewhere else ends the talking first
			if not choice.to then
				Npcs.stop(player)
			end
			act(player)
		end
	end
	if choice.to then
		show(player, talk, choice.to)
	else
		Npcs.stop(player)
	end
end

-- ends conversations with anyone who has walked off or started something else
function Npcs.step()
	for player, talk in talking do
		if not talk.model.Parent or not inRange(player, talk.model) or not host.context(player) then
			Npcs.stop(player)
		end
	end
end

function Npcs.forget(player: Player)
	talking[player] = nil
end

-- placing ---------------------------------------------------------------------

-- a character with a name over its head and a Talk prompt
local function place(parent: Instance, id: string, floor: CFrame, key: Enum.KeyCode, step: number?): (Model, ProximityPrompt)
	local info = Cast.List[id]
	-- a counter would hide most of whoever stands behind it, so they get a step
	if step then
		Build.part(parent, { Name = "Step", Size = Vector3.new(3.4, step, 2.2), CFrame = floor * CFrame.new(0, step / 2, 0),
			Color = Color3.fromRGB(34, 36, 52) })
		floor *= CFrame.new(0, step, 0)
	end
	-- parented last: client/Actors reads its name plate the moment it appears, and it can appear mid-game
	local model = Cast.build(id, nil, floor, { solid = true })
	WinterWear.cast(model, id)
	local head = model:FindFirstChild("Head") :: BasePart
	model:SetAttribute("Job", info.job)

	local plate = Instance.new("BillboardGui")
	plate.Name = "NamePlate"
	plate.Size = UDim2.fromScale(6, 1.7)
	plate.StudsOffsetWorldSpace = Vector3.new(0, 2.4 + (info.tall or 0), 0)
	plate.MaxDistance = 55
	plate.LightInfluence = 0
	for i, line in { { info.name, info.color, 0, 0.62 }, { info.title, Color3.fromRGB(255, 255, 255), 0.62, 0.38 } } do
		local label = Instance.new("TextLabel")
		label.Name = if i == 1 then "Name" else "Title"
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0, line[3] :: number)
		label.Size = UDim2.fromScale(1, line[4] :: number)
		label.FontFace = Fonts.name
		label.TextScaled = true
		label.Text = line[1] :: string
		label.TextColor3 = line[2] :: Color3
		label.TextStrokeColor3 = Color3.fromRGB(23, 16, 46)
		label.TextStrokeTransparency = 0
		label.Parent = plate
	end
	plate.Parent = head
	model.Parent = parent

	local prompt = Build.prompt(model.PrimaryPart :: BasePart, "Talk", "Talk", info.name, "talk")
	prompt.KeyboardKeyCode = key
	prompt.MaxActivationDistance = 10
	prompt.Triggered:Connect(function(player)
		Npcs.start(player, model)
	end)
	return model, prompt
end

-- One card for a character who talks and does a second thing (sells, opens a shop): F talks on the
-- top row, the other prompt sits under it. Talking moves to where the other one is, so the two always
-- show together.
local function shareCard(talk: ProximityPrompt, other: ProximityPrompt, model: Model, icon: string)
	local info = Cast.List[model:GetAttribute("CastId") :: string]
	talk.Parent = other.Parent
	talk.MaxActivationDistance = other.MaxActivationDistance
	talk.GamepadKeyCode = Enum.KeyCode.ButtonY -- the two cannot share a button
	for row, prompt in { talk, other } do
		prompt.ObjectText = info.name
		prompt:SetAttribute("PromptGroup", model.Name)
		prompt:SetAttribute("PromptRow", row)
	end
	talk:SetAttribute("PromptRowIcon", "chat")
	other:SetAttribute("PromptRowIcon", icon)
	other:SetAttribute("PromptCard", true)
	other:SetAttribute("PromptLabel", info.job)
	other:SetAttribute("PromptCovers", model.Name)
end

local function facing(x: number, z: number, atX: number, atZ: number): CFrame
	return CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(atX, 0, atZ))
end

-- Rusty's cart, facing the spawn, and the spot in front of it that buys parts
local CART = facing(-19, 18, 0, 0)
Npcs.CartFrame = CART * CFrame.new(0, 3.3, -3.8)
Npcs.CartSpot = Npcs.CartFrame.Position

local function itemFrame(origin: CFrame, id: string): CFrame
	for _, spec in Layout.items do
		if spec.id == id then
			return origin * CFrame.new(spec.x, 0, spec.z) * CFrame.Angles(0, math.rad(spec.yaw), 0)
		end
	end
	error(`MapLayout.json has no item {id}`)
end

local function hallItem(id: string): any
	for _, spec in Layout.hallItems do
		if spec.id == id then
			return spec
		end
	end
	error(`MapLayout.json has no hall item {id}`)
end

-- the hall's own parts cart, so parts can be sold without walking home
local function cart(hall: Instance, at: CFrame)
	local function block(name: string, size: Vector3, offset: Vector3, color: Color3, extra: any?)
		local props = { Name = name, Size = size, CFrame = at * CFrame.new(offset), Color = color }
		for key, value in extra or {} do
			(props :: any)[key] = value
		end
		return Build.part(hall, props)
	end
	local dark, wood = Color3.fromRGB(34, 36, 52), Color3.fromRGB(150, 104, 70)
	local orange = Color3.fromRGB(255, 154, 46)
	block("CartCounter", Vector3.new(7, 2.6, 2.4), Vector3.new(0, 1.5, -2.2), wood, { Material = Enum.Material.WoodPlanks })
	block("CartTop", Vector3.new(7.5, 0.35, 2.9), Vector3.new(0, 2.95, -2.2), dark)
	block("CartTrim", Vector3.new(7, 0.25, 0.15), Vector3.new(0, 2.2, -3.45), orange, { Material = Enum.Material.Neon })
	for _, x in { -3.3, 3.3 } do
		block("CartWheel", Vector3.new(0.5, 1.6, 1.6), Vector3.new(x * 1.14, 0.8, -2.2), dark, { Shape = Enum.PartType.Cylinder })
		block("CartPost", Vector3.new(0.3, 10, 0.3), Vector3.new(x, 5, 1), dark)
	end
	-- clear of the name tag over whoever stands in front of it
	-- a sign faces +Z, and the cart's front is -Z
	PixelSign.new(hall, { name = "CartSign", at = at * CFrame.new(0, 10.7, 1) * CFrame.Angles(0, math.pi, 0), size = Vector3.new(7.4, 1.8, 0.3), title = "PARTS BOUGHT",
		rim = orange, step = 0.14, back = "words" })
end

local function sellPrompts(parent: Instance, at: CFrame, onSell: (Player) -> ()): ProximityPrompt
	local point = Build.part(parent, {
		Name = "CartPoint",
		Size = Vector3.new(1, 1, 1),
		CFrame = at,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local prompt = Build.prompt(point, "Sell", "Sell bag", "Scrap cart", "sell")
	prompt.Triggered:Connect(onSell)
	return prompt
end

-- `plots` and `hall` are what World.build returned
function Npcs.init(plots: { any }, hall: any, given: Host)
	host = given

	-- one buyer behind every room's counter; E sells at once (World's prompt), F chats
	World.whenFurnished(function(plot)
		local stand = plot.model:FindFirstChild("Sell")
		-- the stand's front faces its local +Z, and a character faces its CFrame's -Z
		local floor = itemFrame(plot.origin, "sell") * CFrame.new(SellStand.BuyerSpot) * CFrame.Angles(0, math.pi, 0)
		-- inside the stand's model, so they move with it when the room grows
		local model, talk = place(stand, "penny", floor, Enum.KeyCode.F, SellStand.BuyerStep)
		shareCard(talk, (stand :: any).SellPoint.Sell, model, "coin")
	end)

	-- shopkeepers stand wherever the walk-in shops leave a KeeperSpot (server/Shops)
	local staffed: { [string]: boolean } = {}
	local function staff(spot: Instance)
		if spot.Name ~= "KeeperSpot" or not spot:IsA("BasePart") then
			return
		end
		local shop = spot:GetAttribute("Shop")
		local id = `keeper_{shop}`
		if Cast.List[id] and not staffed[id] then
			staffed[id] = true
			local model, talk = place(hall.model, id, spot.CFrame, Enum.KeyCode.F, 1)
			-- the shop's Browse prompt, on the counter in front of them (server/Shops)
			local point = (spot.Parent :: Instance):FindFirstChild(if shop == "tools" then "ToolShopPoint" else "BagShopPoint")
			local browse = point and point:FindFirstChildOfClass("ProximityPrompt")
			if browse then
				shareCard(talk, browse, model, if shop == "tools" then "hammer" else "bag")
			end
		end
	end
	for _, d in hall.model:GetDescendants() do
		staff(d)
	end
	hall.model.DescendantAdded:Connect(staff)
	-- the hall's cast: beside the spawn, by the statue and by the benches
	-- close beside the spawn, clear of the statues' pedestals
	local cartAt = CART
	-- a model of its own, so the highlight has something to go round
	local stand = Build.model(hall.model, "Cart")
	cart(stand, cartAt)
	local rusty, talk = place(hall.model, "rusty", cartAt, Enum.KeyCode.F, 0.9)
	local sell = sellPrompts(stand, Npcs.CartFrame, function(player)
		if host.context(player) then
			host.sell(player, Npcs.CartSpot)
		end
	end)
	shareCard(talk, sell, rusty, "coin")
	place(hall.model, "pip", facing(-20.5, 9, 0, 0), Enum.KeyCode.E) -- beside the cart's sell area, not in the way into it
	-- these two follow what they stand beside: the statue and the seating
	local statue, bench = hallItem("statue"), hallItem("bench3")
	place(hall.model, "nova", facing(statue.x - 22, 9, statue.x - 34, 4), Enum.KeyCode.E)
	place(hall.model, "gus", facing(bench.x - 6, 3, bench.x + 2, 0), Enum.KeyCode.E)
end

return Npcs
