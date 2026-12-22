-- lune run tools/ui-preview/rays <out.json> [soft|golden|bold] [seconds] [hour]     (from the game folder)
-- The sun rays (client/GodRays) seen from a few places, for world.mjs. A film steps `seconds` on.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local server, client, shared = Mock.loadProject(".")
Mock.run(server)
Mock.step(0.5)
local GodRays = Mock.require(client:FindFirstChild("GodRays"))
local Sunlight = Mock.require(shared:FindFirstChild("Sunlight"))
Sunlight.Default = process.args[2] or Sunlight.Default
Mock.require(shared:FindFirstChild("ParticleIds")).dapple.id = "preview"
if process.args[4] then
	Mock.game:GetService("Lighting").ClockTime = tonumber(process.args[4])
end
GodRays.init()

local views = {
	{ "spawn", V.new(-14, 8, 9), V.new(30, 11, -2) },
	{ "centre", V.new(20, 8, 8), V.new(46, 13, -3) },
	{ "garden", V.new(126, 7, 9), V.new(152, 12, -3) },
	{ "sunward", V.new(160, 7, 9), V.new(120, 17, -3) },
	{ "room", V.new(-24, 9, -64), V.new(3, 12, -106) },
	{ "room-pad", V.new(26, 13, -74), V.new(0, 9, -102) },
	{ "overhead", V.new(118, 6, 6), V.new(119, 24, 0) },
}
local parts = write.world(Mock.workspace)
local air = Mock.workspace.SunAir
local function rgb(c): string
	return `{math.round(c.R * 255)},{math.round(c.G * 255)},{math.round(c.B * 255)}`
end
local spots, lights = {}, {}
for i, view in views do
	local from = CF.lookAt(view[2], view[3])
	Mock.workspace.CurrentCamera.CFrame = from
	for _ = 1, math.ceil((tonumber(process.args[3]) or 1) * 20) do
		Mock.now += 0.05
		GodRays.update(0.05 + 0.02)
	end
	local rays, floor = {}, {}
	for _, d in air:GetDescendants() do
		if d:IsA("Beam") and d.Enabled then
			local fade = {}
			for _, key in d.Transparency.Keypoints do
				table.insert(fade, { key.Time, key.Value })
			end
			local a, b = air.Position + d.Attachment0.Position, air.Position + d.Attachment1.Position
			table.insert(rays, { from = { a.X, a.Y, a.Z }, to = { b.X, b.Y, b.Z }, w0 = d.Width0, w1 = d.Width1, part = d.TextureLength,
				bright = d.Brightness, color = rgb(d.Color.Keypoints[1].Value), fade = fade })
		elseif d:IsA("ImageLabel") then
			local gui = d.Parent
			local sheet, k = gui.Parent, gui.PixelsPerStud
			-- through the sheet's own turned face, so a wrong turn shows
			local at = sheet.CFrame * V.new(d.Position.X.Offset / k - sheet.Size.X / 2, sheet.Size.Y / 2 - d.Position.Y.Offset / k, sheet.Size.Z / 2)
			if d.Name == "Leaves" then
				table.insert(floor, { leaves = true, at = { sheet.Position.X, sheet.Position.Y + 0.025, sheet.Position.Z }, w = sheet.Size.X, h = sheet.Size.Y,
					x = d.Position.X.Offset / k, y = d.Position.Y.Offset / k, iw = d.Size.X.Offset / k, ih = d.Size.Y.Offset / k,
					alpha = 1 - d.ImageTransparency, color = rgb(d.ImageColor3), turn = d.Rotation })
				continue
			end
			table.insert(floor, { at = { at.X, at.Y, at.Z }, w = d.Size.X.Offset / k, h = d.Size.Y.Offset / k,
				alpha = 1 - d.ImageTransparency, color = rgb(d.ImageColor3), turn = d.Rotation })
		end
	end
	local c = write.round({ from:GetComponents() })
	spots[i] = { name = view[1], from = c, to = c, fov = 70 }
	lights[i] = { rays = rays, spots = floor }
end
fs.writeFile(process.args[1], serde.encode("json", { parts = parts, spots = spots, lights = lights }))
print(#parts, "parts", #lights[1].rays, "rays", #lights[1].spots, "spots")
