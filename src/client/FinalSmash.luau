-- The blow that finishes a toy. For a player's first smash, a Rare toy or better and a Huge or Colossal
-- one (a Keeper excepted): the screen slows down, the fight camera cuts to the burst and then to the drops, black bars close
-- in, and every drop stands in a column of its own light. For any other toy, a catch in the drops and a
-- flash of the columns, with nothing held up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatShot = require(Shared:WaitForChild("CombatShot"))
local Config = require(Shared:WaitForChild("Config"))
local FrameCost = require(Shared:WaitForChild("FrameCost"))

local Anim = require(script.Parent.Anim)
local CombatCam = require(script.Parent.CombatCam)
local Declutter = require(script.Parent.Declutter)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local PileGlow = require(script.Parent.PileGlow)
local Popups = require(script.Parent.Popups)
local SlowMo = require(script.Parent.SlowMo)

local FinalSmash = {}

local NEAR = 70 -- studs: from further off the break is not watched
local OWN = 12 -- seconds since the player's last attack; a toy a worker finishes alone is no scene
local SHINE, FLASH = 3.5, 0.9 -- seconds the drops stay lit: the whole scene, and the short one
local RARE = Config.Rarity.Rare.tier
local BIG = { huge = true, colossal = true }
local BAR, SLIDE = 0.085, 0.18 -- of the screen's height, and seconds to close in

-- What can cross the shot: posts, rails and signs round the pad, never anything broad like a wall or a floor
local ROUND, THIN, ABOVE = 45, 4, 1.5 -- studs from the pad; the most its second-longest side is; over the floor
local LOOK = 0.1 -- seconds between looks

local clutter = Declutter.new()
local running: RBXScriptConnection? = nil
local ends = 0
local screen: ScreenGui? = nil
local bars: { Frame } = {}

local function letterbox()
	local home = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if home and (not screen or not screen.Parent) then
		local gui = Instance.new("ScreenGui")
		gui.Name = "FinalSmash"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = -1 -- the health bar and the pop-ups stay readable over the bars
		gui.Parent = home
		screen, bars = gui, {}
		for i = 0, 1 do
			local bar = Instance.new("Frame")
			bar.Name = "Bar"
			bar.BorderSizePixel, bar.BackgroundColor3 = 0, Color3.new()
			bar.AnchorPoint, bar.Position = Vector2.new(0, i), UDim2.fromScale(0, i)
			bar.Size = UDim2.fromScale(1, 0)
			bar.Parent = gui
			table.insert(bars, bar)
		end
	end
end

local function close(share: number)
	for _, bar in bars do
		bar.Size = UDim2.fromScale(1, BAR * share)
		bar.Visible = share > 0
	end
end

-- what stands round the pad, found once as the shot begins: all of it, and the thin things among it.
-- Signs answer no ray, so the game's own queries cannot be asked.
local function around(pad: Vector3, floor: number): ({ BasePart }, { BasePart })
	local found: { BasePart }, thin: { BasePart } = {}, {}
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		local conveyor = plot:FindFirstChild("Conveyor")
		local frame = conveyor and conveyor:GetAttribute("Frame") :: CFrame?
		if not frame or (frame.Position - pad).Magnitude > ROUND * 2 then
			continue
		end
		local toys = plot:FindFirstChild("Toy")
		for _, part in plot:GetDescendants() do
			if not part:IsA("BasePart") or toys and part:IsDescendantOf(toys) then
				continue
			end
			local size, at, frame = part.Size, part.Position, part.CFrame
			-- how high it stands, however it is turned; what lies below the eye line is floor
			local top = at.Y + (math.abs(frame.RightVector.Y) * size.X + math.abs(frame.UpVector.Y) * size.Y + math.abs(frame.LookVector.Y) * size.Z) / 2
			if part.Transparency >= 0.5 or top <= floor + ABOVE or ((at - pad) * Vector3.new(1, 0, 1)).Magnitude - size.Magnitude / 2 >= ROUND then
				continue
			end
			table.insert(found, part)
			local middle = size.X + size.Y + size.Z - math.max(size.X, size.Y, size.Z) - math.min(size.X, size.Y, size.Z)
			if middle <= THIN then
				table.insert(thin, part)
			end
		end
	end
	return found, thin
end

-- whether the line from `from` to `to` passes through the part's box, a little grown
local function crosses(part: BasePart, from: Vector3, to: Vector3, grown: number): boolean
	local line = to - from
	local along = math.clamp((part.Position - from):Dot(line) / math.max(line:Dot(line), 1e-6), 0, 1)
	if (from + line * along - part.Position).Magnitude > part.Size.Magnitude / 2 + grown * 2 then
		return false -- nowhere near: the cheap answer, for most parts
	end
	local a, b = part.CFrame:PointToObjectSpace(from), part.CFrame:PointToObjectSpace(to)
	local way, half = b - a, part.Size / 2 + Vector3.one * grown
	local enter, leave = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, step, reach = (a :: any)[axis], (way :: any)[axis], (half :: any)[axis]
		if math.abs(step) < 1e-6 then
			if math.abs(start) > reach then
				return false
			end
		else
			local one, two = (-reach - start) / step, (reach - start) / step
			enter, leave = math.max(enter, math.min(one, two)), math.min(leave, math.max(one, two))
			if enter > leave then
				return false
			end
		end
	end
	return true
end

