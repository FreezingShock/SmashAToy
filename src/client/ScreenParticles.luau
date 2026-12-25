-- Particles on a screen, drawn by Roblox's own ParticleEmitter2D: nothing here runs per frame, and all the
-- particles of an emitter are one draw call. Only client/Particles.luau uses this; call Particles.screen.
-- shared/ScreenLook decides how a layer looks, shared/Effects which layers an effect has.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Effects = require(Shared:WaitForChild("Effects"))
local ParticleIds = require(Shared:WaitForChild("ParticleIds"))
local ScreenLook = require(Shared:WaitForChild("ScreenLook"))

local ScreenParticles = {}

export type Play = {
	layers: { any }, colors: { Color3 }, -- one color for each layer
	scale: number, amount: number, z: number, phone: boolean, hold: { number }?,
}
type Rig = {
	holder: Frame, jets: { [string]: { any } }, parent: Instance?, paint: string, z: number,
	last: number, ends: number, turn: number, quick: boolean,
}

local MAX, PHONE_MAX = 520, 240 -- particles on the screen at once
local RAYS, PHONE_RAYS = 12, 8 -- directions in one burst of streaks: each is a draw call
local MORE = 1.5 -- a computer gets this many more of what comes in crowds
local SIDE = 100 -- pixels: the holder's side. Places are given in parts of it
local APART = 0.07 -- seconds before a rig may be moved on: in one frame both bursts would go off at the last place

local LARGE = 512 -- half the pixels of a sheet drawn once to make it sharp
local LARGE_FOR = 10 -- seconds
local SHEET_WAIT = 60 -- seconds at most for a sheet that is still loading

local sharpened = false
local rigs: { [string]: { Rig } } = {}
local alive = 0

local function sequence(points: ScreenLook.Points, scale: number): NumberSequence
	local keys = {}
	for i, point in points do
		keys[i] = NumberSequenceKeypoint.new(point[1], point[2] * scale, (point[3] or 0) * scale)
	end
	return NumberSequence.new(keys)
end

-- light starts white hot, takes its color, and ends a little deeper; solid things only flash
local function heat(color: Color3, hot: number, blend: number): ColorSequence
	if hot <= 0 then
		return ColorSequence.new(color)
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Color3.new(1, 1, 1), hot)),
		ColorSequenceKeypoint.new(if blend > 0 then 0.25 else 0.15, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(color.R * color.R, color.G * color.G, color.B * color.B), if blend > 0 then 0.6 else 0)),
	})
end

-- everything about an emitter that never changes between plays
local function emitterFor(layer: any, look: ScreenLook.Look): any
	local e = Instance.new("ParticleEmitter2D" :: any) :: any
	local entry = ParticleIds[layer.sprite]
	local sheet = look.sheet and ParticleIds[look.sheet]
	e.Enabled = false
	e.EmissionMode = (Enum :: any).ParticleEmitter2DEmissionMode.Point
	e.Lifetime = NumberRange.new(look.life[1], look.life[2])
	e.Drag = look.drag
	e.Transparency = sequence(look.fade, 1)
	e.Blend, e.Brightness = look.blend, look.shine
	e.ZIndex = look.order
	e.RotSpeed = NumberRange.new(-look.spin, look.spin)
	e.Rotation = NumberRange.new(look.turned[1], look.turned[2])
	if look.squash then
		e.Squash = sequence(look.squash, 1)
	end
	if sheet and sheet.id ~= "" then
		e.TextureContent = Content.fromUri(sheet.id)
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookBlendFrames = look.mix
		if look.frames then
			e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			e.FlipbookFramerate = NumberRange.new(look.frames[1], look.frames[2])
			e.FlipbookStartRandom = true
		else
			e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot -- all 16 frames over its life
		end
	else
		e.TextureContent = Content.fromUri(if entry.id ~= "" then entry.id else entry.fallback)
		if layer.sprite == "coin" or layer.sprite == "confetti" then -- flat until its sheet is uploaded: flips by getting thin
			e.Squash = sequence({ { 0, 0 }, { 0.25, 1.2 }, { 0.5, -0.4 }, { 0.75, 1.2 }, { 1, 0 } }, 1)
		end
	end
	return e
end

local function paint(e: any, look: ScreenLook.Look, color: Color3, scale: number)
	e.Color = heat(color, look.hot, look.blend)
	e.Size = sequence(look.size, scale)
	e.Speed = NumberRange.new(look.speed[1] * scale, look.speed[2] * scale)
	e.Acceleration = Vector2.new(look.wind * scale, look.pull * scale)
end

