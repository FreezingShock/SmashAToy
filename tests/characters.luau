-- Characters: their lines, talking to them, and what their answers do.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local V3 = roblox.Vector3.new
local server, client, check, load = Arcade.server, Arcade.client, Arcade.check, Arcade.load

local game = Arcade.start()
game.enter()
local player, rootPart, plot, toServer, last = game.player, game.rootPart, game.plot, game.toServer, game.last
local goTo, findButton, buttonNamed, coins, rejoin = game.goTo, game.findButton, game.buttonNamed, game.coins, game.rejoin

-- a buyer behind a counter has their Talk prompt on the counter, sharing a card with Sell
local function talkPrompt(model)
	local own = model.PrimaryPart:FindFirstChild("Talk")
	if own then
		return own
	end
	-- it shares a card with what they sell, on that prompt's point
	local room = if model.Parent.Name == "Sell" then model.Parent else Mock.workspace
	for _, d in room:GetDescendants() do
		if d.Name == "Talk" and d:IsA("ProximityPrompt") and d:GetAttribute("PromptGroup") == model.Name then
			return d
		end
	end
	error(model.Name .. " has no Talk prompt")
end

-- characters and conversations ---------------------------------------------
do
	local Cast, Dialogue = load("Cast"), load("Dialogue")
	local rich = { name = "T", coins = 0, bag = 50, voxels = 9, won = 3, toys = 50, bonus = 1 }
	local poor = { name = "T", coins = 0, bag = 0, voxels = 0, won = 0, toys = 50, bonus = 0 }
	local faces = { lime = true, cyan = true, yellow = true, orange = true, violet = true, grey = true }
	local IconSheet, Shots = load("IconSheet"), load("TalkShot").List
	for id, info in Cast.List do
		local floor = CF.new(10, 0, 4)
		local model = Cast.build(id, nil, floor)
		check(model.PrimaryPart and model.PrimaryPart.Anchored and model.PrimaryPart.Position.Y == 3, id .. " stands on the floor")
		check(model:FindFirstChildOfClass("Humanoid").RigType == roblox.Enum.HumanoidRigType.R6, id .. " is an R6 rig")
		local r6 = { Torso = V3(2, 2, 1), Head = V3(2, 1, 1), ["Left Arm"] = V3(1, 2, 1), ["Right Arm"] = V3(1, 2, 1),
			["Left Leg"] = V3(1, 2, 1), ["Right Leg"] = V3(1, 2, 1) }
		for name, size in r6 do
			check(model:FindFirstChild(name).Size == size, `{id} has a standard {name}`)
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				check(d.CollisionGroup == "Extras", id .. " is walked through when not solid: " .. d.Name)
				check(not d.CanQuery and not d.CanCollide, id .. " never blocks aim or movement")
				check(d == model.PrimaryPart or not d.Anchored, id .. " moves as one with its root")
				check(d.Position.Y - d.Size.Y / 2 > -0.1, id .. " keeps above the floor: " .. d.Name)
			end
		end
		check(Dialogue.Trees[id], id .. " has something to say")
		check(model.Torso:FindFirstChild("BodyBackAttachment") and model.Head:FindFirstChild("HatAttachment"),
			id .. " has the attachments its accessories sit by")
	end
	-- winter clothes, and the one switch back to the usual ones (Winter.outfits)
	local Winter = Mock.require(Arcade.shared:FindFirstChild("Winter")) -- the copy Cast reads
	local WorkerLooks = load("WorkerLooks")
	local season = Winter.enabled
	Winter.enabled = true
	for _, on in { true, false } do
		Winter.outfits = on
		for id, info in Cast.List do
			check(Cast.lookOf(id) == (if on then info.snow else info.look), `{id} dresses for the switch`)
			check(info.snow.scarf == 0 and info.snow.neck > 0, `{id}'s winter outfit has a scarf`)
		end
		for kind in WorkerLooks.Kinds do
			local outfit = WorkerLooks.outfit(kind, 1)
			check((outfit.scarf > 0) == on, `the {kind} worker's scarf follows the switch`)
		end
	end
	Winter.outfits, Winter.enabled = true, season
	-- a scarf worn lower: moved by the point it holds on by and by the weld it arrived with
	local item = Mock.Instance.new("Accessory")
	local handle = Mock.Instance.new("Part", item)
	handle.Name = "Handle"
	local hold = Mock.Instance.new("Attachment", handle)
	hold.Name, hold.CFrame = "NeckAttachment", CF.new()
	handle.CFrame = CF.new()
	local weld = Mock.Instance.new("Weld", handle)
	weld.Part0, weld.C0 = handle, CF.new()
	load("AvatarRig").lower(item, 0.35)
	check(math.abs(handle.NeckAttachment.CFrame.Y - 0.35) < 0.001 and math.abs(weld.C0.Y - 0.35) < 0.001 and math.abs(handle.Position.Y + 0.35) < 0.001,
		"a neck item sits lower, welded and by its attachment")
	check(Cast.List.nova.snow.drop and Cast.List.nova.look.drop == nil, "only winter scarves are worn lower")
	for id, tree in Dialogue.Trees do
		check(Cast.List[id] and tree.hello, id .. " is a character with a greeting")
		local reached = { hello = true }
		for nodeId in tree do
			for _, context in { rich, poor } do
				local text, choices = Dialogue.view(id, nodeId, context)
				local plain = text and Dialogue.plain(text) or ""
				check(#plain > 0, `{id}.{nodeId} says something`)
				check(#plain <= Dialogue.MaxText, `{id}.{nodeId} fits two lines, not {#plain} letters`)
				check(not plain:find("*", 1, true), `{id}.{nodeId} closes its stars`)
				check(Shots[Dialogue.shot(id, nodeId)], `{id}.{nodeId} has a camera angle`)
				check(#choices >= 1 and #choices <= 3, `{id}.{nodeId} offers 1 to 3 answers, not {#choices}`)
				for _, choice in choices do
					check(IconSheet.Icons[choice.icon], `{id}.{nodeId} has an icon for "{choice.label}"`)
					check(not choice.face or faces[choice.face], `{id}.{nodeId} has a color for "{choice.label}"`)
					check(#choice.label <= Dialogue.MaxLabel, `"{choice.label}" fits its button`)
					check(not choice.to or tree[choice.to], `{id}.{nodeId} leads somewhere real`)
					if choice.to then
						reached[choice.to] = true
					end
				end
			end
		end
		for nodeId in tree do
			check(reached[nodeId], `{id}.{nodeId} can be reached`)
		end
	end
end

-- talking to the characters -------------------------------------------------
do
	local hall = Mock.workspace.Factories.Hall
	local Cast = load("Cast")
	local penny = plot.Sell:FindFirstChild("Character_penny")
	check(penny, "a buyer stands behind the counter")
	check(penny.Head.NamePlate:FindFirstChild("Job") and not penny.Head.NamePlate.Title.Visible, "Penny wears her label over her head")
	for _, id in { "keeper_tools", "rusty", "pip", "nova", "gus" } do
		check(hall:FindFirstChild("Character_" .. id), id .. " is in the hall")
	end
	local function talkTo(model)
		goTo(model.PrimaryPart.Position + V.new(0, -3, 5))
		last.talk, last.talkEnd = nil, nil
		talkPrompt(model).Triggered:Fire(player)
		Mock.step(0.3)
	end
	local function answer(label: string)
		for i, choice in last.talk.choices do
			if choice.label == label then
				local serial = last.talk.serial
				toServer:FireServer("choose", { index = i, serial = serial })
				Mock.step(0.3)
				return
			end
		end
		error("no answer " .. label)
	end

	-- put something in the bag first
	rejoin(function(data)
		data.bagValue, data.bagVoxels = 100, 20
	end)
	penny = plot.Sell:FindFirstChild("Character_penny") -- the room emptied and was built again

	local camera = Mock.workspace.CurrentCamera
	talkTo(penny)
	check(last.talk and last.talk.name == "Penny", "Talk opens a conversation")
	check(camera.CameraType == roblox.Enum.CameraType.Scriptable and camera.FieldOfView < 60, "the camera moves in")
	check(Mock.bound.Talk, "the number keys answer")
	local function platesOn(): boolean
		local a = penny.Head.NamePlate.Enabled ~= false
		local b = hall.Character_gus.Head.NamePlate.Enabled ~= false
		return a or b
	end
	check(not platesOn(), "name tags are hidden during a conversation")
	check(last.talk.choices[1].label == "Sell it all" and last.talk.choices[1].hint, "selling is answer 1, with its worth")
	local before = coins()
	local stale = last.talk.serial
	-- press 1
	Mock.bound.Talk("Talk", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode.One })
	Mock.step(0.3)
	check(coins() > before and last.sold.coins == coins() - before, "key 1 sells the bag")
	local after = coins()
	toServer:FireServer("choose", { index = 1, serial = stale })
	Mock.step(0.3)
	check(coins() == after and last.talk.text:find("Sold!"), "an old answer does nothing")
	answer("Back")
	check(last.talk.choices[1].label == "How do I get parts?", "an empty bag is not offered for sale")
	buttonNamed("Leave").Activated:Fire()
	Mock.step(0.5)
	check(not Mock.bound.Talk and camera.CameraType == roblox.Enum.CameraType.Custom, "Leave closes it")

	-- walking away
	talkTo(penny)
	goTo(rootPart.Position + V.new(7, -2, 0))
	Mock.step(0.5)
	check(not Mock.bound.Talk and camera.CameraType == roblox.Enum.CameraType.Custom, "walking away ends it")
	check(platesOn(), "name tags come back afterwards")
	do
		local head = hall.Character_gus.Head
		local tag, before = head.NamePlate, camera.CFrame
		camera.CFrame = roblox.CFrame.new(head.Position + roblox.Vector3.new(0, 0, 3.5))
		Mock.step(0.05)
		check(tag.Size.X.Scale < 2, "a talker's tag shrinks up close, got " .. tag.Size.X.Scale)
		camera.CFrame = roblox.CFrame.new(head.Position + roblox.Vector3.new(0, 0, 40))
		Mock.step(0.05)
		check(math.abs(tag.Size.X.Scale - 6) < 0.01, "and is full size from afar")
		camera.CFrame = before
	end
	talkTo(penny)
	Mock.bound.Talk("Talk", roblox.Enum.UserInputState.Begin, { KeyCode = roblox.Enum.KeyCode.Q })
	Mock.step(0.3)
	check(not Mock.bound.Talk, "Q ends it")

	-- a name tag never covers the sign behind it, wherever the player stands in front
	local function tagClear(name: string, sign, head, lift: number, height: number)
		local front = (head - sign.Position) * V.new(1, 0, 1)
		local back = math.abs(front:Dot(sign.CFrame.LookVector)) -- studs from the sign to the tag
		local top, bottom = head.Y + lift + height / 2, sign.Position.Y - sign.Size.Y / 2
		for _, eye in { 4.5, 7, 10, 16, 22 } do
			for _, away in { 14, 20, 30, 45 } do -- nearer, the tag shrinks
				-- where the line over the tag's top meets the sign
				local seen = top + (top - eye) * back / away
				check(seen < bottom, `{name}: the tag reaches {seen} on a sign that starts at {bottom}, from {away} studs`)
			end
		end
	end
	local rusty = hall:FindFirstChild("Character_rusty")
	tagClear("Rusty", hall:FindFirstChild("CartSign", true), rusty.Head.Position, rusty.Head.NamePlate.StudsOffsetWorldSpace.Y, rusty.Head.NamePlate.Size.Y.Scale)
	for i, station in Mock.require(server:FindFirstChild("Stations")).get({ model = plot }) do
		-- 1.5 is the head over the root; 2.4 and 1.6 are WorkerView's tag
		tagClear("worker " .. i, station.model:FindFirstChild("Sign"), station.standPosition + V.new(0, Cast.RootHeight + 1.5, 0), 2.4, 1.6)
	end

	-- the goal trail stays out of the shot
	do
		local gus = hall:FindFirstChild("Character_gus")
		local function trail(): any
			return Mock.workspace:FindFirstChild("GoalTrail")
		end
		local Settings = Mock.require(client:FindFirstChild("Settings"))
		Settings.set("guide", 1) -- switched off by the settings check above
		goTo(gus.PrimaryPart.Position + V.new(0, -3, 5))
		Mock.step(0.1)
		check(trail(), "the goal trail shows in the hall")
		talkTo(gus)
		Mock.step(0.4)
		check(Mock.bound.Talk and not trail(), "and hides during a conversation")
		goTo(rootPart.Position + V.new(7, -2, 0))
		Mock.step(0.5)
		check(not Mock.bound.Talk and trail(), "and comes back after walking away")
		Settings.set("guide", 0)
	end

	-- out of reach
	goTo(penny.PrimaryPart.Position + V.new(100, 0, 0))
	last.talk = nil
	talkPrompt(penny).Triggered:Fire(player)
	Mock.step(0.3)
	check(not last.talk, "cannot talk from across the map")

	-- they stand on Roblox's own idle, and talking turns the arm about the torso's axes
	do
		local gus = hall:FindFirstChild("Character_gus")
		local Actors = Mock.require(client:FindFirstChild("Actors"))
		goTo(gus.PrimaryPart.Position + V.new(0, -3, 25))
		camera.CFrame = CF.new(gus.PrimaryPart.Position + V.new(0, 2, 12))
		local function arm(): any -- which way the right arm hangs, seen from the torso
			local shoulder = gus.Torso:FindFirstChild("Right Shoulder")
			return (shoulder.C0 * shoulder.C1:Inverse()).UpVector
		end
		Mock.step(0.2)
		check(arm().Y > 0.99, "an arm hangs from its shoulder")
		local idle = false
		for _, track in Mock.tracks do
			idle = idle or (track.IsPlaying and string.find(track.Animation.AnimationId, "180435571") ~= nil)
		end
		check(idle, "characters play Roblox's idle")
		Actors.speak(gus, 5)
		Mock.step(0.2)
		check(arm().Z > 0.3, "talking lifts a hand out in front")
		Actors.hush()
		Mock.step(0.5)
		check(arm().Y > 0.99, "and puts it down again")

		local function waving(): boolean
			for _, track in Mock.tracks do
				if track.IsPlaying and string.find(track.Animation.AnimationId, "128777973") then
					return true
				end
			end
			return false
		end
		goTo(gus.PrimaryPart.Position + V.new(0, -3, 25))
		Mock.step(9)
		check(not waving(), "no wave from across the hall")
		goTo(gus.PrimaryPart.Position + V.new(0, -3, 8))
		Mock.step(0.2)
		check(waving(), "they wave as you walk up")
		Mock.step(2)
		check(not waving(), "and go back to standing")
	end

	-- an answer that opens a screen; the display by the camera steps out of the shot meanwhile
	local max = hall:FindFirstChild("Character_keeper_tools")
	local station = Mock.workspace:FindFirstChild("MaxStation", true) -- the BUY MAX pad, by the camera
	local function faded(): (number, number)
		local out, all = 0, 0
		for _, d in station:GetDescendants() do
			if d:IsA("BasePart") then
				all += 1
				out += if d.LocalTransparencyModifier == 1 then 1 else 0
			end
		end
		return out, all
	end
	-- the mock finds nothing near a point unless asked: here, parts whose box comes within `radius`
	rawget(Mock.workspace, "_props").GetPartBoundsInRadius = function(_, at, radius, params)
		local found = {}
		for _, d in Mock.workspace:GetDescendants() do
			local skipped = false
			for _, skip in params.FilterDescendantsInstances do
				skipped = skipped or d == skip or d:IsDescendantOf(skip)
			end
			if d:IsA("BasePart") and d.Size and not skipped then
				local seen, half = d.CFrame:PointToObjectSpace(at), d.Size / 2
				if (seen:Max(-half):Min(half) - seen).Magnitude <= radius then
					table.insert(found, d)
				end
			end
		end
		return found
	end
	talkTo(max)
	Mock.step(1)
	local out, all = faded()
	check(all > 0 and out == all, `the BUY MAX station is out of Max's shot, hid {out} of {all}`)
	buttonNamed("Leave").Activated:Fire()
	Mock.step(0.5)
	check(faded() == 0, "and is back afterwards")
	talkTo(hall:FindFirstChild("Character_keeper_tools"))
	answer("Show me the tools")
	check(last.openTools and findButton("^ GEAR"), "the shopkeeper opens UPGRADES")
	buttonNamed("^ X$").Activated:Fire()
	talkTo(hall:FindFirstChild("Character_nova"))
	answer("Open my book")
	check(findButton("MACHINES"), "the collector opens the book")
	buttonNamed("^ X$").Activated:Fire()

	-- the cart sells in the hall
	rejoin(function(data)
		data.bagValue, data.bagVoxels = 100, 20
		data.instantSells = 10 -- the free walk-up sales are used, so this one is the press
	end)
	local point = hall:FindFirstChild("CartPoint", true)
	goTo(point.Position)
	before = coins()
	point:FindFirstChild("Sell").Triggered:Fire(player)
	Mock.step(0.3)
	check(coins() > before, "the hall cart buys parts")
end

Arcade.done("character")
