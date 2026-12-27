-- Records the fight camera in Studio, frame by frame, to find out why it shows what it shows: what
-- it wanted, what was on screen, where the player's body was, and who moved the camera last. Driven
-- by the "camtrace" command (client/DevClient). docs/guides/studio.md says how to run it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Attack = require(script.Parent.Attack)
local CombatCam = require(script.Parent.CombatCam)
local React = require(script.Parent.React)

local CamTrace = {}

local PRIORITY = Enum.RenderPriority
local MOST = 20000 -- lines kept
local SAME = 0.02 -- studs, and about as much of a turn: the camera was not moved

-- each line of the recording starts with one of these letters
CamTrace.Legend = table.concat({
	"F,frame,time,phase,writer,screen,camera,look,wanted,focus,own,torso,head,root,step,toyAt,toySize,fov,distHead",
	"E,frame,time,event,details",
	"writer: fight, roblox, or who changed it after the fight camera (late) or between frames (outside)",
	"screen: where the torso is, x and y from 0 to 1, then ok, edge, out or behind; then who hides it (- nobody)",
	"own is Roblox's own camera; positions are studs from the pad, turned the way the world is",
}, "\n")

local lines: { string } = {}
local running = false
local frame, began = 0, 0
local ending: CFrame? = nil -- the camera when the last frame was drawn
local start: CFrame? = nil
local outside = false
local counts: { [string]: number } = {}

local function add(line: string)
	if #lines < MOST then
		table.insert(lines, line)
	end
end

local function count(name: string)
	counts[name] = (counts[name] or 0) + 1
end

local function short(value: any): string
	if typeof(value) == "Vector3" then
		return string.format("%.1f %.1f %.1f", value.X, value.Y, value.Z)
	elseif type(value) == "number" then
		return string.format("%.2f", value)
	end
	return tostring(value)
end

local function event(name: string, details: { [string]: any }?)
	local words = {}
	for key, value in details or {} do
		table.insert(words, `{key}={short(value)}`)
	end
	table.sort(words)
	count(`event {name}`)
	add(`E,{frame},{short(os.clock() - began)},{name},{table.concat(words, "; ")}`)
end

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < SAME and (a.LookVector - b.LookVector).Magnitude < SAME
end

local function first()
	local camera = Workspace.CurrentCamera
	frame += 1
	start = camera.CFrame
	outside = ending ~= nil and not same(ending :: CFrame, camera.CFrame)
end

local function last()
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	ending = camera.CFrame
	if not character or not root then
		return
	end
	torso, head = torso or root, head or root
	local toy = React.toy()
	local floor = toy and toy:GetAttribute("Floor")
	local pad = if floor then floor.Position else Vector3.zero
	local seen = CombatCam.look()
	local writer = if seen.shown and same(seen.shown, camera.CFrame) then "fight" elseif seen.shown then "late" else "roblox"
	if outside then
		writer ..= "+outside"
	end
	local at = camera:WorldToViewportPoint(torso.Position)
	local size = camera.ViewportSize
	local x, y = at.X / size.X, at.Y / size.Y
	local place = if at.Z <= 0 then "behind"
		elseif x < 0 or x > 1 or y < 0 or y > 1 then "out"
		elseif x < 0.12 or x > 0.88 or y < 0.18 or y > 0.8 then "edge"
		else "ok"
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(camera.CFrame.Position, torso.Position - camera.CFrame.Position, params)
	local hides = if hit then (if toy and hit.Instance:IsDescendantOf(toy) then "toy" else hit.Instance.Name) else "-"
	local box, span = Vector3.zero, Vector3.zero
	if toy then
		local middle, whole = (toy :: Model):GetBoundingBox()
		box, span = middle.Position - pad, whole
	end
	count(`{seen.phase} {place}`)
	count(`writer {writer}`)
	local step = Attack.from(character)
	add(table.concat({
		"F", tostring(frame), short(os.clock() - began), seen.phase, writer, string.format("%.2f %.2f %s %s", x, y, place, hides),
		short(camera.CFrame.Position - pad), short(camera.CFrame.LookVector),
		if seen.wanted then short(seen.wanted) else "-", if seen.focus then short(seen.focus) else "-",
		if seen.own then `{short(seen.own.Position - pad)} > {short(seen.own.LookVector)}` else "-",
		short(torso.Position - pad), short(head.Position - pad), short(root.Position - pad), if step then short(step - pad) else "-",
		short(box), short(span), short(camera.FieldOfView), short((camera.CFrame.Position - head.Position).Magnitude),
	}, ","))
end

function CamTrace.start(): string
	assert(RunService:IsStudio(), "CamTrace is for Studio only")
	CamTrace.stop()
	table.clear(lines)
	table.clear(counts)
	frame, began, ending, running = 0, os.clock(), nil, true
	CombatCam.trace = event
	RunService:BindToRenderStep("CamTraceFirst", PRIORITY.First.Value - 1, first)
	RunService:BindToRenderStep("CamTraceLast", PRIORITY.Last.Value + 1, last)
	event("start", { mouse = UserInputService.MouseBehavior.Name, camera = Workspace.CurrentCamera.CameraType.Name })
	return "recording"
end

-- ends the recording: how many lines there are, and how often each thing happened
function CamTrace.stop(): string
	if running then
		running = false
		CombatCam.trace = nil
		RunService:UnbindFromRenderStep("CamTraceFirst")
		RunService:UnbindFromRenderStep("CamTraceLast")
	end
	local words = {}
	for name, n in counts do
		table.insert(words, `{name}: {n}`)
	end
	table.sort(words)
	return `{#lines} lines\n{table.concat(words, "\n")}`
end

-- some lines of it, from number `from`
function CamTrace.read(from: number, n: number): string
	return table.concat(lines, "\n", math.max(1, from), math.min(#lines, from + n - 1))
end

return CamTrace
