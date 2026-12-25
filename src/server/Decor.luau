-- Stands the props where Shared.DecorLayout puts them: in the hall (with the centrepiece and
-- its toy, and the benches of MapLayout.hallItems) and in each player's room.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DecorLayout = require(Shared.DecorLayout)
local Layout = require(Shared.MapLayout)
local Winter = require(Shared.Winter)
local Center = require(Shared.Models.Props.Center)
local ModelLoader = require(script.Parent.ModelLoader)
local ToyView = require(script.Parent.ToyView)
local MemorySwitches = require(game:GetService("ReplicatedStorage").Shared.MemorySwitches)

local Decor = {}

local SHADOW_SIZE = 3 -- smaller parts are not worth a shadow on a phone

local function frameOf(x: number, y: number, z: number, yaw: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function place(parent: Instance, id: string, at: CFrame): Model
	local model = ModelLoader.spawn(parent, id, at)
	-- decoration has no place in the collection book
	model:SetAttribute("ModelId", nil)
	local winter = string.match(id, "^winter_") ~= nil
	local bulbs = 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			if winter then
				part.CastShadow = false
				if not part.CanCollide then -- nothing to walk into, so nothing for a ray to look at either
					part.CanTouch, part.CanQuery = false, false
				end
			end
			if part:GetAttribute("Role") == "bulb" then -- client/WinterFx fades these in turn
				bulbs += 1
				part:SetAttribute("Phase", bulbs * 0.618 % 1)
				part:AddTag("WinterTwinkle")
			end
			if math.max(part.Size.X, part.Size.Y, part.Size.Z) < SHADOW_SIZE or at.Position.Y > 8 then
				part.CastShadow = false
			end
			for _, light in part:GetChildren() do
				if light:IsA("PointLight") then
					light:AddTag("MoodLight")
				end
			end
		end
	end
	model:SetAttribute("Origin", at) -- client/ClawIdle moves the animated pieces from here
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	return model
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function centerpiece(parent: Instance)
	local c = DecorLayout.center()
	local toy = require(Shared.Toys[c.toy]) :: any
	local scale = Center.ToySize / math.max(toy.grid[1], toy.grid[2], toy.grid[3])
	ToyView.new(parent, toy, frameOf(c.x, Center.ToyY, c.z, c.toyYaw), scale, false)

	-- two warm lamps on the hit, from the spawn's side and the far side
	for _, s in { -1, 1 } do
		local lamp = Instance.new("Part")
		lamp.Name = "CenterLamp"
		lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch = true, false, false, false
		lamp.Transparency = 1
		lamp.Size = Vector3.new(1, 1, 1)
		lamp.CFrame = CFrame.new(c.x + s * 9, 17, c.z)
		local light = Instance.new("PointLight")
		light.Range = 22
		light.Brightness = 0.9
		light.Color = Color3.fromRGB(255, 238, 214)
		light:AddTag("MoodLight")
		light.Parent = lamp
		lamp.Parent = parent
	end
end

function Decor.hall(hall: Instance)
	if MemorySwitches.skip("decor") then
		return
	end
	local parent = folder(hall, "Decor")
	for _, at in DecorLayout.hall() do
		place(parent, at.id, frameOf(at.x, at.y, at.z, at.yaw))
	end
	local seats = if Winter.enabled then { "winter_bench_red", "winter_bench_blue" } else { "bench_arcade_gold", "bench_arcade_pink", "bench_arcade_aqua" }
	local n = 0
	for _, spec: any in Layout.hallItems do
		if spec.kind == "bench" then
			n += 1
			place(parent, seats[(n - 1) % #seats + 1], frameOf(spec.x, 0, spec.z, spec.yaw))
		end
	end
	centerpiece(parent)
end

-- Call again after the room changes size: the walls move and the dressing with them.
function Decor.room(parent: Instance, origin: CFrame, level: number)
	parent:ClearAllChildren()
	if MemorySwitches.skip("decor") then
		return
	end
	for _, at in DecorLayout.room(level) do
		place(parent, at.id, origin * frameOf(at.x, at.y, at.z, at.yaw))
	end
end

return Decor
