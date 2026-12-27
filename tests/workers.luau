-- Workers on screen: Roblox avatars dressed from the catalog, their animations, weapons in hand, attacks,
-- numbers, and the claw that brings a zone its toys. What they earn: tests/crew.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local server, check, load = Arcade.server, Arcade.check, Arcade.load
local Config, Rules = load("Config"), load("Rules")
local Workers, WorkerLooks, ZoneLift = load("Workers"), load("WorkerLooks"), load("ZoneLift")

-- outfits ------------------------------------------------------------------------
do
	for _, kind in Workers.List do
		check(WorkerLooks.Kinds[kind.id], kind.id .. " has something to wear")
		local seen = {}
		for look = 1, 12 do
			local outfit = WorkerLooks.outfit(kind.id, look)
			seen[tostring(outfit.skin) .. outfit.face .. outfit.hair] = true
			check(outfit.hat == 0 or outfit.hair == 0 or kind.id == "cashier", kind.id .. " wears no hair through a hat")
		end
		local count = 0
		for _ in seen do
			count += 1
		end
		check(count >= 3 or WorkerLooks.Kinds[kind.id].skin, kind.id .. " does not always look the same")
	end
	for _, id in WorkerLooks.assets() do
		check(id % 1 == 0 and id > 0, "a catalog id")
	end
end

-- the zone's claw -----------------------------------------------------------------
do
	for _, tall in { 1.5, 3, 5.4 } do
		local before = ZoneLift.at(0, tall)
		for i = 1, 320 do
			local now = ZoneLift.at(ZoneLift.Seconds * i / 320, tall)
			check(math.abs(now.x - before.x) < 0.5 and math.abs(now.head - before.head) < 0.7, "the claw never jumps")
			check(not now.seen or not before.seen or math.abs(now.floor - before.floor) < 0.7, "nor does the toy")
			before = now
		end
		check(before.x == ZoneLift.Pit.X and before.floor == ZoneLift.Pad.Y and before.scale == 1, "it ends over the pit, the toy full size on the pad")
	end
end

local client = Arcade.client
local function made(kind: string, more: any?): any
	local record: any = { kind = kind, name = kind, level = 1, stars = 1, look = 1 }
	for key, value in more or {} do
		record[key] = value
	end
	return record
end

local game = Arcade.start()
game.enter()
local player, goTo, coins, rejoin = game.player, game.goTo, game.coins, game.rejoin
local stateRoot = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("WorkerState")

local function bots(): { [string]: any }
	local out = {}
	for _, room in stateRoot:GetChildren() do
		for _, bot in room:GetChildren() do
			out[bot.Name] = bot
		end
	end
	return out
end

-- steps until `ready` says so; returns whether it did
local function within(seconds: number, ready: () -> any): boolean
	for _ = 1, seconds * 4 do
		if ready() then
			return true
		end
		Mock.step(0.25)
	end
	return false
end

local function session(): any
	return Mock.require(server:FindFirstChild("Sessions")).all[player]
end

-- away from everything, doing nothing
local function idle()
	goTo(session().plot.padPosition + V.new(200, 0, 0))
end

local function crew(workers: { any }, more: ((any) -> ())?)
	rejoin(function(data)
		data.coins, data.tier, data.pad, data.stash, data.vault = 0, 3, nil, {}, {}
		data.workers, data.crew, data.starter = {}, {}, true
		data.tickets, data.capsules, data.fuses, data.bagVoxels, data.bagValue = 0, 0, 0, 0, 0
		for i, record in workers do
			data.workers["t" .. i] = record
			data.crew[i] = "t" .. i
		end
		if more then
			more(data)
		end
	end)
	idle()
end


local function part(name: string): any
	return Mock.require(client:FindFirstChild(name))
end

