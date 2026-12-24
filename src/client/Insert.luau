-- The moment between paying and playing: the ticket, coin, capsule or fuse leaves its stand, goes into the
-- opening on the machine (Shared/Models/Intake), the machine lights up, and the camera is already on its way
-- into the game. The claw, Toy Drop and the Toy Cannon run it as the first phase of their game, with their
-- own camera, so it is one move. Under a second, and a press skips it.
--
-- It only shows. Toy Drop and the Cannon have taken the payment by now; the claw takes it at the grab, once
-- the odds are on screen. The server gives the game's clock the time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DevFlags = require(Shared:WaitForChild("DevFlags"))
local Intake = require(Shared:WaitForChild("Models"):WaitForChild("Intake"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local PlayStage = require(script.Parent.PlayStage)
local PlayStand = require(script.Parent.PlayStand)

local Insert = {}

local T = Config.Insert
local GOLD, EDGE = Color3.fromRGB(255, 214, 74), Color3.fromRGB(214, 150, 30)
local ARC, WINDUP = 0.9, 0.22 -- studs: up on the way over, and back before the push
local INTAKE = T.Fly + T.Line -- when the push begins

local function block(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Color, part.Material = name, size, color, material
	part.Shape = shape or Enum.PartType.Block
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Parent = parent
	return part
end

-- a coin on its edge, as it goes into the slot
local function coin(cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Coin"
	for _, disc in { { 0.13, 0.94, EDGE }, { 0.15, 0.76, GOLD } } :: { { any } } do
		block(model, "Disc", Vector3.new(disc[1], disc[2], disc[2]), disc[3], Enum.Material.Metal, Enum.PartType.Cylinder).CFrame = cf
	end
	return model
end

-- the model as pieces around `middle`, so it can shrink on the way
local function pieces(model: Model, middle: CFrame): { any }
	local out = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(out, { part = part, offset = middle:ToObjectSpace(part.CFrame), size = part.Size })
		end
	end
	return out
end

local function place(run: any, at: CFrame, scale: number)
	for _, piece in run.pieces do
		piece.part.Size = piece.size * scale
		piece.part.CFrame = at * CFrame.new(piece.offset.Position * scale) * piece.offset.Rotation
	end
end

-- A light runs along the machine's front edge, outward from the opening. It outlives the insert, so the
-- game opens on a machine that is still lit.
local function glow(g: any, way: Intake.Way)
	local bar = block(Workspace, "IntakeGlow", Vector3.one * 0.1, GOLD, Enum.Material.Neon)
	local edge = way.edge
	task.spawn(function()
		Motion.over(T.Glow, function(t)
			local out = if Anim.reduced() then 1 else Motion.out(math.min(1, t * 2.5))
			local left, right = Motion.lerp(edge.x, -edge.wide / 2, out), Motion.lerp(edge.x, edge.wide / 2, out)
			bar.Size = Vector3.new(math.max(0.1, right - left), 0.34, 0.12)
			bar.CFrame = g.origin * CFrame.new((left + right) / 2, edge.y, edge.z)
			bar.Transparency = math.clamp(t * 2 - 1, 0, 1)
		end)
		bar:Destroy()
	end)
end

local function clear(run: any)
	if run.trail then
		run.trail:stop()
		run.trail = nil
	end
	if run.id then
		PlayStand.back(run.id)
		run.id = nil
	end
end

-- it is in: the clunk, the sparks and the light
local function taken(g: any, run: any)
	run.inside = true
	Fx.play("coin_total", 1.6)
	Particles.play("brace", g.origin * run.way.mouth, { color = GOLD, scale = 0.5 })
	g.shake = 0.25
	glow(g, run.way)
end

local function finish(g: any)
	local run = g.insert
	g.insert = nil
	if not run.inside then
		taken(g, run)
	end
	clear(run)
	if run.model and run.way.keep then
		place(run, g.origin * (run.way.at + run.way.push), run.way.size)
	elseif run.model then
		run.model:Destroy()
		run.model = nil
	end
	run.done(run.model)
end

-- `kind` is a key of Intake.Ways. `done` starts the game, once; it gets the model of a thing that stays in
-- its opening, for the game to destroy.
function Insert.start(g: any, kind: string, done: (Model?) -> ())
	local way = Intake.Ways[kind]
	local run: any = { way = way, began = os.clock(), done = done, inside = false }
	g.insert = run
	if way.stand then
		run.model, run.from = PlayStand.take(way.stand)
		run.id = if run.model then way.stand else nil
	else
		run.from = PlayStand.at(way.from)
		run.model = if run.from then coin(run.from) else nil
	end
	if run.model then
		run.model.Name = "Inserting"
		run.model.Parent = Workspace
		run.pieces = pieces(run.model, run.from)
	end
	if not run.model or Anim.reduced() or DevFlags.skip("cutscenes") then
		finish(g) -- straight into the game
		return
	end
	run.trail = Particles.attach("carry", run.pieces[1].part, { color = GOLD, scale = 0.4 })
	Fx.play("arrow_fly", 1.3)
	PlayStage.view(g, way.eye, way.look, way.fov, 10)
end

function Insert.step(g: any)
	local run = g.insert
	local t = os.clock() - run.began
	local way = run.way
	local before = g.origin * way.at
	if t < T.Fly then
		local s = Motion.smooth(t / T.Fly)
		local at = run.from:Lerp(before, s)
		place(run, CFrame.new(0, math.sin(s * math.pi) * ARC, 0) * at * CFrame.Angles(s * math.pi * 2, 0, 0), Motion.lerp(1, way.size, s))
	elseif t < INTAKE + T.Push then
		if not run.lined then
			run.lined = true
			Fx.play("claw_touch", 1.4)
		end
		local back = math.sin(math.clamp((t - T.Fly) / T.Line, 0, 1) * math.pi) * WINDUP
		local f = Motion.into(math.clamp((t - INTAKE) / T.Push, 0, 1))
		place(run, g.origin * (way.at + way.push * f - way.push.Unit * back), way.size)
	elseif not run.inside then
		place(run, g.origin * (way.at + way.push), way.size)
		taken(g, run)
	end
	if t >= T.Time then
		finish(g)
	end
end

-- a press, or the server moving on by itself: the game starts now
function Insert.skip(g: any)
	if g.insert and os.clock() - g.insert.began >= T.Skip then
		finish(g)
	end
end

function Insert.now(g: any)
	if g.insert then
		finish(g)
	end
end

-- the game is called off
function Insert.stop(g: any)
	local run = g.insert
	if run then
		g.insert = nil
		clear(run)
		if run.model then
			run.model:Destroy()
		end
	end
end

return Insert
