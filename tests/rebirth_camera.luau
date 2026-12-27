-- lune run tests/rebirth_camera
-- The camera on the way to the rebirth area and back, sixty frames a second.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local check, load = Arcade.check, Arcade.load
local Rules = load("Rules")

saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 900, starter = true, tier = 1, clawStage = 1, rebirths = 1, stars = 3, won = {}, upgrades = {}, tools = {} },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local Rebirth = Mock.require(Arcade.client:FindFirstChild("Rebirth"))
local camera = Mock.workspace.CurrentCamera
local Type = roblox.Enum.CameraType
local prompt = game.find("Rebirth")
local click = Mock.game:GetService("UserInputService").InputBegan

local function atTree(): boolean
	for _, object in game.gui:GetDescendants() do
		if object.Name == "RebirthTree" then
			return object.Visible
		end
	end
	return false
end

-- One camera move, without a jump in place, speed or turn, frame by frame. The two changes of place
-- are far apart in the world, so there only what comes after is looked at.
local function smooth(what: string, clicks: { number }?)
	game.goTo(prompt.Parent.Position + roblox.Vector3.new(0, 2, 0))
	Mock.step(1)
	game.toServer:FireServer("dive")
	local STEP = 1 / 60
	local was, speed, spin = nil :: any, nil :: any, nil :: any
	local worst, worstSpin, where, whereSpin, treeAt, now, clicked = 0, 0, "", "", nil :: number?, 0, 0
	while now < 40 do
		Mock.step(STEP, STEP)
		now += STEP
		if clicks and clicks[clicked + 1] and now > clicks[clicked + 1] then
			clicked += 1
			click:Fire({ UserInputType = roblox.Enum.UserInputType.MouseButton1, KeyCode = roblox.Enum.KeyCode.F1, Position = roblox.Vector3.zero }, false)
		end
		if now > 1 and not Rebirth.active() then
			break
		end
		if atTree() and not treeAt then
			treeAt = now
		elseif treeAt and now - treeAt > 3 then
			treeAt = math.huge
			game.findButton("GO BACK UP").Activated:Fire()
		end
		if camera.CameraType ~= Type.Scriptable then
			continue
		end
		local frame = camera.CFrame
		if was and (frame.Position - was.Position).Magnitude > 500 then
			was, speed, spin = nil, nil, nil
		end
		if was then
			local move = (frame.Position - was.Position) / STEP
			local axis, angle = (was.Rotation:Inverse() * frame.Rotation):ToAxisAngle()
			local turn = axis * (angle / STEP)
			if speed then
				if (move - speed).Magnitude > worst then
					worst, where = (move - speed).Magnitude, string.format("%.2f", now)
				end
				if (turn - spin).Magnitude > worstSpin then
					worstSpin, whereSpin = (turn - spin).Magnitude, string.format("%.2f", now)
				end
			end
			speed, spin = move, turn
		end
		was = frame
	end
	check(now < 40, what .. ": it ends")
	check(worst < 30, `{what}: the speed never jumps, {math.round(worst)} studs a second at {where}`)
	check(worstSpin < 0.6, `{what}: nor does the turn, {string.format("%.2f", worstSpin)} radians a second at {whereSpin}`)
	Mock.step(1)
end
smooth("watched")
smooth("clicked", { 1, 2, 5.5 })
check(#Mock.warnings == 0, tostring(Mock.warnings[1]))
Arcade.done("rebirth camera")
