-- The teeth jump out of the hand, land on the toy and chew their way round it: each time the server
-- takes a bite they hop to that spot and snap shut. Works after the player has put them away too.
local RunService = game:GetService("RunService")

local CombatCam = require(script.Parent.Parent.CombatCam)
local Fx = require(script.Parent.Parent.Fx)
local Particles = require(script.Parent.Parent.Particles)
local Prop = require(script.Parent.Parent.Prop)

local HOP = 0.16 -- seconds from one bite to the next spot
local FREE = 2 -- hops across the floor when there is no toy to eat
local IDLE = 1.3 -- with no bite for this long the toy is gone and they leave

local loose: { [Model]: any } = {} -- by whoever threw them

-- standing at `position`, mouth toward the middle of the toy
local function facing(position: Vector3, middle: Vector3): CFrame
	local flat = Vector3.new(middle.X, position.Y, middle.Z)
	if (flat - position).Magnitude < 0.2 then
		return CFrame.new(position)
	end
	local toward = (flat - position).Unit
	return CFrame.lookAt(position - toward * 0.6, position + toward)
end

local Chompers = {}

function Chompers.wind(ctx: any)
	if ctx.own then
		Fx.play("chompers_wind", 0.94 + math.random() * 0.12)
	end
end

function Chompers.launch(ctx: any)
	local old = loose[ctx.character]
	if old then
		old.finish()
	end
	local bites, gap = ctx.info.bites or 1, ctx.info.biteGap or 0.5
	if ctx.free then
		bites, gap = FREE, HOP
	end
	for _, group in { "lower", "jaw", "key" } do
		ctx.hide(group, ctx.delay + bites * gap)
	end
	local start = ctx.point("muzzle") or CFrame.new(ctx.target)
	local root = ctx.character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- the toy's middle is on past the spot that was hit
	local away = if root then (ctx.target - root.Position) * Vector3.new(1, 0, 1) else Vector3.zAxis
	local middle = ctx.target + (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis) * 4
	local prop = Prop.new("chompers", 1.3)
	local me: any = { from = start, to = facing(ctx.target, middle), time = 0, span = ctx.delay, height = 4, quiet = -ctx.delay, snap = 1, left = bites, own = ctx.own }
	local running: RBXScriptConnection
	function me.finish()
		if loose[ctx.character] == me then
			loose[ctx.character] = nil
		end
		running:Disconnect()
		prop:destroy()
	end
	function me.bite(position: Vector3)
		me.left -= 1
		me.quiet, me.snap = 0, 0
		me.from, me.to = me.at, facing(position, middle)
		me.time, me.span, me.height = 0, HOP, 1.2
	end
	running = RunService.RenderStepped:Connect(function(dt: number)
		me.time += dt
		me.quiet += dt
		me.snap = math.min(1, me.snap + dt / 0.3)
		local t = math.min(1, me.time / me.span)
		me.at = me.from:Lerp(me.to, t) + Vector3.new(0, 4 * t * (1 - t) * me.height, 0)
		-- shut on the bite, then chattering wide again
		local open = 5 + 25 * me.snap * math.abs(math.sin(os.clock() * 16))
		local rattle = if ctx.calm then 0 else math.sin(os.clock() * 50) * 0.04
		prop:place(me.at * CFrame.Angles(0, 0, rattle), {
			jaw = CFrame.Angles(math.rad(open), 0, 0),
			key = CFrame.Angles(-os.clock() * 9 % (2 * math.pi), 0, 0),
		})
		if me.quiet > (if me.left <= 0 then 0.5 else IDLE) then
			Particles.play("poof", me.at.Position, { scale = 0.7 })
			me.finish()
		end
	end)
	me.at = start
	prop:place(start)
	if ctx.own and not ctx.free then
		CombatCam.shot("chompers", { from = start.Position, to = ctx.target, delay = ctx.delay }, function()
			return me.at.Position
		end)
	end
	loose[ctx.character] = me
	if ctx.free then
		-- they land, snap their way across the floor and are gone
		local on = middle - ctx.target
		middle = ctx.target + on * 10
		for hop = 1, FREE do
			task.delay(ctx.delay + (hop - 1) * HOP * 1.5, function()
				if loose[ctx.character] == me then
					me.bite(ctx.target + on.Unit * hop * 1.8)
				end
			end)
		end
	end
end

function Chompers.bite(ctx: any)
	local me = loose[ctx.character]
	if me then
		me.bite(ctx.position)
		Particles.play("crumbs", ctx.position)
		if me.own then
			Fx.play("chompers_bite", 0.9 + math.random() * 0.2)
		end
	end
end

return Chompers
