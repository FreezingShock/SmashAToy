-- Builds the Tool a player holds from the shared model data. The pieces hang from an invisible
-- handle by Motor6Ds ("Body", and one per moving group), which client/Attack turns.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AttackPose = require(ReplicatedStorage.Shared.AttackPose)
local Flush = require(ReplicatedStorage.Shared.Flush)
local TierLook = require(ReplicatedStorage.Shared.Models.TierLook)
local ToolModels = require(ReplicatedStorage.Shared.Models.ToolModels)
local Build = require(script.Parent.Build)

local ToolView = {}

local function join(name: string, from: BasePart, to: BasePart, pivot: CFrame)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = from
	motor.Part1 = to
	motor.C0 = from.CFrame:Inverse() * pivot
	motor.C1 = to.CFrame:Inverse() * pivot
	motor.Parent = to
end

-- `tier` is how far the weapon has climbed (Shared/Tiers), 0 when left out. `copied` is for a weapon that
-- waits in ReplicatedStorage until a client copies it: a WeldConstraint only settles its offset once it is
-- in the world, and by then the core has moved to the hand, so the pieces get Welds with the offset written in
function ToolView.new(info: any, tier: number?, copied: boolean?): Tool
	local attack = AttackPose.get(info.id)
	local tool = Instance.new("Tool")
	tool.Name = info.name
	tool.ToolTip = info.about
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, attack.grip, 0)
	tool:SetAttribute("SmashTool", info.id)
	tool:SetAttribute("Tier", tier or 0)
	local handle = Build.part(tool, {
		Name = "Handle",
		Size = Vector3.one * 0.4,
		CFrame = CFrame.identity,
		Transparency = 1,
		Anchored = false,
		CanCollide = false,
		CanQuery = false,
		Massless = true,
	})
	local core = handle:Clone()
	core.Name = "Core"
	core.Parent = tool
	-- the first piece of each group; the rest are welded to it
	local roots: { [string]: BasePart } = { Body = core }
	local welds: { { BasePart } } = {}
	for _, spec in TierLook.dress(ToolModels[info.id], tier or 0) do
		local group = spec.group or "Body"
		local part = Build.piece(tool, spec, CFrame.identity, 1)
		part.Anchored = false
		part.Massless = true
		local root = roots[group]
		if root then
			table.insert(welds, { root, part })
		else
			roots[group] = part
		end
	end
	-- before anything is joined, so that only the piece itself moves
	Flush.separate(tool:GetDescendants(), nil, true)
	for _, pair in welds do
		local weld: any = Instance.new(if copied then "Weld" else "WeldConstraint")
		if copied then
			weld.C0 = pair[1].CFrame:Inverse() * pair[2].CFrame
		end
		weld.Part0, weld.Part1 = pair[1], pair[2]
		weld.Parent = pair[2]
	end
	join("Body", handle, roots.Body, CFrame.new(0, attack.grip, 0))
	for name, root in roots do
		if name ~= "Body" then
			-- a group with no joint stays put, but can still be hidden
			local joint = attack.joints[name] or { at = { 0, 0, 0 } }
			join(name, roots[joint.parent or "Body"], root, CFrame.new(joint.at[1], joint.at[2], joint.at[3]))
		end
	end
	return tool
end

return ToolView