do
	crew({ made("basher", { job = "smash" }), made("ninja", { job = "smash", weapon = "bat" }), made("wizard", { job = "smash", weapon = "blaster" }) }, function(data)
		for id in { bat = true, blaster = true } do
			data.tools[id] = true
		end
	end)
	local plot = session().plot
	goTo(plot.padPosition + V.new(0, 3, 25)) -- close enough to be told about the fighting
	local camera = Mock.workspace.CurrentCamera
	camera.CFrame = CF.new(plot.bayCFrame.Position + V.new(0, 15, 0))
	Mock.step(0.5)
	local drawn = Mock.workspace:FindFirstChild("WorkerViews")
	check(#drawn:GetChildren() == 3, "every worker is drawn")
	for _, model in drawn:GetChildren() do
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		check(humanoid and humanoid.RigType == roblox.Enum.HumanoidRigType.R6 and humanoid:FindFirstChildOfClass("Animator"), "as a Roblox R6 avatar")
		for _, name in { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
			check(model:FindFirstChild(name), "with a " .. name)
		end
		check(model:GetAttribute("Dressed") and model:FindFirstChildOfClass("Shirt"), "dressed by Roblox")
		local hat = model:FindFirstChildOfClass("Accessory")
		check(hat and not hat:FindFirstChildOfClass("LocalScript"), "with no scripts in what it wears")
		check(hat.Handle:FindFirstChildOfClass("Weld").Part1 == model.Head, "its hat is on its own head")
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				check(d.Anchored == (d == model.PrimaryPart) and not d.CanCollide and not d.CanQuery, d.Name .. " stays out of the way")
			end
		end
	end
	check(drawn.t2:FindFirstChild("WorkerTool") and drawn.t2["Right Arm"]:FindFirstChild("RightGrip"), "a lent weapon is in its hand")
	check(drawn.t2.WorkerTool:GetAttribute("SmashTool") == "bat" and not drawn.t1:FindFirstChild("WorkerTool"), "and others show their fists")

	-- a sale and a win show on the screen and then fly into the HUD, instead of a pop-up
	local function news(): number
		local found = 0
		for _, d in player:FindFirstChildOfClass("PlayerGui"):GetDescendants() do
			found += if d.Name == "WorkerNews" then 1 else 0
		end
		return found
	end
	Mock.step(5)
	local state = bots().t1
	state:SetAttribute("Sold", 40)
	state:SetAttribute("SaleSeq", (state:GetAttribute("SaleSeq") or 0) + 1)
	state:SetAttribute("PrizeToy", "biscuit_bot")
	state:SetAttribute("PrizeRarity", "Common")
	state:SetAttribute("Prize", "Biscuit Bot")
	state:SetAttribute("PrizeRoll", "divine")
	state:SetAttribute("PrizeSeq", (state:GetAttribute("PrizeSeq") or 0) + 1)
	Mock.step(0.2)
	check(news() == 2, "a worker's coins and toy are shown: " .. news())
	local anchor = Mock.workspace:FindFirstChild("WorkerPops")
	local toy = anchor:FindFirstChildOfClass("Model")
	check(toy and #toy:GetChildren() > 0, "the toy is over the worker in real blocks, which always draw")
	for _, block in toy:GetChildren() do
		check(block.Anchored and not block.CanCollide and not block.CanQuery, "that stay out of the way")
	end
	local box, size = toy:GetBoundingBox()
	local rolled = false
	for _, spot in anchor:GetChildren() do
		local gui = spot:IsA("Attachment") and spot:FindFirstChildOfClass("BillboardGui")
		local words = gui and gui:FindFirstChildOfClass("TextLabel")
		if words and words.Text == "DIVINE ROLL!" then
			rolled = true
			check(spot.WorldPosition.Y - 0.6 > box.Position.Y + size.Y / 2, "the rare roll's word is clear over the toy")
		end
	end
	check(rolled, "a rare roll says so over the toy")
	do
		local gui = player:FindFirstChildOfClass("PlayerGui")
		local function find(name: string): any
			for _, d in gui:GetDescendants() do
				if d.Name == name then
					return d
				end
			end
			error("no " .. name)
		end
		local tile = find("WorkerNews")
		check(tile.Parent.ZIndex < find("Side").ZIndex and tile.Parent.ZIndex < find("Chat").ZIndex and tile.Parent.Parent == find("Side").Parent,
			"the news is drawn under the menu tray and the chat")
		-- a tray over the whole left half: the news rests beside it
		find("Side").Visible = true
		rawget(find("Side"), "_props").AbsoluteSize = roblox.Vector2.new(600, 2000)
		Mock.step(0.1)
		for _, d in tile.Parent:GetChildren() do
			check(d.Name ~= "WorkerNews" or d.Position.X.Offset - d.Size.X.Offset / 2 >= 600, "news under the open tray")
		end
		rawget(find("Side"), "_props").AbsoluteSize = roblox.Vector2.zero
	end

	Mock.step(4)
	check(not anchor:FindFirstChildOfClass("Model"), "and go again")
	check(news() == 0, "and fly away into the HUD")

	-- every piece is held by offsets of its own, never by a WeldConstraint, which would leave it behind
	for _, id in { "t2", "t3" } do
		local tool = drawn[id].WorkerTool
		local held = { [tool.Handle] = CF.identity }
		local joints = {}
		for _, d in tool:GetDescendants() do
			check(not d:IsA("WeldConstraint"), "no WeldConstraint in a copied weapon")
			if d:IsA("JointInstance") then
				table.insert(joints, d)
			end
		end
		for _ = 1, #joints do
			for _, joint in joints do
				if held[joint.Part0] and not held[joint.Part1] then
					held[joint.Part1] = held[joint.Part0] * (joint.C0 or CF.identity) * (joint.C1 or CF.identity):Inverse()
				end
			end
		end
		for _, piece in tool:GetChildren() do
			if piece:IsA("BasePart") then
				check(held[piece] and held[piece].Position.Magnitude < 15, `{piece.Name} of {id}'s weapon hangs from the handle`)
			end
		end
	end

	-- watching them for a while
	local Attack, Impact = part("Attack"), part("Impact")
	local swings, moved, crewNumbers, others = {}, false, 0, 0
	local real = Attack.play
	Attack.play = function(model, tool, ...)
		if model then
			swings[model.Name] = tool.id
		end
		return real(model, tool, ...)
	end
	local toys = {}
	for _ = 1, 20 * 24 do
		Mock.step(0.05)
		for _, number in Impact.shown() do
			if number.crew then
				crewNumbers += 1
				check(number.coinsWorth > 0, "a zone's hit shows its coins")
			else
				others += 1
			end
		end
		local shift = drawn:FindFirstChild("t1") and Attack.from(drawn.t1)
		moved = moved or (shift and (shift - drawn.t1.HumanoidRootPart.Position).Magnitude > 3)
		for _, station in plot.model.Stations:GetChildren() do
			local toy = station.StationToy:FindFirstChildOfClass("Model")
			if toy and Mock.now - toy:GetAttribute("Lift") > ZoneLift.Seconds + 0.2 and not toys[toy] then
				toys[toy] = true
			end
		end
	end
	check(swings.t1 == "fists" and swings.t2 == "bat" and swings.t3 == "blaster", "they attack with what they hold")
	check(moved, "and blink round the toy like a player")
	check(crewNumbers > 0 and others == 0, "their hits show numbers of their own")
	check(next(toys), "the claw brings toys")
	Attack.play = real
	local names = {}
	for _, track in Mock.tracks do
		names[track.Animation.AnimationId] = true
	end
	check(names["rbxassetid://180426354"] and names["rbxassetid://180435571"], "Roblox's own walk and idle are played")

	-- far away nobody is drawn, and it costs nothing
	camera.CFrame = CF.new(plot.bayCFrame.Position + V.new(0, 15, 900))
	Mock.step(0.3)
	check(#drawn:GetChildren() == 0, "workers far from the camera are put away")
	check(not Mock.workspace:FindFirstChild("ZoneClaw"), "and so are their claws")
	camera.CFrame = CF.new(plot.bayCFrame.Position + V.new(0, 15, 0))
	Mock.step(0.3)
	check(#drawn:GetChildren() == 3, "they are back when the camera is")
	check(Mock.game:GetService("Players").LocalPlayer == player, "")
end

Arcade.done("workers")
