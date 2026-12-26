--!strict
-- The first time past the title: a new player's toy drops onto the pad with a thud, and on a phone
-- the view is raised so that all of it shows under the health bar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent
local Fx = require(Client.Fx)
local Hud = require(Client.Hud)
local Panorama = require(Client.Panorama)
local React = require(Client.React)
local TapHand = require(Client.TapHand)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Goals = require(Shared:WaitForChild("Goals"))

local FirstView = {}

local MOST = 9 -- studs, the furthest the view is raised
local GAP = 8 -- pixels kept between the health bar and the toy
local AWAY = 30 -- studs from the toy at which the view goes back to normal

local done = false

-- How far up the camera must move, without turning, for `point` to be drawn no higher than
-- `bottom` pixels from the top of a screen `height` pixels tall.
function FirstView.lift(camera: CFrame, fov: number, height: number, bottom: number, point: Vector3): number
	local slope = (height / 2 - bottom) / (height / 2) * math.tan(math.rad(fov) / 2)
	local p = camera:PointToObjectSpace(point)
	local up = camera:VectorToObjectSpace(Vector3.yAxis)
	local per = up.Y + slope * up.Z
	if per <= 0 then
		return 0
	end
	return math.clamp((p.Y + slope * p.Z) / per, 0, MOST)
end

-- the top corners of what can be seen of the toy
local function corners(toy: Instance): { Vector3 }
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in toy:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Bubble" and part.Transparency < 1 then
			low, high = low:Min(part.Position - part.Size / 2), high:Max(part.Position + part.Size / 2)
		end
	end
	local out = {}
	if high.Y > -math.huge then
		for _, x in { low.X, high.X } do
			for _, z in { low.Z, high.Z } do
				table.insert(out, Vector3.new(x, high.Y, z))
			end
		end
	end
	return out
end

local function raise(humanoid: Humanoid, studs: number)
	Fx.rest = Vector3.new(0, studs, 0) -- a shake ends here rather than at nothing
	TweenService:Create(humanoid, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { CameraOffset = Fx.rest }):Play()
end

-- raises the view once Roblox's camera has settled, and puts it back when that toy is done with
local function frame(toy: Instance, top: { Vector3 })
	task.spawn(function()
		local camera = Workspace.CurrentCamera
		local started = os.clock()
		repeat
			RunService.RenderStepped:Wait()
		until os.clock() - started > 0.5 and camera.CameraType ~= Enum.CameraType.Scriptable
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local body = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not body then
			return
		end
		local bottom, studs = Hud.barBottom() + GAP, 0
		for _, point in top do
			studs = math.max(studs, FirstView.lift(camera.CFrame, camera.FieldOfView, camera.ViewportSize.Y, bottom, point))
		end
		if studs <= 0 then
			return
		end
		raise(humanoid, studs)
		while toy.Parent and Hud.firstRound() and ((body :: BasePart).Position - top[1]).Magnitude < AWAY do
			task.wait(0.2)
		end
		raise(humanoid, 0)
	end)
end

local LANDS = 1.2 -- seconds a toy is on the pad, or a step has stood, before the hand comes
local ABOVE = 3 -- studs over a goal's spot on the floor, where the hand points
local hand: Frame? = nil
local seen: any = nil
local since = 0

-- the steps a new player has not done yet, which the hand shows: a sale, the first claw play (with the claw
-- machine to build before it) and the first upgrade
local function untried(state: any, kind: string): boolean
	if kind == "sell" then
		-- walking up sells while Sell Instantly is on, else SELL is pressed: shown until the loop has gone round
		return not state.sold or not Goals.upgraded(state)
	elseif kind == "win" then
		return Goals.unplayed(state)
	elseif kind == "upgrade" then
		return not Goals.upgraded(state)
	end
	return false
end

local function middleOf(gui: GuiObject, root: GuiObject, scale: number): Vector2
	return (gui.AbsolutePosition + gui.AbsoluteSize / 2 - root.AbsolutePosition) / scale
end

local function shownOn(gui: GuiObject, root: GuiObject): boolean
	local node: any = gui
	while node and node ~= root do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end

-- where the hand goes, in the play screen's own units, and what it is showing; nil to put it away
local function aim(root: GuiObject, scale: number): (Vector2?, any)
	local state = Hud.state()
	if not state then
		return nil
	end
	local function onScreen(world: Vector3): Vector2?
		local point, inside = Workspace.CurrentCamera:WorldToScreenPoint(world)
		if not inside then
			return nil
		end
		return (Vector2.new(point.X, point.Y) - root.AbsolutePosition) / scale
	end
	local toy = React.toy()
	-- the first toy of all, and the first one won, until it has been hit
	local untouched = state.toy and state.toy.left >= state.toy.total
	local won = state.grabs == 1 and untouched and not Goals.upgraded(state)
	if toy and (Hud.freshStart() or won) and not Hud.isPanelOpen() then
		local top = corners(toy)
		if #top == 0 then
			return nil
		end
		local middle = Vector3.zero
		for _, point in top do
			middle += point
		end
		middle /= #top
		local floor = toy:GetAttribute("Floor")
		local height = if floor then (middle.Y - floor.Position.Y) / 2 else 1
		return onScreen(middle - Vector3.yAxis * height), toy
	end
	local goal = Hud.goal()
	if not goal or goal.kind == "door" or not untried(state, goal.kind) then
		return nil
	end
	local open = Hud.panelName()
	if open then
		-- at the claw's sign: its buy button
		local buy = if goal.kind == "upgrade" and open == "clawpath" then root:FindFirstChild("Buy", true) :: any else nil
		return if buy and shownOn(buy, root) then middleOf(buy, root, scale) else nil, "buy"
	end
	local card = root:FindFirstChild("QuestButton", true) :: any
	local press = card and shownOn(card, root)
	-- the card's own button, once it does the step from here
	for _, label in if press then card:GetDescendants() else {} do
		if label:IsA("TextLabel") and (label.Text == "PLAY" or label.Text == "UPGRADE") then
			return middleOf(card, root, scale), label.Text
		end
	end
	local there = onScreen(goal.spot + Vector3.yAxis * ABOVE)
	if there then
		return there, goal.kind
	end
	return if press then middleOf(card, root, scale) else nil, "card"
end

-- A hand taps wherever a new player should press or go next, the first time each step comes up.
function FirstView.update()
	local root, compact, scaler = Hud.stage()
	local at: Vector2? = nil
	local what: any = nil
	if Hud.free() and not Panorama.active() then
		at, what = aim(root, scaler.Scale)
	end
	if what ~= seen then
		seen, since = what, os.clock()
	end
	if at and os.clock() - since > LANDS then
		if hand and hand.Parent ~= root then
			hand:Destroy()
			hand = nil
		end
		local shown = hand or TapHand.new(root, if compact then 4 else 6)
		hand = shown
		shown.Position = UDim2.fromOffset(at.X, at.Y)
	elseif hand then
		hand:Destroy()
		hand = nil
	end
end

function FirstView.arrive()
	local toy = React.toy()
	if done or not toy then
		return
	end
	done = true
	local top = corners(toy) -- where it stands, before the drop moves it
	-- BeltQueue plays the drop; starting after the arm's carry, it falls straight away
	toy:SetAttribute("Arrive", Workspace:GetServerTimeNow() - Config.Conveyor.Carry)
	task.delay(Config.Conveyor.Fall + 0.1, function()
		Hud.banner({ kind = "smashIt", sub = "Click or tap your toy", seconds = 1.6 })
	end)
	local _, compact = Hud.stage()
	if compact and #top > 0 then
		frame(toy, top)
	end
end

return FirstView
