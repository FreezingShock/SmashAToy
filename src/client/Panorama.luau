-- Flies the camera past the arcade's best corners while the title screen is up (the stops are
-- in Shared/Tour.luau). With reduced motion it holds one still view.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Tour = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tour"))

local Anim = require(script.Parent.Anim)

local Panorama = {}

export type Screen = {
	fade: Frame, -- covers the world between stops
	stop: (number, number, string) -> (), -- which stop is showing, of how many, and its name
}

local token = 0
local touring = false
local nameDistance = 100

function Panorama.active(): boolean
	return touring
end

-- `room` gives the player's room number and size level, once the server has sent them;
-- `load` asks the server to send the map around a stop
function Panorama.start(screen: Screen, room: () -> (number, number), load: (number) -> ())
	token += 1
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
			screen.stop(at, #spots, spot.name)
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

-- gives the camera back to the player
function Panorama.stop()
	if not touring then
		return
	end
	token += 1
	touring = false
	Players.LocalPlayer.NameDisplayDistance = nameDistance
	ProximityPromptService.Enabled = true
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end

return Panorama
