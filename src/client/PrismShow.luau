-- The opening of the Prismatic Chest, the seventh daily chest, for LootReveal's `grand`. Pressed, seven gems come up
-- round it, one for each day, each with a note and a beam into the chest; they close in and go into it, and it opens:
-- beams of all seven colors turn behind it, square waves run out over the screen, shards fly and keep falling.
-- Moving colors and flashes are left out with "Reduce flashing" and reduced motion.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Effects"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local LootReveal = require(script.Parent.LootReveal)
local Particles = require(script.Parent.Particles)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local PrismShow = {}

local COLORS: { Color3 } = {}
for i, rgb in Effects.Prism do
	COLORS[i] = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end
PrismShow.Colors = COLORS

local GEM = 0.2 -- seconds between two gems
local HOLD, CLOSE = 0.25, 0.45 -- the full ring turns, then goes into the chest
local BEAMS = 7 -- each shines both ways, so there are twice as many
local WAVES, WAVE, APART = 7, 1.1, 0.09 -- the square waves, seconds of each and between two
local RAIN = 0.55 -- seconds between two falls of splinters
local BEHIND = 3 -- as LootReveal: over its rays, under the chest, the words and the cards

-- The seven colors in a line that ends where it starts, so it can go round without a seam. `light` 0 to 1 toward white.
function PrismShow.spectrum(light: number?): ColorSequence
	local keys = {}
	for i = 0, #COLORS do
		table.insert(keys, ColorSequenceKeypoint.new(i / #COLORS, COLORS[i % #COLORS + 1]:Lerp(C.text, light or 0)))
	end
	return ColorSequence.new(keys)
end

-- the colors run through `object`; still with "Reduce flashing"
function PrismShow.paint(object: GuiObject, shine: Shine.Group, light: number?, speed: number?): UIGradient
	object.BackgroundColor3 = C.text
	local gradient = Ui.make("UIGradient", { Color = PrismShow.spectrum(light), Rotation = 20, Parent = object })
	if Shine.on() then
		shine.run(function(now)
			gradient.Rotation = now * (speed or 70) % 360
		end)
	end
	return gradient
end

-- a square on its corner, white in the middle
local function gem(parent: Instance, size: number, color: Color3): Frame
	local holder = Ui.clear({ Name = "Gem", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), ZIndex = 6, Parent = parent })
	for _, layer in { { 1, C.ink }, { 0.84, color }, { 0.5, color:Lerp(C.text, 0.55) }, { 0.22, C.text } } do
		local box = Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(layer[1] :: number, layer[1] :: number),
			Rotation = 45, BackgroundColor3 = layer[2] :: Color3, ZIndex = 6, Parent = holder }, 0)
		if layer[1] == 0.84 then
			Theme.glow(box, color, size * 0.7, 0.2)
		end
	end
	return holder
end

-- a thin beam from `from` to `to`
local function beam(parent: Instance, color: Color3, thick: number): (from: Vector2, to: Vector2, clear: number) -> ()
	local line = Ui.box({ Name = "Beam", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color:Lerp(C.text, 0.3), ZIndex = BEHIND, Parent = parent }, 0)
	return function(from, to, clear)
		local way = to - from
		line.Position = UDim2.fromOffset((from.X + to.X) / 2, (from.Y + to.Y) / 2)
		line.Size = UDim2.fromOffset(way.Magnitude, thick)
		line.Rotation = math.deg(math.atan2(way.Y, way.X))
		line.BackgroundTransparency = clear
	end
end

