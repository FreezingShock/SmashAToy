-- Glints, sparkles and little lights for things worth looking at: deals, prices, the cart. Glints
-- and lights run on one clock, which stops when nothing shines; sparkles and motes are Particles.glitter.
--
--   local shine = Shine.group(holder)          -- ends when `holder` is destroyed
--   shine.glint(picture, { every = 5 })        -- a bright band sweeps across it
--   shine.sparkles(picture, { count = 3, color = C.gold })
--   shine.light(false)                         -- scrolled out of sight: costs nothing
--
-- Nothing is made with "Reduce flashing" on or with reduced motion; "Particles" sets how many sparkles there are.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Anim = require(script.Parent.Anim)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Shine = {}

type Step = (now: number) -> ()
export type Group = {
	lit: boolean, -- set with `light`
	light: (on: boolean) -> (),
	step: Step,
	busy: () -> boolean, -- whether anything in it moves
	again: () -> (), -- makes everything new, after a setting changed
	run: (step: Step) -> (), -- anything else that moves with the group
	glint: (host: GuiObject, look: { every: number?, delay: number?, strength: number?, zIndex: number? }?) -> (),
	sparkles: (host: GuiObject, look: { count: number, color: Color3?, size: number? }) -> (),
	motes: (host: GuiObject, look: { count: number, color: Color3, size: number? }) -> (),
	chase: (host: GuiObject, width: number, height: number, look: { count: number, color: Color3, block: number }) -> (),
}

local groups: { [Group]: boolean } = {}
local clock: RBXScriptConnection? = nil

local function tick_()
	local now = os.clock()
	local any = false
	for group in groups do
		if not group.busy() then
			continue
		end
		any = true
		if group.lit then
			group.step(now)
		end
	end
	if not any and clock then
		clock:Disconnect()
		clock = nil
	end
end

function Shine.on(): boolean
	return not Settings.on("calm") and not Anim.reduced()
end

-- crisp bands instead of a soft streak, so it matches the pixel frames
local BANDS = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.4, 1),
	NumberSequenceKeypoint.new(0.401, 0.45),
	NumberSequenceKeypoint.new(0.52, 0.45),
	NumberSequenceKeypoint.new(0.521, 1),
	NumberSequenceKeypoint.new(0.56, 1),
	NumberSequenceKeypoint.new(0.561, 0.65),
	NumberSequenceKeypoint.new(0.6, 0.65),
	NumberSequenceKeypoint.new(0.601, 1),
	NumberSequenceKeypoint.new(1, 1),
})
local SWEEP = 0.75 -- seconds for one glint

function Shine.group(owner: Instance): Group
	local steps: { Step } = {}
	local effects: { () -> () } = {} -- how to make each one, for when the settings change
	local made: { Instance } = {}
	local loops: { Particles.Handle } = {}
	local lit = true
	local group: Group
	local function add(step: Step)
		table.insert(steps, step)
		if not clock then
			clock = RunService.RenderStepped:Connect(tick_)
		end
	end
	local function keep<T>(object: T): T
		table.insert(made, object :: any)
		return object
	end
	local function effect(make: () -> ())
		table.insert(effects, make)
		if Shine.on() then
			make()
		end
	end
	local function loop(name: string, host: GuiObject, look: Particles.Options)
		effect(function()
			local handle = Particles.glitter(name, host, look)
			handle.rate(if lit then 1 else 0)
			table.insert(loops, handle)
		end)
	end
	group = {
		light = function(on)
			lit = on
			group.lit = on
			for _, handle in loops do
				handle.rate(if on then 1 else 0)
			end
		end,
		lit = true,
		step = function(now)
			for _, step in steps do
				step(now)
			end
		end,
		run = add,
		busy = function()
			return #steps > 0
		end,
		again = function()
			table.clear(steps)
			for _, object in made do
				object:Destroy()
			end
			table.clear(made)
			for _, handle in loops do
				handle:stop()
			end
			table.clear(loops)
			if Shine.on() then
				for _, make in effects do
					make()
				end
			end
		end,
		glint = function(host, look)
			effect(function()
				local options = look or {}
				local every, delay = options.every or 5, options.delay or 0
				local band = keep(Ui.box({ Name = "Glint", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text,
					BackgroundTransparency = 1 - (options.strength or 0.8), Visible = false, ZIndex = options.zIndex or 4, Parent = host }))
				local gradient = Ui.make("UIGradient", { Transparency = BANDS, Rotation = 24, Parent = band })
				add(function(now)
					local at = ((now - delay) % every) / SWEEP
					local showing = at < 1
					if band.Visible ~= showing then
						band.Visible = showing
					end
					if showing then
						gradient.Offset = Vector2.new(at * 2.2 - 1.1, 0)
					end
				end)
			end)
		end,
		sparkles = function(host, look)
			loop("glints", host, { color = look.color or C.text, accent = C.text, amount = look.count / 7, scale = (look.size or 16) / 26, z = 6 })
		end,
		motes = function(host, look)
			loop("motes", host, { color = look.color, accent = C.text, amount = look.count / 20, scale = (look.size or 6) / 12, z = 5 })
		end,
		-- lights running round the edge of a card, like bulbs on a marquee
		chase = function(host, width, height, look)
			effect(function()
				local block = look.block
				local across, down = width - block, height - block
				local around = (across + down) * 2
				for i = 1, look.count do
					for tail = 0, 2 do
						local light = keep(Ui.box({ Name = "Light", Size = UDim2.fromOffset(block, block), BackgroundColor3 = if tail == 0 then C.text else look.color,
							BackgroundTransparency = tail * 0.3, ZIndex = 5, Parent = host }))
						local start = (i - 1) / look.count * around - tail * block * 1.5
						add(function(now)
							local at = (start + now * 170) % around
							local x, y
							if at < across then
								x, y = at, 0
							elseif at < across + down then
								x, y = across, at - across
							elseif at < across * 2 + down then
								x, y = across * 2 + down - at, down
							else
								x, y = 0, around - at
							end
							light.Position = UDim2.fromOffset(math.floor(x / block) * block, math.floor(y / block) * block)
						end)
					end
				end
			end)
		end,
	}
	groups[group] = true
	owner.Destroying:Connect(function()
		groups[group] = nil
	end)
	return group
end

-- "Reduce flashing", reduced motion and the particles setting count at once, also for a screen that is
-- already there.
local function refresh()
	for group in groups do
		group.again()
	end
end
Settings.changed(function(id)
	if id == "calm" or id == "particles" then
		task.defer(refresh) -- after Hud has told Anim, which `Shine.on` asks
	end
end)
pcall(function()
	GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
		task.defer(refresh)
	end)
end)

-- something was bought or went into the cart: a burst of stars, `count` as big
function Shine.burst(parent: GuiObject, at: UDim2, color: Color3, count: number)
	if Shine.on() then
		Particles.screen("stars", parent, at, { color = color, accent = C.gold, scale = 0.35 + count / 50, amount = 0.5 + count / 60 })
	end
end

return Shine
