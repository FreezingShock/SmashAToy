--!nonstrict
-- The one R6 character builder: the classic parts, joints and Humanoid Roblox uses, dressed from the
-- Roblox catalog. Workers (client/WorkerRig) and the arcade's characters (shared/Cast) are both made
-- here. The body stands there at once, in its colors; its clothes, face, hair and hats go on when
-- Roblox has delivered them, a moment later the first time.
--
--   AvatarRig.build(outfit)   the model, unparented; PrimaryPart is its anchored HumanoidRootPart
--   AvatarRig.body(outfit)    the same without ever being dressed
--   AvatarRig.ready(outfit)   whether the clothes have arrived; a dressed model has the attribute "Dressed"
--   AvatarRig.lower(item, n)  wears a neck accessory n studs lower
--   AvatarRig.at(floor)       where that root goes for someone standing on `floor`, facing its look
--
-- An outfit is colors and catalog ids (shared/WorkerLooks.Outfit). Only the root is anchored: move a
-- character by its CFrame.
local Players = game:GetService("Players")

local WorkerLooks = require(script.Parent.WorkerLooks)

local AvatarRig = {}

local AGAIN = { 2, 6, 20 } -- seconds before asking Roblox again, when it did not answer

local V, A = Vector3.new, math.pi / 2
local LIMBS = {
	{ name = "Torso", size = V(2, 2, 1), at = V(0, 0, 0) },
	{ name = "Head", size = V(2, 1, 1), at = V(0, 1.5, 0) },
	{ name = "Left Arm", size = V(1, 2, 1), at = V(-1.5, 0, 0) },
	{ name = "Right Arm", size = V(1, 2, 1), at = V(1.5, 0, 0) },
	{ name = "Left Leg", size = V(1, 2, 1), at = V(-0.5, -2, 0) },
	{ name = "Right Leg", size = V(1, 2, 1), at = V(0.5, -2, 0) },
}
-- the joints of every R6 character, as Roblox makes them; its animations are about these
local JOINTS = {
	{ "RootJoint", "HumanoidRootPart", "Torso", CFrame.Angles(-A, 0, math.pi), CFrame.Angles(-A, 0, math.pi) },
	{ "Neck", "Torso", "Head", CFrame.new(0, 1, 0) * CFrame.Angles(-A, 0, math.pi), CFrame.new(0, -0.5, 0) * CFrame.Angles(-A, 0, math.pi) },
	{ "Right Shoulder", "Torso", "Right Arm", CFrame.new(1, 0.5, 0) * CFrame.Angles(0, A, 0), CFrame.new(-0.5, 0.5, 0) * CFrame.Angles(0, A, 0) },
	{ "Left Shoulder", "Torso", "Left Arm", CFrame.new(-1, 0.5, 0) * CFrame.Angles(0, -A, 0), CFrame.new(0.5, 0.5, 0) * CFrame.Angles(0, -A, 0) },
	{ "Right Hip", "Torso", "Right Leg", CFrame.new(1, -1, 0) * CFrame.Angles(0, A, 0), CFrame.new(0.5, 1, 0) * CFrame.Angles(0, A, 0) },
	{ "Left Hip", "Torso", "Left Leg", CFrame.new(-1, -1, 0) * CFrame.Angles(0, -A, 0), CFrame.new(-0.5, 1, 0) * CFrame.Angles(0, -A, 0) },
}

local function quiet(part: BasePart, anchored: boolean)
	part.Anchored = anchored
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.CollisionGroup = "Extras" -- a Humanoid can make a torso solid again; nobody has to walk round this one
end

