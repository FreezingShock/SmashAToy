-- What each kind of thing in the world costs to draw, measured by switching it off on this screen
-- only, one kind at a time, from wherever the camera stands. Studio only: DevClient's `ablate`.
-- Every kind is put back as it was. "all" is the untouched scene, taken first and last in each round.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local Ablate = {}

-- sets `key` on every instance `pick` answers for, and returns what puts them back
local function set(root: Instance, key: string, value: any, pick: (Instance) -> boolean): () -> ()
	local was: { [Instance]: any } = {}
	for _, object in root:GetDescendants() do
		if pick(object) then
			was[object] = (object :: any)[key]
			;(object :: any)[key] = value
		end
	end
	return function()
		for object, old in was do
			(object :: any)[key] = old
		end
	end
end

local function hide(roots: { Instance }): () -> ()
	local undo = {}
	for _, root in roots do
		table.insert(undo, set(root, "LocalTransparencyModifier", 1, function(d)
			return d:IsA("BasePart")
		end))
		table.insert(undo, set(root, "Enabled", false, function(d)
			return d:IsA("SurfaceGui") or d:IsA("BillboardGui") or d:IsA("Beam") or d:IsA("Light")
		end))
	end
	return function()
		for _, back in undo do
			back()
		end
	end
end

local function off(class: string): () -> () -> ()
	return function()
		return set(Workspace, "Enabled", false, function(d)
			return d:IsA(class)
		end)
	end
end

local function plots(mine: boolean): { Instance }
	local found = {}
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		local own = plot:GetAttribute("Owner")
		if plot.Name:match("^Plot") or own ~= nil then
			if (own == Players.LocalPlayer.UserId) == mine then
				table.insert(found, plot)
			end
		end
	end
	return found
end

local function named(name: string): () -> () -> ()
	return function()
		local found = {}
		for _, d in Workspace:GetDescendants() do
			if d.Name == name and (d:IsA("Folder") or d:IsA("Model")) then
				table.insert(found, d)
			end
		end
		return hide(found)
	end
end

local FAR, SMALL = 150, 2.5 -- studs, for the two candidate fixes that need a line drawn

local FACES: { [string]: Vector3 } = {
	Front = Vector3.new(0, 0, -1), Back = Vector3.new(0, 0, 1), Top = Vector3.new(0, 1, 0),
	Bottom = Vector3.new(0, -1, 0), Left = Vector3.new(-1, 0, 0), Right = Vector3.new(1, 0, 0),
}

local function rigs(): { Instance }
	local found = {}
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Humanoid") and d.Parent and d.Parent ~= Players.LocalPlayer.Character then
			table.insert(found, d.Parent)
		end
	end
	return found
end

-- the screens a candidate fix would leave out, judged from where the camera stands now
local function guis(pick: (part: BasePart, gui: SurfaceGui, eye: Vector3) -> boolean): () -> () -> ()
	return function()
		local eye = Workspace.CurrentCamera.CFrame.Position
		return set(Workspace, "Enabled", false, function(d)
			local part = d:IsA("SurfaceGui") and (d.Adornee or d.Parent)
			return not not (part and part:IsA("BasePart") and pick(part, d :: SurfaceGui, eye))
		end)
	end
end

