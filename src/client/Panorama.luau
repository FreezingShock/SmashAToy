-- Flies the camera past the arcade's best corners while the title screen is up (the stops are
-- in Shared/Tour.luau). With reduced motion it holds one still view.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Tour = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tour"))

local Anim = require(script.Parent.Anim)
local Lens = require(script.Parent.Lens)
local Sight = require(script.Parent.Sight)

local Panorama = {}

export type Screen = {
	fade: Frame, -- covers the world between stops
	stop: (number, number, string) -> (), -- which stop is showing, of how many, and its name
}

local token = 0
local lamp: PointLight? = nil -- lights the stops that ask for it
local touring = false
local flying = false
local lens = Lens.new({}) -- clears what stands right in front of a stop
local nameDistance = 100
local landing: (() -> ())? = nil -- what a flight does when it ends, however it ends
local cover: ScreenGui? = nil -- darkens the world, under the HUD, for a flight that must cut

local FLIGHT = 1 -- seconds from the title's camera into the character
local DIP = 0.18 -- of them, going dark

local function uncover()
	if cover then
		cover:Destroy()
		cover = nil
	end
end

local function darken(): Frame
	uncover()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Dip"
	gui.DisplayOrder = -1
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.BackgroundColor3 = Color3.fromRGB(18, 13, 38)
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = gui
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	cover = gui
	return shade
end

function Panorama.active(): boolean
	return touring
end

-- PLAY has been pressed and the camera is on its way into the character
function Panorama.leaving(): boolean
	return touring and flying
end

local function shine(spot: Tour.Spot)
	local light = lamp
	if not light then
		local holder = Instance.new("Part")
		holder.Name = "TourLamp"
		holder.Size = Vector3.one
		holder.Transparency = 1
		holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
		light = Instance.new("PointLight")
		light.Range = 45
		light.Shadows = false
		light.Color = Color3.fromRGB(255, 240, 220)
		light.Parent = holder
		holder.Parent = Workspace
		lamp = light
	end
	light.Brightness = spot.lamp or 0;
	(light.Parent :: Part).CFrame = CFrame.new(spot.from.Position:Lerp(spot.to.Position, 0.5))
end

-- `room` gives the player's room number and size level, once the server has sent them;
-- `load` asks the server to send the map around a stop
function Panorama.start(screen: Screen, room: () -> (number, number), load: (number) -> ())
	token += 1
	landing = nil -- the title is back before the flight out of it landed
	uncover()
	local mine = token
	local player = Players.LocalPlayer
	local camera = Workspace.CurrentCamera
	if not touring then
		touring = true
		nameDistance = player.NameDisplayDistance or nameDistance
		player.NameDisplayDistance = 0
		ProximityPromptService.Enabled = false
	end
	local function on(): boolean
		return token == mine and screen.fade.Parent ~= nil
	end
	-- holds the camera for `seconds`; `view` gets how far through that is, 0 to 1
	local function hold(seconds: number, view: (number) -> CFrame)
		local started = os.clock()
		repeat
			-- Roblox's own camera script takes over again after a spawn, so this is set every frame
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = view(math.min(1, (os.clock() - started) / seconds))
			lens.look(camera.CFrame)
			RunService.RenderStepped:Wait()
		until not on() or os.clock() - started >= seconds
	end

	task.spawn(function()
		local at = 1
		load(at)
		while on() do
			local spots = Tour.spots(room())
			local spot = spots[at]
			local still = Anim.reduced()
			local function view(alpha: number): CFrame
				return spot.from:Lerp(spot.to, if still then 0.5 else alpha)
			end
			lens.restore()
			screen.stop(at, #spots, spot.name)
			shine(spot)
			hold(0.3, function()
				return view(0) -- a moment behind the fade, for the map to arrive
			end)
			if not on() then
				break
			end
			Anim.tween(screen.fade, Tour.Fade, { BackgroundTransparency = 1 })
			if still then
				hold(math.huge, view)
				break
			end
			local after = at % #spots + 1
			load(after)
			local started = os.clock()
			local function glide(): CFrame
				return view(math.min(1, (os.clock() - started) / Tour.Seconds))
			end
			hold(Tour.Seconds - Tour.Fade, glide)
			if not on() then
				break
			end
			Anim.tween(screen.fade, Tour.Fade, { BackgroundTransparency = 0 })
			hold(Tour.Fade, glide)
			at = after
		end
	end)
end

-- flies the camera from where the tour has it to behind someone standing at `at`, then gives it
-- back to the player and calls `landed`. With something in the way it dips to dark and runs in
-- from close by (Sight.plan). Panorama.stop cuts it short.
function Panorama.fly(at: CFrame, landed: () -> ())
	if not touring then
		landed()
		return
	end
	flying = true
	token += 1
	local mine = token
	landing = landed
	lens.restore()
	local camera = Workspace.CurrentCamera
	local flight = Sight.plan(camera.CFrame, at)

	-- a frame of the flight every frame, until `seconds` are up; false if it was cut short
	local function run(seconds: number, view: (number) -> CFrame): boolean
		local started = os.clock()
		while token == mine do
			local alpha = math.min(1, (os.clock() - started) / seconds)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = view(alpha)
			if alpha >= 1 then
				return true
			end
			RunService.RenderStepped:Wait()
		end
		return false
	end

	task.spawn(function()
		local seconds = FLIGHT
		if flight.dip then
			local shade = darken()
			local held = camera.CFrame
			Anim.tween(shade, DIP, { BackgroundTransparency = 0 })
			if not run(DIP, function()
				return held
			end) then
				return
			end
			Anim.tween(shade, DIP * 1.5, { BackgroundTransparency = 1 })
			seconds = FLIGHT - DIP
		end
		if run(seconds, function(alpha)
			return Sight.at(flight, alpha * alpha * (3 - 2 * alpha))
		end) then
			Panorama.stop()
		end
	end)
end

-- gives the camera back to the player
function Panorama.stop()
	if not touring then
		return
	end
	token += 1
	touring, flying = false, false
	uncover()
	lens.restore()
	if lamp then
		(lamp.Parent :: Part):Destroy()
		lamp = nil
	end
	Players.LocalPlayer.NameDisplayDistance = nameDistance
	ProximityPromptService.Enabled = true
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	local landed = landing
	landing = nil
	if landed then
		landed()
	end
end

return Panorama
