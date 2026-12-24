-- A plain avatar, R6 or R15, for pictures of someone holding a weapon (film.luau, stages.luau).
--   local made = Avatar.new(character, "r15")      its limbs by name
--   Avatar.hold(made, tool, "r15")                 puts a Tool in the right hand, as Roblox does
--   local settle = Avatar.joints(character)        settle() puts every joined part where its joint says
local roblox = require("@lune/roblox")

return function(Mock: any): any
	local Avatar = {}
	local V, CF, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3

	function Avatar.new(character: any, kind: string): { [string]: any }
		local SKIN, SHIRT, PANTS, SHOE = Color3.fromRGB(255, 204, 153), Color3.fromRGB(61, 150, 235), Color3.fromRGB(52, 56, 90), Color3.fromRGB(240, 240, 250)
		local made: { [string]: any } = {}
		local function limb(name: string, size, color, clear: number?)
			local p = Mock.Instance.new("Part", character)
			p.Name, p.Size, p.Color, p.Transparency, p.Material = name, size, color, clear or 0, roblox.Enum.Material.SmoothPlastic
			made[name] = p
			return p
		end
		local function joint(name: string, a: string, b: string, c0, c1, class: string?)
			local m = Mock.Instance.new(class or "Motor6D", made[b])
			m.Name, m.Part0, m.Part1, m.C0, m.C1 = name, made[a], made[b], c0, c1
			m.Transform = CF.identity
		end
		limb("HumanoidRootPart", V.new(2, 2, 1), SKIN, 1)
		if kind == "r6" then
			limb("Torso", V.new(2, 2, 1), SHIRT)
			limb("Head", V.new(1.2, 1.2, 1.2), SKIN)
			limb("Right Arm", V.new(0.98, 2, 0.98), SKIN)
			limb("Left Arm", V.new(0.98, 2, 0.98), SKIN)
			limb("Right Leg", V.new(0.98, 2, 0.98), PANTS)
			limb("Left Leg", V.new(0.98, 2, 0.98), PANTS)
			-- Roblox's R6 joints are turned on their sides
			local flat, r, l = CF.Angles(-math.pi / 2, 0, math.pi), CF.Angles(0, math.pi / 2, 0), CF.Angles(0, -math.pi / 2, 0)
			joint("RootJoint", "HumanoidRootPart", "Torso", flat, flat)
			joint("Neck", "Torso", "Head", CF.new(0, 1, 0) * flat, CF.new(0, -0.5, 0) * flat)
			joint("Right Shoulder", "Torso", "Right Arm", CF.new(1, 0.5, 0) * r, CF.new(-0.5, 0.5, 0) * r)
			joint("Left Shoulder", "Torso", "Left Arm", CF.new(-1, 0.5, 0) * l, CF.new(0.5, 0.5, 0) * l)
			joint("Right Hip", "Torso", "Right Leg", CF.new(1, -1, 0) * r, CF.new(0.5, 1, 0) * r)
			joint("Left Hip", "Torso", "Left Leg", CF.new(-1, -1, 0) * l, CF.new(-0.5, 1, 0) * l)
		else
			limb("LowerTorso", V.new(1.9, 0.45, 0.98), PANTS)
			limb("UpperTorso", V.new(1.95, 1.55, 0.98), SHIRT)
			limb("Head", V.new(1.2, 1.2, 1.2), SKIN)
			local at = CF.new
			joint("Root", "HumanoidRootPart", "LowerTorso", at(0, -0.8, 0), at(0, 0, 0))
			joint("Waist", "LowerTorso", "UpperTorso", at(0, 0.2, 0), at(0, -0.78, 0))
			joint("Neck", "UpperTorso", "Head", at(0, 0.78, 0), at(0, -0.6, 0))
			for side, s in { Right = 1, Left = -1 } do
				limb(side .. "UpperArm", V.new(0.94, 1.1, 0.94), SHIRT)
				limb(side .. "LowerArm", V.new(0.9, 0.95, 0.9), SKIN)
				limb(side .. "Hand", V.new(0.92, 0.32, 0.92), SKIN)
				limb(side .. "UpperLeg", V.new(0.94, 1.15, 0.94), PANTS)
				limb(side .. "LowerLeg", V.new(0.9, 1.1, 0.9), PANTS)
				limb(side .. "Foot", V.new(0.94, 0.32, 1.05), SHOE)
				joint(side .. "Shoulder", "UpperTorso", side .. "UpperArm", at(s, 0.55, 0), at(-0.47 * s, 0.4, 0))
				joint(side .. "Elbow", side .. "UpperArm", side .. "LowerArm", at(0, -0.42, 0), at(0, 0.36, 0))
				joint(side .. "Wrist", side .. "LowerArm", side .. "Hand", at(0, -0.42, 0), at(0, 0.15, 0))
				joint(side .. "Hip", "LowerTorso", side .. "UpperLeg", at(0.5 * s, -0.2, 0), at(0, 0.45, 0))
				joint(side .. "Knee", side .. "UpperLeg", side .. "LowerLeg", at(0, -0.5, 0), at(0, 0.45, 0))
				joint(side .. "Ankle", side .. "LowerLeg", side .. "Foot", at(0, -0.5, 0), at(0, 0.1, 0))
			end
		end
		for _, x in { -0.27, 0.27 } do -- a face, so it is clear which way it looks
			local eye = limb("Eye" .. x, V.new(0.16, 0.34, 0.06), Color3.fromRGB(35, 36, 51))
			made["Eye" .. x] = eye
			joint("Face", "Head", "Eye" .. x, CF.new(x, 0.08, -0.6), CF.identity)
		end
		return made
	end

	function Avatar.hold(made: any, tool: any, kind: string)
		local hand = made.RightHand or made["Right Arm"]
		local gripAt = if kind == "r6" then CF.new(0, -1, 0) else CF.new(0, -0.15, 0)
		local grip = Mock.Instance.new("Weld", hand)
		grip.Name, grip.Part0, grip.Part1 = "RightGrip", hand, tool:FindFirstChild("Handle")
		grip.C0, grip.C1 = gripAt * CF.Angles(-math.pi / 2, 0, 0), tool.Grip
	end

	function Avatar.joints(character: any): () -> ()
		-- the engine's part of the job: put every joined part where its joint says ----------
		local joints, offsets = {}, {}
		for _, d in character:GetDescendants() do
			if d.ClassName == "Motor6D" or d.ClassName == "Weld" then
				table.insert(joints, d)
			elseif d.ClassName == "WeldConstraint" then
				table.insert(joints, d)
				offsets[d] = d.Part0.CFrame:Inverse() * d.Part1.CFrame
			end
		end
		local order, reached = {}, { [character:FindFirstChild("HumanoidRootPart")] = true }
		repeat
			local before = #order
			for _, j in joints do
				if reached[j.Part0] and not reached[j.Part1] then
					reached[j.Part1] = true
					table.insert(order, j)
				end
			end
		until #order == before
		return function()
			for _, j in order do
				local offset = offsets[j] or (j.C0 * (if j.ClassName == "Motor6D" then j.Transform or CF.identity else CF.identity) * j.C1:Inverse())
				j.Part1.CFrame = j.Part0.CFrame * offset
			end
		end
	end

	return Avatar
end
