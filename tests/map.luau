-- The hall and the rooms: shops, belts, roofs, atmosphere, bigger rooms, the title camera tour, the smash bay.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local server, client, shared, check, load = Arcade.server, Arcade.client, Arcade.shared, Arcade.check, Arcade.load
local Config = load("Config")

local game = Arcade.start()
game.enter()
local players, player, rootPart, plot, toServer, last = game.players, game.player, game.rootPart, game.plot, game.toServer, game.last
local coins, rejoin = game.coins, game.rejoin

-- the machines: nothing stands between them and a player's camera -------------------------------------
do
	local origin = load("MapLayout").rooms[tonumber(string.match(plot.Name, "%d+"))]
	local frame = CF.new(origin.x, 0, origin.z) * CF.Angles(0, math.rad(origin.yaw), 0)
	local half = load("MapLayout").roomSize / 2
	local function machine(name: string): any
		return plot:FindFirstChild(name):GetAttribute("Origin").Position + V.new(0, 5, 0)
	end
	local faces = { ["the claw machine"] = machine("ClawMachine"), ["Toy Drop"] = machine("DropMachine"), ["the cannon"] = machine("CannonMachine") }
	local line = plot:FindFirstChild("ScreenPost", true).Parent:FindFirstChild("Screen", true)
	-- does the straight line from a to b go through the TOY LINE sign, with half a board to spare?
	local function covered(a: any, b: any): boolean
		for i = 0, 200 do
			local at = line.CFrame:PointToObjectSpace(a:Lerp(b, i / 200))
			if math.abs(at.X) < line.Size.X / 2 + 1 and math.abs(at.Y) < line.Size.Y / 2 + 1 and math.abs(at.Z) < 0.5 then
				return true
			end
		end
		return false
	end
	for x = -36, 36, 4 do
		for z = -14, 40, 3 do
			for name, at in faces do
				check((name == "the cannon" and x >= 0) or not covered((frame * CF.new(x, 8.2, z)).Position, at), `the TOY LINE sign covers {name} from {x}, {z}`)
			end
		end
	end
	-- MY ARCADE: centred and looking straight in, the camera 12.5 studs behind and the pad ahead
	table.clear(last)
	toServer:FireServer("goRoom")
	Mock.step(3)
	local here = rootPart.CFrame
	local eye = (here * CF.new(0, 4.7, 12)).Position
	check(frame:PointToObjectSpace(eye).Z < half - 9, "arriving by MY ARCADE, the camera is inside the room")
	local own, look = frame:PointToObjectSpace(here.Position), frame:VectorToObjectSpace(here.LookVector)
	check(math.abs(own.X) < 0.5 and look.Z < -0.99, "on the room's centre line, looking straight at the back wall")
end

-- the title screen's camera tour ----------------------------------------------
do
	local Tour, Layout, Rooms = load("Tour"), load("MapLayout"), load("Rooms")
	for room = 1, #Layout.rooms do
		for level = 0, Rooms.MAX do
			local lot = Layout.rooms[room]
			local origin = CF.new(lot.x, 0, lot.z) * CF.Angles(0, math.rad(lot.yaw), 0)
			local half, back, front = Rooms.bounds(level)
			for _, spot in Tour.spots(room, level) do
				for _, at in { spot.from.Position, spot.to.Position } do
					local own = origin:PointToObjectSpace(at)
					local inRoom = math.abs(own.X) < half - 2 and own.Z > back + 2 and own.Z < front - 2
					local inHall = math.abs(at.Z) < Layout.hall.concourseHalfWidth - 2 and math.abs(at.X) < Layout.hall.maxX - 2
					check(inRoom or inHall, `{spot.name} camera stays indoors (room {room}, level {level})`)
					check(at.Y > 4 and at.Y < Layout.wall.height - 3, spot.name .. " camera is between floor and roof")
					-- never inside a machine or shop of the hall
					for _, thing in Layout.hallItems do
						check(math.abs(at.X - thing.x) > thing.w / 2 + 1 or math.abs(at.Z - thing.z) > thing.d / 2 + 1,
							`{spot.name} camera is clear of {thing.id}`)
					end
				end
			end
		end
	end
