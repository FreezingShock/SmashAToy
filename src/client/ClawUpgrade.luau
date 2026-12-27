-- Shows a claw machine, or a Toy Drop or Toy Cannon (`machine = "drop"` or `"cannon"`), turning into its next stage or rarity, with the animation everything shares
-- (Shared/Morph, drawn by MorphShow). This gives it the machine's parts, and gives the owner a short
-- camera move for a new rarity, which a click ends early, and then the result card. A stage just rebuilds,
-- quickly and with no camera. The server has already done the upgrade.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClawMachines = require(Shared:WaitForChild("Models"):WaitForChild("ClawMachines"))
local CannonMachines = require(Shared:WaitForChild("Models"):WaitForChild("CannonMachines"))
local DropMachines = require(Shared:WaitForChild("Models"):WaitForChild("DropMachines"))
local Morph = require(Shared:WaitForChild("Morph"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local ClawGame = require(script.Parent.ClawGame)
local CombatCam = require(script.Parent.CombatCam)
local Controls = require(script.Parent.Controls)
local CannonGame = require(script.Parent.CannonGame)
local DropGame = require(script.Parent.DropGame)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Lens = require(script.Parent.Lens)
local Machine = require(script.Parent.Machine)
local MorphShow = require(script.Parent.MorphShow)
local Motion = require(script.Parent.Motion)
local Panorama = require(script.Parent.Panorama)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Prompts = require(script.Parent.Prompts)
local Spectate = require(script.Parent.Spectate)

local ClawUpgrade = {}

local FAR = 170 -- a morph further away than this is not drawn
local MOST_SHOWS = 3 -- drawn at once; further ones just change with sparks
local CAMERA_IN, CAMERA_OUT = 0.6, 0.5

local KINDS: { [string]: { name: string, find: (string?) -> Model?, models: any, owner: any } } = {
	claw = { name = "Claw machine", find = Machine.find, models = ClawMachines, owner = ClawGame },
	drop = { name = "Toy Drop", find = Machine.drop, models = DropMachines, owner = DropGame },
	cannon = { name = "Toy Cannon", find = Machine.cannon, models = CannonMachines, owner = CannonGame },
}

type Show = {
	data: any,
	show: MorphShow.Show,
	plan: any,
	started: number,
	origin: CFrame,
	listener: RBXScriptConnection,
	tell: boolean?,
}
type Watch = {
	show: Show,
	from: CFrame,
	fov: number,
	side: number,
	ending: number?,
	input: RBXScriptConnection,
	hint: Controls.Hint,
}

local shows: { [Instance]: Show } = {}
local watch: Watch? = nil
local setFrozen: (boolean) -> () = function() end

function ClawUpgrade.init(freeze: (boolean) -> ())
	setFrozen = freeze
end

-- true while the camera is on the machine
function ClawUpgrade.watching(): boolean
	return watch ~= nil
end

-- after a new rarity: what changed, in one card (UpgradeResult)
local function result(data: any)
	if Hud.free() and not Hud.isPanelOpen() then
		Hud.open("upgraded", { tab = data.machine or "claw", item = `{data.fromTier} {data.from.stage} {data.tier}` })
	end
end

-- camera ------------------------------------------------------------------------------------------

local function endWatch()
	local w = watch
	if not w then
		return
	end
	watch = nil
	w.hint.root:Destroy()
	w.input:Disconnect()
	w.lens.restore()
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = w.fov
	camera.CameraType = Enum.CameraType.Custom
	Prompts.setHidden("clawUpgrade", false)
	Hud.setBusy(false)
	setFrozen(false)
	if w.show.tell then
		result(w.show.data) -- the machine finished while the camera was still on it
	end
end

-- The arc starts well off to one side, which beside a machine near a corner is behind the wall. 1 is the
-- side Morph.view takes, -1 its mirror image for when something stands in the way there, 0 straight on.
local function clearSide(show: Show, machine: Instance): number
	local screen = Workspace.CurrentCamera.ViewportSize
	local eye, look = Morph.view(show.plan, show.data.grand, 0, screen.X / math.max(screen.Y, 1))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { machine }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	for _, folder in Workspace:GetChildren() do
		if folder.Name == "MachineMorph" then
			table.insert(skip, folder)
		end
	end
	params.FilterDescendantsInstances = skip
	local from = show.origin * look
	for _, side in { 1, -1 } do
		local to = show.origin * Vector3.new(eye.X * side, eye.Y, eye.Z)
		if not Workspace:Raycast(from, (to - from) * 1.05, params) then
			return side
		end
	end
	return 0
end

local function beginWatch(show: Show, machine: Instance)
	CombatCam.stop()
	local camera = Workspace.CurrentCamera
	setFrozen(true)
	Hud.setBusy(true)
	Prompts.setHidden("clawUpgrade", true)
	local page, compact = Hud.stage()
	local hint = Controls.hint(page, { compact = compact })
	hint.set({ { "action", "skip" } })
	watch = {
		hint = hint,
		show = show,
		from = camera.CFrame,
		fov = camera.FieldOfView,
		side = clearSide(show, machine),
		lens = Lens.new({ machine }),
		input = UserInputService.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			local w = watch
			local pressed = kind == Enum.UserInputType.MouseButton1
				or kind == Enum.UserInputType.Touch
				or input.KeyCode == Enum.KeyCode.Space
				or input.KeyCode == Enum.KeyCode.ButtonA
			if w and not w.ending and pressed and os.clock() - show.started > CAMERA_IN then
				w.ending = os.clock() -- the machine keeps building behind the player's own camera
			end
		end),
	}
	camera.CameraType = Enum.CameraType.Scriptable
end

local function stepWatch(now: number)
	local w = watch
	if not w then
		return
	end
	local show, camera = w.show, Workspace.CurrentCamera
	local t, total = now - show.started, show.plan.times.total
	local eye, look =
		Morph.view(show.plan, show.data.grand, t, camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1))
	local shot = CFrame.lookAt(show.origin * Vector3.new(eye.X * w.side, eye.Y, eye.Z), show.origin * look)
	local f = Motion.smooth(math.clamp(t / CAMERA_IN, 0, 1))
	if not w.ending and t >= total then
		w.ending = now
	end
	if w.ending then
		local back = (now - w.ending) / CAMERA_OUT
		if back >= 1 then
			endWatch()
			return
		end
		f *= 1 - Motion.smooth(back)
	end
	camera.CFrame = w.from:Lerp(shot, f)
	camera.FieldOfView = w.fov + (Morph.Fov - w.fov) * f
	-- on the way out from and back to the player's own view, the room is left as it is
	if f > 0.6 and not w.ending then
		w.lens.look(camera.CFrame)
	else
		w.lens.restore()
	end