local KINDS: { { any } } = {
	{ "surfaceGuis", off("SurfaceGui") },
	{ "billboards", off("BillboardGui") },
	{ "beams", off("Beam") },
	{ "particles", off("ParticleEmitter") },
	-- pieces on the floor, and their light (which holds the other outlines too)
	{ "loosePieces", named("LooseVoxels") },
	{ "looseGlow", named("VoxelGlow") },
	{ "lights", off("Light") },
	{ "lampShadows", function()
		return set(Workspace, "Shadows", false, function(d)
			return d:IsA("Light")
		end)
	end },
	{ "sunShadows", function()
		local was = Lighting.GlobalShadows
		Lighting.GlobalShadows = false
		return function()
			Lighting.GlobalShadows = was
		end
	end },
	{ "postEffects", function()
		return set(Lighting, "Enabled", false, function(d)
			return d:IsA("PostEffect")
		end)
	end },
	{ "seeThrough", function()
		return set(Workspace, "LocalTransparencyModifier", 1, function(d)
			return d:IsA("BasePart") and d.Transparency > 0 and d.Transparency < 1
		end)
	end },
	{ "neon", function()
		return set(Workspace, "Material", Enum.Material.SmoothPlastic, function(d)
			return d:IsA("BasePart") and d.Material == Enum.Material.Neon
		end)
	end },
	{ "rigs", function()
		return hide(rigs())
	end },
	{ "decor", named("Decor") },
	{ "otherArcades", function()
		return hide(plots(false))
	end },
	-- candidate fixes: each is what one change would do, so it is measured before it is made
	{ "farGuis", guis(function(part, _, eye)
		return (part.Position - eye).Magnitude > FAR
	end) },
	{ "awayGuis", guis(function(part, gui, eye)
		local way = FACES[gui.Face.Name]
		local normal = part.CFrame:VectorToWorldSpace(way)
		local face = part.Position + normal * math.abs(way:Dot(part.Size)) / 2
		return normal:Dot(eye - face) < 0
	end) },
	{ "smallShadows", function()
		return set(Workspace, "CastShadow", false, function(d)
			return d:IsA("BasePart") and math.max(d.Size.X, d.Size.Y, d.Size.Z) < SMALL
		end)
	end },
	{ "rigShadows", function()
		local undo = {}
		for _, rig in rigs() do
			table.insert(undo, set(rig, "CastShadow", false, function(d)
				return d:IsA("BasePart")
			end))
		end
		return function()
			for _, back in undo do
				back()
			end
		end
	end },
	{ "rigStates", function()
		local was = {}
		for _, rig in rigs() do
			local humanoid = rig:FindFirstChildOfClass("Humanoid")
			if humanoid then
				was[humanoid] = humanoid.EvaluateStateMachine
				humanoid.EvaluateStateMachine = false
			end
		end
		return function()
			for humanoid, old in was do
				humanoid.EvaluateStateMachine = old
			end
		end
	end },
	{ "everything", function()
		return hide({ Workspace })
	end },
}

local function measure(seconds: number): { [string]: number }
	local frames, total, worst = 0, 0, 0
	local cpu, gpu = 0, 0
	repeat
		local step = RunService.RenderStepped:Wait()
		frames, total, worst = frames + 1, total + step, math.max(worst, step)
		pcall(function()
			cpu += (Stats :: any).RenderCPUFrameTime
			gpu += (Stats :: any).RenderGPUFrameTime
		end)
	until total >= seconds
	local out = { ms = total * 1000 / frames, worst = worst * 1000, cpu = cpu / frames, gpu = gpu / frames, draws = 0, tris = 0 }
	pcall(function()
		out.draws = (Stats :: any).SceneDrawcallCount or 0
		out.tris = (Stats :: any).SceneTriangleCount or 0
	end)
	return out
end

local function line(round: number, name: string, m: { [string]: number }): string
	return string.format("%d %-13s %6.2f ms (worst %4.0f) cpu %5.2f gpu %5.2f draws %4d tris %7d",
		round, name, m.ms, m.worst, m.cpu, m.gpu, m.draws, m.tris)
end

-- what this screen has been sent, so that two runs can be told to be of the same scene
local function census(): string
	local parts, guis, lights = 0, 0, 0
	for _, d in Workspace:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("SurfaceGui") then
			guis += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	local at = Workspace.CurrentCamera.CFrame
	return `scene: {parts} parts, {guis} surface guis, {lights} lights, streaming {Workspace.StreamingEnabled}, `
		.. `camera {at.Position} looking {at.LookVector}, screen {Workspace.CurrentCamera.ViewportSize}`
end

-- `info.only` names the kinds to run; all of them without it. `info.hold` names one kind to leave
-- switched off for `info.seconds`, long enough to take a picture of what it looks like.
function Ablate.run(info: any): string
	if info and info.hold then
		for _, kind in KINDS do
			if kind[1] == info.hold then
				local back = kind[2]()
				task.wait(info.seconds or 20)
				back()
				return `held {info.hold}, now put back`
			end
		end
		return `no kind "{info.hold}"`
	end
	local seconds = info and info.seconds or 3
	local out = { census() }
	local function say(text: string)
		table.insert(out, text)
		print(`[Ablate] {text}`)
	end
	say(out[1])
	table.remove(out, 1)
	for round = 1, info and info.rounds or 2 do
		task.wait(1)
		say(line(round, "all", measure(seconds)))
		for _, kind in KINDS do
			local name, switch = kind[1], kind[2]
			if info and info.only and not table.find(info.only, name) then
				continue
			end
			local back = switch()
			task.wait(1) -- the renderer takes a moment to rebuild
			local ok, result = pcall(measure, seconds)
			back()
			say(if ok then line(round, "no " .. name, result) else `{round} {name}: {result}`)
			task.wait(0.5)
		end
		task.wait(1)
		say(line(round, "all", measure(seconds)))
	end
	return table.concat(out, "\n")
end

return Ablate