end

-- the map
do
	local Layout0 = load("MapLayout")
	local root = Mock.workspace.Factories
	check(root:FindFirstChild("Hall") and root.Hall:FindFirstChild("Belts"), "the hall and its belts are built")
	Mock.require(Arcade.server:FindFirstChild("World")).furnishAll() -- the rooms nobody is in, to look round them
	for i = 1, 6 do
		local room = root:FindFirstChild("Plot" .. i)
		check(room and not room:FindFirstChild("Vending") and room:FindFirstChild("ClawMachine"), "room " .. i .. " has one claw machine")
	end
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(saves.record(42).Data.starter, "the starter toy is only given once")
	players.PlayerAdded:Fire(player)
	Mock.step(1)

	-- the walk-in shops
	local Tools = load("Tools")
	local tools, bags = root.Hall["shop-tools"], root.Hall["shop-bags"]
	for _, tool in Tools.List do
		if tool.bare then
			continue -- hands are not for sale
		end
		local stand = tools:FindFirstChild("Stand_" .. tool.id)
		check(stand and stand:FindFirstChild("Display") and stand:FindFirstChild("ShopItemPoint"), tool.id .. " is on a stand")
		check(stand.ShopItemPoint:FindFirstChild("ShopBuy") and stand.ShopItemPoint:FindFirstChild("ShopMax"), tool.id .. " can be bought there")
		check(stand.ShopItemPoint:GetAttribute("ShopItem") == tool.id, tool.id .. " stand names its item")
	end
	for _, bag in load("Bags").List do
				local stand = bags:FindFirstChild("Stand_" .. bag.id)
		check(stand and stand:FindFirstChild("Display") and stand:FindFirstChild("ShopItemPoint"), bag.id .. " is on a stand")
	end
	for _, bag in load("Bags").Special do
		check(bags:FindFirstChild("Stand_" .. bag.id), bag.id .. " is on show")
	end
	check(tools:FindFirstChild("Stand_fists") and tools:FindFirstChild("MaxStation") and bags:FindFirstChild("MaxStation"), "gloves and both BUY MAX stations stand there")
	for _, shop in { tools, bags } do
		check(shop:FindFirstChild("KeeperSpot") and shop.KeeperSpot:GetAttribute("Shop"), shop.Name .. " has a keeper spot")
	end
	-- the two stand back to back, each open toward its own side of the conveyor
	for _, spec in Layout0.hallItems do
		if spec.kind == "shop" then
			local front = CF.new(spec.x, 0, spec.z) * CF.Angles(0, math.rad(spec.yaw), 0) * V.new(0, 0, spec.d / 2)
			local back = CF.new(spec.x, 0, spec.z) * CF.Angles(0, math.rad(spec.yaw), 0) * V.new(0, 0, -spec.d / 2)
			local belt = Layout0.beltLoop
			check(math.abs(back.Z) < 0.01 and math.abs(front.Z) > spec.d - 0.01, spec.id .. " backs onto the other shop")
			check(belt.z1 - belt.width / 2 - math.abs(front.Z) >= 6, spec.id .. " leaves a path to the conveyor")
		end
	end
	local sent = {}
	Mock.game:GetService("ReplicatedStorage").ToClient.OnClientEvent:Connect(function(kind, payload)
		table.insert(sent, { kind = kind, item = payload and payload.item })
	end)
	tools.ToolShopPoint.ToolShop.Triggered:Fire(player)
	Mock.step(0.1)
	local asked = false
	for _, message in sent do
		asked = asked or message.kind == "openTools"
	end
	check(asked, "the counter opens the tool screen")
	toServer:FireServer("goRoom")
	Mock.step(1)
	local door = plot.Shell.Floor.Position
	check((rootPart.Position - door).Magnitude < Layout0.roomSize, "My room brings the player home")
end

