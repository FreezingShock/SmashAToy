-- lune run tests/players        (from the game folder)
-- The player list, the card, the plates over heads, and what the server says about each player.
local Arcade = require("./arcade")
local check = Arcade.check
local Mock = require("./mock")
local roblox = require("@lune/roblox")
local Enum, Vector2, CF = roblox.Enum :: any, roblox.Vector2, roblox.CFrame
local function client(name: string): any
	return Mock.require(Arcade.client:FindFirstChild(name))
end
local function shared(name: string): any
	return Mock.require(Arcade.shared:FindFirstChild(name))
end
local function find(root: any, name: string): any
	return root:FindFirstChild(name, true)
end
local function said(root: any, text: string): boolean
	for _, d in root:GetDescendants() do
		if d.ClassName == "TextLabel" and d.Text == text then
			return true
		end
	end
	return false
end

-- where it goes: clear of everything else, on every screen -------------------------------
local HudLayout = shared("HudLayout")
for _, view in {
	{ 1280, 720, false }, { 1920, 1080, false }, { 2560, 1080, false }, { 1440, 900, false }, { 800, 600, false }, { 549, 700, false }, { 700, 700, false },
	{ 1024, 768, true }, { 1366, 1024, true }, { 2732, 2048, true }, { 844, 390, true }, { 667, 375, true }, { 932, 430, true }, { 568, 320, true },
} do
	local at = `{view[1]}x{view[2]}`
	local l = HudLayout.get(view[1], view[2], view[3])
	local p, w, h = l.players, l.screen.w, l.screen.h
	local column = l.cores.top + l.cores.height
	local tall = p.pad * 2 + p.head + p.most * (p.row + p.gap)
	local top = h - p.bottom - tall
	check(p.bottom >= l.sprint.bottom + l.sprint.height, `{at}: the list over the sprint bar`)
	local left = w - p.right - p.width
	if p.chip then
		check(top >= 4, `{at}: a full list leaves the screen`)
		local from = w - p.chip.right - p.chip.width
		check(from + p.chip.width <= w - l.sprint.right - l.sprint.width, `{at}: the button over the sprint bar`)
		check(from >= (w + l.hint.width) / 2 or p.chip.bottom >= l.hint.bottom + l.hint.height, `{at}: the button over the guide card`)
		check(p.chip.bottom >= l.bar.bottom + l.bar.height, `{at}: the button over the hotbar`)
		check(h - p.chip.bottom - p.chip.height >= column, `{at}: the button over the counts`)
	else
		check(top >= column, `{at}: a full list over the counts ({top})`)
		check(left >= w - l.boost.right or top >= l.boost.top + l.boost.per * (l.boost.height + l.boost.gap), `{at}: a full list over the boost cards`)
		check(left >= (w + l.hint.width) / 2 or p.bottom >= l.hint.bottom + l.hint.height, `{at}: the list over the guide card`)
		check(left >= (w + l.toy.width) / 2 or top >= l.toy.top + l.toy.height + l.toy.meter + l.toy.tag, `{at}: the list over the health bar`)
	end
end

-- the game belongs to a group; user 7 owns it
rawget(Mock.game, "_props").CreatorType, rawget(Mock.game, "_props").CreatorId = Enum.CreatorType.Group, 99
local calls, hidden = {}, {}
Mock.service("StarterGui", {
	SetCoreGuiEnabled = function(_, part, on)
		hidden[part.Name] = not on
	end,
	SetCore = function(_, name, value)
		table.insert(calls, { name, value })
	end,
	GetCore = function(_, name)
		if name == "GetBlockedUserIds" then
			return {}
		end
		calls[name] = calls[name] or { Event = Mock.signal() }
		return calls[name]
	end,
})
local asked = 0
Mock.service("GroupService", {
	GetGroupInfoAsync = function(_, group)
		asked += 1
		assert(asked > 1, "Roblox does not answer the first time")
		return { Id = group, Owner = if group == 99 then { Id = 7, Name = "boss" } else nil }
	end,
})