end

-- the show ------------------------------------------------------------------------------------------

local function track(show: MorphShow.Show, origin: CFrame, object: Instance, fresh: boolean)
	local part: any = if object:IsA("BasePart") then object else object.Parent
	if (object:IsA("BasePart") or object:IsA("SurfaceGui") or object:IsA("Light")) and part:IsA("BasePart") then
		show.track(object, origin:PointToObjectSpace(part.Position).Y, fresh)
	end
end

function ClawUpgrade.start(data: any)
	local kind = KINDS[data.machine or "claw"]
	local machine = kind.find(data.room)
	local models, owner = kind.models, kind.owner
	local old = machine and shows[machine]
	if machine and old then
		old.show.destroy()
		old.listener:Disconnect()
		shows[machine] = nil
	end
	local origin: CFrame = data.origin
	if not data.mine and (origin.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude > FAR then
		return
	end
	local drawn = 0
	for _ in shows do
		drawn += 1
	end
	-- without the machine there is nothing to hide behind the cubes
	if not machine or (not data.mine and (Pace.light() or drawn >= MOST_SHOWS)) then
		Particles.play(
			"levelup",
			(origin * CFrame.new(0, 1, 5)).Position,
			{ rarity = data.to.rarity, tier = data.tier }
		)
		return
	end
	local mine, rarity = data.mine, data.to.rarity
	local show = MorphShow.new({ name = "MachineMorph", mover = Workspace, origin = origin })
	for _, object in machine:GetDescendants() do
		track(show, origin, object, false)
	end
	-- the new machine arrives before its cubes do
	local listener = machine.DescendantAdded:Connect(function(object)
		track(show, origin, object, true)
	end)
	local entry: Show =
		{ data = data, show = show, plan = nil, started = os.clock(), origin = origin, listener = listener }
	entry.plan = show.change({
		from = models.parts(data.from.rarity, data.from.stage),
		to = models.parts(rarity, data.to.stage),
		word = if data.newRarity then rarity else `Stage {data.to.stage}`,
		grand = data.grand,
		quick = not data.newRarity,
		glow = Color3.fromRGB(table.unpack(Rarity.Info[rarity].trim)),
		limit = MorphShow.budget(if mine then "machine" else "far"),
		sound = if mine then Fx.play else nil, -- other players only see the sparks
		sparks = function(name, at, scale)
			Particles.play(
				name,
				origin * at,
				{ rarity = if name == "chips" then data.from.rarity else rarity, tier = data.tier, scale = scale }
			)
		end,
		built = function()
			if mine then
				Hud.banner({
					kind = "upgraded",
					machine = `{data.machine or "claw"}_{string.lower(rarity)}_{data.to.stage}`,
					rarity = rarity,
					level = if data.newRarity then 3 else 2,
					text = if data.newRarity then `{string.upper(rarity)} TOYS!` else "RARER TOYS!",
					sub = `{kind.name} upgraded`,
				})
			end
		end,
		ended = function()
			shows[machine] = nil
			listener:Disconnect()
			if not mine then
				Spectate.morphing(data.room, data.machine or "claw", false)
			else
				owner.showToys(true)
				if data.newRarity then
					-- the screen is busy until the camera is back: then it is the camera that shows it
					local w = watch
					if w and w.show.data == data then
						w.show.tell = true
					else
						result(data)
					end
				end
			end
		end,
	})
	shows[machine] = entry
	if not mine then
		Spectate.morphing(data.room, data.machine or "claw", true)
	else
		owner.showToys(false)
		if data.newRarity and not Panorama.active() and not watch then
			beginWatch(entry, machine)
		end
	end
end

function ClawUpgrade.update()
	for _, entry in shows do
		entry.show.update()
		if not entry.show.playing() then
			entry.show.destroy()
		end
	end
	stepWatch(os.clock())
end

-- respawning gives the camera back at once
function ClawUpgrade.leave()
	endWatch()
end

return ClawUpgrade
