-- lune run tests/combat_cam
-- The fight camera, through the real client and server: every weapon moves it in quick moves and snaps, never into anything, attacks land
-- as they do without it, and it always ends exactly on the player's own view.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local runs = require("./part")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Tools, Rules, Shot, AttackPose = load("Tools"), load("Rules"), load("CombatShot"), load("AttackPose")

-- every shot, for the smallest and biggest toys: a real view, inside the room
for name, view in Shot.Views do
	local plan = Shot.Plans[name]
	check(plan, `{name} has a plan`)
	for _, half in { V.new(1, 1, 1), V.new(4, 6, 4), V.new(13.5, 15, 13.5) } do
		for _, side in { -1, 1 } do
			local from, to, delay = V.new(3, 3, 17), V.new(0.5, half.Y, half.Z), 1
			for t = 0, delay + plan.stay, 1 / 60 do
				local seen = Shot.fit(view({ t = t, delay = delay, side = side, me = V.new(2, 4, half.Z + 3), stand = from, from = from, to = to,
					half = half, at = from:Lerp(to, math.min(t, 1)), seat = V.new(6, 7, half.Z + 12), gaze = V.new(2, 4, half.Z + 1) }))
				local eye = V.new(math.sin(seen.angle) * seen.far, seen.height, math.cos(seen.angle) * seen.far)
				check(eye == eye and seen.look == seen.look and seen.fov > 40 and seen.fov < 95, `{name} is a real view at {t}`)
				check((eye - seen.look).Magnitude > 3, `{name} is not inside what it looks at, {t}`)
			end
		end
	end
end
for _, tool in Tools.List do
	check(AttackPose.get(tool.id).combo or Shot.Plans[tool.id], `{tool.id} has a camera shot`)
end

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 7, won = {}, upgrades = {}, tools = owned,
	pad = { id = "world_tree", mult = 1, removed = 0, size = "colossal" } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local set, session, worldTree = ToyPad.set, nil, nil
ToyPad.set = function(s, toy, ...)
	session, worldTree = s, toy
	return set(s, toy, ...)
end
local game = Arcade.start()
game.enter()
local character, root, humanoid, backpack = game.character, game.rootPart, game.humanoid, game.backpack
local pad = game.find("PadTop").Position
local Client = Arcade.client
local Cam, Settings, Anim = Mock.require(Client:FindFirstChild("CombatCam")), Mock.require(Client:FindFirstChild("Settings")),
	Mock.require(Client:FindFirstChild("Anim"))
local lens = Mock.workspace.CurrentCamera
local Type = roblox.Enum.CameraType

-- rays are the real ones, unless a check below makes up a wall
local cast = rawget(Mock.workspace, "_props").Raycast
local wall = nil
rawget(Mock.workspace, "_props").Raycast = function(self, from, along, params)
	if wall then
		return wall(from, along)
	end
	return cast(self, from, along, params)
end

-- Roblox's camera, near enough: it turns from wherever the camera looks now, and follows the player
local zoom, drag = 13, 0
local function ownView()
	local way = CF.Angles(0, drag, 0):VectorToWorldSpace(lens.CFrame.LookVector)
	local head = root.Position + V.new(0, 1.5, 0)
	return CF.lookAt(head - way * zoom, head)
end
Mock.game:GetService("RunService"):BindToRenderStep("Roblox", 200, function()
	if lens.CameraType ~= Type.Scriptable then
		lens.CFrame = ownView()
	end
end)
local furthest, busy, was, inside = 0, 0, nil, nil -- busy: the longest run of frames it was on the move
local home, run = nil, 0
Mock.game:GetService("RunService"):BindToRenderStep("Watch", 5000, function(dt)
	local at = lens.CFrame.Position
	furthest = math.max(furthest, if home then (at - home).Magnitude else 0)
	local pace = if was then (at - was).Magnitude / dt else 0
	run = if pace > 12 then run + dt else 0
	busy = math.max(busy, run)
	if Cam.active() then
		local toy = game.toyFolder:GetChildren()[1]
		if toy then
			local middle, size = toy:GetBoundingBox()
			local p, h = middle:PointToObjectSpace(at), size / 2
			if math.abs(p.X) < h.X and math.abs(p.Y) < h.Y and math.abs(p.Z) < h.Z then
				inside = "the toy"
			end
		end
		if at.Y < pad.Y + 1 then
			inside = "the ground"
		elseif (at - root.Position).Magnitude < 3 then
			inside = "the player"
		end
	end
	was = at
end)

