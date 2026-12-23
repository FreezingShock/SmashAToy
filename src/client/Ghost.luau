-- The shape a player leaves behind for a moment when an attack takes them somewhere else in a
-- blink: see-through blocks in the weapon's color. Parts are kept and used again.
--   Ghost.leave(character, color)
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent.Settings)

local Ghost = {}

local LIFE = 0.28
local CLEAR = 0.6 -- how see-through it starts
local MOST = 12 -- ghosts on screen at once: a player's, and those of the workers round them
local LIMBS = {
	Torso = true, Head = true, ["Right Arm"] = true, ["Left Arm"] = true, ["Right Leg"] = true, ["Left Leg"] = true,
	UpperTorso = true, LowerTorso = true, RightUpperArm = true, RightLowerArm = true, LeftUpperArm = true, LeftLowerArm = true,
	RightUpperLeg = true, RightLowerLeg = true, LeftUpperLeg = true, LeftLowerLeg = true,
}

local spare: { Part } = {}
local seen: { any } = {}
local folder: Folder? = nil
local running: RBXScriptConnection? = nil

local function take(): Part
	local part = table.remove(spare)
	if not part then
		part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material = Enum.Material.Neon
	end
	return part :: Part
end

local function putAway(ghost: any)
	for _, part in ghost.parts do
		part.Parent = nil
		table.insert(spare, part)
	end
end

local function update(dt: number)
	for i = #seen, 1, -1 do
		local ghost = seen[i]
		ghost.age += dt
		if ghost.age >= LIFE then
			putAway(table.remove(seen, i))
			continue
		end
		for _, part in ghost.parts do
			part.Transparency = CLEAR + (1 - CLEAR) * ghost.age / LIFE
		end
	end
	if #seen == 0 and running then
		running:Disconnect()
		running = nil
	end
end

function Ghost.leave(character: Model, color: Color3)
	if Settings.get("particles") <= 0 then
		return
	end
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "Ghosts"
		folder.Parent = Workspace
	end
	if #seen >= MOST then
		putAway(table.remove(seen, 1))
	end
	local parts = {}
	for _, limb in character:GetChildren() do
		if limb:IsA("BasePart") and LIMBS[limb.Name] then
			local part = take()
			part.Size, part.CFrame, part.Color, part.Transparency = limb.Size * 0.96, limb.CFrame, color, CLEAR
			part.Parent = folder
			table.insert(parts, part)
		end
	end
	table.insert(seen, { parts = parts, age = 0 })
	running = running or RunService.Heartbeat:Connect(update)
end

return Ghost
