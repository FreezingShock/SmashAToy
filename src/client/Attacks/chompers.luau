-- The teeth jump out of the hand, land on the toy and chew their way round it: each time the server
-- takes a bite they leap to that spot with their mouth wide open and slam it shut, with a far bigger set
-- of glowing teeth round them (Shared/Shots/bite). The last bite is the biggest. Works after the player has put them away too.
local RunService = game:GetService("RunService")

local CombatCam = require(script.Parent.Parent.CombatCam)
local Fx = require(script.Parent.Parent.Fx)
local Particles = require(script.Parent.Parent.Particles)
local Prop = require(script.Parent.Parent.Prop)
local Shots = require(script.Parent.Parent.Shots)

local HOP = 0.13 -- seconds from one bite to the next spot
local GAPE = 0.12 -- seconds before a bite is due that the mouth starts to open
local BIG, STEPS = 1.6, 6 -- how much they grow on the way to the toy, and in how many steps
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
	return CFrame.lookAt(position - toward * 2.1, position + toward)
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
	local tier = ctx.tier or (ctx.tool and ctx.tool:GetAttribute("Tier")) or 0
	local start = ctx.point("muzzle") or CFrame.new(ctx.target)
	local root = ctx.character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- the toy's middle is on past the spot that was hit
	local away = if root then (ctx.target - root.Position) * Vector3.new(1, 0, 1) else Vector3.zAxis
	local middle = ctx.target + (if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis) * 4
	local prop = Prop.new("chompers", 1, nil, tier) -- as big as in the hand
	local me: any = { from = start, to = facing(ctx.target, middle), time = 0, span = ctx.delay, height = 4, quiet = -ctx.delay, snap = 1, left = bites, own = ctx.own, tier = tier, calm = ctx.calm, turn = 0 }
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
		local last = me.left == 0
		me.quiet, me.snap, me.last = 0, 0, last
		me.from, me.to = me.at, facing(position, middle)
		me.time, me.span, me.height = 0, HOP, if last then 3 else 1.2
		-- over the top on the last one, otherwise a twist to one side and then the other
		me.side = -(me.side or 1)
		me.way = if last then 360 else 0
		Shots.extra("bite", { from = position - me.to.LookVector * 5, to = position - me.to.LookVector * 1.6 + Vector3.new(0, 2.5, 0), tier = tier, big = last, calm = ctx.calm }, ctx.own)
	end
	running = RunService.RenderStepped:Connect(function(dt: number)
		me.time += dt
		me.quiet += dt
		me.snap = math.min(1, me.snap + dt / 0.3)
		local t = math.min(1, me.time / me.span)
		if me.left == bites and me.quiet < 0 then
			prop:size(1 + (BIG - 1) * math.floor(t * STEPS) / STEPS)
		else
			prop:size(BIG)
		end
		me.at = me.from:Lerp(me.to, t) + Vector3.new(0, 4 * t * (1 - t) * me.height, 0)
		-- shut on the bite, bouncing off its own teeth, then chattering, and wide open for the next one
		local due = ctx.info.biteGap or 0.5
		local gape = if me.left > 0 and not ctx.free then math.clamp((me.quiet - due + GAPE + HOP) / GAPE, 0, 1) else 0
		local open
		if me.quiet >= 0 and me.quiet < 0.2 then
			open = 11 * math.abs(math.sin(me.quiet * 32)) * (1 - me.quiet / 0.2)
		else
			open = 4 + 13 * me.snap * math.abs(math.sin(os.clock() * 19))
		end
		open += (56 - open) * gape
		-- it squats on its landing and leans into the bite
		local squat = if me.quiet >= 0 then math.exp(-me.quiet * 9) * math.cos(me.quiet * 26) else 0
		local rattle = if ctx.calm then 0 else math.sin(os.clock() * 50) * 0.04
		local lean = math.rad(-16 * squat + 14 * gape)
		local flip = if ctx.calm then 0 else math.rad(-(me.way or 0) * t)
		local over = CFrame.new(0, 1.6, 0)
		prop:place(me.at * over * CFrame.Angles(flip, 0, 0) * over:Inverse()
			* CFrame.Angles(lean, 0, rattle + math.rad(14) * (me.side or 0) * math.max(0, squat)), {
			jaw = CFrame.Angles(math.rad(open), 0, 0),
			key = CFrame.Angles(-os.clock() * 14 % (2 * math.pi), 0, 0),
		})
		if me.quiet > (if me.left <= 0 then 0.5 else IDLE) then
			-- full: a burp, and gone
			Particles.play("poof", me.at.Position + Vector3.new(0, 2, 0), { scale = 1 })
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
	end
end

return Chompers
