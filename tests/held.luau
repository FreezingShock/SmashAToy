-- lune run tests/held [tool,tool]
-- Weapons in the hands of a player, R6 and R15, at every stage: nothing goes through the body, no
-- piece is lost inside another, and nothing hangs loose unless it is meant to float (name = "Tier").
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local V, CF = roblox.Vector3, roblox.CFrame

local server, client, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local body = require("../tools/weapons/body")(Mock, server)
local Tools = Mock.require(shared:FindFirstChild("Tools"))
local ToolModels = Mock.require(shared:FindFirstChild("Models"):FindFirstChild("ToolModels"))
-- weapons whose stages were made by hand; a new one goes in this list
local IDS = string.split(process.args[1] or "blaster,dynamite,anvil,zapper,chompers,disc,rocket,blackhole,nuke", ",")

local passed, wrong = 0, {}
local function check(condition: any, message: string)
	if condition then
		passed += 1
	else
		table.insert(wrong, message)
	end
end

local STEPS = { -1, -0.5, 0, 0.5, 1 }
-- the points of a piece, in the world
local function points(cf, size, shape: string?): { any }
	local out = {}
	for _, x in STEPS do
		for _, y in STEPS do
			for _, z in STEPS do
				local far = if shape == "Ball" then x * x + y * y + z * z elseif shape == "Cylinder" then y * y + z * z else 0
				if far <= 1.001 then
					table.insert(out, cf * V.new(x * size.X / 2, y * size.Y / 2, z * size.Z / 2))
				end
			end
		end
	end
	return out
end
-- how deep a point is inside a piece; 0 or less is outside
local function depth(at, cf, size, shape: string?): number
	local p = cf:PointToObjectSpace(at)
	if shape == "Ball" then
		return size.X / 2 - p.Magnitude
	elseif shape == "Cylinder" then
		return math.min(size.X / 2 - math.abs(p.X), size.Y / 2 - math.sqrt(p.Y * p.Y + p.Z * p.Z))
	end
	return math.min(size.X / 2 - math.abs(p.X), size.Y / 2 - math.abs(p.Y), size.Z / 2 - math.abs(p.Z))
end

-- the model by itself -----------------------------------------------------------
local function solid(spec)
	local at, rot = spec[2], spec.rot or { 0, 0, 0 }
	return CF.new(at[1], at[2], at[3]) * CF.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])), V.new(table.unpack(spec[1])), spec[5]
end
for _, id in IDS do
	for tier = 0, 5 do
		local specs = ToolModels.dressed(id, tier)
		check(#specs <= (if tier == 0 then 60 else 90), `{id} {tier} has {#specs} pieces`)
		local lamps = 0
		local touching, dots, boxes = {}, {}, {}
		for i, spec in specs do
			lamps += if spec.light then 1 else 0
			dots[i] = points(solid(spec))
			boxes[i] = { solid(spec) }
		end
		check(lamps <= 1, `{id} {tier} carries {lamps} lamps`)
		for i, spec in specs do
			touching[i] = spec.name == "Tier"
			for j, other in specs do
				if i == j then
					continue
				end
				local cf, size, shape = table.unpack(boxes[j])
				if (cf.Position - boxes[i][1].Position).Magnitude > (size.Magnitude + boxes[i][2].Magnitude) / 2 then
					continue
				end
				local all, some = true, false
				for _, at in dots[i] do
					local d = depth(at, cf, size, shape)
					all = all and d > 0.01
					some = some or d > -0.02
				end
				check(not all or (other.clear or 0) > 0.3, `{id} {tier}: piece {i} at {table.concat(spec[2], " ")} is lost inside piece {j}`)
				if some then
					touching[i], touching[j] = true, true
				end
			end
		end
		for i, spec in specs do
			check(touching[i], `{id} {tier}: piece {i} at {table.concat(spec[2], " ")} touches nothing`)
		end
	end
end

-- in the hand -------------------------------------------------------------------
local player = Mock.Instance.new("Player", Mock.game:GetService("Players"))
rawget(player, "_props").UserId = 9
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
Mock.workspace.CurrentCamera.CFrame = CF.new(0, 5, 14)
Mock.require(client:FindFirstChild("Attack")).init()
local HOLDS = { RightHand = true, RightLowerArm = true, ["Right Arm"] = true }
for _, kind in { "r6", "r15" } do
	for _, id in IDS do
		for tier = 0, 5 do
			local one = body(kind, Tools.get(id), tier, CF.new(0, 3, 0))
			player.Character = one.character
			Mock.step(0.6, 1 / 30)
			one.settle()
			for _, piece in one.tool:GetDescendants() do
				if not piece:IsA("BasePart") or piece.Transparency >= 0.98 then
					continue
				end
				local shape = if piece.Shape then piece.Shape.Name else nil
				local at = one.tool.Handle.CFrame:PointToObjectSpace(piece.Position)
				for name, limb in one.limbs do
					if limb.Transparency > 0.9 or string.find(name, "Eye") then
						continue
					end
					if (limb.Position - piece.Position).Magnitude > (limb.Size.Magnitude + piece.Size.Magnitude) / 2 then
						continue
					end
					local deepest = 0
					for _, point in points(piece.CFrame, piece.Size, shape) do
						deepest = math.max(deepest, depth(point, limb.CFrame, limb.Size))
					end
					-- the hand closes round the grip, which is what is within reach of its middle
					local grip = HOLDS[name] and math.max(math.abs(at.X), math.abs(at.Z)) < 0.3
					local arm = string.find(name, "Left") -- the other hand holds on too
					check(grip or deepest < (if arm then 0.5 else 0.12), string.format("%s %d on %s: a piece at %.2f %.2f %.2f is %.2f inside %s", id, tier, kind, at.X, at.Y, at.Z, deepest, name))
				end
			end
			one.character:Destroy()
			Mock.step(0.05)
		end
	end
end
for i, message in wrong do
	if i <= 400 then
		print("FAILED: " .. message)
	end
end
assert(#wrong == 0, `FAILED: {#wrong} things are wrong with held weapons`)
print(`OK: {passed} held weapon checks`)
