-- lune run tests/attacks
-- Every weapon's attack: the data is sound, the weapon really meets the toy at the moment of the
-- hit on both kinds of body, and the pose is given back afterwards.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local V, CF = roblox.Vector3, roblox.CFrame
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, client, shared = Mock.loadProject(root)
client.Parent = Mock.game:GetService("ReplicatedStorage")
local function get(parent: any, name: string): any
	return Mock.require(parent:FindFirstChild(name))
end
local AttackPose, Tools, Config = get(shared, "AttackPose"), get(shared, "Tools"), get(shared, "Config")
local ToolModels = get(shared:FindFirstChild("Models"), "ToolModels")

local Combo, Effects = get(shared, "Combo"), get(shared, "Effects")

-- the moves of a weapon: a good stretch of its combos, or the few it has
local function movesOf(attack: any): { any }
	if not attack.combo then
		return attack.moves
	end
	local out = {}
	for n = 0, attack.combo.length * 6 - 1 do
		out[n + 1] = Combo.strike(attack, n).move
	end
	return out
end

-- the data ----------------------------------------------------------------------
for _, tool in Tools.List do
	local attack, id = AttackPose.get(tool.id), tool.id
	check(attack.hit >= 0.05 and attack.hit <= 0.6, id .. " hits soon after the press")
	if tool.cooldown == 0 and tool.delay == 0 then
		check(attack.hit < tool.interval, id .. " hits before it can be swung again")
	end
	local groups = { Body = true }
	for tier = 0, 5 do -- some parts only come with a later stage
		for _, spec in ToolModels.dressed(id, tier) do
			groups[spec.group or "Body"] = true
		end
	end
	local known = {}
	for _, channel in AttackPose.Channels do
		known[channel] = true
	end
	for name, joint in attack.joints do
		check(groups[name], `{id} has pieces for the joint {name}`)
		check(not joint.parent or attack.joints[joint.parent], `{id} joint {name} hangs from a real joint`)
		known[name] = true
	end
	for name in attack.spins or {} do
		check(attack.joints[name], `{id} spins a real joint, {name}`)
	end
	for name in attack.idle or {} do
		check(attack.joints[name], `{id} always turns a real joint, {name}`)
	end
	for _, name in { attack.aura or false, attack.work or false, attack.trail and attack.trail.sheds or false } do
		check(not name or Effects.List[name][1].rate, `{id} sheds an effect that loops, {name}`)
	end
	for name in attack.hide or {} do
		check(groups[name], `{id} hides a real group, {name}`)
	end
	check(#ToolModels[id] <= 60, id .. " is light enough for a phone")
	check((attack.combo ~= nil) == (tool.kind == "swing"), id .. " fights in combos if it is swung")
	for _, move in movesOf(attack) do
		local last = 0
		for _, key in move do
			check(key[1] > last, id .. " keys are in order")
			last = key[1]
			for channel in key[2] do
				check(known[channel], `{id} poses something that exists: {channel}`)
			end
		end
		check(last >= attack.hit, id .. " keeps moving until the hit")
	end
end

-- on a body -----------------------------------------------------------------------
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Parent = Mock.game:GetService("Players")
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player

local function body(kind: string): any
	local character = Mock.Instance.new("Model", Mock.workspace)
	local function part(name: string)
		local p = Mock.Instance.new("Part", character)
		p.Name = name
		return p
	end
	local function joint(name: string, a, b, c0, c1)
		local m = Mock.Instance.new("Motor6D", b)
		m.Name, m.Part0, m.Part1, m.C0, m.C1, m.Transform = name, a, b, c0, c1, CF.identity
	end
	local base = part("HumanoidRootPart")
	local hand
	if kind == "r6" then
		local flat, r = CF.Angles(-math.pi / 2, 0, math.pi), CF.Angles(0, math.pi / 2, 0)
		local torso = part("Torso")
		hand = part("Right Arm")
		joint("RootJoint", base, torso, flat, flat)
		joint("Right Shoulder", torso, hand, CF.new(1, 0.5, 0) * r, CF.new(-0.5, 0.5, 0) * r)
		joint("Left Shoulder", torso, part("Left Arm"), CF.new(-1, 0.5, 0) * r:Inverse(), CF.new(0.5, 0.5, 0) * r:Inverse())
	else
		local low, high, upper, lower = part("LowerTorso"), part("UpperTorso"), part("RightUpperArm"), part("RightLowerArm")
		hand = part("RightHand")
		joint("Root", base, low, CF.new(0, -0.8, 0), CF.identity)
		joint("Waist", low, high, CF.new(0, 0.2, 0), CF.new(0, -0.78, 0))
		joint("RightShoulder", high, upper, CF.new(1, 0.55, 0), CF.new(-0.47, 0.4, 0))
		joint("RightElbow", upper, lower, CF.new(0, -0.42, 0), CF.new(0, 0.36, 0))
		joint("RightWrist", lower, hand, CF.new(0, -0.42, 0), CF.new(0, 0.15, 0))
		local leftUpper, leftLower, leftHand = part("LeftUpperArm"), part("LeftLowerArm"), part("LeftHand")
		joint("LeftShoulder", high, leftUpper, CF.new(-1, 0.55, 0), CF.new(0.47, 0.4, 0))
		joint("LeftElbow", leftUpper, leftLower, CF.new(0, -0.42, 0), CF.new(0, 0.36, 0))
		joint("LeftWrist", leftLower, leftHand, CF.new(0, -0.42, 0), CF.new(0, 0.15, 0))
	end
	return character, hand
end

local Attack = get(client, "Attack")
Attack.init()
for _, kind in { "r6", "r15" } do
	for _, tool in Tools.List do
		local character, hand = body(kind)
		player.Character = character
		local held = if tool.bare then nil else get(server, "ToolView").new(tool)
		if held then
			held.Parent = character
		end
		if held then
			local grip = Mock.Instance.new("Weld", hand)
			grip.Name = "RightGrip"
			grip.C0, grip.C1 = CF.new(0, -0.5, 0) * CF.Angles(-math.pi / 2, 0, 0), held.Grip
		end
		character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(0, 3, 0)
		Mock.workspace.CurrentCamera.CFrame = CF.new(0, 5, 10)
		Mock.step(0.3)
		local attack = AttackPose.get(tool.id)
		local target = V.new(1, 4, -9)
		local body = if kind == "r6" then character.Torso.RootJoint else character.LowerTorso.Root
		-- how far the body is from standing in its own place
		local function away(): number
			local x, y, z = body.Transform:ToOrientation()
			return body.Transform.Position.Magnitude + math.abs(x) + math.abs(y) + math.abs(z)
		end
		local combo = attack.combo
		for swing = 1, if combo then combo.length * 4 else #attack.moves do
			local from, strike, at = nil, nil, target
			if combo then
				strike = swing - 1
				local way = CF.Angles(0, math.rad((Combo.place(combo, strike))), 0) * V.new(0, 0, 1)
				from = V.new(1, 3, -12) + way * 18
				at = V.new(1, 1 + strike % 5 * 2.2, -12) + way * 3 -- low, high, and on that side of the toy
				if tool.bare then -- the game aims punches level with the player
					at = V.new(at.X, 2.6 + strike % 4 * 0.5, at.Z)
				end
			end
			Attack.play(character, tool, at, 1, from, strike)
			Mock.step(attack.hit - 0.01, (attack.hit - 0.01) / 24)
			Mock.step(0.0099, 0.0099) -- to the very moment of the hit
			local miss = (Attack.point(character, "tip").Position - at).Magnitude
			check(attack.far or miss < 0.5, `{tool.id} swing {swing} meets the toy on {kind}, off by {miss}, {combo and Combo.strike(attack, strike).kind} at {at}`)
			if combo then
				local where = Attack.from(character)
				check(where.Y > 2.2, `{tool.id} swing {swing} stays above the floor on {kind}`)
				if tool.bare then
					-- upright and square to the toy, never bent down toward the floor
					local frame = character.HumanoidRootPart.CFrame * body.C0 * body.Transform * body.C0:Inverse()
					local ahead = ((at - where) * V.new(1, 0, 1)).Unit
					check(frame.UpVector.Y > 0.97, `{tool.id} swing {swing} stands upright on {kind}, {frame.UpVector.Y}`)
					check(frame.LookVector:Dot(ahead) > 0.6, `{tool.id} swing {swing} faces the toy on {kind}, {frame.LookVector:Dot(ahead)}`)
				end
				check((where - V.new(1, where.Y, -12)).Magnitude > 2, `{tool.id} swing {swing} stays out of the middle of the toy on {kind}`)
			end
			Mock.step(math.max(0, tool.interval - attack.hit))
		end
		local longest = 0
		for _, move in movesOf(attack) do
			longest = math.max(longest, AttackPose.length(move))
		end
		Mock.step(math.max(longest, Combo.wait(tool.interval)) + 1.1)
		check(away() < 1e-3, `{tool.id} stands still again after its combo on {kind}`)
		if combo then
			-- the same with no toy anywhere: every strike moves the body, stays close, and ends standing
			local seen, kinds = 0, {}
			for strike = 0, combo.length * 2 - 1 do
				Attack.play(character, tool, nil, 1, nil, strike)
				Mock.step(attack.hit, 1 / 240)
				local where = Attack.from(character)
				check((where - V.new(0, 3, 0)).Magnitude < 9, `{tool.id} strike {strike} in the air stays by the player on {kind}`)
				seen += if away() > 0.2 then 1 else 0
				kinds[Combo.strike(attack, strike).kind] = true
				Mock.step(tool.interval - attack.hit)
			end
			local different = 0
			for _ in kinds do
				different += 1
			end
			check(seen == combo.length * 2, `{tool.id} moves the whole body in the air on {kind}`)
			check(different >= 4, `{tool.id} mixes its strikes, {different} kinds`)
			Mock.step(Combo.wait(tool.interval) + 1.1)
			check(away() < 1e-3, `{tool.id} stands still again after an air combo on {kind}`)
		end
		for _, d in character:GetDescendants() do
			if d.Name == "RootJoint" or d.Name == "Root" then
				check((d.Transform.Position).Magnitude < 1e-3, `{tool.id} gives the body back on {kind}`)
			end
		end
		character:Destroy()
		Mock.step(0.1)
	end
end

print(`OK: {passed} attack checks passed`)
process.exit(0)