-- roofs and the conveyor loop
do
	local Layout = load("MapLayout")
	local BeltPath = load("BeltPath")
	local root = Mock.workspace.Factories
	local loop = Layout.beltLoop

	-- the path closes on itself with no jumps, and each tangent points where it goes next
	local previousX, previousZ = BeltPath.at(0)
	local smooth, forward = true, true
	for i = 1, math.ceil(BeltPath.length) do
		local s = math.min(i, BeltPath.length)
		local x, z = BeltPath.at(s)
		local _, _, dx, dz = BeltPath.at(s - 0.5)
		smooth = smooth and math.sqrt((x - previousX) ^ 2 + (z - previousZ) ^ 2) <= 1.01
		forward = forward and (x - previousX) * dx + (z - previousZ) * dz > 0
		previousX, previousZ = x, z
	end
	check(smooth and forward, "the belt path is one smooth loop")

	-- a rider left on the middle of the belt goes all the way round, both corners of each end
	local x, z, corners = 0, loop.z0, {}
	local surfaces = {}
	for _, part in root.Hall.Belts:GetChildren() do
		if part.Name == "Belt" or part.Name == "Corner" then
			table.insert(surfaces, part)
		end
	end
	for _ = 1, 4000 do
		for _, part in surfaces do
			local d = V.new(x, 0.1, z) - part.Position
			if math.abs(d.X) <= part.Size.X / 2 and math.abs(d.Z) <= part.Size.Z / 2 then
				x += part.AssemblyLinearVelocity.X * 0.05
				z += part.AssemblyLinearVelocity.Z * 0.05
				if part.Name == "Corner" then
					corners[part] = true
				end
				break
			end
		end
	end
	local turned = 0
	for _ in corners do
		turned += 1
	end
	check(turned == 4 and math.abs(x) <= loop.x1 + loop.width and math.abs(z) <= loop.z1 + loop.width, "the belt carries a rider round")

	-- every arrow is one joined shape, a shaft and a two-wedge head, with the head leading
	local arrows = {}
	for _, part in Mock.workspace.BeltArrows:GetChildren() do
		if part.Name == "BeltArrow" then
			table.insert(arrows, part)
		end
	end
	local leading = #arrows > 0 and #arrows % 3 == 0
	for i = 1, #arrows, 3 do
		local shaft, left, right = arrows[i], arrows[i + 1], arrows[i + 2]
		local head = (left.Position + right.Position) / 2
		local centre = shaft.Position
		local tip = head
		-- the shaft's end and the head's base are the same line; a wedge's length is its Z
		leading = leading and math.abs((head - centre).Magnitude - (shaft.Size.Z + left.Size.Z) / 2) < 0.01
			and math.abs((left.Position - right.Position).Magnitude - left.Size.Y) < 0.01
		-- nearest point of the path, for the direction of travel there
		local best, bx, bz = math.huge, 0, 0
		for s = 0, BeltPath.length, 0.5 do
			local px, pz, dx, dz = BeltPath.at(s)
			local d = (px - centre.X) ^ 2 + (pz - centre.Z) ^ 2
			if d < best then
				best, bx, bz = d, dx, dz
			end
		end
		leading = leading and (tip.X - centre.X) * bx + (tip.Z - centre.Z) * bz > 0
	end
	check(leading, "belt arrows point the way of travel")

	-- every roof piece lets the camera and players through, and hides from above
	local Collection = Mock.game:GetService("CollectionService")
	local roofs = Collection:GetTagged("Roof")
	local open = #roofs > 0
	for _, part in roofs do
		open = open and not part.CanCollide and part.Anchored
	end
	check(open, "roofs do not collide")
	for i = 1, 6 do
		check(root["Plot" .. i].Shell:FindFirstChild("Roof"), "room " .. i .. " has a roof")
	end
	check(root.Hall:FindFirstChild("Roof"), "the hall has a roof")
	-- the box over a smash pad stays empty up to the raised skylight
	local bay = Layout.smashBay
	local clear = true
	for _, part in root.Plot1.Shell.Roof:GetChildren() do
		local origin = CF.new(Layout.rooms[1].x, 0, Layout.rooms[1].z)
		local d = part.Position - origin * V.new(bay.x, 0, bay.z)
		local inside = math.abs(d.X) < 14.5 + part.Size.X / 2 - 0.5 and math.abs(d.Z) < 14.5 + part.Size.Z / 2 - 0.5
		if inside and part.Position.Y - part.Size.Y / 2 < 32 then
			clear = part.Name == "Lip" or part.Name == "LanternWall"
			if not clear then
				break
			end
		end
	end
	check(clear, "nothing hangs over the smash pad")
	local camera = Mock.workspace.CurrentCamera
	Mock.step(1) -- let a "face the player" turn finish first
	local was = camera.CFrame
	camera.CFrame = CF.new(0, 60, 0)
	Mock.step(0.1)
	check(roofs[1].LocalTransparencyModifier == 1, "roofs hide from a camera above them")
	camera.CFrame = CF.new(0, 8, 0)
	Mock.step(0.1)
	check(roofs[1].LocalTransparencyModifier == 0, "and show again indoors")
	camera.CFrame = was
