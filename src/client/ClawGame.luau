-- The claw machine as the player sees it: toys in the pit, picking one, the trip to it, the cards, the
-- lift, the fall down the shaft, then the reveal. It reacts at once by applying the shared rules
-- (Shared/Claw) to the same numbers it sends; the server's answer is what counts.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Breaking = require(Shared:WaitForChild("Breaking"))
local Claw = require(Shared:WaitForChild("Claw"))
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("MapLayout"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local GlowLooks = require(Shared:WaitForChild("GlowLooks"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rules = require(Shared:WaitForChild("Drift"))
local Pool = require(Shared:WaitForChild("Pool"))
local Landing = require(Shared:WaitForChild("Landing"))
local Odds = require(Shared:WaitForChild("Odds"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))
local WinFacts = require(Shared:WaitForChild("WinFacts"))
local ClawThemes = require(Shared:WaitForChild("Models"):WaitForChild("ClawThemes"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Delivery = require(script.Parent.Delivery)
local CombatCam = require(script.Parent.CombatCam)
local Drift = require(script.Parent.Drift)
local CannonGame = require(script.Parent.CannonGame)
local ChuteGame = require(script.Parent.ChuteGame)
local DropGame = require(script.Parent.DropGame)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Highlighter = require(script.Parent.Highlighter)
local Insert = require(script.Parent.Insert)
local Machine = require(script.Parent.Machine)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local PlayStage = require(script.Parent.PlayStage)
local Reveal = require(script.Parent.Reveal)
local React = require(script.Parent.React)
local Sight = require(script.Parent.Sight)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local ToyModel = require(script.Parent.ToyModel)
local Unbuilt = require(script.Parent.Unbuilt)

local K = Config.Claw
local OPEN, SHUT = 0.36, 0.05 -- prong angles, in radians
local GRABS: { [string]: { any } } = { -- how centred the claw came down
	Perfect = { "DEAD CENTER!", Theme.Colors.gold, "beat_perfect" },
	Good = { "NICE GRAB!", Theme.Colors.green, "beat_good" },
	Miss = { "GOT AN EDGE!", Theme.Colors.blue, "beat_miss" },
}
local HOP_LAG, DRESS_LAG = 0.35, 0.8 -- share of a scramble, and of a trait for all, between the first toy and the last
local OPEN_WAIT = 2 -- seconds a paid game waits for the machine before the coins go back
local OVER_PIT = 1.4 -- studs of trolley travel per tick of the motor sound

local partsOf, hide, view = PlayStage.partsOf, PlayStage.hide, PlayStage.view
local hideCharacters, stepCamera = PlayStage.hideCharacters, PlayStage.stepCamera

local ClawGame = {}

local player = Players.LocalPlayer
local send: (string, any?) -> ()
local setFrozen: (boolean) -> ()

type Toy = any -- a ToyModel

local pit: any = nil -- what the server says is in the machine
local shown: { [number]: { prize: Claw.Prize, toy: Toy } } = {}
local pitHidden = false
local shownAt: CFrame? = nil -- where the machine stood for `shown`: a bigger room moves it
local folder: Folder? = nil
local game_: any = nil -- while playing
local opening: any = nil -- a game paid for, while the machine is not all here
local grab: (any, number?) -> ()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rgb(value: { number }): Color3
	return Color3.fromRGB(value[1], value[2], value[3])
end

local function shape(prize: Claw.Prize): Claw.Shape
	return Claw.shape(K, ToyModel.data(prize.id), prize.size)
end

-- true during Toy Drop and the Toy Cannon as well: whatever stays out of the claw's way stays out of theirs
function ClawGame.playing(): boolean
	return game_ ~= nil or DropGame.playing() or CannonGame.playing() or ChuteGame.playing()
end

-- the pit ------------------------------------------------------------------------

local function clearPit()
	for _, slot in shown do
		slot.toy:destroy()
	end
	shown = {}
	shownAt = nil
end

local function standing(prize: Claw.Prize): CFrame
	return pit.origin * CFrame.new(prize.x, K.Floor + 0.07, prize.z) * CFrame.Angles(0, math.rad(prize.yaw), 0)
end

-- brings the toys on show in line with the server's list, `limit` toys at a time
local function fillPit(limit: number)
	if not pit then
		return
	end
	if shownAt ~= pit.origin then
		clearPit()
		shownAt = pit.origin
	end
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "ClawToys"
		made.Parent = if pitHidden then nil else Workspace
		folder = made
	end
	for i, prize in pit.toys do
		local slot = shown[i]
		local same = slot and slot.prize.id == prize.id and slot.prize.x == prize.x and slot.prize.z == prize.z
			and slot.prize.trait == prize.trait and slot.prize.new == prize.new
		if same then
			slot.prize = prize
		else
			if limit <= 0 then
				return
			end
			limit -= 1
			if slot then
				slot.toy:destroy()
			end
			shown[i] = {
				prize = prize,
				toy = ToyModel.new(folder :: Folder, prize.id, shape(prize).scale, standing(prize), prize.trait, prize.size, "label", 2.1, true),
			}
			local rarity = prize.rarity or pit.tier
			if rarity ~= pit.tier or prize.new then
				shown[i].toy:base(rgb(Rarity.Info[Economy.toy(rarity).rarity].trim), if prize.new then 2.3 else 1.9)
			end
		end
	end
end

function ClawGame.setPit(data: any)
	pit = data
end

-- the pit's toys are out of sight while the machine turns into its next stage
function ClawGame.showToys(on: boolean)
	pitHidden = not on
	if folder then
		folder.Parent = if on then Workspace else nil
	end
end

-- machine parts --------------------------------------------------------------------

local function rig(machine: Model, origin: CFrame): any
	local out = { swing = {}, prongs = {}, stick = {}, button = {}, rest = {}, parts = {}, frames = {} }
	local hub = CFrame.new(0, K.Hub, 0)
	for _, part in partsOf(machine, "Claw") do
		local offset = origin:ToObjectSpace(part.CFrame)
		out.rest[part] = part.CFrame
		local prong = tonumber(string.match(part.Name, "^Prong(%d)$"))
		if part.Name == "Bridge" then
			out.bridge, out.bridgeOffset = part, offset
		elseif part.Name == "Trolley" then
			out.trolley, out.trolleyOffset = part, offset
		elseif part.Name == "Cable" then
			out.cable, out.cableSize = part, part.Size
		elseif prong then
			local hinge = CFrame.Angles(0, math.rad(K.Prongs[prong]), 0) * CFrame.new(K.Hinge.r, K.Hinge.y, 0)
			table.insert(out.prongs, { part = part, hinge = hinge, offset = (hub * hinge):ToObjectSpace(offset) })
		else
			table.insert(out.swing, { part = part, offset = hub:ToObjectSpace(offset) })
		end
	end
	for _, name in { "Stick", "Button" } do
		for _, part in partsOf(machine, name) do
			out.rest[part] = part.CFrame
			table.insert(out[string.lower(name)], { part = part, offset = origin:ToObjectSpace(part.CFrame) })
		end
	end
	return out
end

-- the hub's position in the world
local function hubFrame(g: any): CFrame
	return g.origin * CFrame.new(g.x, K.Pivot, g.z) * CFrame.Angles(g.ax, 0, g.az) * CFrame.new(0, K.Hub - K.Pivot - g.lower, 0)
end

local function pose(g: any)
	local r = g.rig
	local n = 0
	local function put(part: BasePart, cframe: CFrame)
		n += 1
		r.parts[n], r.frames[n] = part, cframe
	end
	local hub = hubFrame(g)
	put(r.bridge, g.origin * CFrame.new(g.x, 0, 0) * r.bridgeOffset)
	put(r.trolley, g.origin * CFrame.new(g.x, 0, g.z) * r.trolleyOffset)
	local length = K.Pivot - K.Hub + g.lower
	r.cable.Size = Vector3.new(r.cableSize.X, length, r.cableSize.Z)
	put(r.cable, hub * CFrame.new(0, length / 2, 0))
	for _, item in r.swing do
		put(item.part, hub * item.offset)
	end
	for _, item in r.prongs do
		put(item.part, hub * item.hinge * CFrame.Angles(0, 0, g.prong) * item.offset)
	end
	local base = CFrame.new(K.Stick.x, K.Floor, K.Stick.z)
	local tilt = base * CFrame.Angles(g.stick.Y * 0.42, 0, -g.stick.X * 0.42) * base:Inverse()
	for _, item in r.stick do
		put(item.part, g.origin * tilt * item.offset)
	end
	for _, item in r.button do
		put(item.part, g.origin * CFrame.new(0, -0.22 * g.pressed, 0) * item.offset)
	end
	Workspace:BulkMoveTo(r.parts, r.frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, held in { g.held or false, g.second or false } :: { any } do
		if held then
			-- the toy hangs from the palm, tipped toward its heavy side
			local palm = CFrame.new(0, -K.PalmBelow, 0)
			held.toy:move(hub * palm * CFrame.Angles(g.tipX * g.sag, 0, g.tipZ * g.sag) * palm:Inverse() * held.offset)
		end
	end
end

-- toys near the claw rock when it lands or pulls one out
local function rock(g: any, x: number, z: number, strength: number, except: number?)
	for i, slot in shown do
		local dx, dz = slot.prize.x - x, slot.prize.z - z
		local distance = math.sqrt(dx * dx + dz * dz)
		if i ~= except and distance < 2.9 and distance > 0.01 then
			g.rocking[i] = { t = 0, x = dz / distance, z = -dx / distance, size = strength * (1 - distance / 4) }
		end
	end
end

local function stepRocking(g: any, dt: number)
	for i, r in g.rocking do
		r.t += dt
		local slot = shown[i]
		local done = r.t > 0.9 or not slot
		local angle = if done then 0 else r.size * math.exp(-4 * r.t) * math.sin(r.t * 19)
		if slot and i ~= g.index then
			slot.toy:move(standing(slot.prize) * CFrame.Angles(r.x * angle, 0, r.z * angle))
		end
		if done then
			g.rocking[i] = nil
		end
	end
end

-- guides -------------------------------------------------------------------------------

-- a ring under the claw showing where it will land
local function reticle(): (Part, UIStroke)
	local part = Instance.new("Part")
	part.Name = "Reticle"
	part.Anchored, part.CanCollide, part.CanQuery, part.CastShadow = true, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(2.2, 0.05, 2.2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	local circle = Instance.new("Frame")
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromScale(0.78, 0.78)
	circle.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = circle
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 9
	stroke.Color = Theme.Colors.text
	stroke.Parent = circle
	circle.Parent = gui
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	local round = corner:Clone()
	round.Parent = dot
	dot.Parent = gui
	gui.Parent = part
	part.Parent = folder
	return part, stroke
end

local function shapes(): { Claw.Shape }
	local out = {}
	for i, prize in pit.toys do
		out[i] = shape(prize)
	end
	return out
end

local LANDED, LANDED_FIRST = 0.3, 1.2 -- seconds the camera stays on a toy that has landed on the pad
local FAR_ZOOM, NEAR_ZOOM = 22, 16 -- studs: past the first, a first play's end is brought in to the second
local SHADE = 0.6 -- how dark the other toys go in a new player's first play

local spotlight: { Part } = {} -- the gold column and floor disc over that one toy

local function beam(at: Vector3, high: number, wide: number, see: number)
	local part = Instance.new("Part")
	part.Name, part.Shape = "Spot", Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Size = Vector3.new(high, wide, wide)
	part.Color, part.Material, part.Transparency = Theme.Colors.gold, Enum.Material.Neon, see
	part.CFrame = CFrame.new(at + Vector3.new(0, high / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	part.Parent = folder
	table.insert(spotlight, part)
end

-- every toy but `index` steps back into the dark and a spotlight stands on that one; nil brings all of them up again
local function shade(index: number?)
	for _, part in spotlight do
		part:Destroy()
	end
	table.clear(spotlight)
	if index and shown[index] then
		local at = shown[index].toy.cframe.Position
		beam(at, 0.12, 3, 0.15)
		beam(at, 7, 2.6, 0.82)
	end
	for i, slot in shown do
		slot.toy:shade(if index and i ~= index then SHADE else 0)
	end
end

-- lights toy `index` as the one the claw is for, or nothing
local function light(g: any, index: number?)
	if index == g.over then
		return
	end
	for _, i in { g.over or false, index or false } :: { any } do
		if i and shown[i] then
			shown[i].toy:focus(i == index)
		end
	end
	g.over = index
	-- the first play has one toy to see: in gold at full strength, with the rest dark
	local only = g.first and g.phase == "aim"
	shade(if only then index else nil)
	Highlighter.set("claw", if index and shown[index]
		then { model = shown[index].toy.body, colors = if only then GlowLooks.of(Theme.Colors.gold) else g.glow,
			priority = Highlighter.Priority.claw, speed = if only then 1.2 else 0.6, strength = if only then 1 else 0.3 }
		else nil)
end

-- what the player's dice can show
local function panel(g: any)
	-- a first play shows its dice, and leaves the star specials for later
	ClawHud.dice(Odds.cards(g.dice), Odds.rolls(g.dice), g.dice, if g.first then nil else Landing.specials(Economy, g.dice))
end

-- the coins a whole toy sells for, as the reveal says it when the dice change nothing
local function worth(g: any, prize: Claw.Prize): number
	local state = Hud.state()
	return Economy.toy(prize.rarity or g.tier).value * Economy.Worth * g.bonus * Traits.value(prize.trait, prize.size) * (if state then state.sellRate or 1 else 1)
end

-- a chance over every toy, and the price on GRAB!. Nothing that costs can be grabbed before they show.
local function show(g: any)
	if not g.first then
		ClawHud.price(g.price) -- a first play is a ticket's, so its button just says GRAB!
	end
	panel(g)
	if g.first then
		return -- the lit toy is the one won; chances over twelve toys are for the second play
	end
	local page = ClawHud.page()
	if not page then
		return
	end
	g.odds[g.picked] = g.odds[g.picked] or Landing.odds(K, Economy, g.toys, g.shapes, g.dice, g.picked)
	local odds = g.odds[g.picked]
	local tags = {}
	for i, prize in g.toys do
		local top = g.origin * Vector3.new(prize.x, K.Floor + g.shapes[i].height + 0.3, prize.z)
		local point = Workspace.CurrentCamera:WorldToScreenPoint(top)
		tags[i] = { at = Vector2.new(point.X, point.Y) - page.AbsolutePosition, chance = odds[i], picked = i == g.picked,
			rarity = prize.rarity or g.tier, worth = math.floor(worth(g, prize) + 1e-6), trait = prize.trait, size = prize.size }
	end
	ClawHud.landing(tags)
end

-- what the card at the left says of toy `index`, looked up once for each
local function facts(g: any, index: number): any
	if g.facts[index] then
		return g.facts[index]
	end
	local prize, state = g.toys[index], Hud.state()
	local tier, toy, value = prize.rarity or g.tier, ToyModel.data(prize.id), worth(g, prize)
	local place = 1
	for _, other in g.toys do
		place += if worth(g, other) > value then 1 else 0
	end
	local highest = #Rarity.Order
	if g.tier == highest then -- only the last machine holds rarities past its own
		for _, info in Economy.Beyond do
			highest += if (state and state.rebirths or 0) >= info.rebirths then 1 else 0
		end
	end
	local toughness = Breaking.power(toy, tier, prize.trait, prize.size) * Pool.ease(Economy, tier, g.tier)
	g.facts[index] = {
		key = `{index}`, id = prize.id, name = Traits.title(toy.name, prize.trait, prize.size), title = toy.name, rarity = Economy.toy(tier).rarity,
		trait = prize.trait, size = prize.size, worth = math.floor(value + 1e-6), core = math.floor(value * Economy.CoreShare + 1e-6),
		oneIn = if prize.chance then Pool.oneIn(prize.chance) else nil, new = prize.new == true, left = prize.left,
		won = if state and state.won then state.won[prize.id] or 0 else 0,
		hits = if state then WinFacts.hits(state, Economy, toughness) else nil, place = place, of = #g.toys, highest = highest,
	}
	return g.facts[index]
end

local function card(g: any)
	local odds = g.odds[g.picked]
	ClawHud.aim(g.deadline - now(), facts(g, g.picked), if g.first then nil else odds and odds[g.picked])
end

-- a ring on toy `index`, `wide` studs across
local function circle(g: any, ring: Part, index: number, wide: number)
	local prize = g.toys[index]
	ring.Size = Vector3.new(wide, 0.05, wide)
	ring.CFrame = g.origin * CFrame.new(prize.x, K.Floor + g.shapes[index].height + 0.12, prize.z)
end

local function stepGuides(g: any)
	if g.phase == "drift" then
		-- the ring rides with the claw, and the toy it would take now lights up
		local index = Claw.settle(K, g.toys, g.shapes, g.x, g.z)
		local touching = Claw.touch(K, g.toys, g.shapes, g.x, g.z) ~= nil
		g.ring.Size = Vector3.new(2.2, 0.05, 2.2)
		g.ring.CFrame = g.origin * CFrame.new(g.x, K.Floor + (if touching then g.shapes[index].height else 0) + 0.12, g.z)
		g.ringStroke.Color = Theme.Colors.text
		light(g, index)
	else
		-- on the picked toy: breathing while choosing, snapping shut once chosen
		local locked = g.phase ~= "aim"
		local wide = if locked
			then 2.2 + 1.6 * math.max(0, 1 - (os.clock() - g.since) / 0.25)
			else 2.3 + 0.18 * math.sin(os.clock() * 6)
		circle(g, g.ring, g.picked, wide)
		g.ringStroke.Color = if locked then Theme.Colors.gold else Theme.Colors.text
		light(g, g.picked)
		if g.phase == "aim" then
			show(g)
			card(g)
		end
	end
end

-- camera -----------------------------------------------------------------------------------

local function viewPit(g: any)
	-- leans after the claw, or it would leave the top of the screen over the back row
	view(g, Vector3.new(g.x * 0.1, 17.4, 9.6), Vector3.new(g.x * 0.08, 4.4, 1.35 + math.min(g.z, 0) * 0.22), 50.5, 6)
end

-- scenes -------------------------------------------------------------------------------------

-- runs one scene at a time; starting another stops the last
local function scene(g: any, run: () -> ())
	if g.thread then
		task.cancel(g.thread)
	end
	g.thread = task.spawn(function()
		run()
		g.thread = nil
	end)
end

local function phase(g: any, name: string)
	g.phase, g.since = name, os.clock()
end

-- the floating trait names, which would cover the claw at work
local function labels(on: boolean)
	for _, slot in shown do
		slot.toy:label(on)
	end
end

local function startAiming(g: any)
	phase(g, "aim")
	g.index, g.answer, g.dealing = nil, nil, nil
	g.over = nil
	g.picked = Claw.favorite(g.toys)
	g.ring.Parent = folder
	labels(g.first) -- else the plates over the toys show their traits
	ClawHud.setAiming(true)
	if g.golden then
		ClawHud.pop("LUCKY PLAY! BETTER TOYS", Theme.Colors.gold, 1.6)
		Fx.play("card_stamp")
	end
	viewPit(g)
end

local startReveal: (any) -> ()

-- the machine as it stands when nobody plays
local function putBack(g: any)
	for part, cframe in g.rig.rest do
		part.CFrame = cframe
	end
	g.rig.cable.Size = g.rig.cableSize
	hide(g.hidden, false)
end

-- A first play ends at the pad, the toy a swing away, and so does a later one with no clear look at the toy
-- from the machine: there the camera, sprung back to the player's zoom, ends up inside it.
local function endAtPad(g: any, root: BasePart, pad: Vector3)
	local spot = Delivery.standing(Layout.smashBay.padSize / 2 + Config.Attack.Edge)
	if not spot then
		return
	end
	root.CFrame = spot
	root.AssemblyLinearVelocity = Vector3.zero
	g.oldView = CFrame.lookAt(spot.Position + Vector3.new(0, 6, 0), pad + Vector3.new(0, 3, 0))
	-- zoomed far out, the camera would stand outside the Arcade with a wall over the toy
	if g.oldZoom > FAR_ZOOM then
		local last = math.huge
		Sight.closer(NEAR_ZOOM, g.oldZoom, function(): boolean
			local state = Hud.state()
			local toy = state and state.toy
			local left = toy and toy.left or 0
			local same = left > 0 and left <= last -- it is still the toy that was won
			last = left
			return same and (root.Position - pad).Magnitude < 30
		end)
	end
end

-- the reveal has been read: the claw takes the toy to its place, then the game is over
local function deliver(g: any)
	if game_ ~= g then
		return
	end
	phase(g, "deliver")
	scene(g, function()
		local landed = Delivery.run(g.result, function()
			putBack(g)
		end, g.oldView, g.first)
		if landed then
			-- it is on the pad: a beat on it, then the player's own view comes back facing it, ready to smash
			local pad = Delivery.pad()
			if pad then
				Particles.play("drop", pad + Vector3.new(0, 0.5, 0), { color = g.color, tier = g.tier })
				Fx.play("claw_prize")
				Motion.over(if g.first then LANDED_FIRST else LANDED, function() end)
			end
			g.oldView = Workspace.CurrentCamera.CFrame
			local body = Players.LocalPlayer.Character
			local root = body and body:FindFirstChild("HumanoidRootPart") :: BasePart?
			if pad and body and root then
				-- later plays leave them at the machine, turned to the toy where that can be done at their zoom
				local head = root.Position + Vector3.new(0, 1.5, 0)
				local toy = React.toy()
				local way = if not g.first and toy then Sight.toward(head, toy, g.oldZoom, body) else nil
				if way then
					g.oldView = CFrame.lookAt(head - way * g.oldZoom, head)
				else
					endAtPad(g, root, pad)
				end
			end
		end
		local first = g.first
		task.defer(function()
			ClawGame.leave()
			if first and landed then
				Hud.banner({ kind = "smashIt", sub = "Click or tap your new toy", seconds = 1.6 })
			end
		end)
	end)
end

local function stopTrail(g: any)
	if g.trail then
		g.trail:stop()
		g.trail = nil
	end
end

local function carry(g: any)
	phase(g, "carry")
	local slot = shown[g.index]
	local prize = slot.prize
	g.held = { toy = slot.toy, offset = hubFrame(g):ToObjectSpace(slot.toy.cframe) }
	-- off-centre grabs hang crooked
	local dx, dz = prize.x - g.x, prize.z - g.z
	g.tipX, g.tipZ, g.sag = dz * 0.2, -dx * 0.2, 0
	local other = g.answer.second and shown[g.answer.second]
	if other then
		-- the second toy swings in under the claw's other side while it lifts
		local from = hubFrame(g):ToObjectSpace(other.toy.cframe)
		local flat = Vector3.new(from.X, 0, from.Z)
		local beside = flat.Unit * math.min(flat.Magnitude, 1.7)
		g.second = { toy = other.toy, offset = from, from = from, to = CFrame.new(beside.X, from.Y + 0.35, beside.Z) * from.Rotation }
		other.toy:label(false)
	end
	-- the prongs take the strain
	Motion.over(0.16, function(t)
		g.lower = g.touchLower - 0.1 * math.sin(t * math.pi * 3)
		g.shake = math.max(g.shake, 0.05)
	end)
	rock(g, g.x, g.z, 0.22, g.index)
	Particles.play("grab", slot.toy.cframe.Position, { color = g.color, tier = g.tier })
	g.trail = Particles.attach("carry", slot.toy.parts[1], { color = g.color, trait = slot.prize.trait, scale = 0.6 })
	Fx.play("claw_grab")
	local from = g.lower
	Motion.over(K.LiftTime, function(t)
		g.lower = Motion.lerp(from, K.CarryLower, Motion.back(t))
		g.sag = Motion.back(math.min(1, t * 1.6))
		if g.second then
			g.second.offset = g.second.from:Lerp(g.second.to, Motion.smooth(math.min(1, t * 2)))
		end
		view(g, Vector3.new(g.x * 0.5, 15.2, 11), Vector3.new(g.x * 0.7, 6.8, g.z * 0.6), 50, 5)
		if math.floor(t * 9) ~= g.tick then
			g.tick = math.floor(t * 9)
			Fx.play("claw_lift", 1 + t)
		end
	end)
	if not g.first then
		ClawHud.tip({ { "action", "to skip" } })
	end
	-- across to the shaft; the sway comes from the trolley's own movement
	local x0, z0 = g.x, g.z
	local x1, z1 = K.Hole.x, K.Hole.z
	local distance = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
	Motion.over(math.max(0.45, distance * 1.35 / K.CarrySpeed), function(t)
		local s = Motion.smooth(t)
		g.x, g.z = Motion.lerp(x0, x1, s), Motion.lerp(z0, z1, s)
		if t < 0.55 then
			view(g, Vector3.new(g.x * 0.5, 15.2, 11), Vector3.new(g.x * 0.8, 6.4, g.z * 0.7), 50, 4)
		else
			view(g, Vector3.new(x1 * 0.8, 15.4, z1 + 5), Vector3.new(x1, 5, z1), 50, 4)
		end
	end)
	Motion.over(0.32, function() end)

	-- let go
	stopTrail(g)
	Fx.play("claw_open")
	local toy = g.held.toy
	local start = toy.cframe
	local pair = g.second and { toy = g.second.toy, start = g.second.toy.cframe }
	g.held, g.second = nil, nil
	task.spawn(function()
		Motion.over(0.14, function(t)
			g.prong = Motion.lerp(SHUT, OPEN, t)
		end)
	end)
	view(g, Vector3.new(x1, 11.5, z1 + 1.1), Vector3.new(x1, 0, z1), 58, 7)
	local centre = g.origin * CFrame.new(x1, 0, z1)
	local landed = false
	local height = (g.origin:ToObjectSpace(start)).Position.Y
	local began = os.clock()
	Motion.over(0.56, function()
		local t = os.clock() - began
		local y = height - 34 * t * t
		local side = Motion.smooth(math.min(1, t / 0.24))
		local flat = Vector3.new(centre.Position.X, 0, centre.Position.Z)
		local at = Vector3.new(start.X, 0, start.Z):Lerp(flat, side)
		toy:move(CFrame.new(at + Vector3.new(0, g.origin.Y + y, 0)) * start.Rotation:Lerp(centre.Rotation, side)
			* CFrame.Angles(t * 0.9, t * 2.2, 0))
		if pair then
			-- a little behind the first one
			local late = math.max(0, t - 0.09)
			local down = pair.start.Position - Vector3.new(0, 34 * late * late, 0)
			local x, z = Motion.lerp(down.X, flat.X, side * 0.75), Motion.lerp(down.Z, flat.Z, side * 0.75)
			pair.toy:move(CFrame.new(x, down.Y, z) * pair.start.Rotation * CFrame.Angles(-t * 1.2, t * 2, 0))
		end
		if y < K.Floor and not landed then
			landed = true
			g.shake = 0.35
			Particles.play("drop", g.origin * Vector3.new(x1, K.Floor + 0.4, z1), { color = g.color, tier = g.tier })
			Fx.play("claw_prize")
			-- the camera goes in after it
			view(g, Vector3.new(x1, 1.6, z1 + 0.12), Vector3.new(x1, -8, z1), 82, 11)
		end
		ClawHud.cover(g.color, math.clamp((t - 0.42) / 0.14, 0, 1))
	end)
	toy.model.Parent = nil
	if pair then
		pair.toy.model.Parent = nil
	end
	startReveal(g)
end

startReveal = function(g: any)
	phase(g, "reveal")
	g.held = nil
	ClawHud.tip("")
	Reveal.fall(g.color, g.theme, g.tier, shown[g.index].prize)
	-- the server's word on the win normally arrives during the lift
	local waited = os.clock()
	while not g.result and os.clock() - waited < 6 do
		RunService.RenderStepped:Wait()
	end
	if not g.result then
		task.defer(ClawGame.leave)
		return
	end
	Reveal.hush()
	phase(g, "done") -- before the show: a press during the count finishes it, and never starts a second one
	Reveal.show(g.result, false)
	if g.first and game_ == g then
		g.asked = os.clock() -- the card is all in: now a press puts the toy on the pad
		ClawHud.nudge()
	end
	Motion.over(K.AutoClose, function() end)
	task.defer(deliver, g)
end

-- skips ahead to the finished reveal
local function skipToReveal(g: any)
	if not g.result then
		return
	end
	phase(g, "done")
	stopTrail(g)
	scene(g, function()
		g.held, g.second = nil, nil
		for _, i in { g.index, g.answer.second or false } :: { any } do
			if i and shown[i] then
				shown[i].toy.model.Parent = nil
			end
		end
		Reveal.jump(g.color, g.theme, g.tier, shown[g.index].prize)
		Reveal.show(g.result, true)
		Motion.over(K.AutoClose, function() end)
		task.defer(deliver, g)
	end)
end

-- the rare rolls turn the toy into what they said, in a burst, just before the claw closes on it
local function become(g: any)
	local into, slot = g.answer.into, shown[g.index]
	if not into or (into.id == slot.prize.id and into.trait == slot.prize.trait and into.size == slot.prize.size) then
		return
	end
	local prize = table.clone(slot.prize)
	prize.id, prize.trait, prize.size, prize.rarity = into.id, into.trait, into.size, into.tier
	g.toys = table.clone(g.toys)
	g.toys[g.index] = prize
	g.shapes[g.index] = shape(prize)
	slot.toy:destroy()
	shown[g.index] = { prize = prize, toy = ToyModel.new(folder :: Folder, prize.id, shape(prize).scale, standing(prize), prize.trait, prize.size, "label", 2.1, true) }
	shown[g.index].toy:label(false)
	local rarity = Economy.toy(into.tier).rarity
	g.shake = 0.5
	Fx.play("up_built")
	Particles.play("reveal", standing(prize).Position + Vector3.new(0, 1, 0), { rarity = rarity, trait = into.trait, tier = into.tier, scale = 0.45 })
	-- the claw rests on the new toy, which may stand higher
	g.touchLower = Claw.reach(K, g.shapes[g.index].height)
	g.lower = g.touchLower
end

-- the prongs close on the toy; how centred it is decides the grade
local function bite(g: any)
	become(g)
	local info = GRABS[g.answer.aim]
	ClawHud.pop(info[1], info[2], 0.8)
	Fx.play(info[3])
	Particles.play(info[3], shown[g.index].toy.cframe.Position + Vector3.new(0, 1, 0), { color = info[2], accent = g.color, scale = 0.8 })
	g.shake = if g.answer.aim == "Perfect" then 0.3 else 0.15
	local from = g.prong
	Motion.over(K.Bite, function(t)
		-- past the mark, then a little back
		g.prong = Motion.lerp(from, SHUT, Motion.back(t))
	end)
	carry(g)
end

-- the claw goes down at x, z, onto toy `index`
local function plunge(g: any, x: number, z: number, index: number, at: number)
	g.index = index
	if g.over and shown[g.over] then
		shown[g.over].toy:focus(false)
	end
	g.over = nil
	phase(g, "drop")
	Highlighter.set("claw", nil)
	g.ring.Parent = nil
	g.mark.Parent = nil
	labels(false)
	Fx.play("claw_lower")
	scene(g, function()
		local x0, z0, from = g.x, g.z, g.lower
		local height = g.shapes[index].height
		g.touchLower = Claw.reach(K, height)
		view(g, Vector3.new(x * 0.62, 14.4, z + 7.6), Vector3.new(x * 0.96, 5, z), 44, 5)
		local wound = 0.12 -- a small hop up before the plunge
		Motion.over(K.DropTime, function(t)
			local slide = Motion.smooth(math.min(1, t * 1.6))
			g.x, g.z = Motion.lerp(x0, x, slide), Motion.lerp(z0, z, slide)
			g.prong = Motion.lerp(OPEN, OPEN + 0.05, t)
			local dive = math.max(0, (t - wound) / (1 - wound))
			g.lower = if t < wound then from - 0.35 * math.sin(t / wound * math.pi / 2)
				else Motion.lerp(from - 0.35, g.touchLower, Motion.into(dive))
		end)
		g.shake = 0.22
		-- contact
		Fx.play("claw_touch")
		rock(g, g.x, g.z, 0.16, index)
		Fx.burst(shown[index].toy.cframe.Position + Vector3.new(0, height, 0), Theme.Colors.text, 8)
		-- without the server's answer the drop never arrived
		while not g.answer do
			if now() > at + K.DropTime + K.Answer then
				task.defer(ClawGame.leave)
				return
			end
			RunService.RenderStepped:Wait()
		end
		bite(g)
	end)
end

-- puts another version of toy `index` in its place, or only moves it there
local function place(g: any, index: number)
	local slot, prize = shown[index], g.toys[index]
	if not slot then
		return
	end
	if slot.prize.trait == prize.trait then
		slot.prize = prize
		slot.toy:move(standing(prize))
		return
	end
	slot.toy:destroy()
	shown[index] = {
		prize = prize,
		toy = ToyModel.new(folder :: Folder, prize.id, shape(prize).scale, standing(prize), prize.trait, prize.size, "label", 2.1, true),
	}
	if g.over == index then
		g.over = nil -- its glow was on the old model
	end
end

-- all toys as the cards left them, for a scene that was cut short
local function arrange(g: any, toys: { Claw.Prize })
	g.toys = toys
	for i, prize in toys do
		if shown[i] and shown[i].prize ~= prize or g.moving then
			place(g, i)
		end
	end
	g.moving = false
end

-- every toy jumps to where another stood
local function hop(g: any, seconds: number)
	local from = {}
	for i, slot in shown do
		from[i] = slot.toy.cframe
	end
	table.clear(g.rocking)
	g.moving = true
	local landed = {}
	Motion.over(seconds, function(t)
		for i, slot in shown do
			local late = HOP_LAG * (i - 1) / math.max(1, #g.toys - 1)
			local f = math.clamp((t - late) / (1 - HOP_LAG), 0, 1)
			local s = Motion.smooth(f)
			if not landed[i] then
				slot.toy:move(from[i]:Lerp(standing(g.toys[i]), s) * CFrame.Angles(0, s * math.pi * 2, 0)
					+ Vector3.new(0, math.sin(f * math.pi) * K.Drift.Hop, 0))
			end
			if f >= 1 and not landed[i] then
				landed[i] = true
				place(g, i)
				Fx.play("circle_in", 0.8 + 0.05 * i)
				Particles.play("drop", standing(g.toys[i]).Position, { color = g.color, scale = 0.5 })
			end
		end
	end)
	g.moving = false
end

-- the trait runs over the toys from the claw outward
local function dressAll(g: any, seconds: number, color: Color3)
	local order = {}
	for i, slot in shown do
		if slot.prize.trait ~= g.toys[i].trait then
			table.insert(order, i)
		end
	end
	table.sort(order, function(a, b)
		local function off(i: number): number
			return (g.toys[i].x - g.x) ^ 2 + (g.toys[i].z - g.z) ^ 2
		end
		return off(a) < off(b)
	end)
	local done = 0
	Motion.over(seconds * DRESS_LAG, function(t)
		while done < math.ceil(t * #order) do
			done += 1
			local i = order[done]
			place(g, i)
			Fx.play("circle_in", 1 + 0.06 * done)
			Particles.play("beat_good", shown[i].toy.cframe.Position + Vector3.new(0, 1, 0), { color = color, scale = 0.7 })
		end
	end)
end

-- what each card does to the machine as it hits
local Hits: { [string]: (any, Rules.Card, Color3) -> () } = {}

local function shove(g: any, card: Rules.Card, color: Color3, shake: number, pitch: number, scale: number)
	g.shake = shake
	Fx.play("arrow_push", pitch)
	Particles.play("push", hubFrame(g).Position, { color = color, scale = scale })
end

function Hits.push(g, card, color)
	shove(g, card, color, 0.25, 1, 1)
end
function Hits.gold(g, _, color)
	g.shake = 0.25
	Fx.play("arrow_gold")
	Particles.play("push_gold", hubFrame(g).Position, { color = color })
end
function Hits.pull(g, card, color)
	shove(g, card, color, 0.3, 1.2, 1)
	Fx.play("brace_perfect")
end
function Hits.chip(g, card, color)
	shove(g, card, color, 0.2, 0.7, 0.7)
end
function Hits.rare(g, card, color) -- after its scene: the die goes into the claw
	g.shake = 0.5
	Fx.play("brace_perfect")
	Particles.play("push_gold", hubFrame(g).Position, { color = color, scale = 1.3 })
end
function Hits.twin(g, _, color)
	g.shake = 0.4
	Fx.play("beat_perfect")
	Particles.play("push_gold", hubFrame(g).Position, { color = color })
end
function Hits.trait(g, card, color)
	g.shake = 0.5
	Fx.play("beat_perfect", 0.8)
	Particles.play("push_gold", hubFrame(g).Position, { color = color })
	scene(g, function()
		dressAll(g, K.Drift.Show[card.id], color)
	end)
end
function Hits.scramble(g, card, color)
	shove(g, card, color, 0.8, 0.5, 1.7)
	scene(g, function()
		hop(g, K.Drift.Show[card.id])
	end)
end

-- the cards are over or skipped: tells the server, and goes down where they left the claw
local function settle(g: any)
	local at = now()
	local state = Drift.finish()
	send("settle")
	Drift.close()
	if g.thread then
		task.cancel(g.thread)
		g.thread = nil
	end
	arrange(g, state.toys)
	local x, z = state.x, state.z
	local index, _, slid = Claw.settle(K, g.toys, g.shapes, x, z)
	if g.answer then
		index, x, z = g.answer.index, g.answer.x, g.answer.z -- the server did not wait for this screen
	elseif slid then
		x, z = g.toys[index].x, g.toys[index].z
	end
	plunge(g, x, z, index, at)
end

local function skipDrift(g: any)
	-- only once the cards are known, and never with the press that dropped the claw
	if g.phase == "drift" and g.dealt and not g.first and os.clock() - g.since >= K.SkipAfter and Drift.skip() then
		settle(g)
	end
end

-- the server's cards, shown once the claw is at its toy
local function deal(g: any, data: any)
	g.dealt = true
	Drift.deal(data.cards, data.hits)
end

-- the cards hit the claw and the toys before it goes down
local function drift(g: any)
	phase(g, "drift")
	g.dealt, g.toX, g.toZ = false, g.x, g.z
	Fx.play("claw_lower")
	-- the picked toy keeps a ring, to see how far the cards carry the claw from it
	g.mark.Parent = folder
	circle(g, g.mark, g.picked, 1.7)
	Drift.open({
		first = g.first,
		dice = g.dice, tier = g.tier, x = g.x, z = g.z, toys = g.toys,
		claw = function()
			return hubFrame(g).Position
		end,
		onHit = function(state, card_, color)
			g.toX, g.toZ, g.toys = state.x, state.z, state.toys
			local run = Hits[card_.id] or Hits.rare
			run(g, card_, color)
		end,
		onSkip = function()
			skipDrift(g)
		end,
	})
	if g.dealing then
		deal(g, g.dealing)
	end
end

local function stepDrift(g: any, dt: number)
	local f, toX, toZ = Motion.follow(K.Drift.Follow, dt), g.toX, g.toZ
	g.x, g.z = Motion.lerp(g.x, toX, f), Motion.lerp(g.z, toZ, f)
	g.pressed *= math.exp(-6 * dt)
	g.stick = g.stick:Lerp(Vector2.zero, Motion.follow(8, dt))
	-- lower and further back than while picking, to see the claw swing
	view(g, Vector3.new(g.x * 0.15 - 0.8, 15.6, 15), Vector3.new(g.x * 0.12 - 0.8, 6.6, 0.4), 52, 6)
	stepGuides(g)
	Drift.step()
	for _, ring in { g.ring, g.mark } do
		(ring:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui).Enabled = not Drift.showing()
	end
	if not g.dealt and os.clock() - g.since > K.Drift.Lost then
		-- the pick never reached the server
		Drift.close()
		g.mark.Parent = nil
		startAiming(g)
	elseif g.dealt and Drift.done() then
		settle(g)
	end
end

-- The trolley on a spring to toy `g.picked`: quick, a touch past it, then still. The claw under it swings
-- (stepSwing), the stick leans the way it goes, and the prongs draw in while it moves and spring open over the toy.
local function glide(g: any, dt: number)
	local prize = g.toys[g.picked]
	local toX, toZ = Claw.limit(K, prize.x, prize.z)
	local spring = K.Glide
	local calm = if Anim.reduced() then 2 * math.sqrt(spring.Pull) else spring.Calm -- no overshoot with reduced motion
	local x, z = g.x, g.z
	local steps = math.ceil(dt * 120)
	for _ = 1, steps do -- small steps: the same motion at 20 frames a second as at 144
		local h = dt / steps
		g.goX += (spring.Pull * (toX - g.x) - calm * g.goX) * h
		g.goZ += (spring.Pull * (toZ - g.z) - calm * g.goZ) * h
		local speed = math.sqrt(g.goX * g.goX + g.goZ * g.goZ)
		if speed > spring.Speed then
			g.goX, g.goZ = g.goX * spring.Speed / speed, g.goZ * spring.Speed / speed
		end
		g.x += g.goX * h
		g.z += g.goZ * h
	end
	local speed = math.sqrt(g.goX * g.goX + g.goZ * g.goZ)
	local share = math.min(speed / 8, 1)
	g.stick = g.stick:Lerp(if share > 0.1 then Vector2.new(g.goX, g.goZ) / speed * share else Vector2.zero, Motion.follow(16, dt))
	g.prong = Motion.lerp(g.prong, OPEN + (SHUT - OPEN) * 0.4 * share, Motion.follow(14, dt))
	g.travel += math.sqrt((g.x - x) ^ 2 + (g.z - z) ^ 2)
	if g.travel > OVER_PIT then
		g.travel = 0
		Fx.play("claw_motor", 1 + 0.4 * share)
	end
end

-- once a toy is chosen: the claw is over it already or about to be, and snaps its prongs, ready to go
local function stepTravel(g: any, dt: number)
	local t = math.min(1, (os.clock() - g.since) / g.tripTime)
	local prize = g.toys[g.picked]
	glide(g, dt)
	g.prong = OPEN + (SHUT - OPEN) * 0.55 * math.abs(math.sin(t * math.pi * 2)) * (1 - t * 0.5)
	g.pressed *= math.exp(-6 * dt)
	view(g, Vector3.new(g.x * 0.35, 16, 10.6), Vector3.new(g.x * 0.45, 4.8, 0.6 + g.z * 0.35), 47, 5)
	stepGuides(g)
	if t >= 1 then
		g.x, g.z, g.goX, g.goZ, g.prong = prize.x, prize.z, 0, 0, OPEN
		g.shake = 0.18
		Fx.play("claw_lined")
		Particles.play("beat_good", shown[g.picked].toy.cframe.Position + Vector3.new(0, 1.4, 0), { color = Theme.Colors.gold, scale = 0.7 })
		drift(g)
	end
end

local function travel(g: any)
	shade(nil)
	ClawHud.landing(nil)
	phase(g, "travel")
	local prize = g.toys[g.picked]
	g.travel = 0
	g.tripTime = Claw.travel(K, prize.x, prize.z)
	g.pressed = 1
	ClawHud.setAiming(false)
	ClawHud.pop("LOCKED ON!", Theme.Colors.gold, g.tripTime)
	Fx.play("card_stamp")
end

-- the player's pick, or the one already lit: tells the server, and the claw goes there
grab = function(g: any, index: number?)
	if g.phase ~= "aim" or os.clock() - g.since < K.SkipAfter / 2 then
		return
	end
	-- when the play costs something, the first tap on a toy only picks it, so its odds are seen before
	-- anything is paid; a second tap on it, GRAB! or SPACE pays
	if g.price and not g.first and index and (index ~= g.picked or index ~= g.tapped) then
		g.picked, g.tapped = index, index
		Fx.play("claw_over")
		return
	end
	if g.price and not g.first and not g.odds[g.picked] then
		return
	end
	g.picked = index or g.picked
	send("drop", { toy = g.picked, time = now() })
	travel(g)
end

-- input ---------------------------------------------------------------------------------------

local thumb = Vector2.zero
local DIRECTIONS: { [Enum.KeyCode]: { number } } = {
	[Enum.KeyCode.W] = { 0, -1 }, [Enum.KeyCode.Up] = { 0, -1 }, [Enum.KeyCode.DPadUp] = { 0, -1 },
	[Enum.KeyCode.S] = { 0, 1 }, [Enum.KeyCode.Down] = { 0, 1 }, [Enum.KeyCode.DPadDown] = { 0, 1 },
	[Enum.KeyCode.A] = { -1, 0 }, [Enum.KeyCode.Left] = { -1, 0 }, [Enum.KeyCode.DPadLeft] = { -1, 0 },
	[Enum.KeyCode.D] = { 1, 0 }, [Enum.KeyCode.Right] = { 1, 0 }, [Enum.KeyCode.DPadRight] = { 1, 0 },
}

local function highlight(g: any, index: number)
	if g.phase == "aim" and index ~= g.picked then
		g.picked = index
		Fx.play("claw_over")
	end
end

local function step(g: any, dx: number, dz: number)
	if g.phase == "aim" then
		highlight(g, Claw.step(g.toys, g.picked, dx, dz))
	end
end

-- the toy a finger or the mouse is on, from a place in the screen's own pixels
local function toyAt(g: any, at: Vector2): number?
	local camera = Workspace.CurrentCamera
	local best: number?, least = nil, camera.ViewportSize.Y * 0.1
	for i, prize in g.toys do
		local middle = g.origin * Vector3.new(prize.x, K.Floor + g.shapes[i].height / 2, prize.z)
		local point, visible = camera:WorldToScreenPoint(middle)
		local off = (Vector2.new(point.X, point.Y) - at).Magnitude
		if visible and off < least then
			best, least = i, off
		end
	end
	return best
end

-- any press that is not a pick
local function press()
	local g = game_
	if not g then
		return
	end
	-- A new player's first play is shown whole: they are still tapping where the hand was, and no press may skip any
	-- of it. The one that counts comes after the reveal's card, to send the toy to the pad.
	if g.first and g.phase ~= "aim" then
		if g.phase == "done" and g.asked and os.clock() - g.asked >= 0.5 then
			deliver(g)
		end
		return
	end
	local settled = os.clock() - g.since >= K.SkipAfter
	if g.phase == "insert" then
		Insert.skip(g)
	elseif g.phase == "aim" then
		grab(g)
	elseif g.phase == "drift" then
		skipDrift(g)
	elseif (g.phase == "carry" or g.phase == "reveal") and settled then
		skipToReveal(g)
	elseif g.phase == "done" and settled then
		if Reveal.finished() then
			deliver(g)
		else
			Reveal.finish()
		end
	elseif g.phase == "deliver" and os.clock() - g.since >= K.SkipAfter then
		ClawGame.leave()
	end
end

-- a click or a tap: on a toy it picks it, anywhere else it only skips
local function tap(at: Vector2)
	local g = game_
	if not g then
		return
	end
	if g.phase ~= "aim" then
		press()
		return
	end
	local page, _, scale = ClawHud.page()
	local index = page and toyAt(g, at * scale + page.AbsolutePosition)
	if index then
		grab(g, index)
	end
end

local function stepAim(g: any, dt: number)
	if g.deadline - now() <= 0 then
		if g.price then
			send("back") -- time running out buys nothing
		else
			send("drop", { toy = g.picked, time = now() })
			travel(g)
		end
		return
	end
	glide(g, dt)
	viewPit(g)
	stepGuides(g)
end

-- the claw hangs from a cable: it lags behind the trolley and swings when it stops
local function stepSwing(g: any, dt: number)
	local vx, vz = (g.x - g.lastX) / dt, (g.z - g.lastZ) / dt
	local ax, az = (vx - g.lastVx) / dt, (vz - g.lastVz) / dt
	g.lastX, g.lastZ, g.lastVx, g.lastVz = g.x, g.z, vx, vz
	local calm = if g.phase == "drop" then 14 else 2.4
	local push = 0.05
	g.sx += (-24 * g.ax - calm * g.sx + push * math.clamp(az, -60, 60)) * dt
	g.sz += (-24 * g.az - calm * g.sz - push * math.clamp(ax, -60, 60)) * dt
	g.ax = math.clamp(g.ax + g.sx * dt, -0.3, 0.3)
	g.az = math.clamp(g.az + g.sz * dt, -0.3, 0.3)
end

-- start and stop ---------------------------------------------------------------------------------

local function whole(): Model?
	return pit and Machine.whole(pit.room)
end

local function open(data: any, machine: Model)
	fillPit(math.huge)
	CombatCam.stop()
	local origin: CFrame = pit.origin
	local camera = Workspace.CurrentCamera
	local info = Rarity.Info[Economy.ToyTiers[data.tier].rarity]
	local machineTheme = ClawThemes[Economy.ToyTiers[data.tier].rarity]
	local hidden = {}
	for _, name in { "Top", "Front" } do
		local group = machine:FindFirstChild(name)
		for _, d in if group then group:GetDescendants() else {} do
			table.insert(hidden, d)
		end
	end
	local look = origin:PointToObjectSpace(camera.CFrame.Position + camera.CFrame.LookVector * 12)
	local g: any = {
		origin = origin, rig = rig(machine, origin), hidden = hidden, hiddenCharacters = {}, nextHide = 0,
		tier = data.tier, dice = data.dice, bonus = data.bonus or 1, golden = data.golden, first = data.first,
		color = rgb(info.trim), theme = machineTheme, deadline = data.deadline,
		toys = pit.toys, shapes = shapes(), rocking = {},
		odds = {}, facts = {}, -- by picked toy
		price = if data.ticket then "{ticket} 1 TICKET" elseif (data.fee or 0) > 0 then "{coin} " .. Ui.number(data.fee) else nil,
		goX = 0, goZ = 0, x = K.Hole.x, z = K.Hole.z, picked = 1, lower = K.AimLower, prong = OPEN, travel = 0,
		lastX = K.Hole.x, lastZ = K.Hole.z, lastVx = 0, lastVz = 0, ax = 0, az = 0, sx = 0, sz = 0,
		stick = Vector2.zero, pressed = 0, shake = 0, sag = 0, tipX = 0, tipZ = 0,
		eye = origin:PointToObjectSpace(camera.CFrame.Position), look = look, fov = camera.FieldOfView or 70,
		oldFov = camera.FieldOfView or 70, oldView = camera.CFrame,
		oldZoom = (camera.CFrame.Position - camera.Focus.Position).Magnitude,
	}
	game_ = g
	Delivery.hold()
	g.ring, g.ringStroke = reticle()
	g.ring.Parent = nil -- until picking starts
	local markStroke
	g.mark, markStroke = reticle()
	markStroke.Color, markStroke.Transparency = Theme.Colors.gold, 0.35
	g.mark.Name, g.mark.Parent = "Picked", nil
	g.glow = GlowLooks.dim(g.color) -- the toy under the claw, in its rarity
	setFrozen(true)
	ProximityPromptService.Enabled = false
	Hud.setBusy(true)
	camera.CameraType = Enum.CameraType.Scriptable
	local page, compact, scale = Hud.stage()
	ClawHud.open(page, compact, scale, press, tap, g.first)
	if not (g.first and data.ticket) then
		ClawHud.price(g.price)
	end
	ContextActionService:BindActionAtPriority("Claw", function(_, inputState, input)
		if inputState == Enum.UserInputState.Begin then
			local key = if input then input.KeyCode else Enum.KeyCode.Space
			local way = DIRECTIONS[key]
			if way then
				step(g, way[1], way[2])
			elseif key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA then
				press()
			elseif g.phase == "aim" and key == Enum.KeyCode.ButtonB then
				local back = ClawHud.page()
				if back and back:FindFirstChild("Back", true) then
					send("back")
				end
			elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonB then
				skipDrift(g)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.F, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB,
		Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left,
		Enum.KeyCode.Right, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight)
	ClawHud.setAiming(false)
	phase(g, "insert")
	Insert.start(g, data.item, function()
		hide(hidden, true)
		Fx.play("claw_start")
		startAiming(g)
		if g.price and not g.first then
			ClawHud.back(function()
				if g.phase == "aim" then
					send("back")
				end
			end)
		end
	end)
end

-- the server has started a play: open the game, or say that it cannot be shown to get the fee back
function ClawGame.start(data: any)
	if game_ then
		send("noshow")
		return
	end
	opening = data
	local began = os.clock()
	local machine = whole()
	while not machine and os.clock() - began < OPEN_WAIT do
		RunService.RenderStepped:Wait()
		if opening ~= data then
			return -- called off meanwhile
		end
		machine = whole()
	end
	opening = nil
	if machine then
		open(data, machine)
	else
		send("noshow")
	end
end

function ClawGame.leave()
	opening = nil
	local g = game_
	if not g then
		return
	end
	game_ = nil
	if g.thread then
		task.cancel(g.thread)
	end
	ContextActionService:UnbindAction("Claw")
	Insert.stop(g)
	stopTrail(g)
	Drift.close()
	Delivery.stop()
	Reveal.close()
	ClawHud.close()
	Hud.setBusy(false)
	g.ring:Destroy()
	g.mark:Destroy()
	Highlighter.set("claw", nil)
	shade(nil)
	putBack(g)
	PlayStage.showCharacters(g)
	-- the won toy's spot is refilled from the server's new list; anything knocked stands up again
	for _, i in { g.index or false, g.answer and g.answer.second or false } :: { any } do
		if i and shown[i] and g.result then
			shown[i].toy:destroy()
			shown[i] = nil
		end
	end
	labels(true)
	for i in g.rocking do
		if shown[i] then
			shown[i].toy:move(standing(shown[i].prize))
		end
	end
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = g.oldFov
	Sight.giveBack(g.oldView)
	ProximityPromptService.Enabled = true
	setFrozen(false)
end

-- for the film kit (Film.luau), which plays a game by itself: the button, and what the game is doing
ClawGame.press = press
function ClawGame.phase(): string?
	return game_ and game_.phase
end

-- server messages -----------------------------------------------------------------------------------

function ClawGame.onDrift(data: any)
	local g = game_
	if not g or g.phase == "drift" and g.dealt then
		return
	end
	Insert.now(g)
	if g.phase == "aim" then
		-- The server picked by itself while this screen stood still (a phone in the background): go along
		-- with it.
		g.picked, g.lower, g.prong = data.toy, K.AimLower, OPEN
		g.x, g.z, g.goX, g.goZ = data.x, data.z, 0, 0
		ClawHud.setAiming(false)
		drift(g)
	end
	if g.phase == "travel" then
		g.dealing = data
	elseif g.phase == "drift" then
		deal(g, data)
	end
end

function ClawGame.onGrab(data: any)
	local g = game_
	if g then
		g.answer = data
		g.index = data.index
	end
end

function ClawGame.onResult(data: any)
	if game_ then
		game_.result = data
		if DevFlags.skip("cutscenes") then
			task.defer(ClawGame.leave) -- a Studio test: the toy is won, so skip the show
		end
	end
end

-- the player or the camera is close enough to see the toys; the title screen's tour moves only the camera
local function inView(at: Vector3): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude < K.IdleRange
		or (root ~= nil and (root.Position - at).Magnitude < K.IdleRange)
end

function ClawGame.update(dt: number)
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local g = game_
	if not g then
		if pit and Machine.find(pit.room) and Unbuilt.inRoom(pit.room, "claw") and inView(pit.origin.Position) then
			fillPit(1)
		elseif next(shown) then
			clearPit()
		end
		return
	end
	if os.clock() > g.nextHide then
		g.nextHide = os.clock() + 0.25
		hideCharacters(g)
	end
	if g.phase == "reveal" or g.phase == "done" then
		Reveal.update(dt)
		return
	end
	if g.phase == "deliver" then
		if Delivery.inRoom() then
			Delivery.update()
		else
			Reveal.update(dt)
		end
		return
	end
	if g.phase == "insert" then
		Insert.step(g)
	elseif g.phase == "aim" then
		stepAim(g, dt)
	elseif g.phase == "travel" then
		stepTravel(g, dt)
	elseif g.phase == "drift" then
		stepDrift(g, dt)
	end
	stepSwing(g, dt)
	pose(g)
	stepRocking(g, dt)
	stepCamera(g, dt)
end

function ClawGame.init(sender: (string, any?) -> (), freeze: (boolean) -> ())
	send, setFrozen = sender, freeze
	Delivery.init(sender)
	Hud.setClawReady(function()
		return whole() ~= nil
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			-- a flick steps once; it has to come back before the next
			local at = Vector2.new(input.Position.X, input.Position.Y)
			if game_ and at.Magnitude > 0.6 and thumb.Magnitude <= 0.6 then
				if math.abs(at.X) > math.abs(at.Y) then
					step(game_, math.sign(at.X), 0)
				else
					step(game_, 0, -math.sign(at.Y))
				end
			end
			thumb = at
		elseif input.UserInputType == Enum.UserInputType.MouseMovement and game_ and game_.phase == "aim" then
			local index = toyAt(game_, Vector2.new(input.Position.X, input.Position.Y))
			-- a paid play's pick is clicked, not hovered: pointing at a toy must not arm the next click
			if index and not game_.price then
				highlight(game_, index)
			end
		end
	end)
end

return ClawGame