local game = Arcade.start()
game.enter()
local function join(id: number, name: string): any
	local player = Mock.Instance.new("Player")
	rawget(player, "_props").UserId = id
	player.Name, player.DisplayName = string.lower(name), name
	Mock.Instance.new("PlayerGui", player)
	Mock.Instance.new("Backpack", player)
	local character = Mock.Instance.new("Model", Mock.workspace)
	for _, part in { "HumanoidRootPart", "Head" } do
		Mock.Instance.new("Part", character).Name = part
	end
	Mock.Instance.new("Humanoid", character)
	player.Character = character
	player.Parent = game.players
	game.players.PlayerAdded:Fire(player)
	Mock.step(1.5)
	return player
end
local boss, other = join(7, "Boss"), join(8, "Admin")
Mock.step(3)

-- what the server says --------------------------------------------------------------------
check(boss:GetAttribute("GameOwner") == true, "the group's owner has no OWNER tag")
check(asked >= 2 and asked <= 4, `asked for the group {asked} times`)
check(not other:GetAttribute("GameOwner") and not game.player:GetAttribute("GameOwner"), "someone else has the OWNER tag")
check(boss:GetAttribute("Room") ~= other:GetAttribute("Room") and boss:GetAttribute("Room") >= 1, "two players share a room number")
check(type(boss:GetAttribute("Coins")) == "number" and boss:GetAttribute("Tier") == 1 and boss:GetAttribute("Rebirth") == 0, "the numbers of the card are missing")
local Layout = shared("MapLayout")
local function stand(player: any, room: number?)
	local spot = room and Layout.rooms[room]
	player.Character.HumanoidRootPart.CFrame = if spot then CF.new(spot.x, 4, spot.z) else CF.new(0, 4, 0)
	Mock.step(1)
end
for room = 1, #Layout.rooms do
	stand(other, room)
	check(other:GetAttribute("At") == room, `standing in Arcade {room} says {other:GetAttribute("At")}`)
end
stand(other)
check(other:GetAttribute("At") == 0, "the hall counts as an Arcade")

