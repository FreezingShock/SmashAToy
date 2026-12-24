-- How a thing stands on the upgrade podium, in UPGRADES and in an Arcade, and where the window's
-- camera is. Things are scaled to the size of a claw machine, so Shared/Morph can change them all.
-- The client only draws (Podium.luau, UpgradeStage.luau, GearStands.luau).
local UpgradeShow = {}

UpgradeShow.Floor = 1.8 -- the top of the podium
UpgradeShow.Middle = Vector3.new(0, 8.3, 1.6) -- what the camera turns around
UpgradeShow.Fov = 32

local BOX = Vector3.new(15.5, 15.5, 13) -- the space a thing may fill

export type Part = {
	cf: CFrame, size: { number }, color: { number }, material: string, shape: string?, transparency: number?,
	face: Vector3?, -- an eye or a mouth: which way it looks. Too fine for cubes, so it is drawn on them (MorphLod.drawn)
	side: number?, -- which of several faces it belongs to
	loose: boolean?, -- what a tier hangs around it: not counted in its size, so a thing never shrinks
}

-- pieces written as in ToolModels, as parts in their own space
function UpgradeShow.fromSpecs(specs: { any }): { Part }
	local out = {}
	for i, spec in specs do
		local at, rot = spec[2], spec.rot or { 0, 0, 0 }
		out[i] = {
			cf = CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])),
			size = spec[1], color = spec[3], material = spec[4], shape = spec[5], loose = spec.name == "Tier", transparency = spec.clear,
			face = if spec.face then Vector3.new(spec.face[1], spec.face[2], spec.face[3]) else nil, side = spec.side,
		}
	end
	return out
end

-- small and right in front of the head
local function onFace(head: BasePart, part: BasePart): boolean
	local at, size = head.CFrame:PointToObjectSpace(part.Position), part.Size
	return math.max(size.X, size.Y, size.Z) < 0.5 and at.Z < -0.45 and math.abs(at.X) < 0.6 and math.abs(at.Y) < 0.5
end

-- the parts of a built model that can be seen
function UpgradeShow.fromModel(model: Instance): { Part }
	local out = {}
	local head = model:FindFirstChild("Head", true) :: BasePart?
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
			local size, color = part.Size, part.Color
			table.insert(out, {
				cf = part.CFrame, size = { size.X, size.Y, size.Z }, color = { color.R * 255, color.G * 255, color.B * 255 },
				material = part.Material.Name, transparency = part.Transparency, loose = part.Name == "Halo",
				face = if head and part ~= head and onFace(head, part) then head.CFrame.LookVector else nil,
			})
		end
	end
	return out
end

local function bounds(parts: { Part }): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		if part.loose then
			continue
		end
		local x, y, z = part.cf.XVector * part.size[1], part.cf.YVector * part.size[2], part.cf.ZVector * part.size[3]
		local half = Vector3.new(math.abs(x.X) + math.abs(y.X) + math.abs(z.X), math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
			math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)) / 2
		low, high = low:Min(part.cf.Position - half), high:Max(part.cf.Position + half)
	end
	return low, high
end

-- Turns the front to the camera, scales to the podium and stands it there. Things made to point
-- forward, like a rocket launcher, are shown from the side.
function UpgradeShow.fit(parts: { Part }): { Part }
	local low, high = bounds(parts)
	local box = high - low
	-- a flat thing is tipped up to show its face
	local tip = CFrame.Angles(math.rad(if box.Y < box.X * 0.3 and box.Y < box.Z * 0.3 then 62 else 0), 0, 0)
	local turn = tip * CFrame.Angles(0, math.rad(if box.Z > box.X * 1.15 then 250 else 200), 0)
	local turned = {}
	for i, part in parts do
		local new = table.clone(part)
		new.cf = turn * part.cf
		new.face = part.face and turn:VectorToWorldSpace(part.face)
		turned[i] = new
	end
	low, high = bounds(turned)
	box = high - low
	local scale = math.min(BOX.X / box.X, BOX.Y / box.Y, BOX.Z / box.Z)
	local foot = Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2)
	-- small flat things float a little instead of lying at the bottom of the view
	local lift = UpgradeShow.Floor + math.max(0, (11 - box.Y * scale) * 0.5)
	for _, part in turned do
		part.cf = CFrame.new((part.cf.Position - foot) * scale + Vector3.new(0, lift, UpgradeShow.Middle.Z)) * part.cf.Rotation
		part.size = { part.size[1] * scale, part.size[2] * scale, part.size[3] * scale }
	end
	return turned
end

-- where the camera is and looks when nothing is happening: a slow sway across the front
function UpgradeShow.view(seconds: number, aspect: number, still: boolean): (Vector3, Vector3)
	local turn = if still then 0 else math.sin(seconds * 0.55) * 0.62
	local tall = 2 * math.tan(math.rad(UpgradeShow.Fov / 2)) -- studs seen per stud of distance
	local reach = math.max(17 / (tall * aspect), 21.5 / tall) + 4
	return UpgradeShow.Middle + Vector3.new(math.sin(turn) * reach, reach * 0.2, math.cos(turn) * reach), UpgradeShow.Middle
end

return UpgradeShow
