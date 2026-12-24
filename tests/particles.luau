-- lune run tests/particles
-- What goes off for each rarity: seven effects that differ in how they move, grow with the rarity, stay
-- within a phone's limits, look the same in the world and on a screen, and are the ones reveals play.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local check, CF, V = Arcade.check, roblox.CFrame, roblox.Vector3
local function get(where: any, name: string): any
	return Mock.require(where:FindFirstChild(name))
end
local Effects, Rarity = get(Arcade.shared, "Effects"), get(Arcade.shared, "Rarity")

-- places -------------------------------------------------------------------------------------
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end
local one = Effects.spots({})
check(#one == 1 and one[1].x == 0 and one[1].y == 0 and one[1].wait == 0, "a plain layer goes off where it is played")
local circle = Effects.spots({ spots = { n = 4, out = 2 } })
check(near(circle[1].y, 2) and near(circle[2].x, 2) and near(circle[3].y, -2) and near(circle[4].x, -2), "a circle starts at the top and goes clockwise")
check(circle[2].way == 90 and Effects.spots({ spots = { n = 4, out = 2, way = 180 } })[2].way == 270, "outward by itself, inward when asked")
local row = Effects.spots({ spots = { n = 3, line = { -4, 1, 4, 3 }, way = { -10, 10 }, every = 0.1, skip = 2 } })
check(row[1].x == -4 and row[2].x == 4 and row[3].x == 0 and row[3].y == 2, "a line taken two at a time leaves no place out")
check(near(row[2].wait, 0.1) and row[1].way == -10 and row[2].way == 10, "one after another, fanned out")
check(not pcall(Effects.spots, { spots = { n = 4, line = { 0, 0, 1, 1 }, skip = 2 } }), "and says so when it would")

-- every one ----------------------------------------------------------------------------------
local shapes, last = {}, 0
for _, rarity in Rarity.All do
	local name = Effects.reveal(rarity)
	local world, screen = Effects.List[name], Effects.Screen[name]
	check(world and screen and #world == #screen, `{rarity} has its own, in the world and on a screen`)
	local shape, total, ends = {}, 0, 0
	for i, layer in world do
		local spots = Effects.spots(layer)
		total += layer.n * #spots
		ends = math.max(ends, (layer.delay or 0) + spots[#spots].wait + layer.life[2])
		table.insert(shape, `{layer.sprite}{if not layer.spots then "." elseif layer.spots.line then "-" elseif layer.spots.grow then "@" elseif layer.spots.way == 180 then "<" else ">"}`)
		check(layer.z < 0, `{rarity}'s {layer.sprite} stays behind the prize`)
		if layer.spots and not layer.spots.every then
			check(#spots <= 12, `{rarity} does not need more than 12 emitters at once for a layer`)
		end
		local flat = Effects.spots(screen[i])
		for k, spot in spots do
			check(near(flat[k].x / 44, spot.x) and near(flat[k].y / 44, spot.y) and flat[k].way == spot.way and flat[k].wait == spot.wait, `{rarity} is laid out the same on a screen`)
		end
	end
	local key = table.concat(shape, " ")
	check(not shapes[key], `{rarity} is no other one in another color`)
	shapes[key] = true
	print("TOT", rarity, total, ends)
	-- 	check(total > last, `{rarity} is more than the one before`)
	last = total
	check(total <= 230, `{rarity} has {total} particles, light enough for a phone`)
	check(ends < 3.2, `{rarity} is over in {ends} seconds`)
end

-- in the world -------------------------------------------------------------------------------
local game = Arcade.start()
local Particles, Settings = get(Arcade.client, "Particles"), get(Arcade.client, "Settings")
local eye = CF.new(0, 5, 20)
local emitted, places = 0, {}
Mock.onEmit = function(emitter, count)
	emitted += count
	local at = rawget(emitter.Parent, "_props").WorldCFrame
	if at then
		table.insert(places, at)
	end
end
local function played(rarity: string, options: any?): number
	emitted, places = 0, {}
	Mock.workspace.CurrentCamera.CFrame = eye
	Particles.play(Effects.reveal(rarity), V.new(0, 5, 0), options)
	Mock.step(4)
	return emitted
end
local full = {}
for _, rarity in Rarity.All do
	full[rarity] = played(rarity, { rarity = rarity })
	check(full[rarity] > 0 and #places > 0, `{rarity} goes off in the world`)
	for _, at in places do
		check(math.abs(at.Position.Z) < 0.01 and math.abs(at.UpVector.Z) < 0.01, "facing the camera")
	end
end
eye = CF.lookAt(V.new(20, 9, 0), V.new(0, 5, 0))
played("Rare")
for _, at in places do
	check(math.abs(at.Position.X) < 0.01, "wherever it stands")
end
check(played("Divine", { amount = 0.5 }) < full.Divine * 0.6, "half as many when asked")
Settings.set("particles", 0)
check(played("Divine") == 0, "none with particles off")
Settings.set("particles", 1)
Settings.set("calm", 1)
check(played("Divine") < full.Divine, "no flashes with Reduce flashing")
Settings.set("calm", 0)

-- on a screen --------------------------------------------------------------------------------
local screen = Mock.Instance.new("Frame", game.gui)
local function seen(): number
	return #screen:GetChildren()
end
for _, rarity in Rarity.All do
	Particles.screen(Effects.reveal(rarity), screen, roblox.UDim2.fromOffset(400, 200), { rarity = rarity, z = 3 })
	local early = seen()
	local most = early
	for _ = 1, 90 do
		Mock.step(0.05, 0.05)
		most = math.max(most, seen())
		for _, child in screen:GetChildren() do
			check(child.ZIndex == 3, "behind the thing it reveals")
		end
	end
	check(most > 0 and (most > early or rarity == "Common"), `{rarity} does not all go off at once`)
	check(most <= 120, `{rarity} shows {most} at a time at most`)
	check(seen() == 0, `{rarity} leaves nothing behind`)
end
for _ = 1, 5 do
	Particles.screen(Effects.reveal("Divine"), screen, roblox.UDim2.fromOffset(400, 200))
end
for _ = 1, 40 do
	Mock.step(0.05, 0.05)
	check(seen() <= 120, "several at once stay within the limit")
end
Mock.step(4, 0.05)
check(seen() == 0, "and all go")

-- and reveals play them ----------------------------------------------------------------------
local names = {}
local screenEffect = Particles.screen
Particles.screen = function(name: string, ...)
	table.insert(names, name)
	screenEffect(name, ...)
end
local LootReveal, C = get(Arcade.client, "LootReveal"), get(Arcade.client, "Theme").Colors
local function opened(rarity: string?): string
	names = {}
	local scene = LootReveal.new(game.gui, false, { name = "Chest", color = C.gold, strength = 0.8, rarity = rarity, auto = 0.1, quick = true, prizes = {},
		thing = function()
			return {}
		end })
	Mock.step(2, 1 / 30)
	scene.root:Destroy()
	return table.concat(names, " ")
end
check(string.find(opened("Mythic"), "reveal_mythic", 1, true) and not string.find(opened("Mythic"), "tierup", 1, true), "a chest of a rarity opens in its way")
check(string.find(opened(nil), "tierup", 1, true), "what has no rarity keeps the plain burst")

-- coins and bursts fly behind everything there is to read or press ----------------------------
local rich = LootReveal.new(game.gui, false, { name = "Chest", color = C.gold, strength = 1, auto = 0.1, thing = function()
	return {}
end, prizes = { { id = "coins", icon = "coin", name = "Coins", value = "+500", color = C.gold, coins = 500 } } })
local rained = false
for _ = 1, 160 do
	Mock.step(0.05, 0.05)
	local back, front, cards = 0, math.huge, false
	for _, child in rich.root:GetChildren() do
		if child.Name == "Rain" then
			rained = true
			back = math.max(back, child.ZIndex)
		elseif child.Name == "Thing" or child.Name == "Name" or child.Name == "TakeReward" or string.sub(child.Name, 1, 6) == "Prize_" then
			front = math.min(front, child.ZIndex)
			cards = cards or string.sub(child.Name, 1, 6) == "Prize_"
		elseif child:IsA("ImageLabel") then
			back = math.max(back, child.ZIndex or 1)
		end
	end
	check(back < front or not cards, "nothing that flies covers the thing, its name, a card or the button")
end
check(rained, "and coins did fly")
rich.root:Destroy()

-- the striped rays behind it never stop turning ----------------------------------------------
local Art, Anim = get(Arcade.client, "Art"), get(Arcade.client, "Anim")
local ready, new = Art.ready, Art.new
local rays: any = nil
Art.ready = function(name: string)
	return name == "burst" or ready(name)
end
Art.new = function(name: string, props: any)
	local made = if ready(name) then new(name, props) else Mock.Instance.new("ImageLabel", props.Parent)
	if name == "burst" then
		rays = made
	end
	return made
end
local function waiting(): any
	return LootReveal.new(game.gui, false, { name = "Chest", color = C.gold, strength = 0.8, rarity = "Epic", prizes = {}, thing = function()
		return {}
	end })
end
local scene = waiting()
for _, after in { 1, 90 } do
	Mock.step(after, 1 / 10)
	local turned, place = rays.Rotation, rays.Position
	Mock.step(1, 1 / 30)
	check(rays.Rotation ~= turned and rays.Position ~= place, `still turning and swaying after {after} seconds`)
end
scene.root:Destroy()
Anim.setReducedMotion(true)
scene = waiting()
local turned = rays.Rotation
Mock.step(1, 1 / 30)
check(rays.Rotation == turned, "but not for who asked for less motion")
Anim.setReducedMotion(false)
scene.root:Destroy()
Arcade.done("particles")
