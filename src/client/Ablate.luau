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

local KINDS: { { any } } = {
	{ "surfaceGuis", off("SurfaceGui") },
	{ "billboards", off("BillboardGui") },
	{ "beams", off("Beam") },
	{ "particles", off("ParticleEmitter") },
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
		local found = {}
		for _, d in Workspace:GetDescendants() do
			if d:IsA("Humanoid") and d.Parent then
				table.insert(found, d.Parent)
			end
		end
		return hide(found)
	end },
	{ "decor", named("Decor") },
	{ "otherArcades", function()
		return hide(plots(false))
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

-- `info.only` names the kinds to run; all of them without it
function Ablate.run(info: any): string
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
