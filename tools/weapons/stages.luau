-- lune run tools/weapons/stages <out.jsonl> [r6 | r15] [hit] [weapon ...]
-- Every tier of the close-up weapons (or those named) in the hands of an avatar, one picture a weapon.
-- `hit` holds the pose of a blow instead of the one between attacks. Then:
--   NODE_MODULES=... node tools/weapons/render.mjs <out.jsonl> <out.jpg> 0
-- Prints every piece of a weapon that is inside the body, other than in the hands that hold it.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")

local V, CF, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local server, client, shared = Mock.loadProject(".")
client.Parent = Mock.game:GetService("ReplicatedStorage")
local function get(parent: any, name: string): any
	return Mock.require(parent:FindFirstChild(name))
end
local Tools, AttackPose, Combo, Tiers, Rig = get(shared, "Tools"), get(shared, "AttackPose"), get(shared, "Combo"), get(shared, "Tiers"), get(client, "Rig")
local Avatar = require("./avatar")(Mock)

local out, kind, blow, wanted = process.args[1], "r15", false, {}
for i = 2, #process.args do
	local word = process.args[i]
	if word == "r6" or word == "r15" then
		kind = word
	elseif word == "hit" then
		blow = true
	else
		table.insert(wanted, word)
	end
end
if #wanted == 0 then
	wanted = { "fists", "hammer", "bat", "nunchucks", "drill", "saw" }
end

local HOLDS = { RightHand = true, LeftHand = true, ["Right Arm"] = true, ["Left Arm"] = true, RightLowerArm = true, LeftLowerArm = true }

-- how deep two boxes are in each other, 0 if they are apart (rounds are measured as slightly smaller boxes)
local function overlap(a: any, b: any): number
	local function half(p: any): any
		local shrink = if p.Shape and p.Shape.Name ~= "Block" then 0.78 else 1
		return p.Size / 2 * shrink
	end
	local ha, hb = half(a), half(b)
	local between, least = b.Position - a.Position, math.huge
	local axes = { a.CFrame.XVector, a.CFrame.YVector, a.CFrame.ZVector, b.CFrame.XVector, b.CFrame.YVector, b.CFrame.ZVector }
	for i = 1, 3 do
		for j = 4, 6 do
			local cross = axes[i]:Cross(axes[j])
			if cross.Magnitude > 0.05 then
				table.insert(axes, cross.Unit)
			end
		end
	end
	local function reach(p: any, h: any, axis: any): number
		return math.abs(p.CFrame.XVector:Dot(axis)) * h.X + math.abs(p.CFrame.YVector:Dot(axis)) * h.Y + math.abs(p.CFrame.ZVector:Dot(axis)) * h.Z
	end
	for _, axis in axes do
		least = math.min(least, reach(a, ha, axis) + reach(b, hb, axis) - math.abs(between:Dot(axis)))
	end
	return math.max(0, least)
end

local lines = {}
local function round(n: number): number
	return math.round(n * 1000) / 1000
end
for _, id in wanted do
	local info, attack = Tools.get(id), AttackPose.get(id)
	local parts, counts = {}, {}
	for tier = 0, Tiers.Top do
		local character = Mock.Instance.new("Model", Mock.workspace)
		local made = Avatar.new(character, kind)
		local tool
		if info.bare then
			get(server, "GloveView").wear(character, tier)
		else
			tool = get(server, "ToolView").new(info, tier)
			tool.Parent = character
			Avatar.hold(made, tool, kind)
		end
		made.HumanoidRootPart.CFrame = CF.new((tier - 2.5) * -5.2, 3, 0) * CF.Angles(0, math.rad(if info.bare then 0 else -24), 0)
		local pose = attack.carry
		if blow then
			pose = AttackPose.sample(Combo.strike(attack, 0).move, {}, attack.hit)
		elseif info.bare then -- on guard, to show the gloves
			pose = { right = { 58, 0, -14 }, rightElbow = { 96 }, left = { 58, 0, 14 }, leftElbow = { 96 } }
		end
		local settle = Avatar.joints(character)
		local rig = Rig.new(character)
		local turns = rig:turns(pose, CF.identity)
		local chest, hand = rig:solve(turns)
		if tool then
			local grip = CF.new(0, attack.grip, 0)
			if attack.off and (hit or not attack.brace) then
				rig:reach(turns, chest, hand * grip * AttackPose.turn(pose.tool) * grip:Inverse() * AttackPose.vector(attack.off))
			end
			for _, d in tool:GetDescendants() do
				if d.ClassName == "Motor6D" and d.Name == "Body" then
					d.Transform = AttackPose.turn(pose.tool)
				end
			end
		end
		rig:apply(turns, 1, 1, if (attack.off and (hit or not attack.brace)) or attack.carry.left or info.bare then 1 else 0)
		settle()
		local count, hidden = 0, {}
		for _, p in character:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 0.95 then
				local held = tool and p.Parent == tool
				if held then
					count += 1
					for name, limb in made do
						if name ~= "HumanoidRootPart" and not HOLDS[name] then
							local deep = overlap(p, limb)
							if deep > 0.06 then
								hidden[name] = math.max(hidden[name] or 0, deep)
							end
						end
					end
				end
				local c = { p.CFrame:GetComponents() }
				local matrix = {}
				for i = 4, 12 do
					matrix[i - 3] = round(c[i])
				end
				local shape = p.Shape and p.Shape.Name
				table.insert(parts, {
					pos = { round(c[1]), round(c[2]), round(c[3]) }, matrix = matrix, size = { round(p.Size.X), round(p.Size.Y), round(p.Size.Z) },
					color = { math.round(p.Color.R * 255), math.round(p.Color.G * 255), math.round(p.Color.B * 255) },
					shape = if shape == "Block" then nil else shape, material = p.Material and p.Material.Name,
					transparency = if p.Transparency > 0 then p.Transparency elseif p.Material and p.Material.Name == "Glass" then 0.35 else nil,
				})
			end
		end
		table.insert(counts, count)
		for name, deep in hidden do
			print(`  {id} tier {tier}: {math.round(deep * 100) / 100} studs inside {name}`)
		end
		character:Destroy()
	end
	print(`{id}: {table.concat(counts, ", ")} pieces`)
	table.insert(lines, serde.encode("json", { parts = parts, cam = { at = { 0.9, 9, -58 }, look = { 0.9, 3.4, 0 }, fov = 9.2 }, sprites = {} }))
end
fs.writeFile(out, table.concat(lines, "\n") .. "\n")
