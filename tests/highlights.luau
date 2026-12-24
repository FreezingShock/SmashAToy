-- The voxel highlight: that its outline is right from every side, follows what it is on, stays inside its
-- budget and hands every block back.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local check = Arcade.check
local function get(where: any, name: string): any
	return Mock.require(where:FindFirstChild(name))
end
local Outline = get(Arcade.shared, "Outline")

-- how long the outline is, by hand-counted shapes. tests/outlines.luau looks at every real model.
do
	local function solid(at: any, size: any, shape: string?): any
		return Outline.item({ CFrame = at, Size = size, Shape = shape and { Name = shape } })
	end
	local function long(items: { any }, eye: any): number
		local sum = 0
		for _, stroke in Outline.trace(items, eye, Outline.Fine).strokes do
			local a, b = Outline.edge(stroke.item, stroke.edge)
			sum += (b - a).Magnitude * (stroke.to - stroke.from)
		end
		return sum
	end
	local function near(a: number, b: number, off: number): boolean
		return math.abs(a - b) < off
	end
	local box = solid(CF.new(1, 2, 3), V.new(4, 6, 2))
	check(near(long({ box }, V.new(30, 30, 30)), 2 * (4 + 6 + 2), 1e-3), "from a corner a box shows six edges")
	check(near(long({ box }, V.new(1, 2, 40)), 2 * (4 + 6), 1e-3), "from the front it shows the front's four")

	-- two halves and a knob on the front are one shape
	local halves = { solid(CF.new(0, 2, 0), V.new(4, 4, 4)), solid(CF.new(4, 2, 0), V.new(4, 4, 4)), solid(CF.new(2, 2, 2.4), V.new(1, 1, 1)) }
	check(near(long(halves, V.new(2, 2, 40)), 2 * (8 + 4), 0.5), `nothing is drawn where two parts meet or across the front, got {long(halves, V.new(2, 2, 40))}`)
	-- a ring round a big hole keeps the hole, one round a slit does not
	local function ring(gap: number): { any }
		return { solid(CF.new(-gap / 2 - 1, 5, 0), V.new(2, 10, 1)), solid(CF.new(gap / 2 + 1, 5, 0), V.new(2, 10, 1)),
			solid(CF.new(0, 9.5, 0), V.new(gap, 1, 1)), solid(CF.new(0, 0.5, 0), V.new(gap, 1, 1)) }
	end
	check(near(long(ring(6), V.new(0, 5, 60)), 2 * (10 + 10) + 2 * (6 + 8), 3), `a big opening is outlined too, got {long(ring(6), V.new(0, 5, 60))}`)
	check(near(long(ring(0.15), V.new(0, 5, 60)), 2 * (4.15 + 10), 1), "a slit is not")

	local ball = long({ solid(CF.new(), V.one * 3, "Ball") }, V.new(3, 5, 30))
	check(near(ball, math.pi * 3, 2.2), `a ball gets a ring, got {ball}`)
	check(#Outline.trace({ solid(CF.new(0, 0, 0), V.new(2, 2, 2)), solid(CF.new(0, 0, 9), V.new(2, 2, 2)) }, V.new(0, 1, 7), Outline.Fine).strokes > 0, "standing inside a model breaks nothing")
	check(Outline.trace({}, V.one, Outline.Fine) == nil, "nothing gives nothing")
end

-- a rarity's gradient
do
	local Looks, Rarity = get(Arcade.shared, "GlowLooks"), get(Arcade.shared, "Rarity")
	for _, name in Rarity.Order do
		local colors = Looks.rarity(name)
		check(colors == Looks.rarity(name), "it is the same table every time")
		local function bright(c: any): number
			return c.R + c.G + c.B
		end
		check(bright(colors[1]) < bright(colors[3]) * 0.6 and bright(colors[3]) < bright(colors[4]), `{name} runs from dark to light`)
	end
	check(Looks.rarity("Nope") == nil and Looks.rarity(nil) == nil, "and no rarity has none")
end

-- on the screen ---------------------------------------------------------------------
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
player.Parent = players
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.Instance.new("PlayerGui", player)
local client = Arcade.client
client.Parent = Mock.game:GetService("ReplicatedStorage")
local Highlighter, GlowBars, Settings = get(client, "Highlighter"), get(client, "GlowBars"), get(client, "Settings")
local camera = Mock.workspace.CurrentCamera
camera.CFrame = CF.lookAt(V.new(20, 14, 20), V.zero)

local function block(parent: any, at: any, size: any): any
	local p = Mock.Instance.new("Part")
	p.CFrame, p.Size, p.Anchored = CF.new(at), size, true
	p.Parent = parent
	return p
end
local function run(seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		Mock.now += 1 / 60
		Highlighter.update(1 / 60)
	end
end
-- the blocks on show: the box round them and how many
local function drawn(): (any, any, number)
	local low, high, n = V.one * math.huge, V.one * -math.huge, 0
	for _, p in Mock.workspace:FindFirstChild("VoxelGlow"):GetChildren() do
		if p.Position.Y < 1000 then
			low, high, n = low:Min(p.Position - p.Size / 2), high:Max(p.Position + p.Size / 2), n + 1
			check(p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch, "nothing about the glow gets in the way")
		end
	end
	return low, high, n
end
local WARM, COLD = { C3.new(1, 0, 0), C3.new(1, 1, 0) }, { C3.new(0, 0, 1), C3.new(0, 1, 1) }

local toy = Mock.Instance.new("Model", Mock.workspace)
local body, head = block(toy, V.new(0, 2, 0), V.new(4, 4, 4)), block(toy, V.new(0, 5, 0), V.new(2, 2, 2))
Highlighter.set("goal", { model = toy, colors = WARM, priority = Highlighter.Priority.goal })
run(1)
local low, high, count = drawn()
check(count > 10 and high.Y > 5.9 and high.Y < 6.6 and low.Y > -0.6, `it wraps the toy, got {low} to {high}`)
check((Highlighter.top("goal") - V.new(0, 6, 0)).Magnitude < 0.06, "and says where its top is")

head:Destroy()
run(1)
low, high = drawn()
check(high.Y < 4.6, `it closes in when the toy loses voxels, got {high}`)

body.CFrame += V.new(5, 0, 0)
run(1 / 60)
low, high = drawn()
check(math.abs((low.X + high.X) / 2 - 5) < 0.3, "it moves in the same frame as the thing")

-- two callers, one thing
Highlighter.set("prompt", { model = toy, colors = COLD, priority = Highlighter.Priority.prompt })
run(1)
local blue = 0
for _, p in Mock.workspace:FindFirstChild("VoxelGlow"):GetChildren() do
	blue += if p.Position.Y < 1000 and p.Color.B > p.Color.R then 1 else 0
end
check(blue == 0, "the goal's colors win over a prompt's")
Highlighter.set("goal", nil)
run(1)
check(select(3, drawn()) > 10, "and the prompt's come back after it")

-- colors: calm keeps them nearly still
local function changes(): number
	local n, was = 0, {}
	for _ = 1, 60 do
		run(1 / 60)
		for _, p in Mock.workspace:FindFirstChild("VoxelGlow"):GetChildren() do
			if p.Position.Y < 1000 then
				n += if was[p] and was[p] ~= tostring(p.Color) then 1 else 0
				was[p] = tostring(p.Color)
			end
		end
	end
	return n
end
local lively = changes()
Settings.set("calm", 1)
local calm = changes()
Settings.set("calm", 0)
check(lively > 0 and calm < lively / 3, `reduce flashing slows the colors, {calm} against {lively} changes`)

-- everything is handed back
toy:Destroy()
run(0.5)
check(GlowBars.stats().used == 0 and select(3, drawn()) == 0, "a toy that is gone leaves nothing lit")
check(Highlighter.stats().lights == 0, "and is forgotten")

-- many at once
local crowd = {}
for i = 1, 60 do
	local thing = Mock.Instance.new("Model", Mock.workspace)
	block(thing, V.new(i % 8 * 3, 1, i // 8 * 3), V.new(2, 2, 2))
	block(thing, V.new(i % 8 * 3, 2.5, i // 8 * 3), V.new(1, 1, 1))
	crowd[i] = thing
	Highlighter.set(thing, { model = thing, colors = COLD })
end
run(3)
local whole, partly = 0, 0
for _, thing in crowd do
	local n, middle = 0, thing:GetPivot().Position
	for _, p in Mock.workspace:FindFirstChild("VoxelGlow"):GetChildren() do
		local off = p.Position - middle
		n += if math.abs(off.X) < 1.4 and math.abs(off.Z) < 1.4 and p.Transparency == 0 then 1 else 0
	end
	whole += if n > 12 then 1 else 0
	partly += if n > 0 and n <= 12 then 1 else 0
end
check(whole > 5 and partly == 0, `an outline is whole or not there at all, {whole} whole and {partly} in part`)
check(GlowBars.stats().used > 200 and GlowBars.stats().used <= GlowBars.most() + 1, "a crowd stays inside the budget")
local made = GlowBars.stats().made
for _, thing in crowd do
	Highlighter.set(thing, nil)
end
run(1)
check(GlowBars.stats().used == 0 and GlowBars.stats().made == made, "and every block goes back to be used again")

-- a shake moves every part as one and its blocks ride along, so nothing is traced again
do
	Highlighter.set("goal", nil)
	run(1)
	local thing = Mock.Instance.new("Model", Mock.workspace)
	local low_, high_ = block(thing, V.new(0, 1, 0), V.new(4, 2, 4)), block(thing, V.new(0, 3, 0), V.new(2, 2, 2))
	Highlighter.set("goal", { model = thing, colors = WARM })
	run(1)
	local before = Highlighter.stats().traces
	local homes = { low_.CFrame, high_.CFrame }
	for i = 1, 60 do
		local turn = CF.Angles(0, 0, math.rad(math.sin(i / 3)))
		low_.CFrame, high_.CFrame = turn * homes[1], turn * homes[2]
		run(1 / 60)
	end
	check(Highlighter.stats().traces == before, `a shake costs no traces, got {Highlighter.stats().traces - before}`)
	for i = 1, 60 do
		high_.CFrame = homes[2] + V.new(math.sin(i / 3), 0, 0)
		run(1 / 60)
	end
	local alone = Highlighter.stats().traces - before
	check(alone >= 1 and alone <= 5, `a part moving by itself is traced a few times a second, got {alone}`)
	high_:Destroy()
	before = Highlighter.stats().traces
	run(0.4)
	check(Highlighter.stats().traces > before, "a lost part is traced within a quarter of a second")
	thing:Destroy()
	run(0.5)
end

-- a place with no model
Highlighter.set("goal", { frame = CF.new(0, 5, 0), size = V.new(8, 10, 2), colors = WARM })
run(1)
check(select(3, drawn()) > 5, "a doorway can be framed too")

-- a part that turns by itself takes its line along
do
	Highlighter.set("goal", nil)
	run(1)
	local thing = Mock.Instance.new("Model", Mock.workspace)
	block(thing, V.new(0, 1, 0), V.new(4, 2, 4))
	local spinner = block(thing, V.new(0, 4, 0), V.new(3, 0.5, 0.5))
	Highlighter.set("goal", { model = thing, colors = WARM })
	run(1)
	for i = 1, 10 do
		spinner.CFrame = CF.new(0, 4, 0) * CF.Angles(0, i / 5, 0)
		run(1 / 60)
		for _, p in Mock.workspace:FindFirstChild("VoxelGlow"):GetChildren() do
			if p.Position.Y > 3 and p.Position.Y < 1000 then
				local at = spinner.CFrame:PointToObjectSpace(p.Position)
				check(math.abs(at.X) < 1.8 and math.abs(at.Y) < 0.6 and math.abs(at.Z) < 0.6, "the line stays on the part while it turns")
			end
		end
	end
	Highlighter.set("goal", nil)
	run(1)
end
-- more lit than there are blocks for, and a thing too big to outline: neither is traced over and over
do
	Highlighter.set("goal", nil)
	Highlighter.set("prompt", nil)
	local many = {}
	for i = 1, 60 do
		local thing = Mock.Instance.new("Model", Mock.workspace)
		block(thing, V.new((i % 8) * 5 - 18, 2, (i // 8) * 5 - 18), V.new(3, 3, 3))
		Highlighter.set(thing, { model = thing, colors = WARM, priority = Highlighter.Priority.trait, range = 400 })
		table.insert(many, thing)
	end
	local wall = Mock.Instance.new("Model", Mock.workspace)
	block(wall, V.new(0, 30, -60), V.new(60, 60, 2))
	Highlighter.set("wall", { model = wall, colors = WARM, range = 400 })
	run(20)
	local used = GlowBars.used()
	check(used > 0 and used <= GlowBars.most(), "the pool is full, not over")
	local before = Highlighter.stats().traces
	run(2)
	local again = Highlighter.stats().traces - before
	check(again <= 9, `what does not fit keeps its trace, got {again} traces in 2 seconds`)
	for _, thing in many do
		Highlighter.set(thing, nil)
		thing:Destroy()
	end
	Highlighter.set("wall", nil)
	wall:Destroy()
end
Arcade.done("highlight")
