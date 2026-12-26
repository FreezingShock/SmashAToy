-- Proximity prompts and key caps.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF = roblox.Vector3, roblox.CFrame
local client, check, load = Arcade.client, Arcade.check, Arcade.load

local game = Arcade.start()
game.enter()
local player, gui, rootPart, find = game.player, game.gui, game.rootPart, game.find

-- proximity prompts ----------------------------------------------------------
do
	local service = Mock.game:GetService("ProximityPromptService")
	local Styles = load("PromptStyles")
	local Anim = Mock.run(client:FindFirstChild("PromptAnim"))
	for _, name in Anim.Names do
		local inside, gone = Anim.enter(name, 1), Anim.exit(name, 0)
		check(inside.scale == 1 and inside.x == 0 and inside.y == 0 and inside.rot == 0, name .. " settles")
		check(gone.scale == 0 and Anim.exit(name, 0.001).scale < 0.05 and Anim.enter(name, 0).scale < 0.05, name .. " starts and ends hidden")
	end
	for _, prompt in Mock.game:GetService("CollectionService"):GetTagged(Styles.Tag) do
		check(prompt.Style == roblox.Enum.ProximityPromptStyle.Custom, "prompt is custom")
		check(Styles.Presets[prompt:GetAttribute("PromptStyle")], "prompt names a preset")
	end

	local prompt = find("ClawMachine"):FindFirstChild("PromptPoint", true):FindFirstChild("Claw")
	local function card()
		for _, view in gui:GetChildren() do
			if view.Name == "Prompt" and view.Adornee == prompt.Parent then
				return view
			end
		end
		return nil
	end
	-- the claw is also the first goal, and the trail's arrow would stand in front of its beacon
	Mock.require(client:FindFirstChild("Settings")).set("guide", 0)
	-- from inside the room: a camera behind a wall hides the beacon
	local out = find("ClawMachine"):GetAttribute("Origin"):VectorToWorldSpace(V.new(0, 0, 1))
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(prompt.Parent.Position + out * 20 + V.new(0, 3, 0), prompt.Parent.Position)
	-- out of the way, then close enough for the beacon but not the card
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 500, 0))
	Mock.step(1)
	check(not card(), "nothing shows from far away")
	rootPart.CFrame = CF.new(prompt.Parent.Position + out * 18)
	Mock.step(0.6)
	check(card() and card().Beacon.Visible and not card().Card.Visible, "coming closer shows the beacon")
	service.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.8)
	check(card().Card.Visible and not card().Beacon.Visible, "in reach opens the card")
	check(card().Card.Heading.Title.Text == "CLAW MACHINE" and card().Card.Action.Text == "PLAY FREE", "card says what it does, and that the first play is free")
	check(card().StudsOffsetWorldSpace.Y > 1, "the card floats over its part")
	prompt:SetAttribute("PromptRarity", "Divine")
	Mock.step(0.1)
	check(card().Card.Heading.Plate.Visible, "a rarity machine wears its rarity")
	local input = Mock.game:GetService("UserInputService")
	local top, face = card().Card.KeyCap.Top, card().Card.Face
	local rest = face.Position.Y.Offset
	input.InputBegan:Fire({ KeyCode = prompt.KeyboardKeyCode })
	Mock.step(0.3)
	check(top.Position.Y.Offset > 0 and face.Position.Y.Offset > rest, "the key and its button click down")
	input.InputEnded:Fire({ KeyCode = prompt.KeyboardKeyCode })
	Mock.step(0.3)
	check(top.Position.Y.Offset == 0 and face.Position.Y.Offset == rest, "and spring back")
	service.PromptTriggered:Fire(prompt, player)
	Mock.step(0.5)
	service.PromptHidden:Fire(prompt)
	Mock.step(0.6)
	check(card().Beacon.Visible and not card().Card.Visible, "stepping back folds it into the beacon")
	check(card().StudsOffsetWorldSpace.Y == 0, "the claw beacon stays under the prizes")
	rootPart.CFrame = CF.new(prompt.Parent.Position + V.new(0, 500, 0))
	Mock.step(0.6)
	check(not card(), "walking away removes it")

	-- a beacon draws over the world, so it leaves by itself behind a wall or the goal trail's big arrow
	local GuideTrail = Mock.require(client:FindFirstChild("GuideTrail"))
	local covers, camera = GuideTrail.covers, Mock.workspace.CurrentCamera
	local home = camera.CFrame
	local at = prompt.Parent.Position
	rootPart.CFrame = CF.new(at + out * 18)
	camera.CFrame = CF.lookAt(at + out * 20 + V.new(0, 3, 0), at)
	Mock.step(1)
	check(card() and card().Beacon.Visible, "the beacon shows in the open")
	GuideTrail.covers = function(point)
		return (point - at).Magnitude < 0.1
	end
	Mock.step(1)
	check(not card(), "but not through the big arrow")
	GuideTrail.covers = covers
	Mock.step(1)
	check(card(), "and is back when the arrow has gone")
	local wall = Mock.Instance.new("Part")
	wall.Size, wall.CFrame, wall.Transparency = V.new(30, 20, 1), CF.lookAt(at + out * 14, at), 0
	wall.Parent = Mock.workspace
	Mock.step(1.5)
	check(not card(), "nor through a wall")
	wall:Destroy()
	camera.CFrame = home
	rootPart.CFrame = CF.new(at + V.new(0, 500, 0))
	Mock.step(1)

	-- an attribute restyles one object
	prompt:SetAttribute("PromptFace", "red")
	check(Styles.resolve(prompt).face == "red" and Styles.resolve(prompt).icon == "claw", "attributes override the preset")
	prompt:SetAttribute("PromptFace", nil)

	do
		local input = Mock.game:GetService("UserInputService")
		local KeyCap = Mock.run(client:FindFirstChild("KeyCap"))
		local downs = {}
		local cap = KeyCap.new({
			text = "1",
			size = 30,
			onDown = function(down)
				table.insert(downs, down)
			end,
		})
		cap.bind({ roblox.Enum.KeyCode.One })
		input.InputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.One })
		Mock.step(0.5)
		check(cap.isDown(), "a bound key holds the cap down")
		input.InputEnded:Fire({ KeyCode = roblox.Enum.KeyCode.One })
		Mock.step(0.3)
		check(not cap.isDown() and downs[1] == true and downs[2] == false, "letting go springs it back")
		cap.tap()
		check(cap.isDown(), "a tap clicks")
		Mock.step(0.3)
		check(not cap.isDown(), "and comes back up")
		cap.set("SPACE")
		check(cap.root.Size.X.Offset > 40, "a long name widens the cap")
		cap.root:Destroy()
	end
