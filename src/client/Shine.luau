-- Glints, sparkles and little lights for things worth looking at: deals, prices, the cart. Everything is
-- made of square blocks and runs on one clock, which stops when nothing shines.
--
--   local shine = Shine.group(holder)          -- ends when `holder` is destroyed
--   shine.glint(picture, { every = 5 })        -- a bright band sweeps across it
--   shine.sparkles(picture, { count = 3, color = C.gold })
--   shine.lit = false                          -- scrolled out of sight: costs nothing
--
-- Nothing is made with "Reduce flashing" on or with reduced motion; "Particles" sets how many sparkles there are.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Anim = require(script.Parent.Anim)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Shine = {}

type Step = (now: number) -> ()
export type Group = {
	lit: boolean,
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

local function many(count: number): number
	return math.ceil(count * Settings.get("particles"))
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

-- a four-pointed pixel star that is resized as a whole
local function star(parent: Instance, color: Color3): Frame
	local holder = Ui.clear({ Name = "Sparkle", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 6, Parent = parent })
	for _, size in { UDim2.fromScale(1, 0.24), UDim2.fromScale(0.24, 1), UDim2.fromScale(0.5, 0.5) } do
		Ui.box({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = color, Parent = holder })
	end
	return holder
end

function Shine.group(owner: Instance): Group
	local steps: { Step } = {}
	local effects: { () -> () } = {} -- how to make each one, for when the settings change
	local made: { Instance } = {}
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
	group = {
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
			effect(function()
				for i = 1, many(look.count) do
					local mark = keep(star(host, if i % 3 == 0 then C.text else look.color or C.text))
					local period = 1.7 + (i * 0.37) % 1.1
					local offset, biggest = i * 0.71, look.size or 16
					local turn = -1
					add(function(now)
						local time = (now + offset) / period
						local round = math.floor(time)
						local at = (time - round) * 2 -- shows half of the time
						if round ~= turn then
							turn = round
							mark.Position = UDim2.fromScale(0.08 + math.random() * 0.84, 0.1 + math.random() * 0.8)
						end
						local showing = at < 1
						if mark.Visible ~= showing then
							mark.Visible = showing
						end
						if showing then
							local size = math.max(4, math.floor(math.sin(at * math.pi) * biggest / 4 + 0.5) * 4)
							mark.Size = UDim2.fromOffset(size, size)
						end
					end)
				end
			end)
		end,
		motes = function(host, look)
			effect(function()
				for i = 1, many(look.count) do
					local size = (look.size or 6) - i % 2 * 2
					local mote = keep(Ui.box({ Name = "Mote", Size = UDim2.fromOffset(size, size), BackgroundColor3 = if i % 3 == 0 then C.text else look.color,
						ZIndex = 5, Parent = host }))
					local lane, period, offset = (i * 0.381) % 1, 2.6 + (i * 0.53) % 1.6, i * 0.9
					add(function(now)
						local at = ((now + offset) / period) % 1
						mote.Position = UDim2.fromScale(0.05 + lane * 0.9 + math.sin((at + lane) * 7) * 0.02, 1 - at)
						mote.BackgroundTransparency = if at < 0.6 then 0.1 else math.floor((at - 0.6) * 10) / 4
					end)
				end
			end)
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

-- blocks thrown out of a point, once: something was bought or went into the cart
function Shine.burst(parent: GuiObject, at: UDim2, color: Color3, count: number)
	if not Shine.on() then
		return
	end
	local layer = Ui.clear({ Name = "Burst", Size = UDim2.fromScale(1, 1), ZIndex = 40, Parent = parent })
	local group = Shine.group(layer)
	group.again = function()
		layer:Destroy()
	end
	local started = os.clock()
	local colors = { color, C.text, C.gold }
	for i = 1, many(count) do
		local size = 5 + i % 3 * 3
		local bit = Ui.box({ Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5), Position = at,
			BackgroundColor3 = colors[i % 3 + 1], Parent = layer })
		local angle, speed = i / count * math.pi * 2 + math.random() * 0.5, 150 + math.random() * 190
		local vx, vy = math.cos(angle) * speed, math.sin(angle) * speed - 120
		group.run(function(now)
			local t = now - started
			bit.Position = at + UDim2.fromOffset(vx * t, vy * t + 420 * t * t)
			bit.BackgroundTransparency = math.clamp((t - 0.45) * 3, 0, 1)
		end)
	end
	task.delay(0.85, function()
		layer:Destroy()
	end)
end

return Shine
