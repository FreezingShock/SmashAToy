-- lune run tests/free_shots
-- Clicking with every shooting weapon: away from a toy it fires at whatever was clicked, near one or
-- pointed at one it goes for the toy, and the character turns to face where it shoots.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Tools, Config, Rules, AttackPose = load("Tools"), load("Config"), load("Rules"), load("AttackPose")

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 7, won = {}, upgrades = {}, tools = owned,
	pad = { id = "world_tree", mult = 1, removed = 0 } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local game = Arcade.start()
game.enter()
local character, root, humanoid, backpack = game.character, game.rootPart, game.humanoid, game.backpack
local pad = game.find("PadTop").Position
local toy = game.find("Toy"):FindFirstChildOfClass("Model")
check(toy, "there is a toy")

local heard = {}
Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, data)
	table.insert(heard, { kind = kind, data = data })
end)
local function count(kind: string): (number, any)
	local n, data = 0, nil
	for _, message in heard do
		if message.kind == kind then
			n += 1
			data = message.data
		end
	end
	return n, data
end
local function pieces(): number
	local n = 0
	for _, part in Mock.workspace:GetChildren() do
		n += if part.Name == "Shot" then 1 else 0
	end
	return n
end
local function hold(tool)
	humanoid:UnequipTools()
	for _, held in character:GetChildren() do
		if held:IsA("Tool") then
			held.Parent = backpack
		end
	end
	local item = backpack:FindFirstChild(tool.name)
	check(item, "the player owns the " .. tool.name)
	item.Parent = character
	return item
end
local function facing(at): number
	local flat = (at - root.Position) * V.new(1, 0, 1)
	return (root.CFrame.LookVector * V.new(1, 0, 1)).Unit:Dot(flat.Unit)
end
local function point(from, at)
	Mock.mouse.UnitRay = { Origin = from, Direction = (at - from).Unit }
end
local function click(item)
	heard = {}
	item.Activated:Fire()
	item.Deactivated:Fire()
end

-- an empty lot with a floor and a wall, far from every room
local lot = V.new(0, 500, 6000)
local function slab(size, at)
	local p = Mock.Instance.new("Part", Mock.workspace)
	p.Name, p.Size, p.CFrame, p.Anchored, p.CanQuery = "Lot", size, CF.new(at), true, true
end
slab(V.new(300, 2, 300), lot - V.new(0, 1, 0))
slab(V.new(300, 60, 2), lot + V.new(0, 30, 40))

local shooters = 0
for _, tool in Tools.List do
	if not Tools.shoots(tool) then
		continue
	end
	shooters += 1
	local id = tool.id
	local item = hold(tool)
	local spots = { floor = lot + V.new(20, 0, 12), wall = lot + V.new(-6, 14, 39) }
	if id == "blaster" or id == "dynamite" then -- one that flies straight and one that falls
		spots.feet, spots.sky = lot + V.new(1, 0, 1), lot + V.new(-900, 600, -20)
	end
	for name, spot in spots do
		root.CFrame = CF.new(lot + V.new(0, 3, 0))
		point(lot + V.new(0, 12, -14), spot)
		click(item)
		check(not humanoid.AutoRotate, `{id} holds the character's turn`)
		Mock.step(AttackPose.get(id).hit + 0.1, 1 / 60)
		local launches, shot = count("launch")
		check(launches == 1 and shot.free, `{id} fires at the {name} with no toy near`)
		check(pieces() > 0 or id == "chompers", `{id} is seen flying at the {name}`)
		check((shot.to - root.Position).Magnitude < Config.Attack.Range + 6, `{id} stays in range at the {name}`)
		check(shot.to.Y >= lot.Y - 0.1, `{id} ends on something, not under the floor`)
		if name == "floor" then
			check(((shot.to - spot) * V.new(1, 0, 1)).Magnitude < 0.5, `{id} goes where the player clicked`)
		end
		Mock.step(0.3, 1 / 60)
		check(facing(shot.to) > 0.98, `{id} turns the character to the {name}`)
		Mock.step(tool.delay + 3, 1 / 30) -- no shot lasts longer (tests/shots)
		check(count("hit") == 0 and count("cooldown") == 0, `{id} breaks nothing and recharges nothing`)
		check(humanoid.AutoRotate, `{id} gives turning back`)
		check(pieces() == 0, `{id} leaves nothing behind`)
	end

	-- near the toy, back turned and pointing away from it
	root.CFrame = CF.lookAt(pad + V.new(0, 3, 14), pad + V.new(0, 3, 40))
	point(pad + V.new(0, 12, 30), pad + V.new(30, 0, 60))
	click(item)
	Mock.step(AttackPose.get(id).hit + 0.25, 1 / 60)
	local launches, shot = count("launch")
	check(launches == 1 and not shot.free, `{id} goes for the toy when near it`)
	check(((shot.to - pad) * V.new(1, 0, 1)).Magnitude < 9, `{id} aims at the toy`)
	check(facing(shot.to) > 0.97, `{id} turns the character to the toy`)
	Mock.step(tool.delay + 0.3, 1 / 30)
	check(count("hit") >= 1, `{id} breaks the toy`)
	toy = game.find("Toy"):FindFirstChildOfClass("Model")
	Mock.step(if id == "nuke" then 3 else 1.5 + (tool.bites or 0) * (tool.biteGap or 0), 1 / 30)