local hits = 0
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind)
	hits += if kind == "hit" then 1 else 0
end)
local function hold(id: string)
	humanoid:UnequipTools()
	for _, held in character:GetChildren() do
		if held:IsA("Tool") then
			held.Parent = backpack
		end
	end
	if Tools.get(id).bare then
		return Arcade.fists()
	end
	local item = backpack:FindFirstChild(Tools.get(id).name)
	item.Parent = character
	return item
end
-- stands the player beside the pad with the camera behind them
local function stand(size: string?)
	Mock.step(2, 1 / 60)
	ToyPad.set(session, worldTree, 1, 0, nil, size or "colossal")
	root.CFrame = CF.lookAt(pad + V.new(0, 1.8, 16.5), pad + V.new(0, 1.8, 0))
	lens.CameraType, lens.FieldOfView = Type.Custom, 70
	lens.CFrame = CF.lookAt(root.Position + V.new(3, 7, 11), root.Position + V.new(0, 1.5, 0))
	Mock.step(1, 1 / 60)
	check(not Cam.active(), "the player's own view before a fight")
	furthest, busy, was, hits, inside, run, home = 0, 0, nil, 0, nil, 0, lens.CFrame.Position
end
local function same(a, b): boolean
	return (a.Position - b.Position).Magnitude < 0.05 and a.LookVector:Dot(b.LookVector) > 0.99999
end
local function press(item, seconds: number)
	item.Activated:Fire()
	Mock.step(seconds, 1 / 60)
	item.Deactivated:Fire()
end

-- two parts for tools/test.sh (tests/part.luau), not indented so that branches still merge
local hammer
if runs(1) then
for _, tool in Tools.List do
	local item = hold(tool.id)
	stand()
	local before = lens.CFrame
	press(item, math.max(1.6, tool.delay + 0.9))
	check(Cam.active() or furthest > 1, `{tool.id} starts the fight camera`)
	Mock.step(3 + (if Shot.Plans[tool.id] then Shot.Plans[tool.id].stay else 0), 1 / 60)
	check(hits > 0, `{tool.id} hits, {hits}`)
	check(furthest > 1, `{tool.id} moves the camera, {furthest}`)
	check(busy < 0.75, `{tool.id} has no long sweeps, {busy} seconds on the move`)
	check(not inside, `{tool.id} keeps the camera out of {inside}`)
	check(not Cam.active(), `{tool.id} gives the camera back`)
	check(same(before, lens.CFrame) and math.abs(lens.FieldOfView - 70) < 1e-3, `{tool.id} ends on the player's own view`)
	check(lens.CameraType == Type.Custom, `{tool.id} never takes Roblox's camera away`)
end

-- a rocket is one cut to the side and one home, whichever side it is (Nate: fewer camera jumps)
for shot = 1, 2 do
	local item = hold("rocket")
	Mock.step(46, 0.1)
	stand()
	local cuts, before = 0, lens.CFrame.Position
	item.Activated:Fire()
	for frame = 1, 300 do
		Mock.step(1 / 60, 1 / 60)
		if frame == 5 then
			item.Deactivated:Fire()
		end
		cuts += if (lens.CFrame.Position - before).Magnitude > 3 then 1 else 0
		before = lens.CFrame.Position
	end
	check(cuts >= 1 and cuts <= 2, `rocket shot {shot} cuts at most twice, {cuts} times`)
end

local function recharge()
	Mock.step(46, 0.1) -- as long as the nuke takes
end

