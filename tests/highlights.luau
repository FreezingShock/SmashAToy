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
local Shell = get(Arcade.shared, "VoxelShell")

-- the outline of a plain box ------------------------------------------------------
local LIMITS = { bars = 600, planes = 30 }
do
	local shell = Shell.build({ { cframe = CF.new(1, 2, 3), size = V.new(4, 6, 2) } }, 10, LIMITS)
	check(shell.low == V.new(-1, -1, 2) and shell.high == V.new(3, 5, 4), "the outline sits on the box's own faces")
	local function outline(eye: any): number
		local long = 0
		for _, bar in shell.bars do
			long += if Shell.lit(bar, eye) then bar.length else 0
		end
		return long
	end
	check(math.abs(outline(V.new(30, 30, 30)) - 2 * (4 + 6 + 2)) < 1e-3, "from a corner a box shows six edges")
	check(math.abs(outline(V.new(1, 2, 40)) - 2 * (4 + 6)) < 1e-3, "from the front it shows the front's four")
	for _, bar in shell.bars do
		check(bar.place >= 0 and bar.place <= 1, "each bar has a place in the gradient")
	end
end

-- a glass case is outlined outside only, and a gap that lets air in is not filled
do
	local walls = {}
	for _, w in { { 0, 0.1, 0, 6, 0.2, 6 }, { 0, 5.9, 0, 6, 0.2, 6 }, { -2.9, 3, 0, 0.2, 6, 6 }, { 2.9, 3, 0, 0.2, 6, 6 }, { 0, 3, -2.9, 6, 6, 0.2 }, { 0, 3, 2.9, 6, 6, 0.2 } } do
		table.insert(walls, { cframe = CF.new(w[1], w[2], w[3]), size = V.new(w[4], w[5], w[6]) })
	end
	local function inside(shell: any): number
		local n = 0
		for _, bar in shell.bars do
			local p = bar.middle - V.new(0, 3, 0)
			n += if math.max(math.abs(p.X), math.abs(p.Y), math.abs(p.Z)) < 2.9 then 1 else 0
		end
		return n
	end
	check(inside(Shell.build(walls, 0.5, LIMITS, true)) == 0, "nothing is outlined inside a closed case")
	local shell = Shell.build(walls, 0.5, LIMITS, true)
	check(shell.low == V.new(-3, 0, -3) and shell.high == V.new(3, 6, 3), "thin walls still land on their faces")
end

-- however busy the model, the outline stays within what it is allowed
do
	math.randomseed(4)
	local boxes = {}
	for _ = 1, 300 do
		table.insert(boxes, { cframe = CF.new(math.random() * 9, math.random() * 9, math.random() * 9) * CF.Angles(math.random(), math.random(), 0), size = V.new(0.8, 0.5, 1) })
	end
	local shell = Shell.build(boxes, 0.2, { bars = 200, planes = 20 }, true)
	check(shell and #shell.bars <= 200, "a busy model gets a coarser outline, not a heavier one")
	check(Shell.build({}, 1, LIMITS) == nil, "nothing gives nothing")

	-- a stand: floor, back wall, roof, and a counter with things on it
	local stand = {
		{ cframe = CF.new(0, 5, -4), size = V.new(12, 10, 1) }, { cframe = CF.new(0, 10, 0), size = V.new(12, 1, 9) },
		{ cframe = CF.new(0, 1.5, 3), size = V.new(12, 3, 2) },
		{ cframe = CF.new(-5.5, 5, 3), size = V.new(1, 10, 1) }, { cframe = CF.new(5.5, 5, 3), size = V.new(1, 10, 1) },
	}
	for i = -2, 2 do
		table.insert(stand, { cframe = CF.new(i * 2, 4, 3), size = V.new(1, 2, 1) })
	end
	local busy, whole = Shell.build(stand, 1, LIMITS, true), Shell.build(stand, 1, LIMITS, true, nil, true)
	local function seen(shell: any): number
		local n = 0
		for _, bar in shell.bars do
			n += if Shell.lit(bar, V.new(6, 12, 30)) then 1 else 0
		end
		return n
	end
	local plain = Shell.build({ { cframe = CF.new(0, 5.25, 0), size = V.new(12, 10.5, 9) } }, 1, LIMITS)
	check(seen(whole) < seen(plain) * 1.8 and seen(whole) < seen(busy), `a stand asked for whole is close to one plain block, {seen(whole)} bars on show for {seen(plain)}`)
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
check(high.Y < 4.6, "it closes in when the toy loses voxels")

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
check(GlowBars.stats().used > 200 and GlowBars.stats().used <= GlowBars.most() + 1, "a crowd stays inside the budget")
local made = GlowBars.stats().made
for _, thing in crowd do
	Highlighter.set(thing, nil)
end
run(1)
check(GlowBars.stats().used == 0 and GlowBars.stats().made == made, "and every block goes back to be used again")

-- a place with no model
Highlighter.set("goal", { frame = CF.new(0, 5, 0), size = V.new(8, 10, 2), colors = WARM })
run(1)
check(select(3, drawn()) > 5, "a doorway can be framed too")

-- speed
do
	local boxes = {}
	for i = 1, 15 do
		table.insert(boxes, { cframe = CF.new(i % 3, i // 3, 0) * CF.Angles(0.1 * i, 0, 0), size = V.new(0.9, 1.1, 0.9) })
	end
	local t = os.clock()
	for _ = 1, 50 do
		Shell.build(boxes, 0.35, LIMITS)
	end
	print(`a character's outline takes {string.format("%.2f", (os.clock() - t) / 50 * 1000)} ms here`)
end
Arcade.done("highlight")