-- what the class is missing on a client too old for it, or if Roblox switches it off: then nothing shows
local works: boolean? = nil
local function ready(): boolean
	if works == nil then
		works = pcall(function()
			(Instance.new("ParticleEmitter2D" :: any) :: any):Destroy()
		end)
	end
	return works == true
end

local function rigFor(name: string, parent: Instance, painted: string, z: number, quick: boolean, now: number): Rig
	local list = rigs[name]
	if not list then
		list = {}
		rigs[name] = list
	end
	for i = #list, 1, -1 do
		local rig = list[i]
		if rig.parent and rig.holder.Parent ~= rig.parent then
			table.remove(list, i) -- went with its screen
		elseif not rig.parent then
			return rig
		elseif quick and rig.quick and rig.parent == parent and rig.paint == painted and rig.z == z and now - rig.last >= APART then
			return rig -- a trail: what it left hangs where it is while the holder moves on
		end
	end
	local holder = Instance.new("Frame")
	holder.Name = "Particles"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(SIDE, SIDE)
	holder.BackgroundTransparency = 1
	holder.Interactable = false
	local rig: Rig = { holder = holder, jets = {}, parent = nil, paint = "", z = 0, last = 0, ends = 0, turn = 0, quick = false }
	table.insert(list, rig)
	return rig
end

local function park(rig: Rig)
	if rig.parent and os.clock() >= rig.ends - 0.01 then
		if rig.holder.Parent == rig.parent then
			rig.holder.Parent = nil
			rig.parent = nil
		end
	end
end

local function key(layer: any, look: ScreenLook.Look, color: Color3): string
	return `{layer.sprite} {color:ToHex()} {table.concat(look.life, ",")} {table.concat(look.speed, ",")} {look.drag} {look.pull} {look.spin} {table.concat(layer.size, ",")} {if layer.fade then table.concat(layer.fade, ",") else ""} {look.blend} {look.hot} {look.shine} {layer.wild or ""} {layer.along or ""} {look.wind} {table.concat(look.fade[#look.fade - 1], ",")}`
end

function ScreenParticles.play(name: string, parent: Instance, at: UDim2, play: Play)
	if not ready() then
		return
	end
	local now = os.clock()
	-- first how many there would be, to thin out all layers alike when the screen is full
	local counts, all = {}, 0
	for i, layer in play.layers do
		local places = if layer.spots then layer.spots.n else 1
		local n = layer.n * places * play.amount
		if not play.phone and layer.n >= 4 then
			n *= MORE
		end
		counts[i] = math.max(1, math.floor(n + 0.5))
		all += counts[i]
	end
	local most = if play.phone then PHONE_MAX else MAX
	local room = most - alive
	if room < 1 then
		return
	end
	local thin = math.min(1, room / all)

	local painted = tostring(play.scale)
	for i, color in play.colors do
		painted ..= color:ToHex()
	end
	local quick = true
	for _, layer in play.layers do
		quick = quick and not layer.delay and not layer.spots
	end
	local rig = rigFor(name, parent, painted, play.z, quick, now)
	local holder = rig.holder
	holder.Position = at
	holder.ZIndex = play.z
	if rig.parent ~= parent then
		holder.Parent = parent
		rig.parent = parent
	end
	rig.turn += 1
	rig.paint, rig.z, rig.quick, rig.last = painted, play.z, quick, now
	local turn = rig.turn

	local busy: { [string]: { number } } = {}
	local steps: { [number]: { () -> () } } = {}
	local ends = 0
	for i, layer in play.layers do
		local count = math.floor(counts[i] * thin + 0.5)
		if count < 1 then
			continue
		end
		local look, color = ScreenLook.of(layer), play.colors[i]
		local same = key(layer, look, color)
		busy[same] = busy[same] or {}
		local jets = rig.jets[same]
		if not jets then
			jets = {}
			rig.jets[same] = jets
		end
		for _, shot in ScreenLook.shots(layer, look, Effects.spots(layer), count, if play.phone then PHONE_RAYS else RAYS, busy[same]) do
			local jet = jets[shot.jet]
			if not jet then
				jet = { emitter = emitterFor(layer, look), scale = 0 }
				jet.emitter.Parent = holder
				jets[shot.jet] = jet
			end
			if jet.scale ~= play.scale then
				jet.scale = play.scale
				paint(jet.emitter, look, color, play.scale)
			end
			steps[shot.t] = steps[shot.t] or {}
			table.insert(steps[shot.t], function()
				local e = jet.emitter
				e.EmissionOffset = Vector2.new(shot.x, shot.y) * play.scale / SIDE
				e.EmissionAngle, e.SpreadAngle = shot.way, shot.spread
				if look.along then
					e.Rotation = NumberRange.new(shot.way)
				end
				e:Emit(shot.n)
			end)
			ends = math.max(ends, shot.t + look.life[2])
		end
		alive += count
		local delay = if layer.spots then (layer.delay or 0) + (layer.spots.every or 0) * layer.spots.n else layer.delay or 0
		task.delay(delay + look.life[2], function()
			alive -= count
		end)
	end
	if play.hold and not quick then -- the blow lands: everything in the air stands nearly still for a moment
		local at, long = play.hold[1], play.hold[2]
		ends += long
		for t, speed in { [at] = 0.08, [at + long] = 1 } do
			task.delay(t, function()
				if rig.turn == turn then
					for _, jets in rig.jets do
						for _, jet in jets do
							jet.emitter.TimeScale = speed
						end
					end
				end
			end)
		end
	end
	rig.ends = math.max(rig.ends, now + ends + 0.1)
	for t, shots in steps do
		local function go()
			if (rig.turn == turn or rig.quick) and holder.Parent == parent then
				for _, shot in shots do
					shot()
				end
			end
		end
		if t <= 0 then
			go()
		else
			task.delay(t, go)
		end
	end
	task.delay(ends + 0.12, park, rig)