-- the tag itself -----------------------------------------------------------------------------
local PlayerTag = shared("PlayerTag")
other.DisplayName = "<b>A&B"
check(string.find(PlayerTag.rich(PlayerTag.of(other)), "&lt;b&gt;A&amp;B", 1, true), "a name can write rich text")
other.DisplayName = "Admin"
check(#PlayerTag.specs(PlayerTag.of(other)) == 0, "a new player has labels")
check(PlayerTag.specs(PlayerTag.of(boss))[1].tag == "owner", "OWNER is not first")
check((PlayerTag.place(0)) == "Arcade Hall" and (PlayerTag.place(2)) == "Sky Arcade", "places are misnamed")

-- the list -------------------------------------------------------------------------------------
local Leaderboard, Hud = client("Leaderboard"), client("Hud")
local root = game.gui.FactoryHud.Root
local board = find(root, "Leaderboard")
local Sessions = Mock.require(Arcade.server:FindFirstChild("Sessions"))
check(board.Visible == false, "a new player already has the player list")
Sessions.all[game.player].data.grabs = 3 -- the third claw play brings it (shared/Stages)
Sessions.all[game.player].dirty = true
Mock.step(1)
local function row(player: any): any
	return find(board, "Player_" .. player.Name)
end
check(board and board.Visible ~= false and row(boss) and row(other) and row(game.player), "someone is missing from the list")
check(find(board, "Count").Text == "3", "wrong number of players: " .. find(board, "Count").Text)
check(find(row(other), "Where").Text == "Arcade Hall", "where they are: " .. find(row(other), "Where").Text)
check(row(other).LayoutOrder == 1, "the same rebirths are not sorted by name")
-- the server writes these twice a second, so a change starts in the save
local function set(player: any, key: string, value: number)
	Sessions.all[player].data[key] = value
	Mock.step(0.6)
end
local button = row(boss)
set(boss, "rebirths", 12)
check(button == row(boss) and button.Parent, "a change replaces the row, and a press on it is lost")
check(button.LayoutOrder == 1 and said(button, "12") and said(button, "OWNER"), "the most rebirths are not first, or the labels are missing")
stand(boss, 2)
check(find(button, "Where").Text == "Sky Arcade", "the row does not follow the player")

-- folding it
local tall = board.Size.Y.Offset
Leaderboard.toggle()
check(board.Size.Y.Offset < tall and not find(board, "List").Visible, "it does not fold away")
Leaderboard.toggle()
check(board.Size.Y.Offset == tall and find(board, "List").Visible, "it does not come back")

-- the short card
local PlayerCard = client("PlayerCard")
local tip = PlayerCard.tip(boss)
check(tip.title == "Boss" and tip.rows[1].value == "Sky Arcade" and #tip.tags == 2, "the hover card is wrong")

-- the card ------------------------------------------------------------------------------------
local friend = false
rawget(game.player, "_props").IsFriendsWithAsync = function()
	return friend
end
local function card(): any
	return find(root, "PlayerCard")
end
local function press(name: string)
	local at = find(card(), name)
	check(at, "no button called " .. name)
	at.Activated:Fire()
	Mock.step(0.3)
end
button.Activated:Fire()
Mock.step(0.6)
check(card() and find(card(), "PlayerName").Text == "Boss" and said(card(), "OWNER"), "a press does not open the card")
check(find(card(), "Message"), "the chat did not bring MESSAGE")
press("Friend")
press("Block")
check(calls[1][1] == "PromptSendFriendRequest" and calls[1][2] == boss and calls[2][1] == "PromptBlockPlayer", "not Roblox's own prompts")
press("Report")
check(#calls == 2 and string.find(find(card(), "Note").Text, "@boss", 1, true), "REPORT does not say how")
calls.PlayerBlockedEvent.Event:Fire(boss)
check(said(find(card(), "Block"), "UNBLOCK"), "a blocked player can only be blocked again")
calls.PlayerFriendedEvent.Event:Fire(boss)
check(said(find(card(), "Friend"), "FRIENDS"), "a new friend can be asked again")
calls.PlayerUnblockedEvent.Event:Fire(boss)
-- the numbers move on their own, without new buttons
local visit = find(card(), "Visit")
set(boss, "coins", 1234)
check(said(card(), "1,234") and find(card(), "Visit") == visit, "the card does not follow the player")

-- VISIT lands inside their door
press("Visit")
Mock.step(6)
check(not card(), "the card stays open")
Mock.step(1)
check(game.player:GetAttribute("At") == boss:GetAttribute("Room"), `VISIT went to {game.player:GetAttribute("At")}`)
game.toServer.OnServerEvent:Fire(game.player, "visit", 12345)
game.toServer.OnServerEvent:Fire(game.player, "visit", "boss")

-- with a chat, and your own
local messaged = nil
PlayerCard.onMessage = function(player)
	messaged = player
end
PlayerCard.open(8)
Mock.step(0.5)
press("Message")
check(messaged == other and not card(), "MESSAGE does not reach the chat")
PlayerCard.open(Arcade.USER)
Mock.step(0.5)
check(find(card(), "Home") and not find(card(), "Block") and not find(card(), "Friend"), "you can block yourself")
press("Close")
Mock.step(0.5)
PlayerCard.open(12345)
check(not card(), "a card for someone who is not here")

-- the real chat: MESSAGE shuts the card and starts a private message there, and a name in it opens the card
PlayerCard.onMessage = client("Chat").whisper
local focused = false
rawget(find(root, "TextBox"), "_props").CaptureFocus = function()
	focused = true
end
PlayerCard.open(8)
Mock.step(0.5)
press("Message")
Mock.step(0.3)
local box = find(root, "TextBox")
check(focused and not card() and box.Text == "/w @admin ", `the chat box says "{box.Text}"`)
box.Text = ""
Mock.game:GetService("TextChatService").MessageReceived:Fire({ MessageId = "one", Text = "hello", TextSource = { UserId = 8 }, Status = Enum.TextChatMessageStatus.Success })
Mock.step(0.3)
local said_by = find(find(root, "Chat"), "PlayerName")
check(said_by and string.find(said_by.Parent.Words.Text, "Admin"), "the message has no name")
said_by.Activated:Fire()
Mock.step(0.5)
check(card() and find(card(), "PlayerName").Text == "Admin", "a name in the chat does not open the card")
press("Close")
Mock.step(0.5)

-- their avatar on the card, in its pose -------------------------------------------------------------
local Cast = shared("Cast")
local V3 = roblox.Vector3
-- the joints Roblox gives an R15 body, newer ones being AnimationConstraints, and a hat welded on
local function r15(kind: string): any
	local model = Mock.Instance.new("Model")
	local made = {}
	local function part(name: string, size: any, parent: any?): any
		local p = Mock.Instance.new("Part")
		p.Name, p.Size, p.Transparency, p.CFrame, p.Parent = name, size, 0, CF.new(), parent or model
		made[name] = p
		return p
	end
	part("HumanoidRootPart", V3.new(2, 2, 1)).Transparency = 1
	local function limb(joint: string, from: string, name: string, size: any, c0: any, c1: any)
		local j = Mock.Instance.new(kind)
		j.Name, j.Part0, j.Part1, j.C0, j.C1, j.Parent = joint, made[from], part(name, size), CF.new(c0), CF.new(c1), made[name]
	end
	limb("Root", "HumanoidRootPart", "LowerTorso", V3.new(2, 0.4, 1), V3.new(0, -1, 0), V3.new(0, 0, 0))
	limb("Waist", "LowerTorso", "UpperTorso", V3.new(2, 1.6, 1), V3.new(0, 0.2, 0), V3.new(0, -0.8, 0))
	limb("Neck", "UpperTorso", "Head", V3.new(1.2, 1.2, 1.2), V3.new(0, 0.8, 0), V3.new(0, -0.6, 0))
	for _, side in { { "Right", 1 }, { "Left", -1 } } do
		local s, x = side[1], side[2]
		limb(s .. "Shoulder", "UpperTorso", s .. "UpperArm", V3.new(1, 1.2, 1), V3.new(x, 0.55, 0), V3.new(-0.5 * x, 0.4, 0))
		limb(s .. "Elbow", s .. "UpperArm", s .. "LowerArm", V3.new(1, 1, 1), V3.new(0, -0.35, 0), V3.new(0, 0.25, 0))
		limb(s .. "Wrist", s .. "LowerArm", s .. "Hand", V3.new(1, 0.3, 1), V3.new(0, -0.5, 0), V3.new(0, 0.12, 0))
		limb(s .. "Hip", "LowerTorso", s .. "UpperLeg", V3.new(1, 1.2, 1), V3.new(0.5 * x, -0.2, 0), V3.new(0, 0.4, 0))
		limb(s .. "Knee", s .. "UpperLeg", s .. "LowerLeg", V3.new(1, 1.2, 1), V3.new(0, -0.4, 0), V3.new(0, 0.25, 0))
	end
	local hat = Mock.Instance.new("Accessory", model)
	part("Handle", V3.new(1, 0.6, 1), hat)
	local weld = Mock.Instance.new("Weld", made.Handle)
	weld.Name, weld.Part0, weld.Part1, weld.C0, weld.C1 = "AccessoryWeld", made.Handle, made.Head, CF.new(0, -0.3, 0), CF.new(0, 0.6, 0)
	Mock.Instance.new("Humanoid", model)
	return model
end
local asked, body3d = 0, nil
rawget(game.players, "_props").CreateHumanoidModelFromUserIdAsync = function(_, id)
	asked += 1
	return assert(body3d, "Roblox is down")
end
local function avatar(): (any, any)
	PlayerCard.open(8)
	Mock.step(0.6)
	local view = find(card(), "Avatar")
	-- the VIEW AVATAR button has the same name
	for _, d in card():GetDescendants() do
		if d.ClassName == "ViewportFrame" and d.Name == "Avatar" then
			view = d
		end
	end
	return view, view:FindFirstChildOfClass("WorldModel")
end
local function shut()
	press("Close")
	Mock.step(0.5)
end
-- whether a point of one part is inside another
local function through(a: any, b: any): boolean
	for x = -0.5, 0.5, 0.25 do
		for y = -0.5, 0.5, 0.125 do
			for z = -0.5, 0.5, 0.25 do
				local at = b.CFrame:PointToObjectSpace(a.CFrame * V3.new(a.Size.X * x, a.Size.Y * y, a.Size.Z * z))
				if math.abs(at.X) < b.Size.X / 2 and math.abs(at.Y) < b.Size.Y / 2 and math.abs(at.Z) < b.Size.Z / 2 then
					return true
				end
			end
		end
	end
	return false
end
for _, kind in { "Motor6D", "AnimationConstraint" } do
	body3d = r15(kind)
	local view, world = avatar()
	check(world and asked > 0, kind .. ": no avatar on the card")
	local b = body3d
	check(b.RightHand.Position.Y > b.Head.Position.Y and b.RightHand.Position.X > 1.4, `{kind}: the hand does not wave ({b.RightHand.Position})`)
	check(math.abs(b.LeftHand.Position.Y - b.LowerTorso.Position.Y) < 0.9 and b.LeftHand.Position.X < -0.7 and b.LeftHand.Position.X > -2,
		`{kind}: the other hand is not on the hip ({b.LeftHand.Position})`)
	for _, name in { "RightUpperArm", "RightLowerArm", "RightHand" } do
		check(not through(b[name], b.Head), `{kind}: {name} goes through the head`)
	end
	check((b.Accessory.Handle.Position - b.Head.Position).Magnitude < 1.1, kind .. ": the hat is left behind")
	check(not find(card(), "Flat").Visible, kind .. ": the flat picture is still in front")
	local camera = view.CurrentCamera
	for _, d in b:GetDescendants() do
		if d.ClassName == "Part" then
			check(d.Anchored, kind .. ": a part can fall")
			local at = camera.CFrame:PointToObjectSpace(d.Position)
			local tall = math.tan(math.rad(camera.FieldOfView / 2)) * -at.Z
			check(at.Z < 0 and math.abs(at.Y) < tall and math.abs(at.X) < tall * 180 / 222, `{kind}: {d.Name} is outside the picture`)
		end
	end
	check(b.Head.CFrame.LookVector:Dot((camera.CFrame.Position - b.Head.Position).Unit) > 0.85, kind .. ": looks away from the camera")
	shut()
end
-- the classic body, with the shoulders where Roblox has them
local function r6(): any
	local model = Mock.Instance.new("Model")
	local made: { [string]: any } = {}
	for name, size in { HumanoidRootPart = V3.new(2, 2, 1), Torso = V3.new(2, 2, 1), Head = V3.new(1.2, 1.2, 1.2), ["Right Arm"] = V3.new(1, 2, 1),
		["Left Arm"] = V3.new(1, 2, 1), ["Right Leg"] = V3.new(1, 2, 1), ["Left Leg"] = V3.new(1, 2, 1) } do
		local p = Mock.Instance.new("Part")
		p.Name, p.Size, p.Transparency, p.CFrame, p.Parent = name, size, if name == "HumanoidRootPart" then 1 else 0, CF.new(), model
		made[name] = p
	end
	local function joint(name: string, from: string, to: string, c0: any, c1: any)
		local j = Mock.Instance.new("Motor6D")
		j.Name, j.Part0, j.Part1, j.C0, j.C1, j.Parent = name, made[from], made[to], c0, c1, made[from]
	end
	joint("RootJoint", "HumanoidRootPart", "Torso", CF.new(), CF.new())
	joint("Neck", "Torso", "Head", CF.new(0, 1, 0), CF.new(0, -0.6, 0))
	for side, x in { Right = 1, Left = -1 } do
		local out = CF.Angles(0, x * math.pi / 2, 0)
		joint(side .. " Shoulder", "Torso", side .. " Arm", CF.new(x, 0.5, 0) * out, CF.new(-0.5 * x, 0.5, 0) * out)
		joint(side .. " Hip", "Torso", side .. " Leg", CF.new(x, -1, 0) * out, CF.new(0.5 * x, 1, 0) * out)
	end
	Mock.Instance.new("Humanoid", model)
	return model
end
body3d = r6()
avatar()
do
	local arm, rest, torso = body3d["Right Arm"], body3d["Left Arm"], body3d.Torso
	local hand = arm.CFrame * V3.new(0, -1, 0)
	check(hand.Y > body3d.Head.Position.Y and hand.X > 1.4, `R6: the arm does not wave ({hand})`)
	check(not through(arm, body3d.Head), "R6: the raised arm goes through the head")
	check(arm.Position.X > 1 and math.abs(arm.Position.Z) < 0.8, "R6: the raised arm is behind the shoulder")
	check((rest.CFrame * V3.new(0, -1, 0)).X > -1.8 and rest.Position.Y < torso.Position.Y + 0.2, "R6: the other arm sticks out")
end
shut()
-- the heads in the list: each framed by its own size, with what is worn on it
do
	local Stage = client("AvatarStage")
	local function headFor(id: number, size: any?, hat: any?, up: number?): (any, any, any)
		body3d = r15("Motor6D")
		if size then
			body3d.Head.Size = size
		end
		if hat then
			body3d.Accessory.Handle.Size = hat
			body3d.Accessory.Handle.AccessoryWeld.C0 = CF.new(0, -(up or 0), 0)
		else
			body3d.Accessory:Destroy()
		end
		local someone = Mock.Instance.new("Player")
		rawget(someone, "_props").UserId = id
		someone.Name, someone.DisplayName = "someone", "Someone"
		someone.Parent = game.players
		local box, there = Mock.Instance.new("Frame", root), false
		Stage.head(box, someone, function()
			there = true
		end)
		Mock.step(0.5)
		check(there, `head {id} never came`)
		local before = asked
		Stage.head(Mock.Instance.new("Frame", root), someone, function() end)
		Mock.step(0.3)
		check(asked == before, "a list built again asks Roblox again")
		someone.Parent = nil
		game.players.PlayerRemoving:Fire(someone)
		local view = find(box, "HeadView")
		return view, view:FindFirstChild("Head", true), view:FindFirstChild("Handle", true)
	end
	local function extent(view: any, part: any): (number, number, number)
		local top, bottom, side = -math.huge, math.huge, 0
		for x = -0.5, 0.5 do
			for y = -0.5, 0.5 do
				for z = -0.5, 0.5 do
					local at = view.CurrentCamera.CFrame:PointToObjectSpace(part.CFrame * V3.new(part.Size.X * x, part.Size.Y * y, part.Size.Z * z))
					local tall = math.tan(math.rad(view.CurrentCamera.FieldOfView / 2)) * -at.Z
					top, bottom, side = math.max(top, at.Y / tall), math.min(bottom, at.Y / tall), math.max(side, math.abs(at.X / tall))
				end
			end
		end
		return top, bottom, side
	end
	local V = V3.new
	for i, one in {
		{ "bald" }, { "small head", V(0.6, 0.6, 0.6) }, { "big head", V(2.4, 2.4, 2.4) }, { "cap", V(1.2, 1.2, 1.2), V(1.3, 0.6, 1.4), 0.2 },
		{ "tall hat", V(1.2, 1.2, 1.2), V(1.6, 1, 1.6), 0.3 }, { "wide brim", V(1.2, 1.2, 1.2), V(2.2, 0.5, 2.2), 0.1 },
	} :: { any } do
		local view, head, hat = headFor(900 + i, one[2], one[3], one[4])
		check(not view:FindFirstChild("UpperTorso", true), one[1] .. ": the body is still there")
		check((hat ~= nil) == (one[3] ~= nil), one[1] .. ": the hat is lost")
		local top, bottom, side = extent(view, head)
		if hat then
			local a, b, c = extent(view, hat)
			top, bottom, side = math.max(top, a), math.min(bottom, b), math.max(side, c)
		end
		check(top < 1.06 and bottom > -1.06 and side < 1.06, `{one[1]}: cut off ({top}, {bottom}, {side})`)
		check(math.max((top - bottom) / 2, side) > 0.85, `{one[1]}: small in its frame ({top}, {bottom}, {side})`)
	end
	-- an older hat whose mesh is taller than its part: room for a crown, and the face still over half the frame
	do
		local build = r15
		r15 = function(kind: string)
			local model = build(kind)
			Mock.Instance.new("SpecialMesh", model.Accessory.Handle)
			return model
		end
		local view, head = headFor(940, V(1.2, 1.2, 1.2), V(1.3, 0.4, 1.3), 0.1)
		r15 = build
		local top, bottom = extent(view, head)
		check((1 - top) / (top - bottom) > 0.55, `a crown is cut off ({top}, {bottom})`)
		check(top - bottom > 1, `the head under a crown is small ({top}, {bottom})`)
	end
	-- horns far beyond the head do not shrink the face away
	local view, head = headFor(950, V(1.2, 1.2, 1.2), V(8, 8, 1), 3)
	local top, bottom = extent(view, head)
	check(top - bottom > 0.8, `the face is lost behind its horns ({top - bottom})`)
	-- without a head the flat picture stays
	body3d = nil
	local box, there = Mock.Instance.new("Frame", root), false
	local nobody = Mock.Instance.new("Player")
	rawget(nobody, "_props").UserId = 990
	Stage.head(box, nobody, function()
		there = true
	end)
	Mock.step(0.5)
	check(not there and not find(box, "HeadView"), "an empty view covers the flat picture")
end
-- Roblox does not answer: a copy of the character in the game, which itself stays as it was
body3d = nil
local mine = Cast.build("nova", Mock.workspace, CF.new(0, 0, 0))
other.Character.Parent = nil
other.Character = mine
other.CharacterAdded:Fire(mine)
Mock.step(0.3)
local before = #mine:GetDescendants()
local _, world = avatar()
check(world and world:FindFirstChildOfClass("Model"):FindFirstChild("PlayerPlate", true) == nil, "the copy carries its name plate")
check(world:FindFirstChildOfClass("Model") ~= mine and mine.Parent == Mock.workspace, "no copy of the character stands in")
check(#mine:GetDescendants() == before and mine.Head:FindFirstChild("PlayerPlate"), "making the copy took something off the character")
shut()
-- nobody at all: the flat picture stays
other.Character = nil
PlayerCard.open(8)
Mock.step(0.6)
check(find(card(), "Flat").Visible ~= false, "an empty frame with no avatar")
shut()
other.Character = mine

-- PREMIUM: Roblox Plus, and the older Premium -----------------------------------------------------
check(not other:GetAttribute("Premium"), "everyone is a member")
rawget(other, "_props").HasRobloxSubscription = true
Mock.step(1)
check(other:GetAttribute("Premium") == true and said(row(other), "PREMIUM"), "a Roblox Plus member has no label on the list")
check(Sessions.all[other].premium == true, "a Roblox Plus member waits as long as anyone for a claw ticket")
check(said(other.Character.Head.PlayerPlate, "PREMIUM"), "nor over their head")
PlayerCard.open(8)
Mock.step(0.5)
check(said(card(), "PREMIUM"), "nor on their card")
shut()
rawget(other, "_props").HasRobloxSubscription = false
rawget(other, "_props").MembershipType = Enum.MembershipType.Premium
Mock.step(1)
check(other:GetAttribute("Premium") == true, "an older Premium member has no label")
check(Sessions.all[other].premium == true, "an older Premium member lost the faster tickets")
rawget(other, "_props").MembershipType = Enum.MembershipType.None
Mock.step(1)
check(not said(row(other), "PREMIUM"), "the label stays after the membership ends")
check(Sessions.all[other].premium == false, "the faster tickets stay after the membership ends")

-- the plates over their heads --------------------------------------------------------------------
Mock.step(0.5)
local head = boss.Character.Head
local plate = head:FindFirstChild("PlayerPlate")
check(plate and said(plate, "Boss") and said(plate, "OWNER") and said(plate, "12"), "the plate is missing something")
check(boss.Character.Humanoid.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None, "Roblox's own name shows too")
check(not rawget(plate, "_props").AlwaysOnTop, "the plate shows through walls")
set(boss, "rebirths", 13)
check(said(plate, "13") and not said(plate, "12"), "the plate keeps the old rebirths")
-- Roblox's chat bubbles hang from a spot over each plate's own top edge, as the camera sees it; its own chat button is off
local bubbles = Mock.game:GetService("TextChatService"):FindFirstChild("BubbleChatConfiguration")
check(bubbles.VerticalStudsOffset == 0 and bubbles.BackgroundTransparency > 0 and bubbles.BackgroundTransparency < 0.4, "the bubbles are solid, or too faint")
local camera = Mock.workspace.CurrentCamera
local was = camera.CFrame
local function over(from: any): (number, number, number)
	camera.CFrame = CF.lookAt(head.Position + from, head.Position)
	client("NameTags").update()
	client("PlayerPlates").update(false)
	check(plate.Enabled, "no plate to stand over")
	local view = camera.CFrame
	local middle = view:PointToObjectSpace(head.Position + plate.StudsOffsetWorldSpace)
	local spot = view:PointToObjectSpace(head:FindFirstChild(bubbles.AdorneeName).WorldPosition)
	-- three lines and the crown, in the lower part of a drawing 116 high
	local size = plate.Size.Y.Scale
	return spot.X, spot.Y - (middle.Y - size / 2 + size * 126 / 116), spot.Z - middle.Z
end
for name, from in { near = V3.new(0, 1, 8), far = V3.new(30, 8, 60), above = V3.new(0, 25, 12), below = V3.new(3, -4, 14) } do
	local aside, clear, deeper = over(from)
	check(math.abs(aside) < 0.01 and math.abs(deeper) < 0.01, `{name}: the bubbles are not centered over the head`)
	check(clear > 0 and clear < 0.5, `{name}: the bubbles start {clear} studs over the labels`)
end
camera.CFrame = was
check(hidden.Chat and hidden.PlayerList and hidden.Backpack, "something of Roblox's is still on screen")
head.LocalTransparencyModifier = 1
Mock.step(0.1)
check(plate.Enabled == false, "the name hangs in the air during a teleport")
head.LocalTransparencyModifier = 0
Mock.step(0.1)
check(plate.Enabled, "the name does not come back")
-- the body is unloaded, and loads again
local body = boss.Character
head.Parent = nil
Mock.step(0.1)
head.Parent = body
body.ChildAdded:Fire(head)
Mock.step(0.1)
check(head:FindFirstChild("PlayerPlate"), "a body that comes back has no name")

-- leaving
boss.Parent = nil
game.players.PlayerRemoving:Fire(boss)
Mock.step(0.5)
check(not find(board, "Player_boss") and find(board, "Count").Text == "2", "someone who left stays on the list")

-- a phone: one button, and the list over it ---------------------------------------------------------
rawget(Mock.game:GetService("UserInputService"), "_props").TouchEnabled = true
Mock.workspace.CurrentCamera.ViewportSize = Vector2.new(844, 390)
Hud.resize()
Mock.step(0.5)
board = find(root, "Leaderboard")
local chip = find(root, "PlayersButton")
check(chip and board.Visible == false and find(chip, "Count").Text == "2", "a phone does not start with just the button")
chip.Activated:Fire()
Mock.step(0.5)
check(board.Visible and find(board, "Player_admin"), "the button does not open the list")
find(board, "Player_admin").Activated:Fire()
Mock.step(0.6)
check(card() and card().Size.X.Offset < 844 and card().Size.Y.Offset < 390, "the card does not fit a phone")
check(board.Visible == false, "the list stays open behind the card")
check(find(board, "Face").Size.Y.Scale == 1, "the head shot is cropped, which cuts hats and tall heads")
-- Roblox refuses a whole batch of pictures when one of them has a type it does not know
for where, name in { [board] = "AvatarHeadShot", [find(card(), "Flat")] = "Avatar" } do
	check(string.match(find(where, "Face").Image, "^rbxthumb://type=(%a+)&") == name, `{where.Name}: the wrong kind of avatar picture`)
end

Arcade.done("player list")
