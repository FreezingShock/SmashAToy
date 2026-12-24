-- lune run tests/spawn_pad     The hall's spawn pad: one unseen SpawnLocation, nothing solid, the
-- moving voxels stay near the pad and the client moves them.
local Mock = require("./mock")

local function check(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

local server, client, shared = Mock.loadProject(".")
local left = Mock.Instance.new("SpawnLocation", Mock.workspace) -- the place file's own
Mock.run(server)
Mock.step(0.5)

check(left.Parent == nil, "the leftover SpawnLocation is removed")
local spawns = 0
for _, d in Mock.workspace:GetDescendants() do
	if d:IsA("SpawnLocation") then
		spawns += 1
		check(d.Transparency == 1, "the spawn itself is unseen")
	end
end
check(spawns == 1, "one spawn")

local Pad = Mock.require(shared:FindFirstChild("SpawnPad"))
local model
for _, d in Mock.workspace:GetDescendants() do
	if d.Name == "SpawnPad" and d:IsA("Model") then
		model = d
	end
end
check(model ~= nil, "the pad is built")
local count = 0
for _, part in model:GetChildren() do
	check(part.Anchored and not part.CanCollide, "nothing on the pad is solid")
	count += 1
end
check(count == #Pad.parts() + 1, "every voxel and the heart")
check(count < 200, "cheap enough for a phone")

for t = 0, 60, 0.7 do
	for _, spec in Pad.parts() do
		if Pad.Moving[spec.role] then
			local at, size, clear = Pad.pose(spec.role, spec.index, t)
			check(math.sqrt(at.X ^ 2 + at.Z ^ 2) <= Pad.Radius + 0.1, spec.role .. " stays over the pad")
			check(at.Y > 0.1 and size > 0 and clear >= 0 and clear <= 1, spec.role .. " pose")
		end
		Pad.paint(spec, t, false)
	end
end

check(#Mock.errors == 0, table.concat(Mock.errors, "\n"))
print("spawn_pad ok")