-- the widest toy, from right beside the pad: this is where Studio saw the camera inside the toy
worldTree = Mock.require(Arcade.shared:FindFirstChild("Toys"):FindFirstChild("kraken_galleon"))
for _, id in { "anvil", "hammer", "nuke", "rocket" } do
	if id == "nuke" then
		recharge()
	end
	local item = hold(id)
	stand()
	press(item, Tools.get(id).delay + 1.3)
	Mock.step(4.5, 1 / 60)
	check(hits > 0 and not inside and not Cam.active(), `{id} on a Colossal ship keeps the camera out of {inside}`)
end

-- another weapon works at once while the nuke is falling
local nuke = hold("nuke")
recharge()
stand()
press(nuke, 0.5)
check(Cam.active(), "the nuke's scene starts")
hammer = hold("hammer")
hits = 0
press(hammer, 1.5)
check(hits >= 2, `the hammer hits during the nuke's scene, {hits}`)
check(Cam.active(), "and the scene goes on")

-- turning their own camera during a fight is kept afterwards
stand()
local yaw = lens.CFrame.LookVector
hammer.Activated:Fire()
Mock.step(0.8, 1 / 60)
drag = 0.02
Mock.step(0.5, 1 / 60)
drag = 0
hammer.Deactivated:Fire()
Mock.step(4, 1 / 60)
local turned = math.deg(math.acos(math.clamp(((lens.CFrame.LookVector * V.new(1, 0, 1)).Unit):Dot((yaw * V.new(1, 0, 1)).Unit), -1, 1)))
check(math.abs(turned - math.deg(0.02 * 30)) < 3, `their own turning is kept, {turned}`)

-- the pointer means what it meant in the player's own view
stand()
local own = lens.CFrame
hammer.Activated:Fire()
Mock.step(1.5, 1 / 60)
local steady = Cam.steady({ Origin = lens.CFrame.Position, Direction = lens.CFrame.LookVector })
check(math.abs((steady.Origin - own.Position).Magnitude) < 2.5 and steady.Direction:Dot(own.LookVector) > 0.98, "a pointer ray is taken from the player's own view")

-- another scene takes the camera in the middle: it starts from the player's view and is left alone
Cam.stop()
check(same(lens.CFrame, own) and not Cam.active(), "stop puts the player's view back at once")
Mock.step(0.8, 1 / 60)
check(Cam.active(), "the next swing starts it again")
lens.CameraType = Type.Scriptable
lens.CFrame = CF.new(1, 2, 3)
Mock.step(1, 1 / 60)
check(not Cam.active() and lens.CFrame.Position == V.new(1, 2, 3), "a scripted scene keeps the camera")
hammer.Deactivated:Fire()

-- something turns the player to a new view: that stays
stand()
press(hammer, 1)
lens.CFrame = CF.lookAt(root.Position + V.new(-12, 5, 0), root.Position)
local moved = lens.CFrame.LookVector
Mock.step(2, 1 / 60)
check(not Cam.active() and lens.CFrame.LookVector:Dot(moved) > 0.98, "a view set by another script is kept")