function PrismShow.new(root: Frame, at: Vector2, side: number, title: TextLabel): LootReveal.Grand
	local layer = Ui.clear({ Name = "Prism", Size = UDim2.fromScale(1, 1), ZIndex = BEHIND, Parent = root })
	local shine = Shine.group(layer)
	local middle = UDim2.fromOffset(at.X, at.Y)
	local small = side < 300
	local scale = if small then 0.56 else 1
	Ui.make("UIGradient", { Name = "Rainbow", Color = PrismShow.spectrum(0.35), Parent = title })
	title.TextColor3 = C.text

	-- the whole screen takes on the colors, faintly, moving across
	local wash = Ui.box({ Name = "Wash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(3, 3), BackgroundTransparency = 1, ZIndex = 1, Parent = root }, 0)
	PrismShow.paint(wash, shine, 0, 14)
	Anim.tween(wash, 0.6, { BackgroundTransparency = 0.86 })

	local charging: Frame? = nil
	local function charge(): number
		local ring = Ui.clear({ Name = "SevenGems", Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = root })
		charging = ring
		local size, far = side * 0.16, side * 0.66
		local gems, beams = {}, {}
		local full = #COLORS * GEM + HOLD
		local clock, lit = 0, 0
		local running: RBXScriptConnection
		running = RunService.RenderStepped:Connect(function(dt: number)
			if not ring.Parent then
				running:Disconnect()
				return
			end
			clock += dt
			while lit < #COLORS and clock >= lit * GEM do
				lit += 1
				gems[lit], beams[lit] = gem(ring, size, COLORS[lit]), beam(ring, COLORS[lit], if small then 4 else 7)
				Fx.play("reveal_step", 0.8 + lit * 0.11)
			end
			local close = math.clamp((clock - full) / CLOSE, 0, 1)
			local turned = clock * 0.5 + close ^ 2 * 5 -- faster and faster as they close in
			for i, one in gems do
				local age = clock - (i - 1) * GEM
				local grown = math.min(1, age / 0.16)
				local angle = (i - 1) / #COLORS * math.pi * 2 - math.pi / 2 + turned
				local out = far * (1.25 - 0.25 * grown) * (1 - close ^ 2)
				-- wider than tall, so the ring stays clear of the name over the chest
				local spot = at + Vector2.new(math.cos(angle) * out * 1.25, math.sin(angle) * out * 0.6)
				one.Position = UDim2.fromOffset(spot.X, spot.Y)
				local now = size * grown * (1 - close * 0.5)
				one.Size = UDim2.fromOffset(now, now)
				beams[i](spot, at, 0.75 - 0.45 * grown + 0.12 * math.sin(clock * 22 + i))
			end
		end)
		return full + CLOSE
	end

	local function burst()
		if charging then
			charging:Destroy()
		end
		Fx.play("reveal_show")
		Particles.screen("prism_burst", root, middle, { scale = scale, z = BEHIND })
		local long = side * 5
		local fan = Ui.clear({ Name = "Fan", Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = root })
		local beams: { Frame } = {}
		for i = 1, BEAMS do
			local one = Ui.box({ Name = "Beam", AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Size = UDim2.fromOffset(long, side * 0.2), Rotation = i / BEAMS * 180,
				BackgroundColor3 = COLORS[i], ZIndex = 2, Parent = fan }, 0)
			-- bright at the chest, gone at both ends
			Ui.make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.86),
				NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(0.7, 0.86), NumberSequenceKeypoint.new(1, 1) }), Parent = one })
			beams[i] = one
		end
		if not Shine.on() then
			return -- the colors stand still
		end
		Anim.tween(wash, 0.12, { BackgroundTransparency = 0.45 })
		task.delay(0.16, function()
			if wash.Parent then
				Anim.tween(wash, 0.9, { BackgroundTransparency = 0.8 })
			end
		end)
		local waves = {}
		for i = 1, WAVES do
			local wave = Ui.clear({ Name = "Wave", AnchorPoint = Vector2.new(0.5, 0.5), Position = middle, Rotation = 45, Visible = false, ZIndex = 2, Parent = root })
			local line = Ui.make("UIStroke", { Thickness = 10 * scale, Color = COLORS[i], ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter, Parent = wave })
			waves[i] = { frame = wave, line = line }
		end
		local started, rained = os.clock(), 0
		shine.run(function(now)
			local since = now - started
			for i, one in beams do
				-- they sweep open out of the chest, then turn, every other one a little wider by turns
				one.Rotation = i / BEAMS * 180 + since * 11 + 60 * (1 - math.min(1, since / 0.7)) ^ 3
				one.Size = UDim2.fromOffset(long * math.min(1, since / 0.35), side * (0.17 + 0.06 * math.sin(since * 1.7 + i * 1.8)))
			end
			for i, wave in waves do
				local t = (since - (i - 1) * APART) / WAVE
				wave.frame.Visible = t > 0 and t < 1
				if t > 0 and t < 1 then
					local reach = side * 3.4 * (1 - (1 - t) ^ 2)
					wave.frame.Size = UDim2.fromOffset(reach, reach)
					wave.line.Transparency = t ^ 1.5
				end
			end
			if since > 0.9 + rained * RAIN then
				rained += 1
				Particles.screen("prism_rain", root, middle, { scale = scale, z = BEHIND })
			end
		end)
	end
	return { charge = charge, burst = burst }
end

return PrismShow
