-- Finding a charm: where the Core lay a beam of light opens in the rarity's color, the charm spins up out
-- of it, turns to be looked at, and flies to its finder. The banner under it says which one it is.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Charms"))
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local Anim = require(script.Parent.Anim)
local CharmArt = require(script.Parent.CharmArt)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Particles = require(script.Parent.Particles)
local Ui = require(script.Parent.Ui)

local CharmFind = {}

local RISE, HOLD, FLY = 0.8, 2.4, 0.55 -- seconds
local SMALL, LARGE = 0.08, 0.26 -- studs a voxel, as it leaves the Core and at the top
local LOW, HIGH = 0.6, 3.4 -- studs over the floor
local BEHIND = 2.4 -- studs from the charm to the beam's middle, so the light never washes over the charm

type Find = { charm: CharmArt.Voxels, beam: BasePart, ring: BasePart, at: Vector3, face: number, color: Color3, age: number, away: boolean }
local finds: { Find } = {}

local function light(at: Vector3, color: Color3, height: number, transparency: number): BasePart
	local part = Instance.new("Part")
	part.Name = "CharmLight"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Shape, part.Material, part.Color, part.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, color, transparency
	part.Size = Vector3.new(height, 0.1, 0.1)
	-- a cylinder lies along X
	part.CFrame = CFrame.new(at + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	part.Parent = Workspace
	return part
end

local function wide(part: BasePart, across: number)
	part.Size = Vector3.new(part.Size.X, across, across)
end

local function out(t: number): number
	return 1 - (1 - math.clamp(t, 0, 1)) ^ 3
end

local function finish(index: number)
	local one = table.remove(finds, index) :: Find
	one.charm.model:Destroy()
	one.beam:Destroy()
	one.ring:Destroy()
end

local function step(dt: number)
	for i = #finds, 1, -1 do
		local one = finds[i]
		one.age += dt
		local up = out(one.age / RISE)
		local leaving = math.clamp((one.age - RISE - HOLD) / FLY, 0, 1)
		local still = Anim.reduced()
		local bob = if still then 0 else math.sin(one.age * 3) * 0.12 * up
		local spot = one.at + Vector3.new(0, LOW + (HIGH - LOW) * up + bob, 0)
		local cell = SMALL + (LARGE - SMALL) * up
		if leaving > 0 then
			if not one.away then
				one.away = true
				Fx.play("pickup", 0.8)
			end
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			spot = spot:Lerp(if root then root.Position else spot, leaving * leaving)
			cell *= 1 - leaving * 0.85
		end
		local turn = if still then 0 else (1 - up) * 9 + math.sin(one.age * 1.6) * 0.45
		CharmArt.move(one.charm, cell, CFrame.new(spot) * CFrame.Angles(0, one.face + turn, 0))
		local glow = up * (1 - leaving)
		wide(one.beam, math.max(0.05, 3.4 * glow))
		wide(one.ring, math.max(0.05, 6.4 * glow))
		if leaving >= 1 then
			Particles.play("collect", spot, { color = one.color })
			finish(i)
		end
	end
end

-- the server found charm `id` in the Core that lay `at`; `found` of its row are the player's now
function CharmFind.show(data: { id: string, at: Vector3, found: number, coins: number? })
	local charm = Charms.get(data.id)
	local row = charm and Charms.row(charm.rarity)
	if not charm or not row then
		return
	end
	local trim = Rarity.Info[charm.rarity].trim
	local color = Color3.fromRGB(trim[1], trim[2], trim[3])
	-- it faces whoever is looking
	local eye = if Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame.Position - data.at else Vector3.zAxis
	local face = math.atan2(eye.X, eye.Z)
	table.insert(finds, { charm = CharmArt.voxels(Workspace, data.id, SMALL, CFrame.new(data.at)), beam = light(data.at - Vector3.new(math.sin(face), 0, math.cos(face)) * BEHIND, color, 14, 0.7),
		ring = light(data.at, color, 0.12, 0.45), at = data.at, face = face, color = color, age = 0, away = false })
	Particles.play("unlock", data.at + Vector3.new(0, 1, 0), { color = color })
	Fx.play("charm_found")
	local full = data.found >= #row.charms
	local power = Charms.Powers[charm.perk]
	local gives = `{Charms.says(charm.perk, charm.amount)} {power.label}`
	if Hud.isPanelOpen() then -- the marquee would cover the window: a ticket says it once that is closed
		Hud.toast(`{charm.name}! {row.name} {data.found}/{#row.charms}` .. (if full then ", row complete" else ""), "good", { kind = "charm", charm = data.id, rarity = charm.rarity })
		return
	end
	Hud.banner({ kind = "charm", charm = data.id, rarity = charm.rarity, text = charm.name, level = if full then 3 else 2, seconds = RISE + HOLD,
		sub = if full then `{row.name} complete! Its powers are doubled` else `{gives}{if data.coins then ` and {Ui.coinText(data.coins)} coins` else ""}! {row.name} {data.found}/{#row.charms}` })
end

-- for the tests
function CharmFind.count(): number
	return #finds
end

RunService.RenderStepped:Connect(FrameCost.wrap("charmFind", step))

return CharmFind
