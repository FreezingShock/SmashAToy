-- What the rebirth area has besides its parts, for world.js: its lamps, its glow pictures, and the
-- emitters of Effects.List.cosmos_* as small voxels, each star at its own moment of swelling and
-- fading. Call it once the room (client/Cosmos) stands in the mock workspace.
local roblox = require("@lune/roblox")
local write = require("./write")
local CF = roblox.CFrame

local function rgb(c: any): { number }
	return write.round({ c.R * 255, c.G * 255, c.B * 255 })
end

return function(Mock: any)
	local sprinkle, lamps, glows = {}, {}, {}
	math.randomseed(4)
	for _, volume in Mock.workspace:GetDescendants() do
		local emitter = volume.Name == "ParticleVolume" and volume:FindFirstChildOfClass("ParticleEmitter")
		if emitter and volume.Size.X > 150 then
			local life = (emitter.Lifetime.Min + emitter.Lifetime.Max) / 2
			local color = emitter.Color.Keypoints[1].Value
			for _ = 1, emitter.Rate * life do
				local size = volume.Size
				table.insert(sprinkle, {
					at = volume.CFrame * CF.new((math.random() - 0.5) * size.X, (math.random() - 0.5) * size.Y, (math.random() - 0.5) * size.Z),
					life = life, phase = math.random(), size = emitter.Size.Keypoints[2].Value * 0.34, color = rgb(color),
				})
			end
		end
	end
	local folder = Mock.workspace:FindFirstChild("Cosmos", true)
	for _, thing in folder:GetDescendants() do
		if thing.ClassName == "PointLight" then
			local at = thing.Parent.Position
			table.insert(lamps, { at = { at.X, at.Y, at.Z }, color = rgb(thing.Color), range = thing.Range, brightness = thing.Brightness })
		elseif thing.Name == "Glow" and thing.ClassName == "SurfaceGui" then
			local picture = thing:FindFirstChildOfClass("ImageLabel")
			table.insert(glows, { cf = write.round({ thing.Parent.CFrame:GetComponents() }), wide = thing.Parent.Size.X, color = rgb(picture.ImageColor3), clear = picture.ImageTransparency })
		end
	end
	return {
		lamps = lamps,
		glows = glows,
		sprinkled = function(now: number): { any }
			local parts = {}
			for _, star in sprinkle do
				local t = (now / star.life + star.phase) % 1
				local size = star.size * (if t < 0.3 then t / 0.3 else (1 - t) / 0.7)
				table.insert(parts, { cf = write.round({ star.at:GetComponents() }), size = { size, size, size }, color = star.color, m = "Neon" })
			end
			return parts
		end,
	}
end
