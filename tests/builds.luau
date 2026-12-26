-- The build buttons: what is offered when, what it costs, old and new saves, and a new player's Arcade
-- from empty to a claw machine, on the server and on the screen (docs/areas/tycoon.md).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V = roblox.Vector3
local check, load = Arcade.check, Arcade.load
local Economy = Mock.require(Arcade.shared:FindFirstChild("Economy"))
Economy.Start.built = Mock.newPlayer.built -- the suites' player has everything; this one starts empty
Economy.Start.coins = 1000
local Builds, BuildIcons, BuildShow, Rules, Cannon, Layout =
	load("Builds"), load("BuildIcons"), load("BuildShow"), load("Rules"), load("Cannon"), load("MapLayout")

-- the list ------------------------------------------------------------------------------------------------
local vip = {}
for i, thing in Builds.List do
	check(BuildIcons.Art[thing.cap], `{thing.id} has a picture on its button`)
	check(BuildShow.Looks[thing.id], `{thing.id} has a way to build`)
	check(#thing.about <= 28 and #thing.name <= 18, `{thing.id}'s words fit the billboard`)
	for _, id in thing.after do
		check(table.find(Builds.List, Builds.get(id)) < i, `{thing.id} comes after {id}`)
	end
	if thing.vip then
		table.insert(vip, thing.id)
		check(Economy.Builds[thing.id] == nil, "what VIP gives has no price in coins")
	elseif not thing.free and thing.id ~= "cannon" then
		check(Economy.Builds[thing.id] > 0, `{thing.id} has a price`)
	end
	local half = Layout.roomSize / 2
	check(math.abs(thing.at[1]) < half - 3 and math.abs(thing.at[2]) < half - 3, `{thing.id}'s button is inside the room`)
	for j = 1, i - 1 do
		local other = Builds.List[j].at
		check((V.new(thing.at[1], 0, thing.at[2]) - V.new(other[1], 0, other[2])).Magnitude > 5.8, `{thing.id} and {Builds.List[j].id} do not touch`)
	end
end
check(#vip == 2 and vip[1] == "arch" and vip[2] == "stand", "the Golden Arch and the Golden Stand are VIP's")

-- buying all of it, always the cheapest offered
local data = Rules.newData()
check(data.built.pad and data.built.sell and not data.built.claw, "a new player has the smash zone and the sell stand")
check(#Builds.offers(data) == 1 and Builds.offers(data)[1].id == "claw", "the first button is the claw machine")
data.coins = 200
check(Builds.view(data, "claw", false).state == "ready" and Builds.price(data, "claw") == 200, "nobody is stuck without a claw machine")
data.coins = 0
check(Builds.ready(data, "claw", false), "not even at zero")
data.coins = 1e9
local steps = 0
while true do
	local offers, sold = Builds.offers(data), 0
	for _, thing in offers do
		sold += if thing.vip then 0 else 1
	end
	check(sold <= Builds.Shown, "never more than three to choose from")
	local bought = false
	for _, thing in offers do
		if not thing.vip and thing.id ~= "cannon" then
			local before = data.coins
			check(Rules.build(data, thing.id, false), `{thing.id} can be bought`)
			check(before - data.coins == Economy.Builds[thing.id], `and costs its price`)
			check(not Rules.build(data, thing.id, false), "only once")
			bought = true
			break
		end
	end
	if not bought then
		break
	end
	steps += 1
end
check(Builds.view(data, "cannon", false).state == "locked", "the Toy Cannon waits for a better claw")
check(not Rules.build(data, "arch", false), "the arch is not for sale")
local gold = Builds.view(data, "arch", false)
check(gold.state == "vip" and gold.face == "yellow" and gold.price == 0, "and its button is gold")
check(Rules.build(data, "arch", true) and data.built.arch, "a VIP builds it for nothing")
data.tier = Economy.Cannon.needs
data.coins = Economy.Cannon.build - 5
local short = Builds.view(data, "cannon", false)
check(short.state == "short" and short.face == "red" and short.missing == 5, "red, with the coins still missing")
data.coins += 5
check(Builds.view(data, "cannon", false).face == "lime", "green the moment it can be paid for")
check(Cannon.upgradePath(data, Economy)[1].cost == Economy.Cannon.build, "the cannon's price is the same everywhere")
check(Builds.stations(data) == 4 and Builds.stations({ built = { zone1 = true } }) == 1, "a worker for each station")

-- saves
check(Rules.sanitize({ coins = 5 }, Economy).built.zone4 and Rules.sanitize({ coins = 5 }, Economy).built.claw, "a save from before the buttons keeps its Arcade")
check(not Rules.sanitize({ coins = 5 }, Economy).built.arch, "but not an arch it did not have")
check(not Rules.sanitize({ coins = 5, built = { pad = true } }, Economy).built.claw, "a newer save keeps what it had")

-- a station fills itself from the bench, best first
do
	local Workers = load("Workers")
	local room = Rules.newData()
	room.built.chute = true
	local first = Workers.add(room, { kind = "sweeper", name = "Dot", level = 1, stars = 1, look = 1 })
	local best = Workers.add(room, { kind = "king", name = "Rex", level = 1, stars = 3, look = 1 })
	check(#room.crew == 0, "nobody works before a station stands")
	room.built.zone1 = true
	local started = Workers.fillStations(room)
	check(#started == 1 and Workers.working(room, best) and not Workers.working(room, first), "the best one starts at it")
	room.built.zone2 = true
	check(#Workers.fillStations(room) == 1 and Workers.working(room, first), "the next station takes the next one")
	check(#Workers.fillStations(room) == 0, "and a full crew stays as it is")

	-- a save stuck with a station and an empty crew starts working when it loads
	local saved = { version = Rules.VERSION, coins = 0, built = { chute = true, zone1 = true }, workers = room.workers, crew = {} }
	check(#Rules.load(saved, Economy).crew == 1, "an empty station fills on joining")

	-- a player who takes everyone off keeps it that way, until a station or a new worker
	for _, uid in table.clone(room.crew) do
		Workers.unequip(room, uid)
	end
	check(room.crewOff, "an emptied crew is remembered")
	saved.crewOff = true
	check(#Rules.load(saved, Economy).crew == 0, "and joining leaves it empty")
	check(#Workers.fillStations(room, 0) == 0, "buying anything else takes nobody on")
	room.built.zone3 = true
	check(#Workers.fillStations(room, 1) == 1 and not room.crewOff, "a new station takes on one")
end

-- the tiles fill each block exactly
local CF = roblox.CFrame
local solids = { { at = CF.new(3, 4, 5), size = V.new(6, 3, 2), whole = false }, { at = CF.new(0, 1, 0), size = V.new(0.2, 9, 0.2), whole = false },
	{ at = CF.new(0, 1, 0), size = V.new(2, 2, 2), whole = true } }
for id in BuildShow.Looks do
	local tiles = BuildShow.plan(id, solids, V.new(0, 0.7, 0), 600, 1)
	local volume, whole, late, low, high = 0, 0, 0, V.new(9, 9, 9), V.new(-9, -9, -9)
	for i, tile in tiles do
		check(i == 1 or tile.born >= tiles[i - 1].born, "sorted by when they leave")
		late = math.max(late, tile.lands)
		check(tile.born < tile.lands and tile.born >= BuildShow.Times.open, "every tile has time to fly")
		if tile.solid == 1 then
			volume += tile.size.X * tile.size.Y * tile.size.Z
			low = low:Min(tile.offset.Position - tile.size / 2)
			high = high:Max(tile.offset.Position + tile.size / 2)
		elseif tile.solid == 3 then
			whole += 1
		end
	end
	check(math.abs(volume - 36) < 5 or volume < 36, `{id} does not overlap`)
	check((high - low - V.new(6, 3, 2)).Magnitude < 0.01, `{id} fills the block to its edges`)
	check(whole == 1, "an odd shape is one piece")
	check(late <= BuildShow.last(id) + 1e-6, "all there before the lamps come on")
end
local many = {}
for i = 1, 300 do
	many[i] = { at = CF.new(i % 9, i % 7, i % 5), size = V.new(8, 8, 8), whole = false }
end
check(#BuildShow.plan("claw", many, V.new(0, 0, 0), 240, 1) <= 300, "a slow device gets one piece a part at most")

-- in the game: from empty to a claw machine ------------------------------------------------------------------
local game = Arcade.start()
local plot, player = game.plot, game.player
local Unbuilt = Mock.require(Arcade.client:FindFirstChild("Unbuilt"))
local Client = Mock.require(Arcade.client:FindFirstChild("Builds"))
local session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
local BuildPads = Mock.require(Arcade.server:FindFirstChild("BuildPads"))
local saved = session.data
local function pieces(): number
	local n = 0
	local folder = Mock.workspace:FindFirstChild("BuildButtons")
	for _, d in if folder then folder:GetChildren() else {} do
		n += if d.Name == "Piece" then 1 else 0
	end
	return n
end
local function hidden(model: any): (number, number)
	local off, all = 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 then
			all += 1
			off += if d.LocalTransparencyModifier == 1 and d.CanCollide == false then 1 else 0
		end
	end
	return off, all
end
local off, all = hidden(plot.ClawMachine)
check(all > 20 and off == all, `the claw machine is out of sight, {off} of {all}`)
off, all = hidden(plot.Bay.Deck)
check(off == all, "a new player's smash zone waits for PLAY")
for _, room in Mock.workspace.Factories:GetChildren() do
	if room ~= plot and string.match(room.Name, "^Plot") and room:GetAttribute("Owner") == nil then
		check(not room:FindFirstChild("ClawMachine") and select(1, hidden(room.Shell)) == 0, "a free room holds no machines, and shows what it has")
		break
	end
end
for _, d in plot.ClawMachine:GetDescendants() do
	check(not d:IsA("ProximityPrompt") or d.MaxActivationDistance == 0, "no prompt on what is not there")
end

local eye = Mock.workspace.CurrentCamera
eye.CFrame = session.plot.origin * roblox.CFrame.lookAt(roblox.Vector3.new(0, 10, 23), roblox.Vector3.new(0, 4, 0))
local function health(): boolean
	local bar = game.gui:FindFirstChild("ToyHealth", true)
	return bar ~= nil and bar.Visible
end
game.enter()
Mock.step(2)
check(pieces() > 10, "the smash zone builds itself")
check(not health(), "no health bar before there is a toy")
Mock.step(3)
check(health(), "it comes with the toy")
check(Unbuilt.stands(plot, "pad") and not Unbuilt.stands(plot, "sell"), "the sell stand waits behind the player's back")
eye.CFrame = session.plot.origin * roblox.CFrame.lookAt(roblox.Vector3.new(0, 10, 0), roblox.Vector3.new(26, 4, 26))
Mock.step(0.6)
check(pieces() > 10 and not Unbuilt.stands(plot, "sell"), "it builds itself when they turn to it")
Mock.step(4.5)
check(Unbuilt.stands(plot, "pad") and Unbuilt.stands(plot, "sell"), "both stand")
off = hidden(plot.Bay.Deck)
check(off == 0, "and nothing of them is left out of sight")
check(pieces() < 120, `the flying pieces are put away, {pieces()} left`)
check(Client.spot("claw"), "the first button is on the floor")
check(not Client.spot("rail"), "and only that one")

local origin = session.plot.origin
local function standOn(id: string)
	local at = Builds.get(id).at
	game.goTo((origin * roblox.CFrame.new(at[1], 1, at[2])).Position)
	Mock.step(0.5)
end
local toServer = game.toServer
saved.coins = 600
check(not BuildPads.allows(session, "play", nil), "the claw cannot be played before it stands")
game.goTo((origin * roblox.CFrame.new(-34, 1, 20)).Position)
Mock.step(0.6)
check(next(saved.seen) == nil, "the BOOK finds no machine that is not built")
do
	-- near the edge of its plate, and only for a moment
	local at = Builds.get("claw").at
	game.goTo((origin * roblox.CFrame.new(at[1] + 2.6, 1, at[2])).Position)
	Mock.step(0.1)
end
check(saved.built.claw and saved.coins == 100, `stepping on it buys it at once, {saved.coins} coins left`)
check(not Unbuilt.stands(plot, "claw"), "it is on its way")
Mock.step(1)
check(pieces() > 60, `voxels fly, {pieces()}`)
Mock.step(6)
check(Unbuilt.stands(plot, "claw"), "it stands")
check(next(saved.seen) ~= nil, "now the BOOK finds it")
off = hidden(plot.ClawMachine)
check(off == 0, `all of it, {off} parts missing`)
check(not Client.spot("claw") and Client.spot("rail") and Client.spot("bench"), "its button is gone and the next two are there")

-- a gear stand not built yet has no beacon, and gets it once it stands
local function beacons(): number
	local n = 0
	for _, d in plot.Gear:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			game.goTo(d.Parent.Position)
			Mock.step(0.6)
			for _, gui in game.gui:GetChildren() do
				n += if gui.Name == "Prompt" and gui.Adornee == d.Parent then 1 else 0
			end
		end
	end
	return n
end
check(beacons() == 0, "no beacon over gear that is not built")
do
	local word = plot:GetAttribute("Built")
	plot:SetAttribute("Built", word .. ",bench,bags,buyer")
	Mock.step(12)
	check(beacons() > 0, "the beacons come with the gear")
	plot:SetAttribute("Built", word)
	Mock.step(1)
end

-- the bench's button behind the rail's, seen from behind the rail's: their billboards do not cover each other
do
	local function at(id: string): any
		local spot = Builds.get(id).at
		return (origin * roblox.CFrame.new(spot[1], 0, spot[2])).Position
	end
	local up = roblox.Vector3.new(0, 1, 0)
	local back = at("rail") + (at("rail") - at("bench")).Unit * 14
	game.goTo(back + up)
	local function shown(): number
		local n = 0
		for _, gui in game.gui:GetChildren() do
			n += if gui.Name == "BuildSign" and gui.Enabled then 1 else 0
		end
		return n
	end
	eye.CFrame = roblox.CFrame.lookAt(back + up * 7, at("bench") - up * 3)
	Mock.step(2)
	check(shown() == 1, "with no room under the health bar only the nearer one shows")
	eye.CFrame = roblox.CFrame.lookAt(back + up * 7, at("bench") + up * 9)
	Mock.step(2)
	local signs = {}
	for _, gui in game.gui:GetChildren() do
		if gui.Name == "BuildSign" and gui.Enabled then
			local spot = eye:WorldToViewportPoint(Mock.billboardAnchor(gui))
			local card = gui:FindFirstChild("Card")
			local size = card:FindFirstChildOfClass("UIScale").Scale
			local foot = spot.Y - (gui.SizeOffset.Y - 0.5) * gui.Size.Y.Offset
			table.insert(signs, { x = spot.X, foot = foot, top = foot - card:FindFirstChild("Sign").Size.Y.Offset * size, half = 162 * size, up = gui.SizeOffset.Y })
		end
	end
	check(#signs == 2, `two billboards in sight, {#signs}`)
	for _, gui in game.gui:GetChildren() do
		local sign = gui.Name == "BuildSign" and gui.Card:FindFirstChild("Sign")
		check(not sign or (sign.AnchorPoint.Y == 1 and sign.Position.Y.Scale == 1), "a billboard's tail is at the lower edge of its frame, on the button")
	end
	local a, b = signs[1], signs[2]
	check(math.abs(a.x - b.x) < a.half + b.half, "one behind the other")
	check(a.top > b.foot - 3 or b.top > a.foot - 3, "and neither covers the other")
	local HudLayout = Mock.require(Arcade.shared:FindFirstChild("HudLayout"))
	local layout = HudLayout.get(eye.ViewportSize.X, eye.ViewportSize.Y, false)
	local floor = eye.ViewportSize.Y - (layout.hint.bottom + layout.hint.height + layout.hint.strip) * layout.factor
	check(math.min(a.up, b.up) < 0.51 or math.max(a.foot, b.foot) <= floor + 3, "the nearer one stays over its button, or on the guide card")
end

-- "up" must be up: a billboard with a world offset never hangs on a tipped part
for _, gui in game.gui:GetChildren() do
	if gui.Name == "BuildSign" then
		check(gui.Adornee.CFrame.UpVector.Y > 0.999, "the billboard's part stands upright")
		local lifted = Mock.billboardAnchor(gui) - gui.Adornee.Position
		check(math.abs(lifted.X) < 0.01 and math.abs(lifted.Z) < 0.01, "its lift goes straight up")
	end
end

-- a billboard low on the screen keeps over the hotbar and guide card, which are drawn on top of it
do
	local HudLayout = Mock.require(Arcade.shared:FindFirstChild("HudLayout"))
	local spot = Builds.get("rail").at
	local rail = (origin * roblox.CFrame.new(spot[1], 0, spot[2])).Position
	game.goTo(rail + roblox.Vector3.new(0, 1, 14))
	-- looking well over it, so its button is near the bottom of the screen
	local from = rail + roblox.Vector3.new(0, 10, 22)
	local desktop = eye.ViewportSize
	local view = desktop
	local layout = HudLayout.get(view.X, view.Y, false)
	local floor = view.Y - (layout.hint.bottom + layout.hint.height + layout.hint.strip) * layout.factor
	local low: any = nil
	for up = 0, 30, 0.5 do
		eye.CFrame = roblox.CFrame.lookAt(from, rail + roblox.Vector3.new(0, up, 0))
		local y = eye:WorldToViewportPoint(rail).Y
		if y > view.Y - 30 and y < view.Y then
			low = y
			break
		end
	end
	check(low, "the camera sees the rail's button near the bottom")
	Mock.step(3)
	local seen = false
	for _, gui in game.gui:GetChildren() do
		if gui.Name == "BuildSign" and gui.Enabled then
			local at = eye:WorldToViewportPoint(Mock.billboardAnchor(gui))
			local foot = at.Y - (gui.SizeOffset.Y - 0.5) * gui.Size.Y.Offset
			if math.abs(at.X - view.X / 2) < 100 then
				seen = true
				check(foot <= floor + 3, `over the guide card: {foot} above {floor}`)
			end
		end
	end
	check(seen, "and its billboard shows")
end

-- and wherever its button is, from above the guide card to under the bottom edge: with the road open and shut,
-- in several windows. Whatever of it would be on the screen stands clear above what the HUD draws there
do
	local HudLayout = Mock.require(Arcade.shared:FindFirstChild("HudLayout"))
	local Quest = Mock.require(Arcade.client:FindFirstChild("Quest"))
	local Hud = Mock.require(Arcade.client:FindFirstChild("Hud"))
	local realSpot, before = Quest.spot, eye.ViewportSize
	local spot = Builds.get("rail").at
	local rail = (origin * roblox.CFrame.new(spot[1], 0, spot[2])).Position
	game.goTo(rail + roblox.Vector3.new(0, 1, 3))
	local from = rail + roblox.Vector3.new(0, 10, 22)
	local failures: { string } = {}
	for _, size in { { 1280, 720 }, { 1189, 804 }, { 1000, 900 }, { 1920, 1080 }, { 640, 480 }, { 844, 390 } } do
		for _, road in { false, true } do
			eye.ViewportSize = roblox.Vector2.new(size[1], size[2])
			local layout = HudLayout.get(size[1], size[2], false)
			local card = size[2] - (layout.hint.bottom + layout.hint.height + layout.hint.strip) * layout.factor
			local floor = if road then size[2] - (layout.hint.bottom + layout.hint.height + layout.hint.saving) * layout.factor else card
			Quest.spot = function()
				if not road then
					return nil, 0, 0
				end
				local half = layout.hint.road * layout.factor / 2
				return size[1] / 2 - half, size[1] / 2 + half, floor
			end
			Mock.step(0.5)
			local seen, sunk = 0, 0
			for up = 0, 36, 1.2 do
				eye.CFrame = roblox.CFrame.lookAt(from, rail + roblox.Vector3.new(0, up, 0))
				Mock.step(0.6)
				for _, gui in game.gui:GetChildren() do
					local at = gui.Name == "BuildSign" and gui.Enabled and eye:WorldToViewportPoint(Mock.billboardAnchor(gui))
					if not at or math.abs(at.X - size[1] / 2) > 100 or at.Y <= floor then
						continue
					end
					local sign = gui.Card:FindFirstChild("Sign")
					local tall = sign.Size.Y.Offset * gui.Card:FindFirstChildOfClass("UIScale").Scale
					if at.Y - tall >= size[2] then
						continue -- none of it was on the screen to begin with
					end
					seen += 1
					sunk = math.max(sunk, at.Y - size[2])
					local foot = at.Y - (gui.SizeOffset.Y - 0.5) * gui.Size.Y.Offset
					local where = `{size[1]}x{size[2]} road {road} anchor {math.floor(at.Y)}`
					if foot > floor + 3 then
						table.insert(failures, `{where}: foot {math.floor(foot)} under {math.floor(floor)}`)
					end
					if foot - tall < Hud.ceiling() - 3 then
						table.insert(failures, `{where}: top {math.floor(foot - tall)} over the health bar`)
					end
				end
			end
			check(seen > 2 and sunk > 0, `{size[1]}x{size[2]} road {road}: the sweep reaches below the screen ({seen}, {sunk})`)
		end
	end
	Quest.spot, eye.ViewportSize = realSpot, before
	Mock.step(0.5)
	check(#failures == 0, `{#failures} covered, first: {table.concat(failures, "; ", 1, math.min(6, #failures))}`)
end

-- a billboard: name and price from far, the line and rarity closer, the rest right by it, and a click buys
local function billboard(title: string): (any, any)
	for _, gui in game.gui:GetChildren() do
		local label = gui.Name == "BuildSign" and gui:FindFirstChild("Title", true)
		if label and label.Text == title then
			return gui, gui.Card.Sign
		end
	end
	return nil, nil
end
local function walkTo(id: string, studs: number)
	local at = Builds.get(id).at
	local spot = (origin * roblox.CFrame.new(at[1], 1, at[2])).Position
	local toward = (origin.Position - spot) * roblox.Vector3.new(1, 0, 1)
	game.goTo(spot + toward.Unit * studs)
	eye.CFrame = roblox.CFrame.lookAt(spot + toward.Unit * (studs + 6) + roblox.Vector3.new(0, 30, 0), spot) -- over the toy
	Mock.step(1)
end
do
	local function seen(sign: any, name: string): boolean
		return sign:FindFirstChild(name, true).Visible
	end
	walkTo("bench", 45)
	local gui, sign = billboard("WORKBENCH")
	check(gui.Enabled, "seen from across the room")
	check(not seen(sign, "About") and not seen(sign, "ToGoRow"), "far off, only the name and the price")
	local far = sign.Size.Y.Offset
	walkTo("bench", 24)
	check(seen(sign, "About") and not seen(sign, "ToGoRow"), "closer, what it is")
	check(sign.Size.Y.Offset > far, "and it has grown")
	walkTo("bench", 9)
	check(seen(sign, "ToGoRow"), "right by it, what is missing")
	walkTo("bench", 45)
	check(not seen(sign, "About") and sign.Size.Y.Offset == far, "and it shrinks again on the way out")
	sign.Press.Activated:Fire()
	Mock.step(1)
	check(not saved.built.bench and saved.coins == 100, "clicking a red one takes nothing")
	check(seen(sign, "ToGoRow"), "but shows what is missing for a while")
	Mock.step(5)
	check(not seen(sign, "ToGoRow"), "then goes back")
end

standOn("bench")
check(not saved.built.bench and saved.coins == 100, "a red button takes nothing")
check(string.find(game.texts(), "TO GO"), "and says how much is missing")
saved.coins = 1e6
session.dirty = true
Mock.step(1)
check(saved.built.bench, "until there are enough coins")
do
	walkTo("bags", 30)
	local _, sign = billboard("BAG RACK")
	local gui = billboard("BAG RACK")
	check(not gui.AlwaysOnTop, "walls, machines and players cover a billboard")
	-- your own name plate steps aside while it would lie over one
	local Plates = Mock.require(Arcade.client:FindFirstChild("PlayerPlates"))
	local head = Mock.Instance.new("Part", game.player.Character)
	head.Name, head.Position = "Head", game.player.Character.HumanoidRootPart.Position + roblox.Vector3.new(0, 1.5, 0)
	Mock.step(0.2)
	if not head:FindFirstChild("PlayerPlate") then
		Plates.init()
	end
	local plate = head:FindFirstChild("PlayerPlate")
	Plates.update(false, function()
		return false
	end)
	check(plate.Enabled, "your name is over your head")
	Plates.update(false, function()
		return true
	end)
	check(not plate.Enabled, "and steps aside from a billboard behind it")
	sign.Press.Activated:Fire()
	Mock.step(1)
	check(saved.built.bags, "a click on a green billboard buys it from where you stand")
end
-- the arch without VIP
for id in Builds.all() do
	if id ~= "arch" and id ~= "cannon" then
		saved.built[id] = true
	end
end
session.dirty = true
Mock.require(Arcade.server:FindFirstChild("Room")).refresh(session)
Mock.step(8)
check(Client.spot("arch"), "the golden button is there")
local before = saved.coins
standOn("arch")
check(not saved.built.arch and saved.coins == before, "without VIP it gives nothing and takes nothing")
check(string.find(game.texts(), "VIP ONLY"), "and says who gets it")

-- somebody who played before the buttons: a save without `built` comes back with the whole Arcade
game.rejoin(function(old)
	old.built = nil
	old.coins, old.tier, old.clawStage, old.cannonTier, old.cannonStage = 12345, 6, 2, 5, 2
	old.upgrades.bag, old.won = 4, { rubber_duck = 3 }
end)
Mock.step(3)
session = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[player]
saved, plot = session.data, session.plot.model
check(saved.coins == 12345 and saved.tier == 6 and saved.clawStage == 2 and saved.cannonTier == 5 and saved.cannonStage == 2 and saved.upgrades.bag == 4,
	"an old save keeps its coins, machines and upgrades")
local LATER = { blueprint = true } -- came after the buttons did: an old player buys it like everyone else
for _, thing in Builds.List do
	if LATER[thing.id] then
		check(not Unbuilt.stands(plot, thing.id) and Client.spot(thing.id), `an old player gets a button for the {thing.name}`)
		continue
	end
	check(thing.vip or Unbuilt.stands(plot, thing.id), `an old player still has the {thing.name}`)
	check(thing.vip or not Client.spot(thing.id), `and no button for the {thing.name}`)
end
for _, name in { "ClawMachine", "DropMachine", "CannonMachine", "WorkerChute", "Shelves", "Charms", "KeeperShelf", "Stations", "Gear", "Conveyor", "Sell" } do
	check(select(1, hidden(plot[name])) == 0, `{name} is all in sight for an old player`)
end

-- the picture page and the game agree
local mock = serde.decode("json", fs.readFile(Arcade.root .. "/tools/tycoon/things.json"))
check(#(mock.things or mock) >= 20, "the mockup's list is there")

check(#Mock.errors == 0, `no errors: {Mock.errors[1]}`)
Arcade.done("build button")
