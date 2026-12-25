-- The one place particles are made. Effects are named in src/shared/Effects.luau.
--   Particles.play("grab", position, { color = color })      a burst in the world
--   local handle = Particles.attach("carry", part, opts)    loops on a part until handle:stop()
--   Particles.screen("perfect", gui, UDim2.fromScale(x, y), opts)   flat, on a screen
-- opts, all optional: color, accent (Color3), rarity, trait (ids), tier (1-7), scale, amount,
-- glow (1 or less: how strongly the glowing layers shine), z (on a screen: their ZIndex, 50 by itself),
-- way (the direction that layers marked `ahead` fly in), at (attach only: where on the part, in its own space),
-- on (attach only: an attachment of the caller's to follow instead).
-- A looping effect can be turned down or up: handle.rate(0) rests it, handle.rate(1) is full.
-- Follows the Particles and Reduce flashing settings, and keeps a budget so phones stay smooth.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameCost = require(Shared:WaitForChild("FrameCost"))
local Effects = require(Shared:WaitForChild("Effects"))
local ParticleIds = require(Shared:WaitForChild("ParticleIds"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Traits = require(Shared:WaitForChild("Traits"))

local Settings = require(script.Parent.Settings)

local Particles = {}

export type Options = {
	color: Color3?, accent: Color3?, rarity: string?, trait: string?, tier: number?, scale: number?, amount: number?, glow: number?,
	white: Color3?, -- what layers with the tint "white" get instead
	z: number?, way: Vector3?, at: Vector3?, on: (Attachment | BasePart)?,
}
export type Handle = { stop: (Handle) -> (), rate: (number) -> () }

local SLOTS = 4 -- emitters kept ready for each layer
local PHONE_BUDGET, BUDGET = 260, 700 -- particles alive at once before bursts thin out
local WEAPON_LOW = 0.6 -- what weapons' effects keep of the Low setting: they go off all the time
local SCREEN_MAX = 120 -- pictures on a screen at once

local anchor: Part? = nil
local pools: { [any]: { any } } = {}
local alive = 0
local looping: { [any]: boolean } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function colors(name: string, opts: Options): (Color3, Color3)
	local main, accent = opts.color, opts.accent
	local trait = opts.trait and Traits.get(opts.trait)
	if trait then
		main = main or rgb(trait.color)
		accent = accent or rgb(trait.look.aura.cycle[2])
	end
	local info = opts.rarity and Rarity.Info[opts.rarity]
	if info then
		main = main or rgb(info.trim)
	end
	local color = main or rgb(Effects.Colors[name] or Effects.Colors.default)
	return color, accent or color:Lerp(Color3.new(1, 1, 1), 0.55)
end

local function tintOf(layer: any, main: Color3, accent: Color3, white: Color3?): Color3
	if layer.tint == "main" then
		return main
	elseif layer.tint == "accent" then
		return accent
	elseif layer.tint == "white" then
		return white or Color3.new(1, 1, 1)
	end
	return rgb(layer.tint)
end

local function texture(sprite: string): string
	local entry = ParticleIds[sprite]
	return if entry.id ~= "" then entry.id else entry.fallback
end

Particles.picture = texture -- for something that is drawn with one but is no particle

local function sequence(values: { number }, scale: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, values[1] * scale),
		NumberSequenceKeypoint.new(0.3, values[2] * scale),
		NumberSequenceKeypoint.new(1, values[3] * scale),
	})
end

-- everything about an emitter that never changes between plays
local function emitterFor(layer: any): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = texture(layer.sprite)
	e.Lifetime = NumberRange.new(layer.life[1], layer.life[2])
	e.SpreadAngle = Vector2.new(layer.spread, layer.spread)
	e.Drag = layer.drag
	e.Transparency = sequence(layer.fade, 1)
	e.LightEmission = layer.light
	e.LightInfluence = 0
	e.LockedToPart = layer.locked == true
	e.ZOffset = layer.z or (if layer.sprite == "glow" then -1 else 0.5)
	e.RotSpeed = NumberRange.new(-layer.spin, layer.spin)
	e.Rotation = if layer.sprite == "ring" or layer.along then NumberRange.new(0) else NumberRange.new(0, 360)
	if layer.along then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(90)
	elseif layer.flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	end
	if layer.flip then
		e.Squash = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.25, 1.2),
			NumberSequenceKeypoint.new(0.5, -0.4),
			NumberSequenceKeypoint.new(0.75, 1.2),
			NumberSequenceKeypoint.new(1, 0),
		})
	end
	return e