local function limb(model: Model, name: string, size: Vector3, at: Vector3, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Color = color
	part.Material = Enum.Material.Plastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	quiet(part, false)
	part.Parent = model
	return part
end

local function body(outfit: WorkerLooks.Outfit): Model
	local model = Instance.new("Model")
	local root = limb(model, "HumanoidRootPart", V(2, 2, 1), Vector3.zero, outfit.torso)
	root.Transparency = 1
	root.CastShadow = false
	root.Anchored = true
	local colors: { [string]: Color3 } = { Torso = outfit.torso, Head = outfit.skin, ["Left Arm"] = outfit.arms, ["Right Arm"] = outfit.arms,
		["Left Leg"] = outfit.legs, ["Right Leg"] = outfit.legs }
	for _, spec in LIMBS do
		limb(model, spec.name, spec.size, spec.at, colors[spec.name])
	end
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.one * 1.25
	mesh.Parent = model:FindFirstChild("Head")
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png" -- comes with Roblox itself, until its own has loaded
	face.Parent = model:FindFirstChild("Head")
	for _, joint in JOINTS do
		local motor = Instance.new("Motor6D")
		motor.Name = joint[1] :: string
		motor.Part0 = model:FindFirstChild(joint[2] :: string) :: BasePart
		motor.Part1 = model:FindFirstChild(joint[3] :: string) :: BasePart
		motor.C0, motor.C1 = joint[4] :: CFrame, joint[5] :: CFrame
		motor.Parent = if joint[1] == "RootJoint" then root else model:FindFirstChild("Torso")
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.EvaluateStateMachine = false -- it is moved by its root; no walking or falling to work out
	humanoid.Parent = model
	Instance.new("Animator").Parent = humanoid
	model.PrimaryPart = root
	return model
end

-- clothes ---------------------------------------------------------------------

type Wardrobe = { from: Model?, waiting: { Model }, tried: number }
local wardrobes: { [string]: Wardrobe } = {}

local function keyOf(outfit: WorkerLooks.Outfit): string
	return `{outfit.shirt},{outfit.pants},{outfit.face},{outfit.hat},{outfit.hair},{table.concat(outfit.faceWear, "+")},{outfit.neck},{outfit.back},{outfit.shoulders},{outfit.aura},{outfit.scarf}`
end

-- Gives each limb the attachments Roblox's own limbs have. On the server Roblox welds an accessory
-- again by its attachment, and with none to match it lands on the head: a backpack over the face.
local function attachments(model: Model, from: Model)
	for _, spec in LIMBS do
		local limbOf, own = from:FindFirstChild(spec.name), model:FindFirstChild(spec.name)
		if not limbOf or not own then
			continue
		end
		for _, child in limbOf:GetChildren() do
			if child:IsA("Attachment") and not own:FindFirstChild(child.Name) then
				child:Clone().Parent = own
			end
		end
	end
end

-- where an accessory made for the neck holds on; hats and backpacks use other points
local NECK = { "NeckAttachment", "BodyFrontAttachment" }

-- Wears a neck item `studs` lower: its own attachment moves up, which Roblox welds by on the server,
-- and so does the weld it arrived with.
function AvatarRig.lower(item: Instance, studs: number)
	local handle = item:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	for _, name in NECK do
		local hold = handle:FindFirstChild(name)
		if hold and hold:IsA("Attachment") then
			local up = CFrame.new(0, studs, 0)
			hold.CFrame = up * hold.CFrame
			for _, weld in handle:GetChildren() do
				if weld:IsA("Weld") and weld.Part0 == handle then
					weld.C0 = up * weld.C0
				elseif weld:IsA("Weld") and weld.Part1 == handle then
					weld.C1 = up * weld.C1
				end
			end
			handle.CFrame *= CFrame.new(0, -studs, 0)
			return
		end
	end
end

-- copies what `from` wears onto `model`; the same parts, so everything fits where it was
local function dress(model: Model, from: Model)
	-- the clothes are brought to the body's size, never the other way round: scaling a body to 1 and back lost its head
	local scale = model:GetScale()
	if scale ~= 1 then
		from = from:Clone()
		from:ScaleTo(scale)
	end
	attachments(model, from) -- before the accessories, which look for them
	for _, item in from:GetChildren() do
		if item:IsA("Accessory") then
			local copy = item:Clone()
			for _, d in copy:GetDescendants() do
				if d:IsA("BasePart") then
					quiet(d, false)
					d.CastShadow = false
				elseif d:IsA("LuaSourceContainer") then
					d:Destroy()
				elseif d:IsA("JointInstance") then
					-- the weld still points at the limb it was cut from
					for _, side in { "Part0", "Part1" } do
						local limbOf = (d :: any)[side]
						if limbOf and limbOf.Parent == from then
							(d :: any)[side] = model:FindFirstChild(limbOf.Name)
						end
					end
				end
			end
			local drop = model:GetAttribute("NeckDrop") :: number?
			if drop then
				AvatarRig.lower(copy, drop * scale)
			end
			copy.Parent = model
		elseif item:IsA("Clothing") then
			item:Clone().Parent = model
		end
	end
	local head, other = model:FindFirstChild("Head"), from:FindFirstChild("Head")
	local mine, theirs = head and head:FindFirstChildOfClass("Decal"), other and other:FindFirstChildOfClass("Decal")
	if mine and theirs then
		mine.Texture = theirs.Texture
	end
	if scale ~= 1 then
		from:Destroy()
	end
	model:SetAttribute("Dressed", true)
end

local function fetch(key: string, outfit: WorkerLooks.Outfit)
	local wardrobe = wardrobes[key]
	wardrobe.tried += 1
	task.spawn(function()
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(WorkerLooks.describe(outfit), Enum.HumanoidRigType.R6)
		end)
		if ok and result then
			wardrobe.from = result
			for _, model in wardrobe.waiting do
				dress(model, result)
			end
			table.clear(wardrobe.waiting)
			return
		end
		local wait = AGAIN[wardrobe.tried]
		if wait then
			task.delay(wait, fetch, key, outfit)
		else
			warn(`[AvatarRig] no clothes for a character: {result}`)
			table.clear(wardrobe.waiting) -- they stay in plain colors
		end
	end)
end

AvatarRig.body = body

function AvatarRig.build(outfit: WorkerLooks.Outfit): Model
	local model = body(outfit)
	model:SetAttribute("NeckDrop", outfit.drop)
	local key = keyOf(outfit)
	local wardrobe = wardrobes[key]
	if not wardrobe then
		wardrobe = { from = nil, waiting = {}, tried = 0 }
		wardrobes[key] = wardrobe
		table.insert(wardrobe.waiting, model)
		fetch(key, outfit)
	elseif wardrobe.from then
		dress(model, wardrobe.from)
	else
		table.insert(wardrobe.waiting, model)
	end
	return model
end

function AvatarRig.ready(outfit: WorkerLooks.Outfit): boolean
	local wardrobe = wardrobes[keyOf(outfit)]
	return wardrobe ~= nil and wardrobe.from ~= nil
end

function AvatarRig.at(floor: CFrame): CFrame
	return floor * CFrame.new(0, 3, 0)
end

return AvatarRig
