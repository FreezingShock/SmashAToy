-- The gear upgrades standing in an Arcade: they look like the menu's, are bought there one level or
-- all at once, and the menu and the Arcade always show the same level.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load
local Economy, Flush, GearInfo, Tiers = load("Economy"), load("Flush"), load("GearInfo"), load("Tiers")
local MorphLod = load("MorphLod")

local game = Arcade.start()
game.enter()
local plot, player, toServer, last = game.plot, game.player, game.toServer, game.last
local MorphShow = Mock.require(Arcade.client:FindFirstChild("MorphShow"))
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local data = session.data

local function stand(id: string, room: any?): any
	for _, d in ((room or plot):FindFirstChild("Gear")):GetDescendants() do
		if d:GetAttribute("Id") == id then
			return d
		end
	end
	error("no stand for " .. id)
end
local function look(id: string): { any }
	local out = {}
	for _, part in stand(id).Look:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Podium" then
			table.insert(out, part)
		end
	end
	return out
end
local function cubes(): number
	local n = 0
	for _, folder in Mock.workspace:GetChildren() do
		if folder.Name == "GearMorph" then
			for _, part in folder:GetChildren() do
				n += if part.Transparency < 1 then 1 else 0
			end
		end
	end
	return n
end
-- how many cubes it stands in from nearby: the ones its animation is made of
local function voxels(id: string, level: number): number
	return #MorphLod.of(GearInfo.parts(id, level), MorphShow.budget("stand")).voxels
end
local function standBy(id: string)
	local at = stand(id):GetAttribute("At")
	game.goTo((at * roblox.CFrame.new(0, 0, 6)).Position)
	Mock.step(1)
end
local function rich(coins: number)
	data.coins = coins
	session.dirty = true -- sends it to the client
	Mock.step(1)
end

local prompts = Mock.game:GetService("ProximityPromptService")
local function card(): any
	return game.gui:FindFirstChild("UpgradeCard", true)
end
local function part(name: string): any
	return card() and card():FindFirstChild(name, true)
end
local function words(): string
	local out = {}
	for _, d in card() and card():GetDescendants() or {} do
		if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end
-- the card at a stand: walked up to, then one of its two buttons
local function walkUp(id: string)
	standBy(id)
	prompts.PromptShown:Fire(stand(id).PromptPoint.GearBuy, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.6)
end
local function walkAway(id: string)
	prompts.PromptHidden:Fire(stand(id).PromptPoint.GearBuy)
	Mock.step(0.1)
end
local function press(id: string, name: string)
	walkUp(id)
	local button = part(name)
	if button then
		button.Activated:Fire()
	end
	Mock.step(0.1)
	walkAway(id)
