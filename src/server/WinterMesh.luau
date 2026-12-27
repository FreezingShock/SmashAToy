-- The winter props as meshes. Studio holds them all in one model, ReplicatedStorage.Assets.winter_meshes
-- (assets/models/winter_meshes.rbxm); this says what a prop is made of once they are there: its mesh, the
-- glowing and moving parts of the detailed recipe, and one unseen box to walk into. Until then, or for a prop
-- whose mesh is missing, ModelLoader builds the plain parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Frost = require(Shared.Models.Props.Frost)
local Meshes = require(Shared.Models.WinterMeshes)

local WinterMesh = {}

local MANY = 12 -- a prop of more solid pieces than this is a scene, and keeps its big ones apart
local BIG = 6 -- cubic studs

-- what stops a player: one box round a prop's solid pieces, or a scene's own big ones
local function solids(parts: { any }): { any }
	local list = {}
	for _, spec in parts do
		if spec.collide ~= false and spec.size[1] * spec.size[2] * spec.size[3] >= 0.8 then
			table.insert(list, spec)
		end
	end
	local function unseen(size: { number }, pos: { number }, rot: { number }?): any
		return { name = "Solid", size = size, pos = pos, rot = rot, color = { 255, 255, 255 }, transparency = 1 }
	end
	local out = {}
	if #list > MANY then
		for _, spec in list do
			if spec.size[1] * spec.size[2] * spec.size[3] >= BIG then
				table.insert(out, unseen(spec.size, spec.pos, spec.rot))
			end
		end
	elseif #list > 0 then
		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, spec in list do
			local at, half = Vector3.new(spec.pos[1], spec.pos[2], spec.pos[3]), Vector3.new(spec.size[1], spec.size[2], spec.size[3]) / 2
			low, high = low:Min(at - half), high:Max(at + half)
		end
		local size, middle = high - low, (low + high) / 2
		table.insert(out, unseen({ size.X, size.Y, size.Z }, { middle.X, middle.Y, middle.Z }))
	end
	return out
end

local recipes: { [string]: { any } }? = nil

-- the meshes and the parts of prop `id`, or nil when it has to be built plain
function WinterMesh.of(id: string, plain: { any }): ({ BasePart }?, { any }?)
	local rows = Meshes[id]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local store = rows and assets and assets:FindFirstChild("winter_meshes")
	if not store then
		return nil, nil
	end
	local meshes = {}
	for _, row in rows do
		local mesh = store:FindFirstChild(row.name, true)
		if not mesh or not mesh:IsA("BasePart") then
			warn(`[Models] winter_meshes has no {row.name}, using the built-in parts`)
			return nil, nil
		end
		local copy = mesh:Clone()
		copy:ClearAllChildren()
		copy.Size = Vector3.new(row.size[1], row.size[2], row.size[3])
		-- Roblox's import of the uploaded FBX turns every mesh half way round (seen in Studio: benches sat
		-- backwards), so it is turned back here; `at` and `size` are already in the recipe's own frame
		copy.CFrame = CFrame.new(row.at[1], row.at[2], row.at[3]) * CFrame.Angles(0, math.pi, 0)
		copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery, copy.CastShadow = true, false, false, false, false
		table.insert(meshes, copy)
	end
	if not recipes then
		local all = {}
		for _, prop in require(Shared.Models.WinterProps).list(true) do
			all[prop.id] = prop.parts
		end
		recipes = all
	end
	local parts = solids(plain)
	for _, spec in (recipes :: any)[id] do
		if Frost.live(spec) then
			table.insert(parts, spec)
		end
	end
	return meshes, parts
end

return WinterMesh