end
if runs(2) then
worldTree = Mock.require(Arcade.shared:FindFirstChild("Toys"):FindFirstChild("kraken_galleon"))
-- a held combo: a jump now and then, never far round, and the player is in the picture
local function watch(id: string, size: string)
	hold(id)
	stand(size)
	local item = character:FindFirstChildOfClass("Tool")
	local cuts, soonest, widest, first, lowest, highest, steady, last, before = 0, 99, 0, 99, 99999, -99999, true, nil, nil
	item.Activated:Fire()
	for frame = 1, 600 do
		Mock.step(1 / 60, 1 / 60)
		local now = lens.CFrame
		if before and (now.Position - before.Position).Magnitude > 3 then
			cuts += 1
			if last then
				soonest = math.min(soonest, (frame - last) / 60)
			else
				first = frame / 60
			end
			last = frame
			widest = math.max(widest, math.deg(math.acos(math.clamp((now.LookVector * V.new(1, 0, 1)).Unit:Dot((before.LookVector * V.new(1, 0, 1)).Unit), -1, 1))))
		end
		before, lowest, highest = now, math.min(lowest, now.Position.Y), math.max(highest, now.Position.Y)
		steady = steady and Cam.calm() and math.abs(lens.FieldOfView - 70) < 1e-3 and math.abs(now.RightVector.Y) < 1e-3
	end
	item.Deactivated:Fire()
	Mock.step(3, 1 / 60)
	check(steady, `{id}: a combo never zooms or tilts the view`)
	check(cuts >= 1 and cuts <= 5, `{id} on a {size} toy jumps when the side changes, {cuts} times in 10 seconds`)
	check(first > 1.1 and soonest > 1.1, `{id} on a {size} toy stays a while on each side, {first} then {soonest} seconds`)
	check(widest < 125, `{id} on a {size} toy: no jump turns further, {widest}`)
	check(highest < pad.Y + 19.5, `{id} on a {size} toy: never up behind the beams, {highest - pad.Y}`)
	check(lowest > pad.Y + 5, `{id} on a {size} toy: never down at the floor, {lowest - pad.Y}`)
end
-- the view rests while the player is near the middle of the screen, and follows no further than it must
do
	local seat, first = V.new(0, 8, 20), V.new(0, 4, 0)
	local function off(a, b): number
		return math.deg(math.acos(math.clamp((a - seat).Unit:Dot((b - seat).Unit), -1, 1)))
	end
	check(off(Shot.gaze(seat, V.new(2, 5, 0), V.new(2, 5, 0), first), first) < 0.01, "a blow close by does not turn the view")
	for _, at in { V.new(14, 4, 0), V.new(-14, 18, 2), V.new(0, 20, -3), V.new(9, 1, 8) } do
		local now = Shot.gaze(seat, at, at, first)
		check(off(now, at) < 14 and off(now, first) < off(at, first), `the player stays near the middle, {off(now, at)}`)
	end
	check(Shot.gaze(seat, first, first, nil) == first, "a new view starts on the player")
end
-- clicking for every strike is as calm as holding: one fight from the first click to the last
for _, one in { { "hammer", 0.7 }, { "fists", 0.4 } } do
	local item = hold(one[1])
	stand()
	local cuts, before, left = 0, lens.CFrame.Position, 0
	for click = 1, 9 do
		item.Activated:Fire()
		for frame = 1, math.floor(one[2] * 60) do
			Mock.step(1 / 60, 1 / 60)
			if frame == 5 then
				item.Deactivated:Fire()
			end
			cuts += if (lens.CFrame.Position - before).Magnitude > 3 then 1 else 0
			left += if Cam.calm() then 0 else 1
			before = lens.CFrame.Position
		end
	end
	check(left < 3, `{one[1]}: the camera does not go home between clicks, {left} frames`)
	check(cuts <= 3, `{one[1]}: clicking jumps no more than holding, {cuts} times`)
	-- and the way home keeps clear of the player
	local near = math.huge
	for _ = 1, 180 do
		Mock.step(1 / 60, 1 / 60)
		near = math.min(near, (lens.CFrame.Position - root.Position).Magnitude)
	end
	check(near > 8, `{one[1]}: the way home does not go through the player, {near} studs`)
	check(not Cam.active(), `{one[1]}: it does go home`)
end
-- what no ray hits is written down in CombatShot: it has to match the room
do
	local plot = game.find("Banner")
	local floor = game.toyFolder:GetChildren()[1]:GetAttribute("Floor")
	local sign = floor:PointToObjectSpace(plot.Position)
	check(Shot.shaded(sign - V.new(0, 0, 3), sign + V.new(0, 0, 3)), "the sign is where the camera thinks it is")
	local lantern = game.find("LanternWall")
	local edge = floor:PointToObjectSpace(V.new(lantern.Position.X, lantern.Position.Y - lantern.Size.Y / 2, lantern.Position.Z))
	check(Shot.shaded(V.new(0, 28, 0), V.new(0, 21, 28)) and not Shot.shaded(V.new(0, 25, -5), V.new(0, 11, -28)), "a high player is seen only through the opening in the ceiling")
	check(math.abs(edge.Y - 22.8) < 1.2 and math.max(math.abs(edge.X), math.abs(edge.Z)) > 14, `the opening is where the camera thinks it is, {edge}`)
