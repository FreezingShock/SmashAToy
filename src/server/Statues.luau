-- Across the belt from each Arcade's path: a pedestal in the Arcade's colour, and on it a giant statue of
-- whoever owns that Arcade, their own avatar playing its idle animation. A little pine stands each side of the two
-- in the middle of the hall.
-- An empty Arcade keeps its pedestal, with the glowing outline of a player where the statue would be.
--
-- The statue is a real character model, so the idle is the real one: only its root is anchored and the
-- server's Animator moves the rest. It is built from what the player wears, without their bag or tool.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ArcadeColors = require(Shared.ArcadeColors)
local Fonts = require(Shared.Fonts)
local Layout = require(Shared.MapLayout)
local Build = require(script.Parent.Build)
local Lights = require(script.Parent.Lights)
local Winter = require(Shared.Winter)
local WinterWear = require(script.Parent.WinterWear)

local Statues = {}

local SPEC = Layout.statuePedestals
local TOP = 4 -- the pedestal's height, where the statue's feet are
local BODY = 14.5 -- how tall the body stands; hats go above it
local MOST = 18.5 -- and with the tallest hat, to stay under the hall's roof
local EMPTY = "OPEN ARCADE"

local IDLE = {
	[Enum.HumanoidRigType.R15] = "rbxassetid://507766388",
	[Enum.HumanoidRigType.R6] = "rbxassetid://180435571",
}

type Stand = { frame: CFrame, model: Model, plates: { TextLabel }, outline: { BasePart }, plain: Color3, statue: Model?, turn: number, gold: { [any]: { any } }? }

local stands: { [number]: Stand } = {}

-- the middle of pedestal `room` on the floor, +Z toward its Arcade
function Statues.frame(room: number): CFrame
	local lot = Layout.rooms[room]
	local side = math.sign(lot.z)
	return CFrame.new(lot.x, 0, side * SPEC.z) * CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
end

-- the edge of a standing player, as bars { x, y, width, height } from the pedestal's middle and top
local OUTLINE = {
	{ -1.3, 0, 2.2, 0 }, { 1.3, 0, 2.2, 0 }, { -2.4, 3, 0, 6 }, { 2.4, 3, 0, 6 }, { -0.2, 2.5, 0, 5 }, { 0.2, 2.5, 0, 5 },
	{ 0, 5, 0.4, 0 }, { -3.4, 6, 2, 0 }, { 3.4, 6, 2, 0 }, { -4.4, 8.5, 0, 5 }, { 4.4, 8.5, 0, 5 },
	{ -3.05, 11, 2.7, 0 }, { 3.05, 11, 2.7, 0 }, { -1.7, 12.75, 0, 3.5 }, { 1.7, 12.75, 0, 3.5 }, { 0, 14.5, 3.4, 0 },
}
local BAR = 0.3
local PINE = 7 -- studs from the pedestal's middle, clear of the Golden Stand's posts