-- what stands between the camera and the drops goes see-through for the length of the shot
local function clear(things: { BasePart }, pad: Vector3)
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, part in things do
		for _, to in { pad, pad + Vector3.new(0, 5, 0), pad + Vector3.new(6, 1, 0), pad - Vector3.new(6, -1, 0) } do
			if not clutter.has(part) and crosses(part, eye, to, 0.6) then
				clutter.hide(part)
			end
		end
	end
end

local ROOM = 1.5 -- studs kept between the camera and anything
-- places tried, best first: radians round from the player for each cut, then studs higher and share of the way out.
-- All stay on the player's side of the pad (Nate): the view never jumps round behind the toy.
local TURNS = { { 0.7, -0.55 }, { -0.7, 0.55 }, { 0.5, -0.8 }, { -0.5, 0.8 }, { 0.95, -0.4 }, { -0.95, 0.4 }, { 1.2, -0.95 }, { -1.2, 0.95 }, { 0.3, -1.2 }, { -0.3, 1.2 } }
local TRIES = { { 2, 1 }, { 5, 1 }, { 2, 0.8 }, { 5, 0.8 }, { 8, 0.6 } }

-- how much a place to look from is in the way: behind something is bad, inside something far worse
local function trouble(things: { BasePart }, pad: Vector3, scene: any, cut: CombatShot.Cut, number: number, limit: number): number
	local spread = math.clamp(math.max(scene.half.X, scene.half.Z), 4, 9)
	local bad = 0
	for _, t in if number == 1 then { 0, CombatShot.Cut * 0.9 } else { CombatShot.Cut, CombatShot.Plans.final.stay } do
		scene.t, scene.cuts = t, { cut, cut }
		local view = CombatShot.fit(CombatShot.Views.final(scene))
		local eye = pad + Vector3.new(math.sin(view.angle) * view.far, view.height, math.cos(view.angle) * view.far)
		for _, part in things do
			if crosses(part, eye, eye, ROOM) then
				bad += 20
				break
			end
		end
		for _, to in { view.look, Vector3.new(spread, 1, 0), Vector3.new(-spread, 1, 0), Vector3.new(0, 1, spread), Vector3.new(0, 1, -spread), Vector3.new(0, 1.5, 0) } do
			for _, part in things do
				if crosses(part, eye, pad + to, 0.3) then
					bad += 1
					break
				end
			end
		end
		if bad >= limit then
			break
		end
	end
	return bad
end

-- the two places with the clearest view of the burst and the drops
local function choose(things: { BasePart }, pad: Vector3, scene: CombatShot.Scene): { CombatShot.Cut }
	local cuts = {}
	for number = 1, 2 do
		local best: CombatShot.Cut, least = { turn = scene.side * TURNS[1][number], high = 0, reach = 1 }, math.huge
		for _, try in TRIES do
			for _, turns in TURNS do
				local cut = { turn = scene.side * turns[number], high = try[1], reach = try[2] }
				local bad = trouble(things, pad, scene, cut, number, least)
				if bad < least then
					best, least = cut, bad
				end
				if least == 0 then
					break
				end
			end
			if least == 0 then
				break
			end
		end
		cuts[number] = best
	end
	return cuts
end

local function finish()
	if running then
		running:Disconnect()
		running = nil
	end
	SlowMo.stop()
	clutter.restore()
	Particles.pace(1)
	close(0)
end

-- whether the toy of a "core" message gets the whole scene
function FinalSmash.worth(data: any): boolean
	if data.keeper then
		return false -- it rebuilds and is smashed over and over
	end
	local rarity = (Config.Rarity :: any)[data.rarity]
	return data.first == true or BIG[data.size] == true or rarity ~= nil and rarity.tier >= RARE
end

-- `data` is the "core" message. False when there is nothing to show.
function FinalSmash.play(data: any): boolean
	local position: Vector3 = data.position
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - position).Magnitude > NEAR or CombatCam.quiet() > OWN then
		return false
	end
	finish()
	local full = FinalSmash.worth(data)
	SlowMo.start(not full)
	if not full then
		PileGlow.blaze(FLASH, 0)
		running = RunService.RenderStepped:Connect(FrameCost.wrap("finalSmash", function()
			Particles.pace(SlowMo.rate())
			if SlowMo.rate() >= 1 then
				finish()
			end
		end))
		return true
	end
	PileGlow.blaze(SHINE)
	Fx.play("core", 0.45) -- a deep boom that goes with the slow motion
	local standing, thin = around(position, root.Position.Y - 3)
	local filmed = CombatCam.final(position, function(pad, scene)
		return choose(standing, pad, scene)
	end)
	if filmed then
		letterbox()
	end
	local things: { BasePart } = if filmed then thin else {}
	local looked = 0
	Popups.hush(CombatShot.Plans.final.stay) -- tickets wait: they would sit over the shot
	local began = os.clock()
	ends = began + CombatShot.Plans.final.stay
	running = RunService.RenderStepped:Connect(FrameCost.wrap("finalSmash", function()
		local now = os.clock()
		Particles.pace(SlowMo.rate())
		if filmed then
			if now - looked >= LOOK then
				looked = now
				clear(things, position)
			end
			local edge = math.min(1, (now - began) / SLIDE, math.max(0, ends - now) / SLIDE)
			-- they open early if the player walks off or the camera is taken away
			close(if CombatCam.playing() == "final" then edge else 0)
			filmed = not Anim.reduced()
		end
		if CombatCam.playing() ~= "final" then
			clutter.restore() -- the view is the player's own again
		end
		if now >= ends then
			finish()
		end
	end))
	return true
end

FinalSmash.stop = finish

return FinalSmash