end
for _, one in { { "hammer", "colossal" }, { "nunchucks", "colossal" }, { "bat", "small" } } do
	watch(one[1], one[2])
end
hammer = hold("hammer")

-- a wall in the way brings it closer
stand()
wall = function(from, along)
	return { Instance = { Transparency = 0, Size = V.new(40, 20, 1) }, Position = from + along * 0.5, Normal = V.new(0, 0, 1) }
end
press(hammer, 1.5)
Mock.step(4, 1 / 60)
check(not Cam.active(), "it still gets home past a wall")
wall = nil

-- a model standing where the camera wants to be: it stops short of it
stand()
hammer.Activated:Fire()
Mock.step(1.4, 1 / 60)
local block, looks, within = lens.CFrame.Position, 0, 0
rawget(Mock.workspace, "_props").GetPartBoundsInRadius = function(_, at, radius)
	looks += 1
	return if (at - block).Magnitude < 3 + radius then { { Transparency = 0 } } else {}
end
for frame = 1, 150 do
	Mock.step(1 / 60, 1 / 60)
	if frame == 1 then
		continue -- it was standing there when the model appeared
	end
	within += if Cam.active() and (lens.CFrame.Position - block).Magnitude < 3 then 1 else 0
end
hammer.Deactivated:Fire()
check(looks > 5 and within == 0, `it stays out of a model in its way, {within} frames inside`)
rawget(Mock.workspace, "_props").GetPartBoundsInRadius = function()
	return {}
end
Mock.step(2, 1 / 60)

-- the player's own weapon never covers the view, and is whole again afterwards
stand()
local head = Mock.Instance.new("Part", hammer)
head.Size = V.new(2, 2, 2)
hammer.Activated:Fire()
Mock.step(0.8, 1 / 60)
check(Cam.active() and head.LocalTransparencyModifier == 0, "a weapon far from the camera is whole")
for _ = 1, 3 do
	head.CFrame = lens.CFrame * CF.new(0, 0, -3)
	Mock.step(1 / 60, 1 / 60)
end
check(head.LocalTransparencyModifier > 0.9, `right in front of it, it is gone, {head.LocalTransparencyModifier}`)
hammer.Deactivated:Fire()
Mock.step(3, 1 / 60)
check(not Cam.active() and head.LocalTransparencyModifier == 0, "and back when the camera goes home")
head:Destroy()

-- far away, off, first person and Reduce Motion: the camera stays put
stand()
press(hammer, 1)
root.CFrame += V.new(300, 0, 0)
Mock.step(0.1, 1 / 60)
check(not Cam.active(), "leaving ends it")
local function still(why: string)
	press(hammer, 1.5)
	check(hits > 0 and not Cam.active() and furthest < 3, `{why}: the camera stays with the player, {furthest}`)
end
stand()
Settings.set("cinema", 0)
still("switched off")
Settings.set("cinema", 1)
stand()
local keys = Mock.game:GetService("UserInputService")
zoom, keys.MouseBehavior = 0.5, roblox.Enum.MouseBehavior.LockCenter
Mock.step(0.2, 1 / 60)
furthest, home = 0, lens.CFrame.Position
still("first person")
-- something close behind the player squeezes Roblox's camera in just as near: the fight is still shown
keys.MouseBehavior = roblox.Enum.MouseBehavior.Default
hits = 0
press(hammer, 1.5)
check(hits > 0 and Cam.active() and (lens.CFrame.Position - root.Position).Magnitude > 8, "a squeezed camera does not end it")
zoom = 13
stand()
Anim.reduced = function()
	return true
end
still("Reduce Motion")

end
rawget(Mock.workspace, "_props").Raycast = cast
Arcade.done("combat camera")
