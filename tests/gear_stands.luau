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
local function press(id: string, name: string, who: any?)
	stand(id).PromptPoint[name].Triggered:Fire(who or player)
	Mock.step(0.1)
end
local function rich(coins: number)
	data.coins = coins
	session.dirty = true -- sends it to the client
	Mock.step(1)
end

-- all six stand in every room, and are built where the player is
local size = 0
for _, id in Economy.GearOrder do
	size += 1
	for i = 1, 6 do
		check(stand(id, Mock.workspace.Factories["Plot" .. i]).PromptPoint:FindFirstChild("GearBuyAll"), `{id} stands in room {i}`)
	end
	standBy(id)
	check(#look(id) == voxels(id, 0), `{id} stands in the detailed cubes`)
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
check(size == 6, "six gear upgrades")

-- from afar it is in its few plain parts, and close by in cubes again
local claw = stand("claw"):GetAttribute("At")
game.goTo((claw * roblox.CFrame.new(0, 0, 40)).Position)
Mock.step(1)
check(#look("claw") == #GearInfo.parts("claw", 0), "plain parts from afar")
standBy("claw")
check(#look("claw") == voxels("claw", 0), "cubes close by")
-- and in finer ones when the device keeps up
local Settings = Mock.require(Arcade.client:FindFirstChild("Settings"))
local coarse, particles = #look("claw"), Settings.get("particles")
Settings.set("particles", 1)
Mock.step(1)
check(#look("claw") == voxels("claw", 0) and #look("claw") > coarse * 1.5, "finer cubes on a quick device")
Settings.set("particles", particles)

-- one level
local magnet = Economy.Upgrades.magnet.cost
local function level(id: string): number
	return data.upgrades[id]
end
standBy("magnet")
rich(magnet[level("magnet") + 1] + 5)
local before = level("magnet")
local buy = stand("magnet").PromptPoint.GearBuy
check(string.find(buy.ActionText, "^BUY 1 ") and buy:GetAttribute("PromptPrice") and buy:GetAttribute("PromptAfford") == true and buy.Enabled and buy:GetAttribute("PromptFace") == nil, "the prompt says what it buys, the price beside it: " .. buy.ActionText)
press("magnet", "GearBuy")
check(level("magnet") == before + 1 and data.coins == 5, "BUY buys one level")
Mock.step(0.15) -- the numbers go out a few times a second
check(stand("magnet"):GetAttribute("Level") == before + 1 and last.state.upgrades.magnet.level == before + 1, "the Arcade and the menu's numbers both change")
check(cubes() > 0, "voxels show it")
Mock.step(4)
check(cubes() == 0, "and are gone after it")
check(buy:GetAttribute("PromptFace") == "grey", "too few coins turns it grey")
press("magnet", "GearBuy")
check(level("magnet") == before + 1 and data.coins == 5, "and nothing is bought")

-- all that the coins reach, past a new tier
rich(1e12)
check(stand("magnet").PromptPoint.GearBuyAll.ActionText == "BUY ALL", "BUY ALL says what it gets: " .. stand("magnet").PromptPoint.GearBuyAll.ActionText)
press("magnet", "GearBuyAll")
check(level("magnet") == #magnet, "BUY ALL goes to the top")
Mock.step(0.3)
check(not buy.Enabled, "no prompt while it changes")
Mock.step(8)
check(not buy.Enabled, "nor at the top")
check(cubes() == 0 and #look("magnet") > 0, "the new one stands")
for _, part in look("magnet") do
	check(part.Transparency < 1, "every piece can be seen again")
end

-- presses in a row are each counted, whatever is being shown
local core = #Economy.Upgrades.core.cost
standBy("core")
local start = level("core")
for _ = 1, 3 do
	stand("core").PromptPoint.GearBuy.Triggered:Fire(player)
end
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
local no = game.gui:FindFirstChild("NoThanks", true)
if no then
	no.Activated:Fire()
end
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
		press("bag", "GearBuy")
	else
		toServer:FireServer("buy", "bag")
		Mock.step(0.1)
	end
	check(level("bag") == turn and stand("bag"):GetAttribute("Level") == turn, `bag {turn} is the same in both`)
end
for _, id in Economy.GearOrder do
	press(id, "GearBuyAll")
end
Mock.step(7)
for _, id in Economy.GearOrder do
	local most = GearInfo.max(id)
	standBy(id)
	check(level(id) == most and #look(id) == voxels(id, most), `{id} ends in its top look`)
	check(#Flush.find(stand(id).Look:GetDescendants()) == 0, `{id} does not flicker at the top`)
end

-- the gold arch of a finished Arcade stands clear of everything, with all the gear at its biggest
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
		table.insert(if part.Name == "Arch" then arch else rest, part)
	end
end
for _, folder in Mock.workspace:GetChildren() do
	if folder.Name == "GearMorph" then
		for _, part in folder:GetChildren() do
			table.insert(rest, part)
		end
	end
end
check(#arch == 3, "a finished Arcade has its arch")
for _, piece in arch do
	local low, high = box(piece)
	for _, other in rest do
		local a, b = box(other)
		local floor = b.Y < 0.5 -- rugs and floor light run under its feet
		check(floor or a.X >= high.X - 0.01 or b.X <= low.X + 0.01 or a.Y >= high.Y - 0.01 or b.Y <= low.Y + 0.01 or a.Z >= high.Z - 0.01 or b.Z <= low.Z + 0.01,
			`the arch cuts into {other.Parent.Name}.{other.Name}`)
	end
end

-- someone else's stand sells you nothing
local stranger = Mock.Instance.new("Player")
stranger.Name = "Stranger"
data.upgrades.claw = 0
press("claw", "GearBuy", stranger)
check(level("claw") == 0, "only the owner buys")

-- and an empty room starts over
game.players.PlayerRemoving:Fire(player)
Mock.step(1)
for _, id in Economy.GearOrder do
	check(stand(id):GetAttribute("Level") == 0, id .. " goes back when its owner leaves")
end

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
