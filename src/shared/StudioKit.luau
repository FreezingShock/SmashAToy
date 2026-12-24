-- One entry point for testing from Studio's Luau (execute_luau or the command bar). Batch everything
-- into one call, because each call asks for permission. docs/guides/studio.md has the recipes.
--   local Kit = require(game.ReplicatedStorage.Shared.StudioKit)
-- Edit, before Play:    Kit.arm({ save = "kit1", skip = "menu cutscenes", preset = "mid" })
--   add passes = false to play as someone who owns no pass, and to test buying one
--   add plus = true to see the shop as a Roblox Plus member, with made-up prices 10% down
-- Edit, right after:    Kit.disarm()   -- the running session keeps its save and switches
-- Edit, any time:       Kit.render({ kind = "toy", id = "..." })   Kit.render() takes it away
-- Play, either side:    return Kit.run({ { "state" }, { "toy", { trait = "galaxy" } }, { "perf" } })
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local StudioKit = {}

local function studioOnly()
	assert(RunService:IsStudio(), "StudioKit is for Studio only")
end

function StudioKit.arm(options: { save: string?, skip: string?, preset: string?, passes: boolean?, plus: boolean?, live: boolean? }?): string
	studioOnly()
	local o = options or {}
	local save = o.save or "kit"
	local switches = o.skip or "menu cutscenes"
	if o.preset then
		switches ..= ` preset={o.preset}`
	end
	ServerStorage:SetAttribute("TestSave", save)
	ServerStorage:SetAttribute("Dev", switches)
	ServerStorage:SetAttribute("NoPasses", if o.passes == false then true else nil)
	ServerStorage:SetAttribute("LiveShop", if o.live then true else nil)
	ReplicatedStorage:SetAttribute("PlusTest", if o.plus then true else nil)
	return `armed: test save "{save}", {switches}. Press Play, then call disarm in Edit.`
end

function StudioKit.disarm(): string
	studioOnly()
	ServerStorage:SetAttribute("TestSave", nil)
	ServerStorage:SetAttribute("Dev", nil)
	ServerStorage:SetAttribute("NoPasses", nil)
	ServerStorage:SetAttribute("LiveShop", nil)
	ReplicatedStorage:SetAttribute("PlusTest", nil)
	return "disarmed: the next Play uses the Studio save"
end

-- Studio's phone preview: a device id such as "iphone_14" (the default), or false to go back. The
-- game's own scripts cannot reach this service (GetService gives them nil), so it runs here, in the
-- caller's script, and not through a bridge.
function StudioKit.phone(device: (string | boolean)?): string
	studioOnly()
	local ok, problem = pcall(function()
		local simulator = game:GetService("StudioDeviceSimulatorService") :: any
		assert(simulator, "this context cannot reach StudioDeviceSimulatorService")
		if device == false then
			simulator:StopSimulationAsync()
		else
			simulator:SetDeviceAsync(if type(device) == "string" then device else "iphone_14")
		end
	end)
	if not ok then
		return `ERROR: {problem}`
	end
	task.wait(2) -- the screen takes a moment to lay itself out again
	return if device == false then "desktop" else "phone"
end

-- Runs commands on the side this is called from, in order, and returns one report. A step is
-- { "name", argument }, or { "wait", seconds }. "help" lists the commands of this side.
function StudioKit.run(steps: { { any } }): string
	studioOnly()
	local server = RunService:IsServer()
	local folder: Instance = if server then ServerStorage else ReplicatedStorage
	local name = if server then "DevBridge" else "DevClientBridge"
	local bridge = folder:FindFirstChild(name) :: BindableFunction?
	assert(bridge, "no game is running here: press Play, and call this on the Server or the Client")
	local lines = {}
	for _, step in steps do
		if step[1] == "wait" then
			task.wait(math.min(step[2], 60)) -- a long script dies when Play stops and loses its report
		else
			local result: any = if step[1] == "phone" then StudioKit.phone(step[2]) else bridge:Invoke(step[1], step[2])
			if type(result) == "table" then
				local ok, text = pcall(function()
					return HttpService:JSONEncode(result)
				end)
				result = if ok then text else result
			end
			local line = `{step[1]}: {tostring(result)}`
			print(`[Kit] {line}`) -- at once, so it is in Output even if this script is cut off
			table.insert(lines, line)
		end
	end
	return table.concat(lines, "\n")
end

-- Edit mode: one model on its own, framed by the camera, for screen_capture. `kind` is "toy",
-- "tool" or "model" (a machine or prop). `turn` spins the view, in degrees.
function StudioKit.render(what: { kind: string, id: string, trait: string?, size: string?, turn: number? }?): string
	studioOnly()
	local Lineup = require(game:GetService("ServerScriptService").Game.Lineup) :: any
	if not what then
		Lineup.clear()
		return "cleared"
	end
	local size, middle = Lineup.one(what.kind, what.id, what)
	local camera = workspace.CurrentCamera
	local turn = math.rad(what.turn or 30)
	local distance = math.max(size.X, size.Y, size.Z) * 1.4 + 4
	local from = middle + Vector3.new(math.sin(turn) * distance, distance * 0.4, math.cos(turn) * distance)
	camera.CFrame = CFrame.lookAt(from, middle)
	camera.Focus = CFrame.new(middle)
	return `{what.kind} {what.id}: {math.floor(size.X * 10) / 10} x {math.floor(size.Y * 10) / 10} x {math.floor(size.Z * 10) / 10} studs`
end

return StudioKit
