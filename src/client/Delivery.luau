-- A won toy's trip from the reveal to its place: a claw of the ceiling line lifts it off the table and
-- up the shaft, the shaft's wall passes down the screen, and behind it the toy comes up its machine's
-- chute onto the rail, with the camera going along, or a claw lowers it onto the empty pad. A press
-- skips it (each machine's game calls `stop`).
--
-- The whole show is for special wins (shared/Delivery); the rest get the wall and the toy's arrival.
-- Every game that gives a toy calls `hold` when it opens and `stop` however it ends.
-- What the toy does in the room is client/BeltQueue's; it is told when through `hold`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Chute = require(Shared:WaitForChild("Chute"))
local Plan = require(Shared:WaitForChild("Delivery"))

local Anim = require(script.Parent.Anim)
local BeltQueue = require(script.Parent.BeltQueue)
local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Lens = require(script.Parent.Lens)
local Motion = require(script.Parent.Motion)
local Reveal = require(script.Parent.Reveal)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Delivery = {}

local STRIPES = 6

local send: (string, any?) -> () = function() end

local wall: Frame? = nil
-- nil while still in the prize chamber; with a `chute`, the camera follows the trip up it
local lens = Lens.new({})
local shot: { eye: Vector3, look: Vector3, fov: number, frame: CFrame, chute: Chute.Chute? }? = nil

-- A press belongs to the game if it began before the game ended. The weapon is back in the hand while
-- that finger is still down, and the won toy is right under it: see `spent`.
local watching = false -- from `hold` to `stop`
local AFTER = 0.3 -- seconds after the game, or after the finger is lifted, before a press may swing
local overAt = -math.huge
local pressed: { [any]: boolean } = {} -- the game's presses that are still down

local function pressOf(input: InputObject): any
	local kind = input.UserInputType
	return if kind == Enum.UserInputType.Touch
		then input
		elseif kind == Enum.UserInputType.MouseButton1 then kind
		else nil
end

local function watchPresses()
	UserInputService.InputBegan:Connect(function(input)
		local press = pressOf(input)
		if not press then
			return
		end
		-- the press that ends the game may be heard here just after it did
		if watching or os.clock() - overAt < 0.05 then
			pressed[press] = true
		else
			table.clear(pressed) -- a new one: whatever was still held has been let go unheard
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local press = pressOf(input)
		if press and pressed[press] then
			pressed[press] = nil
			overAt = os.clock()
		end
	end)
end

-- whether a press now still belongs to a game that gives a toy, so it must not swing a weapon
function Delivery.spent(): boolean
	return watching or os.clock() - overAt < AFTER or next(pressed) ~= nil
end

function Delivery.init(sender: (string, any?) -> ())
	send = sender
	watchPresses()
end

-- the player's toy stays out of sight in the room until the reveal is over
function Delivery.hold()
	watching = true
	BeltQueue.hold(true)
end

-- the wall of the shaft: 0 above the screen, 1 covering it, 2 gone below
local function pass(f: number)
	local page = ClawHud.page()
	if not page then
		return
	end
	if not wall then
		local frame = Ui.make(
			"Frame",
			{
				Name = "ShaftWall",
				Size = UDim2.fromScale(Ui.Cover, Plan.WallHigh),
				BackgroundColor3 = C.well,
				BorderSizePixel = 0,
				ZIndex = 50,
				Parent = page,
			}
		)
		for i = 0, STRIPES - 1 do
			-- a rung with its glow, as in the shaft
			Ui.make(
				"Frame",
				{
					Name = "Rung",
					Position = UDim2.fromScale(0, (i + 0.1) / STRIPES),
					Size = UDim2.fromScale(1, 0.016),
					BackgroundColor3 = if i % 2 == 0 then C.gold else C.blue,
					BorderSizePixel = 0,
					ZIndex = 51,
					Parent = frame,
				}
			)
			Ui.make(
				"Frame",
				{
					Name = "Shade",
					Position = UDim2.fromScale(0, (i + 0.1) / STRIPES + 0.016),
					Size = UDim2.fromScale(1, 0.04),
					BackgroundColor3 = C.edge,
					BorderSizePixel = 0,
					ZIndex = 51,
					Parent = frame,
				}
			)
		end
		wall = frame
	end
	(wall :: Frame).Position = UDim2.fromScale(-Ui.Over, Plan.wall(f))
end

-- less motion: a plain fade to dark and back in place of the moving wall
local function fade(f: number)
	ClawHud.cover(C.well, 1 - math.abs(f - 1))
end

local function roomFrame(): CFrame?
	local player = game:GetService("Players").LocalPlayer
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		if plot:GetAttribute("Owner") == player.UserId then
			local line = plot:FindFirstChild("Conveyor")
			return line and line:GetAttribute("Frame") :: CFrame?
		end
	end
	return nil
end

-- the middle of this player's smash pad, on the floor
function Delivery.pad(): Vector3?
	local frame = roomFrame()
	return frame and frame.Position
end

-- where someone stands `back` studs from the pad's middle, on the Arcade's door side, facing it
function Delivery.standing(back: number): CFrame?
	local frame = roomFrame()
	if not frame then
		return nil
	end
	local up = Vector3.new(0, 3.5, 0) -- a root's height, as World stands a new player
	return CFrame.lookAt(frame:PointToWorldSpace(Vector3.new(0, 0, back) + up), frame:PointToWorldSpace(up))
end

-- `leaving` is called behind the wall, when the prize chamber is out of sight; `home` is where the
-- camera was before the game. Yields until the toy is in its place. True if the camera is left facing
-- the pad.
function Delivery.run(result: any, leaving: () -> (), home: CFrame, first: boolean?): boolean
	local gentle = Anim.reduced()
	local full = Reveal.on() and Plan.full(result.tier, result.won) and not gentle
	local cover = if gentle then fade else pass
	shot = nil
	ClawHud.tip("")
	if not gentle then
		Fx.play("shaft_ride")
	end
	if full then
		Reveal.lift(cover)
	else
		Motion.over(Plan.Cover, cover)
	end
	cover(1)
	local place, tall, claw, chute = BeltQueue.held()
	local frame = roomFrame()
	Reveal.close()
	leaving()
	if not place or not frame then
		-- nothing to see in the room: straight back to the machine
		Workspace.CurrentCamera.CFrame = home
		shot = nil
		BeltQueue.hold(false)
		Motion.over(Plan.Clear, function(t)
			cover(1 + t)
		end)
		return false
	end
	if place == "line" and chute then
		shot = { eye = Vector3.zero, look = Vector3.zero, fov = Plan.LineFov, frame = frame, chute = chute }
	else
		local view = Plan.view(place, tall, claw)
		shot = { eye = view.eye, look = view.look, fov = view.fov, frame = frame }
	end
	local speed = if full then 1 else Plan.Repeat
	BeltQueue.hold(false, if full then "carried" else nil, speed)
	if gentle and place == "line" then
		BeltQueue.skip() -- less motion: it is simply there on the rail
	end
	Delivery.update()
	local began = os.clock()
	Motion.over(Plan.Clear, function(t)
		cover(1 + t)
	end)
	if not gentle and not first then
		ClawHud.tip({ { "action", "to skip" } })
	end
	local watch = if gentle and place == "line" then 0.8 else Plan.watch(place, full)
	Motion.over(math.max(0, watch - (os.clock() - began)), function() end)
	if place == "line" or gentle then
		-- back to the machine, ready for another play, through the dark
		Motion.over(Plan.Dim, function(t)
			ClawHud.cover(C.well, t)
		end)
		Workspace.CurrentCamera.CFrame = if place == "line" then home else Workspace.CurrentCamera.CFrame
		shot = nil
	end
	-- on the pad: Roblox's camera goes on looking the way this one does, so the player faces the toy
	return place ~= "line" and not gentle
end

function Delivery.inRoom(): boolean
	return shot ~= nil
end

function Delivery.update()
	if shot then
		if shot.chute then
			shot.eye, shot.look = Chute.camera(shot.chute, if Anim.reduced() then Chute.Held else BeltQueue.tripTime())
		end
		local camera = Workspace.CurrentCamera
		camera.CFrame = CFrame.lookAt(shot.frame * shot.eye, shot.frame * shot.look)
		camera.FieldOfView = shot.fov
		lens.look(camera.CFrame)
	end
end

-- over, or called off half way: the toy goes on to its place by itself
function Delivery.stop()
	watching, overAt = false, os.clock()
	send("seen") -- the server lets the toy be hit from now on, and the arm take it from the line
	BeltQueue.skip() -- still in its chute: straight to its place
	BeltQueue.hold(false)
	shot, wall = nil, nil
	lens.restore()
end

return Delivery
