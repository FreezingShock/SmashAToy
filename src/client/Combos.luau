-- Which strike of a combo this player is on, and where round the toy it comes from. AutoAim looks
-- for a spot on that side, and the press sends both, so every screen shows the same strike.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AttackPose = require(Shared:WaitForChild("AttackPose"))
local Combo = require(Shared:WaitForChild("Combo"))
local Config = require(Shared:WaitForChild("Config"))

local Combos = {}

local nextStrike = math.random(0, 5000) -- a different run of combos every time the game starts
local lapses = 0 -- when the combo is over if nothing follows

local function specOf(info: any): any
	return AttackPose.get(info.id).combo
end

-- the strike the next press makes; a pause starts a new combo
function Combos.upcoming(info: any): number?
	local spec = specOf(info)
	if not spec then
		return nil
	end
	if nextStrike % spec.length ~= 0 and os.clock() > lapses then
		nextStrike = Combo.after(spec, nextStrike)
	end
	return nextStrike
end

-- counts a press, and says which strike it is; nil for a weapon that has no combos
function Combos.take(info: any): number?
	local n = Combos.upcoming(info)
	if n then
		nextStrike = n + 1
		lapses = os.clock() + info.interval * 1.15 + 0.07 + Combo.Home
	end
	return n
end

-- changes when the next strike comes from somewhere new
function Combos.angle(info: any): number?
	local n = Combos.upcoming(info)
	return n and (Combo.place(specOf(info), n))
end

-- A point beside the toy, level with the player, that the next strike comes from, and whether it
-- goes for the upper part. Nil for a weapon that has no combos.
function Combos.from(toy: Instance, info: any): (Vector3?, boolean)
	local n = Combos.upcoming(info)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local floor = toy:GetAttribute("Floor")
	if not n or not root or not floor then
		return nil, false
	end
	local out = (root.Position - floor.Position) * Vector3.new(1, 0, 1)
	out = if out.Magnitude < 0.5 then Vector3.zAxis else out.Unit
	local angle, high = Combo.place(specOf(info), n)
	local way = CFrame.Angles(0, math.rad(angle), 0) * out
	return Vector3.new(floor.Position.X, root.Position.Y, floor.Position.Z) + way * Config.Attack.Ring, high
end

return Combos
