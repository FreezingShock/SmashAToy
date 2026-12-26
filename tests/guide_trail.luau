-- lune run tests/guide_trail: the goal trail finds its way round everything the server really builds,
-- quickly, and its voxels keep to a budget, follow the settings and get out of the way.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local check = Arcade.check
local function module(folder: any, name: string): any
	return Mock.require(folder:FindFirstChild(name))
end
local game = Arcade.start()
local Walkways, Looks, Layout = module(Arcade.shared, "Walkways"), module(Arcade.shared, "TrailLooks"), module(Arcade.shared, "MapLayout")
local Rooms, ArcadeColors = module(Arcade.shared, "Rooms"), module(Arcade.shared, "ArcadeColors")

-- the way, against every solid part of the built map ------------------------------------------
type Solid = { frame: any, half: any, name: string }
local bins: { [string]: { Solid } } = {}
local function bin(x: number, z: number): string
	return `{x // 8} {z // 8}`
end
for _, d in Mock.workspace:GetDescendants() do
	if d:IsA("BasePart") and d.Size and d.CanCollide ~= false and not d:IsDescendantOf(game.character) then
		local reach = d.Size.Magnitude / 2
		local at = d.Position
		if at.Y - reach < 4 and at.Y + reach > 1.6 then
			local c = { d.CFrame:GetComponents() }
			local s = d.Size
			local ex = (math.abs(c[4]) * s.X + math.abs(c[5]) * s.Y + math.abs(c[6]) * s.Z) / 2
			local ez = (math.abs(c[10]) * s.X + math.abs(c[11]) * s.Y + math.abs(c[12]) * s.Z) / 2
			for x = (at.X - ex) // 8, (at.X + ex) // 8 do
				for z = (at.Z - ez) // 8, (at.Z + ez) // 8 do
					local key = `{x} {z}`
					bins[key] = bins[key] or {}
					table.insert(bins[key], { frame = d.CFrame, half = s / 2, name = `{(d.Parent :: any).Name}.{d.Name}` })
				end
			end
		end
	end
end
local function blocker(at: any): string?
	for _, solid in bins[bin(at.X, at.Z)] or {} do
		for _, y in { 1.8, 3.5 } do
			local p = solid.frame:PointToObjectSpace(V.new(at.X, y, at.Z))
			if math.abs(p.X) < solid.half.X and math.abs(p.Y) < solid.half.Y and math.abs(p.Z) < solid.half.Z then
				return solid.name
			end
		end
	end
	return nil
end

-- behind the Toy Cannon's stand in one of the rooms
local function cornered(from: any): boolean
	for _, room in Layout.rooms do
		local s = if room.yaw == 180 then -1 else 1
		if math.abs(s * (from.X - room.x) + 40) < 1 and math.abs(s * (from.Z - room.z) + 33) < 1 then
			return true
		end
	end
	return false
end