end
check(shooters == 9, "all nine shooting weapons were tried")

-- further off than the weapon reaches: only pointing at the toy makes it a real shot
local blaster = hold(Tools.get("blaster"))
local far = pad + V.new(0, 3, Tools.get("blaster").reach + 14)
root.CFrame = CF.new(far)
local block = game.find("Toy"):FindFirstChildOfClass("Model"):FindFirstChild("Body"):GetChildren()[1]
point(block.Position + V.new(0, 40, 0.01), block.Position)
click(blaster)
Mock.step(1)
local _, shot = count("launch")
check(shot and not shot.free and count("hit") == 1, "pointing at the toy hits it from further away")
point(far + V.new(0, 9, 0), far + V.new(8, -3, 14))
Mock.step(1)
click(blaster)
Mock.step(1)
_, shot = count("launch")
check(shot and shot.free and count("hit") == 0, "pointing elsewhere from there is a free shot")

-- holding the button away from a toy keeps firing
root.CFrame = CF.new(lot + V.new(0, 3, 0))
point(lot + V.new(0, 12, -14), lot + V.new(5, 0, 20))
Mock.step(2)
heard = {}
blaster.Activated:Fire()
Mock.step(3.5, 1 / 60)
blaster.Deactivated:Fire()
check(count("launch") >= 3, "holding the button keeps firing, got " .. count("launch"))
Mock.step(3)

-- a drill is one motor for as long as the button is held, and none is left running after it
Mock.require(Arcade.shared:FindFirstChild("SoundIds")).drill_loop_P1 = 950
Mock.require(Arcade.client:FindFirstChild("Fx")).init()
Mock.step(0.5)
local function motors(): number
	local n = 0
	for _, sound in Mock.game:GetService("SoundService"):GetChildren() do
		n += if sound.Name == "drill_held" then 1 else 0
	end
	return n
end
local drill = hold(Tools.get("drill"))
Mock.step(1)
drill.Activated:Fire()
for _ = 1, 8 do
	Mock.step(0.25, 1 / 60)
	check(motors() == 1, "one motor runs while the drill is held, got " .. motors())
end
drill.Deactivated:Fire()
Mock.step(1, 1 / 60)
check(motors() == 0, "and it stops when the button is let go")
hold(Tools.get("blaster"))
Mock.step(1)

-- the server does not trust the client
local function send(aim, id: string?)
	heard = {}
	game.toServer.OnServerEvent:Fire(game.player, "swing", { tool = id or "blaster", aim = aim, free = true })
	Mock.step(1)
	return count("launch")
end
check(send(lot + V.new(0, 0, 900)) == 0, "a free shot cannot land across the map")
check(send("x") == 0 and send(V.new(0 / 0, 0, 0)) == 0, "nor nowhere at all")
check(send(lot, "nuke") == 0, "nor come from a weapon that is not held")
check(send(lot + V.new(0, 0, 20)) == 1, "a fair one is shown")

Arcade.done("free shot")