end

-- what a play changes: color and how big it all is
local function paint(e: ParticleEmitter, layer: any, color: Color3, scale: number, glow: number?)
	if layer.light >= 0.5 then
		local shine, fade = glow or 1, layer.fade
		e.LightEmission = layer.light * shine
		e.Transparency = sequence({ 1 - (1 - fade[1]) * shine, 1 - (1 - fade[2]) * shine, 1 - (1 - fade[3]) * shine }, 1)
	end
	e.Color = ColorSequence.new(color)
	e.Size = sequence(layer.size, scale)
	e.Speed = NumberRange.new(layer.speed[1] * scale, layer.speed[2] * scale)
	e.Acceleration = Vector3.new(0, layer.pull * scale, 0)
end

local function invisible(name: string, size: Vector3, position: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = size
	p.Position = position
	p.Parent = Workspace
	return p
end

local function slotFor(layer: any): any
	if not anchor or not anchor.Parent then
		anchor = invisible("ParticleAnchor", Vector3.one, Vector3.new(0, -200, 0))
		pools = {}
	end
	local pool = pools[layer]
	if not pool then
		pool = {}
		pools[layer] = pool
	end
	local now, oldest = os.clock(), nil
	for _, slot in pool do
		if slot.free <= now then
			return slot
		end
		if not oldest or slot.free < oldest.free then
			oldest = slot
		end
	end
	-- places that go off together need an emitter each; one that is reused leaves its particles behind
	local spots = layer.spots
	if #pool >= (if spots and not spots.every then math.max(SLOTS, spots.n) else SLOTS) then
		return oldest
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = anchor
	local emitter = emitterFor(layer)
	emitter.Parent = attachment
	local slot = { attachment = attachment, emitter = emitter, free = 0 }
	table.insert(pool, slot)
	return slot
end

function Particles.phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- the Low setting: whatever else lights up a weapon or a hit is left out too
function Particles.low(): boolean
	local setting = Settings.get("particles")
	return setting > 0 and setting < 1
end

-- how much of a layer the Particles setting leaves
local function level(name: string, layer: any): number
	local setting = Settings.get("particles")
	if not Effects.Weapon[name] or not Particles.low() then
		return setting
	elseif layer.extra then
		return 0
	end
	return if layer.locked then setting else setting * WEAPON_LOW -- a glow that is held blinks if it gets thinner
end

local function budget(): number
	return if Particles.phone() then PHONE_BUDGET else BUDGET
end

local paced = 1

-- slow motion (client/FinalSmash): every burst, those in the air too, runs at `rate` of full speed
function Particles.pace(rate: number)
	if rate == paced then
		return
	end
	paced = rate
	for _, pool in pools do
		for _, slot in pool do
			slot.emitter.TimeScale = rate
		end
	end
end

-- how many of `count` particles the i-th of `places` gets, so thinning out spares no place twice
local function share(count: number, places: number, i: number): number
	return math.floor(count * i / places + 0.5) - math.floor(count * (i - 1) / places + 0.5)
end

-- the frame a layer is laid out in: as the camera sees it, flat on the floor, or facing `way`
local UPWARD = CFrame.Angles(-math.pi / 2, 0, 0) -- turns "up" to straight ahead
local function laid(layer: any, at: CFrame, way: Vector3?): CFrame
	if layer.floor then
		return at * UPWARD
	elseif layer.ahead and way and way.Magnitude > 0.01 then
		local frame = CFrame.lookAt(at.Position, at.Position + way, if math.abs(way.Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
		return if layer.spots then frame else frame * UPWARD
	end
	return at
end

local function burst(layer: any, middle: CFrame, color: Color3, scale: number, amount: number, glow: number?, way: Vector3?)
	local at = laid(layer, middle, way)
	local spots = Effects.spots(layer)
	local count = math.max(1, math.floor(layer.n * #spots * amount + 0.5))
	if alive > budget() then
		count = math.max(1, math.floor(count * 0.3))
	end
	for i, spot in spots do
		local n = share(count, #spots, i)
		if n < 1 then
			continue
		end
		local function go()
			alive += n
			task.delay(layer.life[2], function()
				alive -= n
			end)
			local slot = slotFor(layer)
			slot.emitter.TimeScale = paced
			slot.free = os.clock() + layer.life[2]
			if layer.spots then
				local lift = CFrame.Angles(math.rad(layer.lift or 0), 0, 0) -- out of the plane they lie in, toward its front
				slot.attachment.WorldCFrame = at * CFrame.new(spot.x * scale, spot.y * scale, 0) * CFrame.Angles(0, 0, -math.rad(spot.way)) * lift
			elseif layer.ahead then
				slot.attachment.WorldCFrame = at
			else
				slot.attachment.WorldPosition = at.Position
			end
			paint(slot.emitter, layer, color, scale, glow)
			slot.emitter:Emit(n)
		end
		if spot.wait > 0 then
			task.delay(spot.wait, go)
		else
			go()
		end
	end
end

local function skipped(layer: any, tier: number): boolean
	return (layer.flash and Settings.on("calm")) or (layer.tier ~= nil and tier < layer.tier)
end

function Particles.play(name: string, position: Vector3, options: Options?)
	local effect = Effects.List[name]
	assert(effect, "no particle effect called " .. tostring(name))
	local opts: Options = options or {}
	local setting = Settings.get("particles")
	if setting <= 0 then
		return
	end
	local main, accent = colors(name, opts)
	local tier = opts.tier or 1
	local scale = opts.scale or 1
	local amount = opts.amount or 1
	if opts.tier then -- rarer prizes go off bigger
		scale *= 0.82 + tier * 0.06
		amount *= 0.65 + tier * 0.12
	end
	-- places are laid out as the camera sees them now, but upright
	local look = Workspace.CurrentCamera.CFrame.LookVector
	local at = CFrame.new(position) * CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
	for _, layer in effect do
		local left = level(name, layer)
		if layer.n and left > 0 and not skipped(layer, tier) then
			local color = tintOf(layer, main, accent, opts.white)
			if layer.delay then
				task.delay(layer.delay, burst, layer, at, color, scale, amount * left, opts.glow, opts.way)
			else
				burst(layer, at, color, scale, amount * left, opts.glow, opts.way)
			end
		end
	end
end

-- Loops on a part, following it. Always returns a handle, even with particles off.
function Particles.attach(name: string, part: BasePart, options: Options?): Handle
	local effect = Effects.List[name]
	assert(effect, "no particle effect called " .. tostring(name))
	local opts: Options = options or {}
	local main, accent = colors(name, opts)
	local scale = opts.scale or 1
	local tier = opts.tier or 1
	local made: { Instance } = {}
	local running: { { emitter: ParticleEmitter, rate: number, life: number, layer: any } } = {}
	local followers: { any } = {}
	local follow: RBXScriptConnection? = nil
	for _, layer in effect do
		if layer.rate and not skipped(layer, tier) then
			local emitter = emitterFor(layer)
			paint(emitter, layer, tintOf(layer, main, accent, opts.white), scale)
			local holder: Instance
			if layer.radius or layer.box then
				local box = layer.box
				local size = if box
					then Vector3.new(box[1], box[2], box[3]) * scale
					else Vector3.one * (layer.radius * 2 * scale)
				local offset = Vector3.new(0, -(layer.drop or 0) * scale, 0)
				local volume = invisible("ParticleVolume", size, part.Position + offset)
				emitter.Shape = if box then Enum.ParticleEmitterShape.Box else Enum.ParticleEmitterShape.Sphere
				emitter.ShapeStyle = if box
					then Enum.ParticleEmitterShapeStyle.Volume
					else Enum.ParticleEmitterShapeStyle.Surface
				if not box then
					emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
					emitter.SpreadAngle = Vector2.zero
				end
				table.insert(followers, { volume = volume, part = part, offset = offset })
				holder = volume
			elseif opts.on then
				holder = opts.on
			else
				holder = Instance.new("Attachment")
				if opts.at then
					(holder :: Attachment).Position = opts.at
				end
				holder.Parent = part
			end
			emitter.Rate = layer.rate * (opts.amount or 1) * level(name, layer)
			emitter.Enabled = emitter.Rate > 0
			emitter.Parent = holder
			table.insert(made, if holder == opts.on then emitter else holder)
			table.insert(running, { emitter = emitter, rate = layer.rate * (opts.amount or 1), life = layer.life[2], layer = layer })
		end
	end
	local handle = { share = 1, name = name }
	handle.running = running
	function handle.rate(share: number)
		if share == handle.share then
			return
		end
		handle.share = share
		for _, one in running do
			one.emitter.Rate = one.rate * share * level(name, one.layer)
			one.emitter.Enabled = one.emitter.Rate > 0
		end
	end
	function handle.stop()
		if not looping[handle] then
			return
		end
		looping[handle] = nil
		if follow then
			follow:Disconnect()
		end
		local longest = 0
		for _, one in running do
			one.emitter.Enabled = false
			longest = math.max(longest, one.life)
		end
		task.delay(longest, function()
			for _, holder in made do
				holder:Destroy()
			end
		end)
	end
	looping[handle] = true
	if #followers > 0 then
		-- emitting volumes are parts of their own, so keep them with the part they belong to
		follow = RunService.RenderStepped:Connect(function()
			if not part.Parent then
				handle.stop()
				return
			end
			for _, one in followers do
				one.volume.Position = one.part.Position + one.offset
			end
		end)
	end
	return handle :: any
end

Settings.changed(function(id)
	if id == "particles" then
		for handle in looping do
			for _, one in handle.running do
				one.emitter.Rate = one.rate * handle.share * level(handle.name, one.layer)
				one.emitter.Enabled = one.emitter.Rate > 0
			end
		end
	end
end)

-- flat, on screen --------------------------------------------------------------------

local bits: { any } = {} -- those whose turn is still to come have no picture yet
local pictures = 0
local spare: { [string]: { GuiObject } } = {}
local stepping: RBXScriptConnection? = nil

local function picture(sprite: string): GuiObject
	local free = spare[sprite]
	local object = free and table.remove(free)
	if object then
		return object
	end
	local id = ParticleIds[sprite].id
	if id ~= "" then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = id
		return image
	end
	-- before the upload: a dot, a square or an outline drawn by Roblox itself
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	if sprite == "ring" then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 5
		stroke.Parent = frame
	end
	if sprite == "ring" or sprite == "glow" or sprite == "puff" or sprite == "coin" then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	return frame
end

local function show(bit: any, fade: number)
	local object = bit.object :: any
	if object:IsA("ImageLabel") then
		object.ImageColor3 = bit.color
		object.ImageTransparency = fade
	else
		local stroke = object:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = bit.color
			stroke.Transparency = fade
			object.BackgroundTransparency = 1
		else
			object.BackgroundColor3 = bit.color
			-- a soft glow or smoke has to stay see-through without its picture
			local soft = if bit.sprite == "glow" then 0.6 elseif bit.sprite == "puff" then 0.35 else 0
			object.BackgroundTransparency = soft + (1 - soft) * fade
		end
	end
end

-- a value over a particle's life: from one to the other, or through three as in the world
local function during(values: { number }, t: number): number
	if #values == 2 then
		return values[1] + (values[2] - values[1]) * t
	elseif t < 0.3 then
		return values[1] + (values[2] - values[1]) * t / 0.3
	end
	return values[2] + (values[3] - values[2]) * (t - 0.3) / 0.7
end

local function step(dt: number)
	for i = #bits, 1, -1 do
		local bit = bits[i]
		bit.age += dt
		local t = bit.age / bit.life
		if t >= 1 or not bit.parent.Parent then
			if bit.object then
				pictures -= 1
				if bit.parent.Parent then
					bit.object.Parent = nil
					spare[bit.sprite] = spare[bit.sprite] or {}
					table.insert(spare[bit.sprite], bit.object)
				else -- destroyed with its screen, so it cannot be used again
					bit.object:Destroy()
				end
			end
			table.remove(bits, i)
			continue
		elseif bit.age < 0 then
			continue
		elseif not bit.object then
			if pictures >= SCREEN_MAX then
				table.remove(bits, i)
				continue
			end
			pictures += 1
			bit.object = picture(bit.sprite)
			bit.object.AnchorPoint = Vector2.new(0.5, 0.5)
			bit.object.ZIndex = bit.z
			bit.object.Parent = bit.parent
		end
		-- quick out of the middle, then slowing
		local out = if bit.even then bit.age else (1 - (1 - t) ^ 3) * bit.life * 0.5
		local x = bit.vx * out
		local y = bit.vy * out + 0.5 * bit.pull * bit.age ^ 2
		local size = during(bit.size, t) * bit.scale
		bit.object.Position = UDim2.new(bit.at.X.Scale, bit.at.X.Offset + x, bit.at.Y.Scale, bit.at.Y.Offset + y)
		bit.object.Size = UDim2.fromOffset(size, size)
		bit.object.Rotation = if bit.along
			then math.deg(math.atan2(bit.vy + bit.pull * bit.age, bit.vx)) + 90
			else bit.turn + bit.spin * bit.age
		if bit.along then -- thin, pointing where it flies
			bit.object.Size = UDim2.fromOffset(if bit.sprite == "streak" and ParticleIds.streak.id == "" then size * 0.3 else size, size)
		end
		show(bit, if bit.fade then during(bit.fade, t) else math.clamp((t - 0.5) * 2, 0, 1))
	end
	if #bits == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

function Particles.screen(name: string, parent: Instance, at: UDim2, options: Options?)
	local effect = Effects.Screen[name]
	assert(effect, "no screen effect called " .. tostring(name))
	local opts: Options = options or {}
	local setting = Settings.get("particles")
	if setting <= 0 then
		return
	end
	local main, accent = colors(name, opts)
	local scale = opts.scale or 1
	for _, layer in effect do
		if layer.flash and Settings.on("calm") then
			continue
		end
		local color = tintOf(layer, main, accent, opts.white)
		local spots = Effects.spots(layer)
		local count = math.max(1, math.floor(layer.n * #spots * (opts.amount or 1) * setting + 0.5))
		local fan = math.rad(math.min(180, layer.spread or 180))
		for place, spot in spots do
			local n = share(count, #spots, place)
			for i = 1, n do
				-- evenly over the way they may go, 0 being right and going round clockwise
				local angle = if fan >= math.pi
					then (i + math.random() * 0.7) / n * math.pi * 2
					else math.rad(spot.way - 90) + ((i - 0.5 + (math.random() - 0.5) * 0.7) / n * 2 - 1) * fan
				local speed = (layer.speed[1] + math.random() * (layer.speed[2] - layer.speed[1])) * scale
				table.insert(bits, {
					parent = parent, z = opts.z or 50, sprite = layer.sprite, color = color,
					at = at + UDim2.fromOffset(spot.x * scale, -spot.y * scale), age = -((layer.delay or 0) + spot.wait),
					life = layer.life * (if layer.even then 1 else 0.8 + math.random() * 0.4),
					vx = math.cos(angle) * speed, vy = math.sin(angle) * speed, even = layer.even,
					along = layer.along, pull = (layer.pull or 0) * scale, size = layer.size, fade = layer.fade, scale = scale,
					turn = if layer.sprite == "ring" then 0 else math.random() * 90, spin = (math.random() - 0.5) * 2 * (layer.spin or 0),
				})
			end
		end
	end
	if not stepping and #bits > 0 then
		stepping = RunService.RenderStepped:Connect(FrameCost.wrap("particles", step))
	end
	step(0)
end

return Particles