end
Mock.require(Arcade.server:FindFirstChild("World")).furnishAll() -- a free room is bare
-- the dice and the five gear upgrades stand in every room, and are built where the player is
local size = 0
for _, id in { "dice", table.unpack(Economy.GearOrder) } do
	size += 1
	for i = 1, 6 do
		check(stand(id, Mock.workspace.Factories["Plot" .. i]).PromptPoint:FindFirstChild("GearBuy"), `{id} stands in room {i}`)
	end
	standBy(id)
	-- the pictures on the dice are too fine for cubes and lie on them as they are
	local level = stand(id):GetAttribute("Level")
	local parts = GearInfo.parts(id, level)
	local lod = MorphLod.of(parts, MorphShow.budget("stand"))
	check(#look(id) == #lod.voxels + #MorphLod.drawn(parts, lod), `{id} stands in the detailed cubes`)
	local top = stand(id):GetAttribute("At")
	for _, part in look(id) do
		local off = top:PointToObjectSpace(part.Position)
		check(off.Y > 0 and off.Y < 6 and math.abs(off.X) < 3.2 and math.abs(off.Z) < 3.2, `{id} stands on its table`)
	end
	-- it faces the player, who then walks round to the side
	game.goTo((top * roblox.CFrame.new(6, 0, 3)).Position)
	Mock.step(2)
	local front = look(id)[1].CFrame
	game.goTo((top * roblox.CFrame.new(-6, 0, 3)).Position)
	Mock.step(2)
	local turned = (front:Inverse() * look(id)[1].CFrame)
	local _, angle = turned:ToAxisAngle()
	angle = math.min(angle, 2 * math.pi - angle)
	check(math.abs(math.deg(angle) - 2 * math.deg(math.atan2(6, 3))) < 4, `{id} turns to the player ({math.deg(angle)})`)
	check(#Flush.find(stand(id).Look:GetDescendants()) == 0, `{id} does not flicker`)
end
check(size == 6, "the dice and five gear upgrades")

-- Roblox leaves out what lies wholly outside a billboard, so on every screen the whole card is inside its own (seen
-- live at 1080p: no keys and no step count)
do
	local lens, id = Mock.workspace.CurrentCamera, Economy.GearOrder[1]
	local was, view = lens.CFrame, lens.ViewportSize
	for _, wide in { view, roblox.Vector2.new(1920, 1080), roblox.Vector2.new(3840, 2160), roblox.Vector2.new(1024, 768), view } do
		lens.ViewportSize = wide
		Mock.step(1)
		walkUp(id)
		Mock.step(0.5)
		local at = stand(id).PromptPoint.Position
		for _, degrees in { 0, 40, -40 } do
			for _ = 1, 20 do
				lens.CFrame = roblox.CFrame.lookAt(at + roblox.Vector3.new(0, 4, 12), at) * roblox.CFrame.Angles(0, -math.rad(degrees), 0)
				Mock.step(0.05)
			end
			local root = card()
			local gui, face, zoom = root.Parent, root:FindFirstChild("Card"), root:FindFirstChildOfClass("UIScale").Scale
			for _, axis in { "X", "Y" } do
				local reach = (math.abs(face.Position[axis].Offset) + root.Size[axis].Offset / 2 + 40) * zoom
				check(reach <= gui.Size[axis].Offset / 2, `{wide.X} wide, turned {degrees}: the card reaches {reach}, its billboard {gui.Size[axis].Offset / 2}`)
			end
			check(face:FindFirstChild("BuyKey", true) and face:FindFirstChild("Steps", true).Text ~= "", "with its key and its count")
		end
		local guide = game.gui:FindFirstChild("Next", true)
		check(guide and not guide.Visible, "the guide card makes room")
		walkAway(id)
		Mock.step(0.5)
		check(guide.Visible or not Mock.require(Arcade.client:FindFirstChild("Settings")).on("guide"), "and comes back after")
	end
	lens.CFrame = was
end

-- a stand at either edge of the screen: its card stays off the menu buttons and the tickets (seen in Studio)
do
	local lens, id = Mock.workspace.CurrentCamera, Economy.GearOrder[1]
	local was = lens.CFrame
	walkUp(id)
	local at = stand(id).PromptPoint.Position
	for _, degrees in { 0, 25, 50, -15, -30, -45 } do
		local eye = roblox.CFrame.lookAt(at + roblox.Vector3.new(0, 4, 12), at) * roblox.CFrame.Angles(0, -math.rad(degrees), 0)
		for _ = 1, 20 do
			lens.CFrame = eye
			Mock.step(0.05)
		end
		-- it hangs in the world, so where it is on the screen is worked out as Roblox would
		local root = card()
		local gui, face = root.Parent, root:FindFirstChild("Card")
		check(gui.ClassName == "BillboardGui" and gui.Adornee == stand(id).PromptPoint, "it faces the camera at its thing, as every prompt does")
		local hung = lens:WorldToViewportPoint(gui.Adornee.Position + gui.StudsOffsetWorldSpace + eye.RightVector * gui.StudsOffset.X)
		local size = root.Size
		local x, y = hung.X + face.Position.X.Offset, hung.Y + face.Position.Y.Offset
		local edge = x - size.X.Offset / 2 + 4 -- it sways
		check(edge > Mock.require(Arcade.client:FindFirstChild("Hud")).menuEdge(), `turned {degrees}: the card's left edge is at {edge}`)
		local across, down = Mock.require(Arcade.client:FindFirstChild("Hud")).purseEdge()
		local top = y - size.Y.Offset / 2
		check(edge + size.X.Offset - 8 <= 1280 - across or top >= down - 1, `turned {degrees}: the card's top is at {top}`)
		local wide, high = Mock.require(Arcade.client:FindFirstChild("Leaderboard")).reach()
		check(edge + size.X.Offset - 8 <= 1280 - wide or y + size.Y.Offset / 2 <= 720 - high + 1, `turned {degrees}: it stands over the player list`)
		-- its pointer is on the side its thing is on
		local tail = face:FindFirstChild("Tail")
		check((tail.Position.X.Scale == 0) == (gui.StudsOffset.X > 0) and tail.Position.Y.Scale == 0.5, `turned {degrees}: its pointer is on the side of the thing`)
	end
	-- walking off and straight back turns the same card round
	local same = card()
	prompts.PromptHidden:Fire(stand(id).PromptPoint.GearBuy)
	Mock.step(0.08)
	check(card() == same, "it takes a moment to leave")
	prompts.PromptShown:Fire(stand(id).PromptPoint.GearBuy, roblox.Enum.ProximityPromptInputType.Keyboard)
	Mock.step(0.6)
	check(card() == same, "walking back brings the same card back")
	local kept = {}
	for _, d in same:GetDescendants() do
		kept[d] = true
	end
	Mock.step(0.5)
	for _, d in card():GetDescendants() do
		check(kept[d], "nothing is built again while it waits")
	end
	lens.CFrame = was
	walkAway(id)
end

-- from afar it is in its few plain parts, and close by in cubes again
local core = stand("core"):GetAttribute("At")
game.goTo((core * roblox.CFrame.new(0, 0, 40)).Position)
Mock.step(1)
check(#look("core") == #GearInfo.parts("core", 0), "plain parts from afar")
for kind = 1, #Economy.Drift.cost do
	check(#GearInfo.parts("dice", GearInfo.diceLevel(kind, 7), true) <= 170, `seven dice of kind {kind} stay light from afar: ` .. #GearInfo.parts("dice", GearInfo.diceLevel(kind, 7), true))
end
standBy("core")
check(#look("core") == voxels("core", 0), "cubes close by")
-- and in finer ones when the device keeps up
local Settings = Mock.require(Arcade.client:FindFirstChild("Settings"))
local coarse, particles = #look("core"), Settings.get("particles")
Settings.set("particles", 1)
Mock.step(1)
check(#look("core") == voxels("core", 0) and #look("core") > coarse * 1.5, "finer cubes on a quick device")
Settings.set("particles", particles)

-- one level
local magnet = Economy.Upgrades.magnet.cost
local function level(id: string): number
	return data.upgrades[id]
end
rich(magnet[level("magnet") + 1] - 1)
walkUp("magnet")
check(string.find(words(), "NEED 1 MORE", 1, true), "short of coins, it says how many are left: " .. words())
rich(magnet[level("magnet") + 1] + 5)
check(not part("Saving"), "and stops saying it once they are there")
local before = level("magnet")
check(string.find(words(), "PARTS MAGNET", 1, true) and string.find(words(), `LV {before}`, 1, true) and string.find(words(), `LV {before + 1}`, 1, true), "walking up opens its card, now and next: " .. words())
check(string.find(words(), "PULL", 1, true) and string.find(words(), "UPGRADE", 1, true), "it says what you get")
check(string.find(words(), `{before}/{#magnet}`, 1, true) and not part("Every"), "and how many levels are done, with no link under it")
press("magnet", "Buy")
check(level("magnet") == before + 1 and data.coins == 5, "UPGRADE buys one level")
Mock.step(0.15) -- the numbers go out a few times a second
check(stand("magnet"):GetAttribute("Level") == before + 1 and last.state.upgrades.magnet.level == before + 1, "the Arcade and the menu's numbers both change")
check(cubes() > 0, "voxels show it")
Mock.step(4)
check(cubes() == 0, "and are gone after it")
press("magnet", "Buy")
check(level("magnet") == before + 1 and data.coins == 5, "too few coins buys nothing")
-- the deal that offers the rest covers the screen until it is turned down
local function noThanks()
	local no = game.gui:FindFirstChild("NoThanks", true)
	if no then
		no.Activated:Fire()
		Mock.step(0.3)
	end
end
noThanks()

-- the key does the same, but not the moment the card opens
rich(magnet[level("magnet") + 1])
standBy("magnet")
local tap = stand("magnet").PromptPoint.GearBuy
prompts.PromptShown:Fire(tap, roblox.Enum.ProximityPromptInputType.Keyboard)
Mock.step(0.1)
prompts.PromptTriggered:Fire(tap, player)
Mock.step(0.1)
check(level("magnet") == before + 1, "a tap the moment it opens buys nothing")
Mock.step(0.5)
prompts.PromptTriggered:Fire(tap, player)
Mock.step(0.1)
check(level("magnet") == before + 2, "one tap, one level")
Mock.lastInput = roblox.Enum.UserInputType.Gamepad1
rich(1e12)
check(part("BuyKey") and string.find(words(), "| X |", 1, true) and string.find(words(), "| Y", 1, true), "a controller sees its own buttons: " .. words())
Mock.lastInput = nil
walkAway("magnet")
Mock.step(4)

-- all that the coins reach, past a new tier
rich(1e12)
walkUp("magnet")
check(string.find(words(), `MAX +{#magnet - level("magnet")}`, 1, true), "MAX says how many it buys: " .. words())
press("magnet", "Max")
check(level("magnet") == #magnet, "MAX goes to the top")
walkUp("magnet")
check(string.find(words(), "Fully upgraded!", 1, true) and not part("Buy") and not part("Max"), "at the top the card stays, with nothing to buy")
walkAway("magnet")
Mock.step(8)
check(cubes() == 0 and #look("magnet") > 0, "the new one stands")
for _, one in look("magnet") do
	check(one.Transparency < 1, "every piece can be seen again")
end

-- presses in a row are each counted, whatever is being shown
local core = #Economy.Upgrades.core.cost
walkUp("core")
local start = level("core")
for _ = 1, 3 do
	prompts.PromptTriggered:Fire(stand("core").PromptPoint.GearBuy, player)
	Mock.step(0.15)
end
walkAway("core")
Mock.step(8)
check(level("core") == math.min(core, start + 3) and stand("core"):GetAttribute("Level") == level("core"), "quick presses all count")

-- bought in the menu: the Arcade follows when the window shuts, in one change
standBy("frenzy")
toServer:FireServer("buy", "frenzy")
Mock.step(6)
check(stand("frenzy"):GetAttribute("Level") == level("frenzy") and level("frenzy") >= 1, "the menu's button changes the Arcade")
local parts = #look("frenzy")
local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
Hud.open("upgrades", { tab = "gear" })
Mock.step(0.5)
toServer:FireServer("buy", { id = "frenzy", tier = true })
Mock.step(1)
-- an earlier buy came up short, and the deal that offers the rest is over the screen
noThanks()
check(cubes() == 0 and #look("frenzy") == parts, "nothing plays behind the window")
Hud.closePanel()
Mock.step(0.6)
check(cubes() > 0, "it plays when the window shuts")
Mock.step(6)
check(#look("frenzy") ~= parts, "and the new look stands")

-- one thing bought in the menu and at its stand in turn, and everything at the top
standBy("bag")
rich(1e12)
for turn = 1, 4 do
	if turn % 2 == 0 then
		press("bag", "Buy")
	else
		toServer:FireServer("buy", "bag")
		Mock.step(0.1)
	end
	check(level("bag") == turn and stand("bag"):GetAttribute("Level") == turn, `bag {turn} is the same in both`)
end
for _, id in Economy.GearOrder do
	press(id, "Max")
end
Mock.step(7)
for _, id in Economy.GearOrder do
	local most = GearInfo.max(id)
	standBy(id)
	check(level(id) == most and #look(id) == voxels(id, most), `{id} ends in its top look`)
	check(#Flush.find(stand(id).Look:GetDescendants()) == 0, `{id} does not flicker at the top`)
end

-- the gold arch of a finished Arcade stands clear of everything in the room, with all the gear at its biggest.
-- It is built onto the door wall, and outside round the entrance, so those two are not in its way.
local World = Mock.require(Arcade.server:FindFirstChild("World"))
World.setStage(session.plot, 4, true, true)
for _, id in Economy.GearOrder do
	standBy(id)
end
local function box(part: any): (any, any)
	local c, s = part.CFrame, part.Size
	local half = V.new(
		math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z,
		math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z,
		math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z) / 2
	return c.Position - half, c.Position + half
end
local arch, rest = {}, {}
for _, part in plot:GetDescendants() do
	if part:IsA("BasePart") and part.Transparency < 0.98 then
		if part.Parent.Name ~= "Arch" then
			if part.Parent.Name ~= "Shell" and part.Parent.Name ~= "Front" then
				table.insert(rest, part)
			end
		elseif session.plot.origin:PointToObjectSpace(part.Position).Z < 48 then
			table.insert(arch, part)
		end
	end
end
for _, folder in Mock.workspace:GetChildren() do
	if folder.Name == "GearMorph" then
		for _, part in folder:GetChildren() do
			table.insert(rest, part)
		end
	end
end
check(#arch > 20, "a finished Arcade has its arch")
for _, piece in arch do
	local low, high = box(piece)
	for _, other in rest do
		local a, b = box(other)
		local floor = b.Y < 0.5 -- rugs and floor light run under its feet
		check(floor or a.X >= high.X - 0.01 or b.X <= low.X + 0.01 or a.Y >= high.Y - 0.01 or b.Y <= low.Y + 0.01 or a.Z >= high.Z - 0.01 or b.Z <= low.Z + 0.01,
			`the arch cuts into {other.Parent.Name}.{other.Name}`)
	end
end

-- the player's own dice lie on the Workbench, and the next ones are sold there
do
	local drift = Economy.Drift
	rich(0)
	walkUp("dice")
	check(string.find(words(), "YOU ROLL 3 DICE", 1, true) and string.find(words(), "LUCKY OAK", 1, true) and string.find(words(), "FROSTBITE", 1, true), "the card says what you roll and what is next: " .. words())
	part("Buy").Activated:Fire()
	Mock.step(0.3)
	check(data.diceKind == 1 and data.coins == 0, "no coins, no dice")
	walkAway("dice")
	rich(drift.cost[2] + drift.slots[1])
	press("dice", "Buy")
	Mock.step(0.5)
	check(data.diceKind == 2 and data.coins == drift.slots[1], "a better kind is bought there")
	press("dice", "Max")
	Mock.step(6)
	check(data.diceCount == 4 and data.coins == 0, "and one more die")
	check(stand("dice"):GetAttribute("Level") == GearInfo.diceLevel(2, 4), "the stand says so")
	standBy("dice")
	Mock.step(4)
	game.toServer:FireServer("wearDice", 1)
	Mock.step(1)
	check(stand("dice"):GetAttribute("Level") == GearInfo.diceLevel(1, 4), "an older kind that is rolled again is what lies there")
	data.diceKind, data.diceCount, data.diceWorn = #drift.cost, drift.start + #drift.slots, 0
	rich(1e9)
	walkUp("dice")
	check(not part("Buy") and string.find(words(), "best dice", 1, true), "nothing is left to buy at the top: " .. words())
	walkAway("dice")
	data.diceKind, data.diceCount = 1, drift.start
	rich(0)
end

-- someone else's stand offers no card
local other = stand("core", Mock.workspace.Factories[if plot.Name == "Plot1" then "Plot2" else "Plot1"])
prompts.PromptShown:Fire(other.PromptPoint.GearBuy, roblox.Enum.ProximityPromptInputType.Keyboard)
Mock.step(0.6)
check(not card(), "only the owner's gear has a card")
prompts.PromptHidden:Fire(other.PromptPoint.GearBuy)

-- and an empty room starts over
game.players.PlayerRemoving:Fire(player)
Mock.step(1)
check(not plot:FindFirstChild("GearStands"), "the gear goes with its owner")

-- Roblox drops an Instance from a weak table while it still stands in the world, and the plates went
-- with it. The mock keeps it, so look for the pattern itself: no server code may key one by Instance.
for _, name in fs.readDir(Arcade.root .. "/src/server") do
	if string.find(name, "%.luau$") then
		for line in string.gmatch(fs.readFile(Arcade.root .. "/src/server/" .. name), "[^\n]+") do
			check(not (string.find(line, "__mode", 1, true) and string.find(line, "%[Instance%]")), name .. " keys a weak table by Instance: " .. line)
		end
	end
end

Arcade.done("gear stand")