end

-- the atmosphere: it shifts by area and the setting turns it off
do
	local Lighting = Mock.game:GetService("Lighting")
	local Collection = Mock.game:GetService("CollectionService")
	local grade = Lighting:FindFirstChild("MoodColor")
	check(grade and Lighting:FindFirstChild("ArcadeHaze"), "the mood effects are made")
	-- exactly one bloom and one colour grade are live, whatever the place brought with it
	local Lights = Mock.require(server:FindFirstChild("Lights"))
	-- the project file must not set what Lights sets: in a play test Rojo's numbers win
	local project = require("@lune/serde").decode("json", require("@lune/fs").readFile("default.project.json"))
	local set = (project.tree.Lighting and project.tree.Lighting["$properties"]) or {}
	for _, name in {
		"Ambient", "OutdoorAmbient", "ClockTime", "TimeOfDay", "Brightness", "GeographicLatitude",
		"ExposureCompensation", "EnvironmentSpecularScale", "EnvironmentDiffuseScale", "ShadowSoftness", "ColorShift_Top", "ColorShift_Bottom",
	} do
		check(set[name] == nil, `only Lights sets the lighting numbers, not the project file: {name}`)
	end
	local LightLooks = load("LightLooks")
	-- tests/day_sky has the day and night. This is about the look by itself: no lean with the hour, no day's sky
	local DaySky, DaySkyIds = Mock.require(Arcade.shared:FindFirstChild("DaySky")), Mock.require(Arcade.shared:FindFirstChild("DaySkyIds"))
	local DayNight = Mock.require(client:FindFirstChild("DayNight"))
	DaySky.Shift = 0
	Mock.step(0.5)
	DaySkyIds.noon_px = 0
	DayNight.try(false)
	Mock.step(0.5)
	for key, value in LightLooks.current().light do
		check(Lighting[key] == value, `the running arcade has the look's {key}: {Lighting[key]} not {value}`)
	end
	for name, look in LightLooks.Looks do
		-- the sun rays need a sun at least 30 degrees up, and snow must not melt into the glow
		local up = -math.cos(look.light.ClockTime / 24 * math.pi * 2) * (if look.shafts.moon then -1 else 1)
		check(up > 0.6 and look.bloom.Threshold >= 1.5, `{name} keeps the sun rays and the snow`)
		local seen = {}
		for swatch, color in look.paint do
			check(LightLooks.Paint[swatch] and not seen[color:ToHex()], `{name}'s {swatch} is a paint of its own`)
			seen[color:ToHex()] = true
		end
		for _, channel in { "R", "G", "B" } do
			check(look.hall.tint[channel] > 0.9, `{name} leaves toy colors alone`)
			check(look.light.Ambient[channel] <= look.light.OutdoorAmbient[channel], `{name} is not darker outdoors than in`)
		end
	end
	local slab = Mock.workspace.Factories:FindFirstChild("Slab", true)
	check(slab.Color:ToHex() == LightLooks.current().paint.slab:ToHex(), "the building wears the look's paint")
	local skies = 0
	Mock.Instance.new("Sky", Lighting)
	Lights.apply(Lighting)
	for _, child in Lighting:GetChildren() do
		skies += if child:IsA("Sky") then 1 else 0
	end
	check(skies == 1 and Lighting:FindFirstChild("ArcadeSky"), "one sky, and it is ours")
	-- a face that never loads would be a black hole over the glass roof
	local Air = Mock.require(client:FindFirstChild("Atmosphere"))
	local own, clouds = LightLooks.faces(LightLooks.Looks.bluehour), LightLooks.sky().SkyboxUp
	check(Lighting.ArcadeSky.SkyboxUp == clouds, "the server hangs the clouds")
	Mock.pictures.broken[own.SkyboxUp] = true
	Air.wear(LightLooks.Looks.bluehour)
	Mock.step(5)
	check(Lighting.ArcadeSky.SkyboxBk == LightLooks.sky().SkyboxBk and Lighting:GetAttribute("OwnSky") == false, "one face missing: clouds all round")
	Mock.pictures.broken[own.SkyboxUp] = nil
	Mock.step(12)
	local whole = Lighting:GetAttribute("OwnSky") == true
	for face, id in own do
		whole = whole and Lighting.ArcadeSky[face] == id
	end
	check(whole, "all six faces in: our own sky")
	Air.wear(LightLooks.Looks.before)
	Mock.step(1)
	check(Lighting.ArcadeSky.SkyboxUp == clouds, "a look without a sky brings the clouds back")
	Air.wear(LightLooks.current())
	Mock.step(1)
	local stray = Mock.Instance.new("BloomEffect", Lighting)
	Lights.apply(Lighting)
	local blooms, grades = 0, 0
	for _, child in Lighting:GetChildren() do
		if child:IsA("BloomEffect") and child.Enabled ~= false then
			blooms += 1
		elseif child:IsA("ColorCorrectionEffect") and child.Enabled ~= false then
			grades += 1
		end
	end
	check(stray.Enabled == false and blooms == 1 and grades == 1, "no doubled bloom or colour grade")
	local function tintAt(position)
		rootPart.CFrame = CF.new(position)
		Mock.step(3)
		return grade.TintColor
	end
	local hall = tintAt(V.new(0, 3, 0))
	local room = tintAt(V.new(load("MapLayout").rooms[1].x, 3, load("MapLayout").rooms[1].z))
	check(math.abs(hall.R - room.R) + math.abs(hall.G - room.G) + math.abs(hall.B - room.B) > 0.05, "a room has its own mood")
	local accents = Collection:GetTagged("MoodLight")
	check(#accents > 0, "there are accent lights")
	-- a faded-in mood is left alone, exactly on its numbers
	tintAt(V.new(0, 3, 0))
	check(grade.TintColor == LightLooks.current().hall.tint, "the mood arrives")
	local rest = grade.Saturation
	grade.Saturation = 0.9
	Mock.step(1)
	check(grade.Saturation == 0.9, "a settled mood sends nothing")
	grade.Saturation = rest
	local choices = Mock.require(client:FindFirstChild("Settings"))
	for _, value in { 0, 1 } do
		choices.set("mood", value)
		Mock.step(0.3)
		local follows = grade.Enabled == (value == 1)
		local wants = LightLooks.current()
		follows = follows and Lighting.DepthOfField.Enabled == (value == 1 and wants.depth ~= nil)
		follows = follows and Lighting.ArcadeRays.Enabled == (value == 1 and wants.rays ~= nil)
		for _, light in accents do
			follows = follows and light.Enabled == (value == 1)
		end
		check(follows, "the atmosphere setting turns the mood " .. (if value == 1 then "on" else "off"))
	end

	-- all three light types are used, and the costly shadows follow their setting
	local kinds, shafts = {}, 0
	for _, d in Mock.workspace.Factories:GetDescendants() do
		if d:IsA("Light") then
			kinds[d.ClassName] = true
		elseif d:IsA("Beam") then
			shafts += 1
		end
	end
	check(kinds.PointLight and kinds.SpotLight and kinds.SurfaceLight and shafts > 0, "point, spot, surface lights and shafts")
	local casting = Collection:GetTagged("ShadowLight")
	check(#casting > 0 and #casting <= 14, "only a few lamps cast shadows")
	for _, value in { 0, 1 } do
		choices.set("shadows", value)
		check(casting[1].Shadows == (value == 1), "shadow lamps follow the setting")
	end
end

-- the hall is finished: two stalls and its decoration, no machine on show, nothing "soon"
do
	local Layout = load("MapLayout")
	local hall = Mock.workspace.Factories.Hall
	local unfinished = 0
	for _, d in hall:GetDescendants() do
		if d:IsA("TextLabel") and string.find(d.Text, "SOON", 1, true) then
			unfinished += 1
		end
	end
	check(unfinished == 0, "nothing in the hall says soon")
	local old, shown = 0, 0
	for _, d in Mock.workspace:GetDescendants() do
		local id = d:GetAttribute("ModelId")
		if id then
			old += if string.match(id, "^vend_") then 1 else 0
			shown += if string.match(id, "^claw") and d:IsDescendantOf(hall) then 1 else 0
		end
	end
	check(old == 0, "no old vending machine stands anywhere")
	check(shown == 0 and not hall:FindFirstChild("Gallery"), "no machine is on display in the hall")
	local built = if Mock.require(shared:FindFirstChild("Winter")).enabled then { "Decor" } else { "fizz-bar", "toy-showcase", "Decor" } -- winter puts the stalls away
	for _, id in built do
		local piece = hall:FindFirstChild(id)
		check(piece and #piece:GetChildren() > 10, id .. " is built")
	end
	-- the line from spawn to each shop front is clear of set pieces
	for _, shop in Layout.hallItems do
		if shop.kind == "shop" then
			for _, other in Layout.hallItems do
				if other ~= shop and other.kind ~= "shop" then
					for t = 0.1, 0.95, 0.05 do
						local x, z = shop.x * t, shop.z * t
						check(not (math.abs(x - other.x) < other.w / 2 and math.abs(z - other.z) < other.d / 2), other.id .. " stands between spawn and " .. shop.id)
					end
				end
			end
		end
	end
end

-- expanding the room: walls move out, wall fixtures move with them, and it is saved
do
	local Rooms = load("Rooms")
	local Layout = load("MapLayout")
	-- the copy the server reads, so switching it here reaches the game
	local Economy = Mock.require(shared:FindFirstChild("Economy"))
	local claw = plot.ClawMachine:GetPivot().Position
	local floor = plot.Shell.Floor.Size
	local startW, startD = Rooms.size(0)
	local maxW, maxD = Rooms.size(Rooms.MAX)
	local origin = plot.ClawMachine:GetAttribute("Origin").Position
	check(math.abs(floor.X - startW) < 0.1 and math.abs(floor.Z - startD) < 0.1, "a room starts at its level 0 size")
	check(not Economy.RoomExpansions.open, "room expansions are switched off for now")
	Economy.RoomExpansions.open = true -- the rest keeps the switched-off code working
	rejoin(function(data)
		data.coins = 1e7
	end)
	local function toyOffset()
		local toy = plot:FindFirstChild("Toy")
		local at = toy and toy:GetPivot().Position - plot.Bay.PadTop.Position
		return if at then V.new(at.X, 0, at.Z).Magnitude else nil
	end
	local offset = toyOffset()
	for level = 1, Rooms.MAX do
		local before = coins()
		toServer:FireServer("expand")
		Mock.step(0.3)
		local width, depth = Rooms.size(level)
		local _, _, front = Rooms.bounds(level)
		floor = plot.Shell.Floor.Size
		check(floor.X == width and floor.Z == depth, `level {level} floor is {width} x {depth}`)
		check(plot:GetAttribute("Expansion") == level, "the plot says its level")
		check(before > coins(), "the expansion was charged")
		local x, z = Rooms.padPosition(level)
		check(x == 0 and z == (front - depth / 2), `level {level} pad is in the middle`)
		local middle = plot.Shell.Floor.Position
		local at = plot.Bay.PadTop.Position
		check(math.abs(at.X - middle.X) < 0.01 and math.abs(at.Z - middle.Z) < 0.01, "the pad moved to the new middle")
		check(offset == nil or math.abs(toyOffset() - offset) < 0.01, "the toy moved with the pad")
		local lips = 0
		for _, part in plot.Shell.Roof:GetChildren() do
			local d = part.Position - at
			if part.Position.Y < 32 and math.abs(d.X) < 14.5 and math.abs(d.Z) < 14.5 and part.Name ~= "Lip" and part.Name ~= "LanternWall" then
				lips += 1
			end
		end
		check(lips == 0, "the skylight is over the pad")
	end
	check(offset ~= nil, "a toy was on the pad to move")
	check(math.abs((plot.ClawMachine:GetPivot().Position - claw).Magnitude - (maxW - startW) / 2) < 0.01, "the claw moved out with the left wall")
	check(math.abs((plot.ClawMachine:GetAttribute("Origin").Position - origin).Magnitude - (maxW - startW) / 2) < 0.01, "the claw origin follows")
	local spent = coins()
	toServer:FireServer("expand")
	Mock.step(0.3)
	check(coins() == spent, "a full room cannot be expanded")
	players.PlayerRemoving:Fire(player)
	Mock.step(0.5)
	check(saves.record(42).Data.expansion == Rooms.MAX, "the room size is saved")
	check(plot.Shell.Floor.Size.Z == startD and not plot:FindFirstChild("ClawMachine"), "a freed room shrinks back, and is bare")
	players.PlayerAdded:Fire(player)
	Mock.step(1)
	check(plot.Shell.Floor.Size.Z == maxD, "the room is restored on rejoin")

	-- switched off: a bought room loads at the normal size, sells nothing and keeps the saved level
	local function rejoinWith(open: boolean)
		players.PlayerRemoving:Fire(player)
		Mock.step(0.5)
		Economy.RoomExpansions.open = open
		players.PlayerAdded:Fire(player)
		Mock.step(1)
	end
	local rich = coins()
	rejoinWith(false)
	check(plot.Shell.Floor.Size.X == startW and plot.Shell.Floor.Size.Z == startD, "a bought room loads at the normal size")
	check(last.state.upgrades.room == nil and last.state.expansion == 0, "no bigger room is offered")
	toServer:FireServer("expand")
	Mock.step(0.3)
	check(coins() == rich and plot.Shell.Floor.Size.Z == startD, "the expansion cannot be bought")
	rejoinWith(true)
	check(saves.record(42).Data.expansion == Rooms.MAX and plot.Shell.Floor.Size.Z == maxD, "the bought size comes back")

	-- no two fixtures overlap, and all stay inside the walls, at every size
	for level = 0, Rooms.MAX do
		local edge, back, front = Rooms.bounds(level)
		local boxes = {}
		for _, spec in Layout.items do
			local x, z = Rooms.position(spec, level)
			local w, d = spec.w, spec.d
			if spec.id == "trophies" then
				w = Rooms.shelfWidth(spec, level)
			end
			if spec.yaw % 180 == 90 then
				w, d = d, w
			end
			check(x - w / 2 >= -edge and x + w / 2 <= edge and z - d / 2 >= back and z + d / 2 <= front, `{spec.id} is inside at level {level}`)
			for _, other in boxes do
				check(x + w / 2 <= other[1] or x - w / 2 >= other[2] or z + d / 2 <= other[3] or z - d / 2 >= other[4], `{spec.id} overlaps at level {level}`)
			end
			table.insert(boxes, { x - w / 2, x + w / 2, z - d / 2, z + d / 2 })
		end
	end
end

-- the smash pad leaves room for the biggest toy, and worker stations are ready to use ------
do
	local SmashPad = Mock.run(server:FindFirstChild("SmashPad"))
	local Stations = Mock.run(server:FindFirstChild("Stations"))
	local ToyView = Mock.run(server:FindFirstChild("ToyView"))
	local Layout = load("MapLayout")
	local room = Mock.Instance.new("Model", Mock.workspace)
	SmashPad.build(room, CF.new(), roblox.Color3.new(1, 0, 0))
	Stations.build(room, CF.new(), roblox.Color3.new(1, 0, 0))

	local fence = Layout.smashBay
	check(math.min(fence.fenceW, fence.fenceD) - 1 > Config.MaxToyWidth, "loose parts have room round the biggest toy")

	local biggest = V.zero
	local shelf = {}
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		local toy = Mock.run(module)
		local g, voxel = toy.grid, Config.voxel(toy.grid)
		biggest = V.new(math.max(biggest.X, g[1] * voxel), math.max(biggest.Y, g[2] * voxel), math.max(biggest.Z, g[3] * voxel))
		table.insert(shelf, toy)
	end
	biggest *= 1.75 -- a Colossal toy

	local bay = room:FindFirstChild("Bay")
	local deck = bay:FindFirstChild("PadTop")
	local top = deck.Position.Y + deck.Size.Y / 2
	check(math.abs(top - Layout.smashBay.padTop) < 0.01, "toys stand on the deck")
	for _, part in bay:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Target" and part.Name ~= "Tick" then
			local p = deck.CFrame:PointToObjectSpace(part.Position)
			local half = part.Size / 2
			local inside = math.abs(p.X) - half.X < biggest.X / 2 - 0.01
				and math.abs(p.Z) - half.Z < biggest.Z / 2 - 0.01
				and part.Position.Y + half.Y > top + 0.01
				and part.Position.Y - half.Y < top + biggest.Y
			check(not inside, `{part.Name} stays out of the space a toy needs`)
		end
	end

	local plotStub = { model = room }
	local list = Stations.get(plotStub)
	check(#list == #Layout.stations, "every station in the layout is built")
	for i, station in list do
		for _, toy in shelf do
			local view = ToyView.new(station.toy, toy, station.toyCFrame, Stations.scaleFor(toy), false)
			view:destroy()
		end
		local standing = station.standPosition
		for _, part in station.model:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local p = part.CFrame:PointToObjectSpace(V.new(standing.X, part.Position.Y, standing.Z))
				local blocks = math.abs(p.X) < part.Size.X / 2 + 1
					and math.abs(p.Z) < part.Size.Z / 2 + 1
					and part.Position.Y + part.Size.Y / 2 > 0.5
				check(not blocks, `{part.Name} leaves station {i}'s worker room to stand`)
			end
		end
		Stations.setState(plotStub, i, "locked")
		check(station.state == "locked" and not station.owner, "a zone nobody works in stays dark")
		Stations.setState(plotStub, i, "working", "Dot")
		check(station.state == "working" and station.owner == "Dot", "a worker's zone lights up in its name")
	end
	-- the pad is centred, and the stations keep to the back wall as the room grows
	check(Layout.smashBay.x == 0 and Layout.smashBay.z == 0, "the smash zone is in the middle of the room")
	local Rooms = load("Rooms")
	for level = 0, Rooms.MAX do
		Stations.setLevel(plotStub, level)
		local _, back = Rooms.bounds(level)
		for i, station in list do
			local at = station.toyCFrame.Position
			check(at.Z - back > 0 and at.Z - back < 6, `station {i} stands against the back wall at level {level}`)
			check(math.abs(station.standPosition.Z - at.Z - 5) < 0.01, "the worker's spot moves with its station")
			local mat = station.model:FindFirstChild("Mat")
			check(math.abs(mat.Position.Z - (back + 5)) < 0.01, "the station's parts move with it")
			check(station.toyCFrame.LookVector.Z > 0.99, "toys on the stations face into the room")
		end
	end
	Stations.setLevel(plotStub, 0)
	Stations.reset(plotStub)
	for _, station in list do
		check(station.state == "locked" and #station.toy:GetChildren() == 0, "a freed room's stations are empty")
	end
end

-- the hall's wall clocks run, on the player's own screen
do
	local clock = Mock.workspace.Factories.Hall.Decor:FindFirstChild("wall_clock")
	local hand = clock and clock:FindFirstChild("SecondHand")
	check(hand, "a wall clock hangs in the hall")
	if hand then
		local seen = {}
		for _ = 1, 4 do
			Mock.step(3)
			local at = hand.Position
			seen[`{math.round(at.X * 10)} {math.round(at.Y * 10)}`] = true
		end
		local places = 0
		for _ in seen do
			places += 1
		end
		check(places >= 3, "its second hand goes round")
	end
end

Arcade.done("map")