end

-- a machine's PLAY and ODDS and the upgrade card of the stand beside it: one of them holds E, and only that one is up -----
do
	local service = Mock.game:GetService("ProximityPromptService")
	local keyboard = roblox.Enum.ProximityPromptInputType.Keyboard
	local stand = find("ClawMachine"):FindFirstChild("PromptPoint", true)
	local up, odds = find("ClawStand"):FindFirstChild("ClawUpgrade", true), stand.ClawOdds
	rootPart.CFrame = CF.new(up.Parent.Position)
	service.PromptShown:Fire(up, keyboard) -- nearer for E; the machine still wins F
	service.PromptShown:Fire(odds, keyboard)
	Mock.step(0.8)
	check(gui:FindFirstChild("UpgradeCard", true), "the upgrade card is up")
	check(not odds.Enabled, "and the machine's other key rests, so its card stays away")
	service.PromptHidden:Fire(up)
	Mock.step(0.5)
	check(odds.Enabled and not gui:FindFirstChild("UpgradeCard", true), "it is back when the stand lets go of E")
	service.PromptHidden:Fire(odds)
	rootPart.CFrame = CF.new(stand.Position + V.new(0, 500, 0))
	Mock.step(0.8)
end

-- the open card stays clear of its neighbors' beacons ------------------------
do
	local service = Mock.game:GetService("ProximityPromptService")
	local stand = Mock.workspace.Factories.Hall["shop-tools"].Stand_bat.ShopItemPoint
	local function beacons(): number
		local count = 0
		for _, view in gui:GetChildren() do
			if view.Name == "Prompt" and view.Beacon.Visible then
				count += 1
			end
		end
		return count
	end
	local camera = Mock.workspace.CurrentCamera
	local home = camera.CFrame
	camera.CFrame = CF.lookAt(stand.Position + V.new(0, 6, 14), stand.Position)
	rootPart.CFrame = CF.new(stand.Position + V.new(0, 0, 3))
	Mock.step(1)
	check(beacons() > 1, "stands side by side show their beacons")
	service.PromptShown:Fire(stand.ShopBuy, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.8)
	check(beacons() == 0, "none of them draws over an open card")
	service.PromptHidden:Fire(stand.ShopBuy)
	Mock.step(0.8)
	check(beacons() > 1, "and they are back when it closes")
	rootPart.CFrame = CF.new(stand.Position + V.new(0, 500, 0))
	Mock.step(0.8)

	-- on a phone the card stays over the guide card and the hotbar
	local HudLayout = load("HudLayout")
	local wide = camera.ViewportSize
	camera.ViewportSize = roblox.Vector2.new(844, 390)
	local layout = HudLayout.get(844, 390, false)
	local floor = 390 - (layout.hint.bottom + layout.hint.height + layout.hint.saving) * layout.factor
	camera.CFrame = CF.lookAt(stand.Position + V.new(0, 12, 14), stand.Position + V.new(0, 9, 0))
	rootPart.CFrame = CF.new(stand.Position + V.new(0, 0, 3))
	Mock.step(0.5)
	service.PromptShown:Fire(stand.ShopBuy, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(1)
	local view
	for _, child in gui:GetChildren() do
		if child.Name == "Prompt" and child.Card.Visible then
			view = child
		end
	end
	local point = camera:WorldToViewportPoint(stand.Position + view.StudsOffsetWorldSpace)
	local bottom = point.Y + view.Card.Position.Y.Offset + view.Card.Size.Y.Offset / 2 * view.Card.UIScale.Scale
	check(bottom <= floor, `the card ends at {bottom}, the guide card starts at {floor}`)
	-- the buttons at the screen's edge learn that the card is over them, and only then
	local Prompts = Mock.require(client:FindFirstChild("Prompts"))
	local middle = roblox.Vector2.new(point.X, bottom - 10)
	check(Prompts.covers(middle - roblox.Vector2.one, middle + roblox.Vector2.one), "an open card does not say what it covers")
	check(not Prompts.covers(roblox.Vector2.new(0, 389), roblox.Vector2.new(1, 390)), "a card says it covers the far corner")
	service.PromptHidden:Fire(stand.ShopBuy)
	rootPart.CFrame = CF.new(stand.Position + V.new(0, 500, 0))
	Mock.step(0.8)
	camera.ViewportSize = wide
	camera.CFrame = home
end

-- Penny's two prompts are rows of one card ------------------------------------
do
	local service = Mock.game:GetService("ProximityPromptService")
	local input = Mock.game:GetService("UserInputService")
	local point = find("SellPoint")
	local talk, sell = point.Talk, point.Sell
	check(talk.KeyboardKeyCode == roblox.Enum.KeyCode.F and sell.KeyboardKeyCode == roblox.Enum.KeyCode.E, "F talks and E sells")
	check(talk.GamepadKeyCode ~= sell.GamepadKeyCode, "a controller can reach both")
	check(talk.MaxActivationDistance == sell.MaxActivationDistance, "both come into reach together")
	local function cards()
		local found = {}
		for _, view in gui:GetChildren() do
			if view.Name == "Prompt" and view.Adornee == point then
				table.insert(found, view)
			end
		end
		return found
	end
	-- the sign from across the room: the card itself, folded up to its header
	local out = point.Parent:GetAttribute("Origin"):VectorToWorldSpace(V.new(0, 0, 1))
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(point.Position + out * 20 + V.new(0, 4, 0), point.Position)
	local function sign(words: string?, tag: string?, stays: boolean?)
		for _, prompt in { sell } do
			prompt:SetAttribute("PromptSign", words)
			prompt:SetAttribute("PromptSignTag", tag)
			prompt:SetAttribute("PromptSignStays", stays)
			prompt:SetAttribute("PromptNotice", if words then 48 else nil)
		end
	end
	local function to(studs: number)
		rootPart.CFrame = CF.new(point.Position + out * studs)
		Mock.step(1)
	end
	sign("SELL INSTANTLY!", "7 LEFT", true)
	to(44)
	check(#cards() == 1 and cards()[1].Card.Visible and not cards()[1].Beacon.Visible, "a sign, not a beacon")
	local folded = cards()[1].Card
	local far = folded.Size
	check(folded.Heading.Title.Text == "SELL INSTANTLY!" and not folded.Heading.Plate.Visible, "from afar only what it does")
	check(not folded.Face.Visible and not folded.Face2.Visible and not folded.KeyCap.Visible and not folded.Tap1.Visible, "and no buttons")
	-- shut, nothing of the card under the header shows, and the words are in the middle of the sign (Nate)
	local band = folded.Window
	local function centered(tall: number): boolean
		return math.abs(folded.Heading.Position.Y.Offset + folded.Heading.Size.Y.Offset / 2 - tall / 2) <= 0.5
	end
	local function shut(): boolean
		return not band.Rail.Visible and not band.Foot.Visible and band.Header.Size.Y.Offset == folded.Size.Y.Offset and centered(folded.Size.Y.Offset)
	end
	check(shut(), "the header fills the sign, with its words in the middle")
	to(20)
	check(shut(), "also with the plate beside them")
	check(folded.Size.X.Offset > far.X.Offset and folded.Size.Y.Offset == far.Y.Offset and folded.Heading.Plate.Visible, "closer, how many are left")
	service.PromptShown:Fire(sell, roblox.Enum.ProximityPromptInputType.Keyboard)
	service.PromptShown:Fire(talk, roblox.Enum.ProximityPromptInputType.Keyboard)
	local last, grew, railed = folded.Size.Y.Offset, true, true
	for _ = 1, 40 do
		Mock.step(1 / 60, 1 / 60)
		grew = grew and folded.Size.Y.Offset >= last and folded.Visible
		last = folded.Size.Y.Offset
		railed = railed and (not band.Rail.Visible or (centered(band.Header.Size.Y.Offset) and last - band.Header.Size.Y.Offset >= 12))
	end
	check(railed and band.Rail.Visible and band.Header.Size.Y.Offset == 40, "the rail comes in over the card, never against the sign's edge")
	check(grew and last > far.Y.Offset * 2 and cards()[1].Card == folded, "the same card unrolls, never away and back")
	check(folded.Heading.Title.Text == "SELL INSTANTLY!" and folded.Face.Visible and folded.Face2.Visible and folded.KeyCap2.Visible, "its words stay over the buttons")
	service.PromptHidden:Fire(talk)
	service.PromptHidden:Fire(sell)
	Mock.step(1)
	check(folded.Size.Y.Offset == far.Y.Offset and not folded.Face.Visible, "and rolls up again")
	check(shut(), "to the whole sign as before")
	-- the last instant sale happens with the card open: it stays, as Penny's gold card, and closes as one
	to(5)
	service.PromptShown:Fire(sell, roblox.Enum.ProximityPromptInputType.Keyboard)
	service.PromptShown:Fire(talk, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(1)
	local green = cards()[1].Card
	local lime = green.Heading.Title.Text
	sign(nil, nil, nil)
	for _ = 1, 30 do
		Mock.step(1 / 60, 1 / 60)
		check(#cards() == 1 and cards()[1].Card == green and green.Visible, "the card doesn't blink away")
	end
	check(lime == "SELL INSTANTLY!" and green.Heading.Title.Text == "PENNY", "and is Penny's again")
	service.PromptHidden:Fire(talk)
	service.PromptHidden:Fire(sell)
	to(5)
	service.PromptShown:Fire(sell, roblox.Enum.ProximityPromptInputType.Keyboard)
	service.PromptShown:Fire(talk, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(1)
	sign("SELL INSTANTLY!", nil, true) -- the pass is bought right at the stand
	Mock.step(1)
	check(#cards() == 1 and cards()[1].Card.Heading.Title.Text == "SELL INSTANTLY!" and cards()[1].Card.Face2.Visible, "bought at the stand, the open card is the new one")
	sign(nil, nil, nil)
	Mock.step(0.5)
	service.PromptHidden:Fire(talk)
	service.PromptHidden:Fire(sell)
	-- without a sign: the small beacon, and none from across the room
	to(5)
	check(#cards() == 1 and cards()[1].Beacon.Visible and not cards()[1].Card.Visible, "a beacon again, not a sign")
	to(44)
	check(#cards() == 0, "nothing from afar")
	to(5)
	service.PromptShown:Fire(sell, roblox.Enum.ProximityPromptInputType.Keyboard)
	service.PromptShown:Fire(talk, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.8)
	check(#cards() == 1, "one card for the two")
	local card = cards()[1].Card
	check(card.Heading.Title.Text == "PENNY" and card.Heading.Plate.Visible, "named Penny, wearing her label")
	check(card.Action.Text == "TALK" and card.Action2.Text == "SELL BAG", "talk on top, sell under it")
	check(card.Face.Position.X.Offset == card.Face2.Position.X.Offset and card.Face.Size.X.Offset == card.Face2.Size.X.Offset, "buttons line up")
	check(card.KeyCap.Position.X.Offset == card.KeyCap2.Position.X.Offset, "keys line up")
	check(card.RowIcon.Position.X.Offset == card.RowIcon2.Position.X.Offset, "row pictures line up")
	local penny = point.Parent.Character_penny
	check(penny.Head.NamePlate.MaxDistance < 1, "her overhead name steps aside")
	local rest = card.Face.Position.Y.Offset
	input.InputBegan:Fire({ KeyCode = talk.KeyboardKeyCode })
	Mock.step(0.3)
	check(card.Face.Position.Y.Offset > rest and card.Face2.Position.Y.Offset == rest + 50, "F sinks only the top row")
	input.InputEnded:Fire({ KeyCode = talk.KeyboardKeyCode })
	Mock.step(0.3)
	service.PromptHidden:Fire(talk)
	service.PromptHidden:Fire(sell)
	rootPart.CFrame = CF.new(point.Position + V.new(0, 500, 0))
	Mock.step(0.8)
	check(#cards() == 0 and penny.Head.NamePlate.MaxDistance > 1, "walking away brings her name back")
end

-- every other pair is one card too --------------------------------------------
do
	local service = Mock.game:GetService("ProximityPromptService")
	local function partner(name: string, other: string)
		for _, d in Mock.workspace:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.Name == other and d.Parent:FindFirstChild(name) then
				return d.Parent:FindFirstChild(name), d
			end
		end
		return nil, nil
	end
	local pairs_ = {}
	for _, d in Mock.workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d:GetAttribute("PromptCard") then
			table.insert(pairs_, d)
		end
	end
	local seen = {}
	for _, lead in pairs_ do
		local key = lead:GetAttribute("PromptGroup")
		if seen[key] then
			continue
		end
		seen[key] = true
		local members = {}
		for _, other in lead.Parent:GetChildren() do
			if other:IsA("ProximityPrompt") then
				table.insert(members, other)
			end
		end
		check(#members == 2, key .. " has its two prompts on one point")
		check(members[1].KeyboardKeyCode ~= members[2].KeyboardKeyCode and members[1].GamepadKeyCode ~= members[2].GamepadKeyCode, key .. " rows have their own keys")
		check(members[1].MaxActivationDistance == members[2].MaxActivationDistance, key .. " rows come into reach together")
	end
	for _, id in { "Character_rusty", "Character_keeper_tools", "Character_keeper_bags" } do
		check(seen[id], id .. " has one card")
	end
	-- every card that names a character puts that overhead name away, wherever the character stands
	local input = roblox.Enum.ProximityPromptInputType.Keyboard
	for _, lead in pairs_ do
		local who = lead:GetAttribute("PromptCovers")
		local room = lead.Parent
		while room and room.Name ~= "Hall" do
			room = room.Parent
		end
		if who and room then
			local plate = room:FindFirstChild(who, true).Head.NamePlate
			rootPart.CFrame = CF.new(lead.Parent.Position + V.new(0, 0, 4))
			Mock.step(0.5)
			service.PromptShown:Fire(lead, input)
			Mock.step(0.8)
			check(plate.MaxDistance < 1, who .. " keeps no name over the card")
			service.PromptHidden:Fire(lead)
			rootPart.CFrame = CF.new(lead.Parent.Position + V.new(0, 500, 0))
			Mock.step(0.8)
			check(plate.MaxDistance > 1, who .. " gets the name back")
		end
	end
	local talk = partner("Talk", "ShopItem")
	check(talk == nil, "the shop stands keep their single prompt")
end

-- Q and E turn the hotbar's pages, but a prompt in reach keeps its key -----------
do
	local Tools = load("Tools")
	local service = Mock.game:GetService("ProximityPromptService")
	local input = Mock.game:GetService("UserInputService")
	game.rejoin(function(data)
		for _, tool in Tools.List do
			data.tools[tool.id] = true
		end
	end)
	local function page2(): boolean
		for _, object in gui:GetDescendants() do
			if object.Name == "Page2" then
				return object.Visible
			end
		end
		error("the hotbar has no second page")
	end
	local function press(name: string, processed: boolean?)
		input.InputBegan:Fire({ KeyCode = (roblox.Enum.KeyCode :: any)[name] }, processed or false)
		input.InputEnded:Fire({ KeyCode = (roblox.Enum.KeyCode :: any)[name] }, false)
		Mock.step(0.5)
	end
	check(not page2(), "starts on the first page")
	press("E", true)
	check(not page2(), "a press typed into chat turned the page")
	press("E")
	check(page2(), "E turns the page")
	press("Q")
	check(not page2(), "Q turns back")
	local prompt = find("ClawMachine"):FindFirstChild("PromptPoint", true):FindFirstChild("Claw")
	check(prompt.KeyboardKeyCode == roblox.Enum.KeyCode.E, "the claw prompt is on E")
	service.PromptShown:Fire(prompt, roblox.Enum.ProximityPromptInputType.Keyboard)
	press("E")
	check(not page2(), "E turned the page while a prompt was offering it")
	press("Q")
	check(page2(), "Q still turns while an E prompt shows")
	press("Q")
	service.PromptHidden:Fire(prompt)
	press("E")
	check(page2(), "E turns again once the prompt is gone")
	press("Q")
	game.click("Side_items")
	Mock.step(0.5)
	press("E")
	game.buttonNamed("^ X$").Activated:Fire()
	Mock.step(0.5)
	check(not page2(), "E turned the page behind an open window")
end

-- What draws over the world shows through walls and the goal trail's arrow. Only these may: the prompts,
-- which hide their beacons themselves, the upgrade card, which is one of them and only opens within reach, the ring under the claw, which is there only during a claw game, and
-- the owner cards, which Nate wants in front of their Arcade's pillars and sign: they are put away wherever a wall stands between (tests/owner_boards). And the new player's tapping hand, far off behind every other billboard (tests/pointers).
do
	local fs = require("@lune/fs")
	local allowed = { ["Prompts.luau"] = true, ["ClawGame.luau"] = true, ["UpgradeCard.luau"] = true, ["OwnerBoards.luau"] = true, ["TapHand.luau"] = true }
	local function scan(folder: string)
		for _, name in fs.readDir(folder) do
			local path = folder .. "/" .. name
			if fs.isDir(path) then
				scan(path)
			elseif string.match(name, "%.luau$") then
				check(allowed[name] or not string.find(fs.readFile(path), "AlwaysOnTop"), `{path} draws over everything: walls and the goal arrow cannot cover it`)
			end
		end
	end
	scan(Arcade.root .. "/src")
	for _, d in find("ClawMachine"):GetDescendants() do
		check(not (d.Name == "GlassFront" or d.Name == "GlassSide") or d.Material ~= roblox.Enum.Material.Glass, "labels and particles show through the machine's panes")
	end
end

-- A card's motion, frame by frame: the long frame that builds it must not eat its entrance, its corners
-- must not fly at 60 fps, its size may not jump, and it lands without a twitch.
do
	local Body = Mock.run(client:FindFirstChild("PromptBody"))
	local Ui = Mock.require(client:FindFirstChild("Ui"))
	local white = roblox.Color3.new(1, 1, 1)
	local device = rawget(Mock.game:GetService("UserInputService"), "_props")
	local touch, keys = device.TouchEnabled, device.KeyboardEnabled
	for _, one in { { true, false, "drop", "swing" }, { false, true, "spin", "bob" }, { false, false, "spin", "bob" } } do
		device.TouchEnabled, device.KeyboardEnabled = one[1], one[2]
		local style = Body.motion()
		check(style.enter == one[3] and style.idle == one[4], "a phone's cards drop in and swing, a computer's and a console's spin and bob")
		local card = Ui.clear({ Size = roblox.UDim2.fromOffset(300, 140), Parent = gui })
		local body = Body.new(card, white)
		Body.step(body, 0.25, true)
		check(body.open < 0.1, `{style.enter}: a slow first frame does not skip the entrance`)
		local turn, grow, land = 0, 0, 0
		local size, angle = body.scale.Scale, card.Rotation
		for _ = 1, 120 do -- two seconds
			local landed = body.open >= 1
			Body.step(body, 1 / 60, true)
			local now, tilt = body.scale.Scale, card.Rotation
			turn = math.max(turn, math.abs(tilt - angle) * now)
			if now > 0.95 then
				grow = math.max(grow, math.abs(now - size))
			end
			if landed then
				land = math.max(land, math.abs(tilt - angle))
			end
			size, angle = now, tilt
		end
		check(turn < 6, `{style.enter}: it turns {turn} degrees in a frame`)
		check(grow < 0.06, `{style.enter}: its size jumps by {grow}`)
		check(land < 1.5, `{style.enter}: it turns {land} degrees in a frame after landing`)
		check(body.scale.Scale == 1, `{style.enter}: it rests at its full size`)
		card:Destroy()
	end
	device.TouchEnabled, device.KeyboardEnabled = touch, keys
end

-- between two things, one takes E for a frame and gives it back before Roblox noticed that the other's F rested:
-- no PromptShown comes, and the card must be there all the same (a weapon stand in the shop, Studio 2026-12-25)
do
	local service = Mock.game:GetService("ProximityPromptService")
	local keyboard = roblox.Enum.ProximityPromptInputType.Keyboard
	local play = find("ClawMachine"):FindFirstChild("PromptPoint", true):FindFirstChild("Claw")
	local odds = play.Parent:FindFirstChild("ClawOdds")
	local Prompts = Mock.require(client:FindFirstChild("Prompts"))
	local other = nil
	for _, one in Mock.workspace:GetDescendants() do
		if one.ClassName == "ProximityPrompt" and one.Name == "Keepers" and Prompts.mine(one) then -- a card of one row never gives way
			other = one
		end
	end
	rootPart.CFrame = CF.new(play.Parent.Position + V.new(0, 0, 3))
	Mock.step(1)
	check(other and other.KeyboardKeyCode == play.KeyboardKeyCode, "the two want the same key")
	service.PromptShown:Fire(other, keyboard)
	service.PromptShown:Fire(odds, keyboard)
	Mock.step(1 / 60, 1 / 60)
	check(not odds.Enabled, "a card that lost its E rests its F")
	service.PromptHidden:Fire(other)
	Mock.step(0.8)
	local up = false
	for _, view in gui:GetChildren() do
		up = up or (view.Name == "Prompt" and view.Adornee == play.Parent and view.Card.Visible)
	end
	check(odds.Enabled and up, "and is up again when the key is free")
	service.PromptHidden:Fire(odds)
	Mock.step(1)
end

Arcade.done("prompt")