end

-- Roblox loads a small, blurred copy of a sheet and keeps it until a particle was large for a while; preloading
-- does not help (devforum.roblox.com/t/5034773). So each sheet is drawn large once, from when `loaded` says it
-- is there. All but 2 pixels are cut off, so it costs next to nothing. Seen in Studio: 1.2 seconds are enough, 0.5
-- are not; the rest is for slow phones.
function ScreenParticles.sharpen(loaded: (image: string) -> boolean)
	if sharpened or not ready() then
		return
	end
	sharpened = true
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "SharpParticles", -100, false
	local holder = Instance.new("Frame")
	holder.AnchorPoint, holder.Position, holder.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(2, 2)
	holder.ClipsDescendants = true
	holder.BackgroundTransparency, holder.Interactable, holder.Parent = 1, false, gui
	local left = 0
	for _, name in ScreenLook.sheets() do
		local image = ParticleIds[name].id
		if image == "" then
			continue
		end
		left += 1
		task.spawn(function()
			local giveUp = os.clock() + SHEET_WAIT
			while not loaded(image) and os.clock() < giveUp do
				task.wait(0.2)
			end
			local e = Instance.new("ParticleEmitter2D" :: any) :: any
			e.Enabled = false
			e.EmissionMode = (Enum :: any).ParticleEmitter2DEmissionMode.Point
			e.TextureContent = Content.fromUri(image)
			e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
			e.Speed, e.Lifetime = NumberRange.new(0), NumberRange.new(LARGE_FOR)
			e.Size = NumberSequence.new(LARGE)
			e.Color, e.Transparency = ColorSequence.new(Color3.new()), NumberSequence.new(0.99) -- at 1 it would not count as shown
			e.Parent = holder
			e:Emit(1)
			task.wait(LARGE_FOR + 0.1)
			e:Destroy()
			left -= 1
			if left == 0 then
				gui:Destroy()
			end
		end)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

export type Loop = { rate: (share: number) -> (), stop: () -> () }

-- Goes on by itself all over `gui`, until stopped or `gui` is gone
function ScreenParticles.loop(gui: GuiObject, play: Play): Loop
	local holder: Frame? = nil
	local running: { { emitter: any, rate: number } } = {}
	local longest = 0
	if ready() then
		local made = Instance.new("Frame")
		made.Name = "Particles"
		made.Size = UDim2.fromScale(1, 1)
		made.BackgroundTransparency = 1
		made.Interactable = false
		made.ZIndex = play.z
		for i, layer in play.layers do
			local look = ScreenLook.of(layer)
			local e = emitterFor(layer, look)
			paint(e, look, play.colors[i], play.scale)
			e.EmissionMode = (Enum :: any).ParticleEmitter2DEmissionMode.BoundingBox
			e.SpreadAngle, e.LockedToParent = look.spread, true
			if look.along then
				e.Rotation = NumberRange.new(0)
			end
			e.Parent = made
			table.insert(running, { emitter = e, rate = layer.rate * (if play.phone then 0.6 else 1) })
			longest = math.max(longest, look.life[2])
		end
		made.Parent = gui
		holder = made
	end
	local function rate(share: number)
		for _, one in running do
			one.emitter.Rate = one.rate * share
			one.emitter.Enabled = share > 0
		end
	end
	rate(play.amount)
	return {
		rate = rate,
		stop = function()
			rate(0)
			if holder then
				task.delay(longest, holder.Destroy, holder)
				holder = nil
			end
		end,
	}
end

return ScreenParticles