local slowest, flood, longest, bad = 0, 0, 0, {}
local routes, floods, spent, flooded = 0, 0, 0, 0
local function walk(goal: any, field: any, from: any, what: string)
	local began = os.clock()
	local route = Walkways.route(field, from)
	slowest = math.max(slowest, os.clock() - began)
	routes, spent = routes + 1, spent + os.clock() - began
	check(route, `{what}: a way from ({from.X}, {from.Z})`)
	longest = math.max(longest, route.length)
	check(math.abs(route.left[#route.points]) < 1e-6 and route.length >= 0, `{what}: counts down to nothing`)
	for left = 0, route.length, 0.5 do
		local at, way = Walkways.at(route, left)
		-- the whole width of an arrow, once it is clear of wherever the player happens to stand.
		-- The seat by the centrepiece (66, 4) has no way out that is wide enough, nor has the corner behind the
		-- cannon's stand.
		local wide = if left > 1.5 and route.length - left > 7 then (if from.X == 66 or cornered(from) then 1 else 2.1) else 0
		local side = V.new(-way.Z, 0, way.X) * wide
		local hit = blocker(at) or blocker(at + side) or blocker(at - side)
		if hit then
			bad[`{what} from ({from.X}, {from.Z}) runs through {hit} at ({math.round(at.X)}, {math.round(at.Z)})`] = true
		end
	end
	local last = route.points[#route.points]
	check((last - V.new(goal.X, 0, goal.Z)).Magnitude < 26, `{what}: ends at the goal`)
	return route
end

local state = game.last.state
local starts = { V.new(0, 3, 0), V.new(-110, 3, 38), V.new(110, 3, -38), V.new(-190, 3, 26), V.new(200, 3, 40), V.new(-20, 3, 10), V.new(-73, 3, 13), V.new(-73, 3, -13), V.new(66, 3, 4) }
-- a prompt works from wherever its trail ends, and from wherever the trail says the player is there
local function works(prompt: any, field: any, goal: any, route: any, what: string)
	local range, point = prompt.MaxActivationDistance, prompt.Parent.Position
	local last = route.points[#route.points]
	local far = (V.new(last.X, 3, last.Z) - point).Magnitude
	check(far <= range - 5, `{what}: ends {far} studs from a prompt that reaches {range}`)
	for turn = 0, 350, 10 do
		for away = 1, 20 do
			local at = V.new(goal.X + math.cos(math.rad(turn)) * away, 3, goal.Z + math.sin(math.rad(turn)) * away)
			if Walkways.away(field, at) <= 0 then
				check((at - point).Magnitude <= range - 3, `{what}: arrives {(at - point).Magnitude} studs from a prompt that reaches {range}`)
			end
		end
	end
end
local function promptUnder(parent: any, near: any): any
	local best, least = nil, math.huge
	for _, d in parent:GetDescendants() do
		if d.ClassName == "ProximityPrompt" and (d.Parent.Position - near).Magnitude < least then
			best, least = d, (d.Parent.Position - near).Magnitude
		end
	end
	check(least < 0.5, "found the prompt at a goal")
	return best
end
do
	local map = Mock.workspace.Factories
	local goals = { claw = state.claw, sell = state.sell, cart = state.cart }
	for name, goal in goals do
		local field = Walkways.field(goal, { [state.plot] = 0 })
		local prompt = promptUnder(map, goal)
		local from = table.clone(starts)
		table.move({ V.new(-18, 3, 48), V.new(18, 3, 48), V.new(0, 3, 40), V.new(-3.5, 3, 27.5), V.new(12, 3, 21) }, 1, 5, #from + 1, from)
		for _, spot in from do
			works(prompt, field, goal, walk(goal, field, spot, name), name)
		end
	end
end
for index, room in Layout.rooms do
	local s = if room.yaw == 180 then -1 else 1
	local function here(x: number, z: number): any
		return V.new(room.x + s * x, 3, room.z + s * z)
	end
	local goals = { claw = here(-38, 27), pad = here(0, 0), sell = here(32, 32), door = here(0, 48) }
	for name, goal in goals do
		local began = os.clock()
		local field = Walkways.field(goal, { [index] = 0 })
		flood = math.max(flood, os.clock() - began)
		floods, flooded = floods + 1, flooded + os.clock() - began
		local what = `room {index} {name}`
		for _, from in starts do
			walk(goal, field, from, what)
		end
		for _, from in { here(0, 40), here(-40, -33), here(40, -30), here(0, -30), here(30, 20), here(-36, 5) } do
			walk(goal, field, from, what)
		end
		-- from a friend's room
		local other = index % 6 + 1
		local away = Layout.rooms[other]
		walk(goal, Walkways.field(goal, { [index] = 0, [other] = 0 }), V.new(away.x + 20, 3, away.z - 20), what .. ", from a friend's")
	end
end
for level = 1, Rooms.MAX do
	local field = Walkways.field(V.new(0, 3, -100), { [2] = level })
	check(Walkways.route(field, V.new(0, 3, 0)), `a way into a bigger room, level {level}`)
end
for problem in bad do
	print("FAIL " .. problem)
end
check(next(bad) == nil, "the trail goes through something solid")
print(string.format("a goal %.1f ms (first %.1f), a route %.2f ms (worst %.2f), longest way %d studs", flooded / floods * 1000, flood * 1000,
	spent / routes * 1000, slowest * 1000, longest))
check(flood < 0.25 and slowest < 0.05, "the way is found quickly")

-- on the belt it rides higher
check(Walkways.floor(0, 30) > Walkways.floor(0, 20) and Walkways.floor(0, 40) == Walkways.floor(0, 20), "the trail lifts over the belt")

-- the looks ------------------------------------------------------------------------------------
for id, look in Looks.Goals do
	check(#Looks.ramp(look.colors) == Looks.SHADES and #look.colors >= 4, `{id} has a run of colors`)
end
for i = 1, 6 do
	check(Looks.of("door", i).main == ArcadeColors.of(i), "the way home has the Arcade's color")
end

-- on screen --------------------------------------------------------------------------------------
game.enter()
module(Arcade.client, "Settings").set("guide", 1)
local function trail(): any
	return Mock.workspace:FindFirstChild("GoalTrail")
end
local function near(): number -- cubes in use
	local n = 0
	for _, d in trail():GetDescendants() do
		if d.Name == "TrailVoxel" and d.Position.Y < 100 then
			n += 1
		end
	end
	return n
end
local toClient = Mock.game:GetService("ReplicatedStorage").ToClient
state = table.clone(game.last.state)
state.whole = true -- a made-up state is sent whole (shared/StateDelta)
local function tell(change: { [string]: any })
	for key, value in change do
		state[key] = value
	end
	toClient:FireClient(game.player, "state", state)
	Mock.step(0.6)
end
local room = Layout.rooms[state.plot]
local out = -math.sign(room.z)
state.won = { biscuit_bot = 1 }
tell({ bagVoxels = 0, bagValue = 0, loose = 0, stash = {} })
state.toy = nil
game.goTo(V.new(room.x, 1, 0))
tell({})
check(trail(), "the trail shows")
check(near() > 60, `it is made of voxels: {near()}`)
local total = 0
for _, d in trail():GetDescendants() do
	if d:IsA("BasePart") then
		total += 1
		check(d.Anchored and not d.CanCollide and not d.CanQuery and not d.CanTouch and not d.CastShadow, "the trail never touches play")
	end
end
check(total <= 240, `a small budget of parts: {total}`)
local glow = trail().GoalGlow:FindFirstChildOfClass("PointLight")
check(glow.Color == Looks.Goals.win.main, "the claw machine is cyan")

-- what it leads to is lit
local Highlighter = module(Arcade.client, "Highlighter")
local asked, pile = nil, nil
local set, pileOf = Highlighter.set, Highlighter.pile
Highlighter.set = function(key: any, spec: any)
	if key == "goal" then
		asked = spec
	end
	return set(key, spec)
end
Highlighter.pile = function(colors: any)
	pile = colors
	return pileOf(colors)
end
Mock.step(0.3)
check(asked and asked.model == Mock.workspace.Factories.Plot1:FindFirstChild("ClawMachine") and asked.colors == Highlighter.rarity(asked.model) and asked.colors, "the claw machine is lit, in its rarity")
do
	local stand, camera = Mock.workspace.Factories.Plot1:FindFirstChild("ClawMachine"), Mock.workspace.CurrentCamera
	local at, was = stand:GetAttribute("Origin"), camera.CFrame
	for _, away in { 10, 40, 90 } do
		camera.CFrame = roblox.CFrame.lookAt((at * roblox.CFrame.new(0, 7, away)).Position, at.Position)
		Mock.step(1.5)
		for _, d in trail().GoalArrow:GetChildren() do
			if d.Position.Y < 1000 then
				check(d.Position.Y - d.Size.Y / 2 > 9, `from {away} studs the arrow hangs clear of the claw machine's play and its card`)
				check(((d.Position - at.Position) * V.new(1, 0, 1)).Magnitude < 13, "and right before it")
			end
		end
		local beam = trail():FindFirstChild("GoalGlow"):FindFirstChildOfClass("Beam")
		check((beam.Width0 < 0.01) == (away == 10), "its light steps aside up close")
	end
	camera.CFrame = was
	Mock.step(0.3)
end
for _, d in Mock.workspace:GetDescendants() do
	check(d.ClassName ~= "Highlight", "nothing shows through walls")
end

-- it marches
local function moved(seconds: number): number
	local was, most = {}, 0
	for _, d in trail():GetDescendants() do
		if d.Name == "TrailVoxel" and d.Position.Y < 100 then
			was[d] = d.Position
		end
	end
	Mock.step(seconds)
	for d, at in was do
		most = math.max(most, (d.Position - at).Magnitude)
	end
	return most
end
check(moved(0.2) > 0.5, "it moves")

-- each arrow is one solid piece: its cubes keep their places while it marches and hops
local cubes = {}
for _, d in trail():GetChildren() do
	if d.Name == "TrailVoxel" then
		table.insert(cubes, d)
	end
end
local solid = 0
for _ = 1, 12 do -- the way to the machine is short, so few arrows at a time
	Mock.step(0.13)
	for first = 1, math.floor(Looks.Trail.length / Looks.Trail.gap) * #Looks.Chevron, #Looks.Chevron do
		local nose = cubes[first]
		if nose.Position.Y < 100 and nose.Size.X > Looks.CUBE * 0.95 then
			solid += 1
			for k, spot in Looks.Chevron do
				local at = nose.CFrame:PointToObjectSpace(cubes[first + k - 1].Position)
				local want = V.new(spot[1] - Looks.Chevron[1][1], 0, spot[2] - Looks.Chevron[1][2]) * Looks.STEP * nose.Size.X / Looks.CUBE
				check((at - want).Magnitude < 0.06, "an arrow comes apart")
			end
		end
	end
end
check(solid > 20, "whole arrows were seen")

-- a new goal changes its colors
tell({ bagVoxels = state.capacity, bagValue = 50 })
Mock.step(0.5)
check(glow.Color == Looks.Goals.sell.main, "selling is green")
check(asked and asked.colors == Looks.Goals.sell.colors, "whoever buys is lit in the colors of selling")

-- loose parts are lit up as a pile, with nothing else lit
tell({ bagVoxels = 0, bagValue = 0, loose = 9 })
Mock.step(0.5)
check(not asked and pile, "loose parts glow stronger")
tell({ bagVoxels = state.capacity, bagValue = 50, loose = 0 })
Mock.step(0.5)
check(asked and pile == nil, "and calm down after")

-- what the big arrow stands in front of
do
	local GuideTrail, camera = module(Arcade.client, "GuideTrail"), Mock.workspace.CurrentCamera
	local low, high = V.new(1, 1, 1) * 1e9, V.new(1, 1, 1) * -1e9
	for _, d in trail().GoalArrow:GetChildren() do
		low, high = low:Min(d.Position), high:Max(d.Position)
	end
	local middle, was = (low + high) / 2, camera.CFrame
	camera.CFrame = roblox.CFrame.lookAt(middle + V.new(0, 2, 30), middle)
	local through = (middle - camera.CFrame.Position).Unit
	check(GuideTrail.covers(middle + through * 6), "it covers what is behind it")
	check(not GuideTrail.covers(middle - through * 10), "not what is in front")
	check(not GuideTrail.covers(middle + through * 6 + V.new(14, 0, 0)), "nor what is beside it")
	camera.CFrame = was
end

-- the sell stand's own sign shows from across the room on the very first walk: the big arrow stays, behind it
do
	local camera, home, was = Mock.workspace.CurrentCamera, game.rootPart.CFrame, Mock.workspace.CurrentCamera.CFrame
	local point = game.find("SellPoint")
	local out = point.Parent:GetAttribute("Origin"):VectorToWorldSpace(V.new(0, 0, 1))
	local function arrow(): boolean
		for _, d in trail().GoalArrow:GetChildren() do
			if d.Position.Y < 1000 then
				return true
			end
		end
		return false
	end
	local function sign(): boolean
		for _, d in game.player.PlayerGui:GetDescendants() do
			if d.Name == "Title" and d.ClassName == "TextLabel" and d.Text == "SELL INSTANTLY!" then
				return true
			end
		end
		return false
	end
	local function from(studs: number)
		game.rootPart.CFrame = roblox.CFrame.new(point.Position + out * studs)
		camera.CFrame = roblox.CFrame.lookAt(point.Position + out * (studs + 12) + V.new(0, 6, 0), point.Position)
		Mock.step(1.5)
	end
	from(60)
	check(arrow() and not sign(), "from far off the arrow says where")
	for _, studs in { 40, 30, 20, 14 } do
		from(studs)
		check(sign(), `the sign shows from {studs} studs`)
		check(arrow(), `and the arrow stays behind it from {studs}`)
		check(trail():FindFirstChild("GoalGlow").Position.Y < 1000, "the light on the goal stays")
		for _ = 1, 30 do
			Mock.step(1 / 30, 1 / 30)
			check(sign() and arrow(), "neither flickers")
		end
	end
	from(60)
	check(arrow() and not sign(), "and the sign goes as it came")
	game.rootPart.CFrame, camera.CFrame = home, was
	Mock.step(1)
end

-- the big arrow keeps off the SMASH ZONE sign, from wherever a player looks at the pad
do
	local sign = game.plot:FindFirstChild("Banner", true)
	local lowest, highest = math.huge, -math.huge
	for _, d in if sign:IsA("BasePart") then { sign } else sign:GetDescendants() do
		if d:IsA("BasePart") then
			lowest, highest = math.min(lowest, d.Position.Y - d.Size.Y / 2), math.max(highest, d.Position.Y + d.Size.Y / 2)
		end
	end
	local face = if sign:IsA("BasePart") then sign.Position else sign:GetPivot().Position
	local s = if room.yaw == 180 then -1 else 1
	local plane, hidden, looks = s * (face.Z - room.z), 0, 0
	for _, top in { 3, 6, 9, 12, 14.9 } do -- a toy's height
		for _, ex in { -20, 0, 12 } do
			for ez = 12, 44, 8 do
				for _, ey in { 3, 8, 14, 20 } do
					for _, big in { 1, 1.4 } do
						local eye = V.new(room.x + s * ex, ey, room.z + s * ez)
						local y = Walkways.offSign(1, eye, V.new(room.x, top + 1.8 + 3 * big, room.z), 3.1 * big, 1.5, top)
						looks += 1
						if not y then
							hidden += 1
							continue
						end
						check(y - 3.1 * big >= top - 0.01, "the arrow is inside the toy")
						local k = (ez - plane) / ez
						local low, high = ey + (y - 3.1 * big - ey) * k, ey + (y + 3.1 * big + 1.5 - ey) * k
						check(high <= lowest + 0.01 or low >= highest - 0.01 or math.abs(ex - ex * k) > 11 + 3 * big * k,
							`the arrow covers the sign from ({ex}, {ey}, {ez}) over a toy {top} high`)
					end
				end
			end
		end
	end
	print(`the arrow gives way to the sign altogether from {hidden} of {looks} places`)
	check(hidden < looks * 0.1, "the arrow is hardly ever given up")
end

-- the pad's own deck is lit on the way to it, then the toy on it
do
	local deck = game.plot:FindFirstChild("Bay"):FindFirstChild("Deck")
	local Guide = module(Arcade.client, "Guide")
	local setGoal = Guide.setGoal
	Guide.setGoal = function() end
	local toy = game.plot:FindFirstChild("Toy"):FindFirstChildOfClass("Model"):FindFirstChild("Body")
	setGoal({ spot = V.new(room.x, 0, room.z), kind = "smash", target = "pad", room = state.plot, level = 0 })
	game.goTo(V.new(room.x, 1, room.z + out * 42))
	Mock.workspace.CurrentCamera.CFrame = roblox.CFrame.lookAt(V.new(room.x, 14, room.z + out * 46), V.new(room.x, 3, room.z))
	Mock.step(1)
	check(deck and asked and asked.model == deck and asked.colors == Looks.Goals.smash.colors, "the smash pad is outlined on the way to it")
	local function noArrow()
		for _, d in trail().GoalArrow:GetChildren() do
			check(d.Position.Y > 1000, "no arrow points down at the smash pad")
		end
		local glowing = trail().GoalGlow
		check(glowing:FindFirstChildOfClass("Beam").Width0 == 0 and glowing:FindFirstChildOfClass("PointLight").Brightness == 0, "nor its light")
	end
	noArrow()
	local marching = 0
	for _, d in trail():GetChildren() do
		marching += if d.Name == "TrailVoxel" and d.Position.Y < 100 then 1 else 0
	end
	check(marching > 0, "the floor arrows still lead to the pad")
	for _, d in trail():GetChildren() do
		local off = d:IsA("BasePart") and d.Position - V.new(room.x, 0, room.z)
		check(not off or math.max(math.abs(off.X), math.abs(off.Z)) > Layout.smashBay.padSize / 2 or d.Name == "GoalGlow", "nothing circles the goal")
	end
	game.goTo(V.new(room.x, 1, room.z + out * 15))
	Mock.step(1)
	check(asked and asked.model == toy, "there, the toy is outlined instead")
	Guide.setGoal = setGoal
end

-- held still
local Anim = module(Arcade.client, "Anim")
Anim.setReducedMotion(true)
Mock.step(0.5)
Mock.step(1) -- everything has glided into place
check(moved(0.3) < 1e-3, "reduced motion holds it still")
Anim.setReducedMotion(false)

-- there, and away again
game.goTo(state.sell + V.new(0, -2, 0))
Mock.step(0.6)
check(not trail(), "it leaves when the player is there")
check(asked, "the goal stays lit until the step is done")
game.goTo(V.new(room.x, 1, 0))
Mock.step(0.6)
check(trail(), "and comes back when they walk off")

-- out of the way of a conversation, and off with its switch
local Talk = module(Arcade.client, "Talk")
local isOpen = Talk.isOpen
Talk.isOpen = function()
	return true
end
Mock.step(0.6)
check(not trail() and not asked, "it hides during a conversation, and the light goes out")
Talk.isOpen = isOpen
Mock.step(0.6)
check(trail(), "and returns after it")
-- A player walks from one full-size arrow to the next, so what counts is where the last of them is
-- drawn, at any moment of the march and from any distance: its prompt has to work from there.
do
	local Guide = module(Arcade.client, "Guide")
	local SellArea = module(Arcade.client, "SellArea")
	local root = game.character.HumanoidRootPart
	local set = Guide.setGoal
	Guide.setGoal = function() end -- the walk below says where to
	for name, way in { cart = V.new(0, 0, -1), claw = V.new(1, 0, 0), sell = V.new(-0.7, 0, -0.7) } do
		local spot = state[name]
		local range = promptUnder(Mock.workspace.Factories, spot).MaxActivationDistance
		set({ spot = spot, kind = if name == "claw" then "win" else "sell", target = name, room = state.plot, level = 0 })
		for _, away in { 24, 18, 14, 12, 11, 10, 9, 8, 7, 6 } do
			root.CFrame = roblox.CFrame.new(V.new(spot.X, 3, spot.Z) + way * away)
			Mock.step(0.8)
			local farthest, closest, short = 0, math.huge, 0
			for _ = 1, 14 do -- longer than one arrow takes to reach the next one's place
				Mock.step(0.05)
				local nearest, edge = math.huge, math.huge
				for _, d in trail():GetChildren() do
					if d.Name == "TrailVoxel" and d.Size.X > Looks.CUBE * 0.95 and d.Position.Y < 100 then
						nearest = math.min(nearest, (V.new(d.Position.X, 3, d.Position.Z) - spot).Magnitude)
						edge = math.min(edge, SellArea.gap(d.Position))
					end
					if d.Name == "TrailVoxel" and d.Position.Y < 100 then
						for _, x in { -0.5, 0.5 } do
							for _, z in { -0.5, 0.5 } do
								closest = math.min(closest, SellArea.gap(d.CFrame * (d.Size * V.new(x, 0, z))))
							end
						end
					end
				end
				farthest, short = math.max(farthest, nearest), math.max(short, edge)
			end
			if name == "claw" then
				check(farthest <= range - 3, `{name}, from {away} studs: the last full arrow is {farthest} studs from a prompt that reaches {range}`)
			else -- the glowing area is out, and sells at its gold edge
				check(closest > 0, `{name}, from {away} studs: an arrow lies on the sell area`)
				-- a player a step from the edge has the area itself before them
				check(short < 3 and farthest < range or SellArea.gap(root.Position) < 4, `{name}, from {away} studs: the last full arrow is {short} studs from the gold edge`)
			end
		end
	end
	Guide.setGoal = set
end

-- SHOW ME with the sign straight behind: the camera swings round, keeps its pitch and distance, and is
-- handed back. A touch screen's follow camera undoes any turn made while Roblox has the camera, so
-- the turn is only made while it is switched off.
do
	local Guide = module(Arcade.client, "Guide")
	local camera, root = Mock.workspace.CurrentCamera, game.character.HumanoidRootPart
	local spot = state.clawUp
	local custom, scriptable = roblox.Enum.CameraType.Custom, roblox.Enum.CameraType.Scriptable
	root.CFrame = roblox.CFrame.new(V.new(spot.X + 20, 3, spot.Z))
	local focus = root.Position
	camera.CameraType = custom
	camera.Focus = roblox.CFrame.new(focus)
	camera.CFrame = roblox.CFrame.lookAt(focus + V.new(-12, 5, 0), focus) -- facing +X, away from the sign
	local pitch = camera.CFrame.LookVector.Y
	Guide.show(spot)
	local before = camera.CFrame
	for _ = 1, 40 do
		Mock.step(0.02)
		check(math.abs(camera.CFrame.LookVector.Y - pitch) < 0.01, `SHOW ME tipped the camera to {camera.CFrame.LookVector.Y}`)
		check(camera.CameraType == scriptable or camera.CameraType == custom, "SHOW ME left the camera an odd type")
		if (camera.CFrame.LookVector - before.LookVector).Magnitude > 0.001 and camera.CameraType == custom then
			check(before.LookVector.X < -0.8, "SHOW ME turned the camera while Roblox still had it")
		end
		before = camera.CFrame
	end
	local look = camera.CFrame.LookVector
	check(look.X < -0.92 and math.abs(look.Z) < 0.01, `SHOW ME did not turn round: {look}`)
	check(camera.CameraType == custom, "SHOW ME did not hand the camera back")
	check(math.abs((camera.CFrame.Position - camera.Focus.Position).Magnitude - 13) < 0.01, "SHOW ME changed the distance")

	-- a scene that takes the camera halfway through keeps it
	camera.CFrame = roblox.CFrame.lookAt(focus + V.new(-12, 5, 0), focus)
	Guide.show(spot)
	Mock.step(0.1)
	check(camera.CameraType == scriptable, "SHOW ME did not take the camera")
	local scene = roblox.CFrame.lookAt(V.new(0, 50, 0), V.new(0, 0, 10))
	camera.CFrame = scene
	Mock.step(0.6)
	check(camera.CameraType == scriptable, "SHOW ME switched Roblox's camera back on over a scene")
	check((camera.CFrame.Position - scene.Position).Magnitude < 0.01, "SHOW ME moved a scene's camera")
	camera.CameraType = custom
end

module(Arcade.client, "Settings").set("guide", 0)
Mock.step(0.6)
check(not trail(), "the guide switch turns it off")

Arcade.done("goal trail")