local function pedestal(parent: Instance, room: number)
	local frame = Statues.frame(room)
	local accent = ArcadeColors.of(room)
	local deep = accent:Lerp(Color3.new(0, 0, 0), 0.72)
	local black = Color3.fromRGB(14, 13, 24)
	local steel = Color3.fromRGB(154, 167, 184)
	local model = Build.model(parent, "Pedestal" .. room)
	local w = SPEC.size

	local function part(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?): Part
		return Build.part(model, {
			Name = name,
			Size = size,
			CFrame = frame * CFrame.new(x, y, z),
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			CastShadow = material ~= Enum.Material.Neon,
		})
	end
	local neon = Enum.Material.Neon

	part("Step", Vector3.new(w, 0.6, w), 0, 0.3, 0, black, Enum.Material.Metal)
	part("StepGlow", Vector3.new(w - 0.5, 0.25, w - 0.5), 0, 0.72, 0, accent, neon)
	part("Foot", Vector3.new(w - 1, 0.55, w - 1), 0, 1.12, 0, steel, Enum.Material.Metal)
	part("Column", Vector3.new(w - 2, 1.9, w - 2), 0, 2.34, 0, deep, Enum.Material.Marble)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part("Corner", Vector3.new(0.45, 1.9, 0.45), x * (w / 2 - 1), 2.34, z * (w / 2 - 1), accent, neon)
		end
	end
	part("Lip", Vector3.new(w - 0.8, 0.3, w - 0.8), 0, 3.44, 0, accent, neon)
	local top = part("Top", Vector3.new(w - 1.4, TOP - 3.59, w - 1.4), 0, (TOP + 3.59) / 2, 0, black, Enum.Material.Marble)

	-- the name, on the Arcade's side and on the side the spawn pad looks at
	local plates = {}
	for _, side in { 1, -1 } do
		local plate = part(if side > 0 then "Plate" else "BackPlate", Vector3.new(w - 3.2, 1.5, 0.2), 0, 2.34, side * ((w - 2) / 2 + 0.1), black)
		if side < 0 then
			plate.CFrame *= CFrame.Angles(0, math.pi, 0)
		end
		local label = Build.label(plate, EMPTY, accent:Lerp(Color3.new(1, 1, 1), 0.55))
		label.FontFace = Fonts.heading
		table.insert(plates, label)
	end

	-- only the two facing the spawn pad have room for pines; nothing bumps into them
	for _, s in if Layout.rooms[room].x == 0 then { -1, 1 } else {} do
		local x = s * PINE
		part("PinePot", Vector3.new(1.9, 1, 1.9), x, 0.5, 0, deep)
		part("PinePotGlow", Vector3.new(2, 0.2, 2), x, 1.1, 0, accent, neon)
		for i, wide in { 2.6, 1.9, 1.2 } do
			part("Pine", Vector3.new(wide, 1.1, wide), x, 0.65 + i * 1.1, 0, Color3.fromRGB(24, 130, 100))
			if Winter.enabled then
				part("PineSnow", Vector3.new(wide - 0.3, 0.16, wide - 0.3), x, 1.28 + i * 1.1, 0, Color3.fromRGB(235, 244, 255))
			end
		end
		part("PineTop", Vector3.new(0.6, 0.6, 0.6), x, 5.35, 0, Color3.fromRGB(255, 214, 72), neon)
	end

	for _, d in model:GetChildren() do
		if string.find(d.Name, "^Pine") then
			(d :: BasePart).CanCollide = false
			(d :: BasePart).CanQuery = false
		end
	end

	local outline = {}
	for _, bar in OUTLINE do
		-- one clean corner each: the flat bar runs to the upright's outer edge, the upright stops under it
		local size = if bar[4] == 0 then Vector3.new(bar[3] + BAR, BAR, BAR) else Vector3.new(BAR, bar[4] - BAR, BAR)
		local ghost = part("Outline", size, bar[1], TOP + BAR / 2 + bar[2], 0, accent, neon)
		ghost.CanCollide, ghost.CanQuery = false, false
		table.insert(outline, ghost)
	end

	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Top
	glow.Angle = 60
	glow.Range = 18
	glow.Brightness = 1.4 * Lights.LAMPS
	glow.Color = accent
	glow.Shadows = false
	glow.Parent = top

	stands[room] = { frame = frame, model = model, plates = plates, outline = outline, plain = plates[1].TextColor3, statue = nil, turn = 0, gold = nil }
end

-- what each part of a golden pedestal turns into (the Golden Stand, server/Gold has the rest)
local GILDED: { [string]: { any } } = {
	StepGlow = { Color3.fromRGB(255, 214, 72), Enum.Material.Neon },
	Lip = { Color3.fromRGB(255, 214, 72), Enum.Material.Neon },
	Corner = { Color3.fromRGB(255, 214, 72), Enum.Material.Neon },
	Foot = { Color3.fromRGB(255, 200, 60), Enum.Material.Foil },
	Column = { Color3.fromRGB(176, 118, 26), Enum.Material.Metal },
}
local GOLD_WORDS = Color3.fromRGB(255, 226, 120)

-- turns a room's pedestal gold, and back to the Arcade's color
function Statues.gild(room: number, on: boolean)
	local stand = stands[room]
	if not stand or (stand.gold ~= nil) == on then
		return
	end
	if on then
		local was: { [any]: { any } } = {}
		for _, part in stand.model:GetDescendants() do
			local look = GILDED[part.Name]
			if part:IsA("BasePart") and look then
				was[part] = { part.Color, part.Material }
				part.Color, part.Material = look[1], look[2]
			elseif part:IsA("SurfaceLight") then
				was[part] = { part.Color }
				part.Color = look and look[1] or GOLD_WORDS
			end
		end
		stand.gold = was
		for _, plate in stand.plates do
			plate.TextColor3 = GOLD_WORDS
		end
	else
		for part, look in stand.gold :: any do
			part.Color = look[1]
			if look[2] then
				part.Material = look[2]
			end
		end
		stand.gold = nil
		for _, plate in stand.plates do
			plate.TextColor3 = stand.plain
		end
	end
end

function Statues.build(hall: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Pedestals"
	folder.Parent = hall
	for room = 1, #Layout.rooms do
		pedestal(folder, room)
	end
end

local function write(stand: Stand, words: string)
	for _, plate in stand.plates do
		plate.Text = words
	end
end

local function folder(): Instance
	local found = workspace:FindFirstChild("Statues")
	if found then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = "Statues"
	made.Parent = workspace
	return made
end

-- the player's character once their avatar is on it, waiting a while for both
local function dressed(player: Player): Model?
	for _ = 1, 40 do
		local character = player.Character
		if character and character:FindFirstChildOfClass("Humanoid") then
			local ok, ready = pcall(function()
				return player:HasAppearanceLoaded()
			end)
			if not ok or ready then
				return character
			end
		end
		task.wait(0.25)
	end
	return player.Character
end

local function idleOf(model: Instance?): string?
	local animate = model and model:FindFirstChild("Animate")
	local idle = animate and animate:FindFirstChild("idle")
	local first = idle and (idle:FindFirstChild("Animation1") or idle:FindFirstChildOfClass("Animation"))
	local id = first and (first :: any).AnimationId
	return if id and id ~= "" then id else nil
end

-- A fresh body in the player's clothes; a copy of their character if Roblox won't make one (Studio's
-- test players have no real user id).
local function body(player: Player, character: Model?): Model?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local model: Model? = nil
	if humanoid then
		pcall(function()
			model = (Players :: any):CreateHumanoidModelFromDescriptionAsync(humanoid:GetAppliedDescription(), humanoid.RigType)
		end)
	end
	if not model and player.UserId > 0 then
		pcall(function()
			model = (Players :: any):CreateHumanoidModelFromUserIdAsync(player.UserId)
		end)
	end
	if not model and character then
		local was = character.Archivable
		character.Archivable = true
		model = character:Clone()
		character.Archivable = was
	end
	return model
end

-- the lowest and highest the model's visible parts reach: the body alone, then with everything worn
local function reach(model: Model): (number, number, number)
	local low, high, hat = math.huge, -math.huge, -math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "HumanoidRootPart" then
			local half = d.Size / 2
			local tall = math.abs(d.CFrame.RightVector.Y) * half.X + math.abs(d.CFrame.UpVector.Y) * half.Y
				+ math.abs(d.CFrame.LookVector.Y) * half.Z
			if d.Parent == model then
				low, high = math.min(low, d.Position.Y - tall), math.max(high, d.Position.Y + tall)
			end
			hat = math.max(hat, d.Position.Y + tall)
		end
	end
	return low, high, math.max(high, hat)
end

-- takes off what only a living character needs, and leaves the joints free to animate
local function still(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("Highlight") or d:IsA("Tool")
			or d:IsA("LayerCollector") or d:IsA("ProximityPrompt") then
			d:Destroy()
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.EvaluateStateMachine = false
			d.BreakJointsOnDeath = false
			d.RequiresNeck = false
		elseif d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end
end

local function animate(model: Model, id: string)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, problem = pcall(function()
		local track = (animator :: Animator):LoadAnimation(animation)
		track.Looped = true
		track:Play()
	end)
	if not ok then
		warn(`[Statue] idle {id}: {problem}`)
	end
end

local function make(room: number, player: Player, turn: number)
	local stand = stands[room]
	local character = dressed(player)
	if stand.turn ~= turn then
		return
	end
	local idle = idleOf(character)
	local model = body(player, character)
	if stand.turn ~= turn or not model then
		return -- they left while Roblox was answering
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		model:Destroy()
		return
	end
	idle = idle or idleOf(model) or IDLE[humanoid.RigType] or IDLE[Enum.HumanoidRigType.R15]
	still(model)
	model.Name = "AvatarStatue" .. room
	model.PrimaryPart = root

	WinterWear.statue(model, room) -- before it is measured, so a hat still clears the roof
	local low, high, hat = reach(model)
	if high <= low then
		model:Destroy()
		return
	end
	model:ScaleTo(model:GetScale() * math.min(BODY / (high - low), MOST / (hat - low)))
	low = reach(model)
	-- a character faces its -Z, and the pedestal's +Z is toward the Arcade
	local above = root.Position.Y - low
	model:PivotTo(stand.frame * CFrame.new(0, TOP + above, 0) * CFrame.Angles(0, math.pi, 0))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folder()
	stand.statue = model
	for _, ghost in stand.outline do
		ghost.Transparency = 1
	end
	animate(model, idle :: string)
end

-- empties a room's pedestal
function Statues.clear(room: number)
	local stand = stands[room]
	if not stand then
		return
	end
	stand.turn += 1
	write(stand, EMPTY)
	for _, ghost in stand.outline do
		ghost.Transparency = 0
	end
	if stand.statue then
		stand.statue:Destroy()
		stand.statue = nil
	end
end

-- puts `player` on their room's pedestal; the avatar follows when Roblox has made it
function Statues.show(room: number, player: Player)
	local stand = stands[room]
	if not stand then
		return
	end
	Statues.clear(room)
	write(stand, player.DisplayName)
	local turn = stand.turn
	task.spawn(function()
		local ok, problem = pcall(make, room, player, turn)
		if not ok then
			warn(`[Statue] {problem}`)
		end
	end)
end

return Statues
