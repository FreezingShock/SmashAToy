-- lune run tests/impacts
-- What a hit shows: its number, its burst and the blocks round it, and that all of it stays within limits.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")

local V, CF, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local check = Arcade.check
local function get(where: any, name: string): any
	return Mock.require(where:FindFirstChild(name))
end
local Impacts, Tools, Effects = get(Arcade.shared, "Impacts"), get(Arcade.shared, "Tools"), get(Arcade.shared, "Effects")

-- the data ------------------------------------------------------------------------------------
for _, tool in Tools.List do
	local look = Impacts.Looks[tool.id]
	check(look, `{tool.id} has its own look`)
	check(Effects.List[look.effect], `{tool.id}'s burst exists`)
	check(look.hold + Impacts.Out < 2, `{tool.id}'s number does not hang about`)
end
check(Impacts.percent(0.284) == "-28%" and Impacts.percent(0.02) == "-2%" and Impacts.percent(0.0345) == "-3.5%", "percentages read simply")
check(Impacts.percent(0.0004) == "-0.04%" and Impacts.percent(0.0000001) == "-0.01%", "a tiny hit never says 0")
check(Impacts.percent(1) == "-100%", "nor more than the toy")
local last = -1
for share = 0, 1, 0.01 do
	local force = Impacts.force(share, 0.5)
	check(force >= last and force <= 1, "a bigger bite hits harder")
	last = force
end
check(Impacts.force(0.02, 3) > Impacts.force(0.02, 0.15), "a heavy weapon hits harder for the same bite")
for t = 0, 1.2, 1 / 120 do
	local scale, _, _, clear = Impacts.pose(t, 0.7, 1, 1, false)
	check(scale > 0 and scale < 1.7 and clear >= 0 and clear <= 1, "the number stays a sensible size")
	check((Impacts.pose(t, 0.7, 1, 1, true)) == 1, "and does not jump with Reduce Motion")
end

check(Impacts.glare(40, 10) == 1, "an ordinary hit from the normal view glows in full")
check(Impacts.glare(9, 10) < 0.5 and Impacts.glare(9, 240) < Impacts.glare(9, 10), "less close up, and less again when a lot breaks off")
check(Impacts.glow(0, Impacts.glare(9, 240)) > 0.75 and Impacts.glow(Impacts.Glow, 0.3) == 1, "the toy shows through")

-- on screen ------------------------------------------------------------------------------------
local players = Mock.game:GetService("Players")
local me = Mock.Instance.new("Player")
rawget(me, "_props").UserId = 1
Mock.Instance.new("PlayerGui", me)
me.Parent = players
Mock.localPlayer = me
rawget(players, "_props").LocalPlayer = me
local plot = Mock.Instance.new("Model", Mock.Instance.new("Folder", Mock.workspace))
plot.Parent.Name = "Factories"
plot:SetAttribute("Owner", 1)
local toyFolder = Mock.Instance.new("Folder", plot)
toyFolder.Name = "Toy"
local toy = Mock.Instance.new("Model", toyFolder)
local body = Mock.Instance.new("Model", toy)
body.Name = "Body"
for x = -3, 3 do
	for y = 0, 6 do
		local part = Mock.Instance.new("Part", body)
		part.Size, part.CFrame, part.Transparency = V.one, CF.new(x, y, 0), 0
	end
end
Mock.workspace.CurrentCamera.CFrame = CF.lookAt(V.new(0, 5, 20), V.new(0, 3, 0))
local Impact, PriceTag, Anim, Settings = get(Arcade.client, "Impact"), get(Arcade.client, "PriceTag"), get(Arcade.client, "Anim"), get(Arcade.client, "Settings")
PriceTag.setRate(2)
local function hit(id: string, more: { [string]: any }?)
	local data: { [string]: any } = { position = V.new(0, 3, 0.5), color = Color3.new(1, 0, 0), count = 12, share = 0.12, worth = 20 }
	for key, value in more or {} do
		data[key] = value
	end
	Impact.hit(Tools.get(id), data)
end
local function settle(seconds: number)
	for _ = 1, math.ceil(seconds * 60) do
		Mock.step(1 / 60, 1 / 60)
	end
end

hit("bat")
Mock.step(1 / 60, 1 / 60)
local shown = Impact.shown()
check(#shown == 1 and shown[1].percent.Text == "-12%", "a hit says what it took off the toy")
check(shown[1].coins.Text == "40", "and what the voxels sell for now, bonuses in")
local camera = Mock.workspace.CurrentCamera
local struck, hung = camera:WorldToViewportPoint(V.new(0, 3, 0.5)), camera:WorldToViewportPoint(shown[1].at.WorldPosition)
check(math.abs(struck.X - hung.X) < 0.5 and math.abs(struck.Y - hung.Y) < 0.5, "right where the weapon hit, as the camera sees it")
check(hung.Z < struck.Z - 5, "and in front of the toy")
check(Impact.stats().blocks > 10, "blocks light up and burst round it")
check(not shown[1].extra.Visible, "an ordinary hit is not a double one")
settle(2)
check(Impact.stats().showing == 0 and Impact.stats().blocks == 0 and Impact.stats().running == 0, "then it is all gone and nothing keeps running")

hit("hammer", { big = true })
check(Impact.shown()[1].extra.Visible, "a double hit says so")
settle(2)

hit("nunchucks")
settle(0.25)
hit("nunchucks", { share = 0.03 })
settle(0.1)
shown = Impact.shown()
check(#shown == 2, "each whack has its own number")
settle(2)

for _ = 1, 4 do
	hit("saw", { share = 0.01, worth = 1 })
	settle(0.15)
end
shown = Impact.shown()
check(#shown == 1 and shown[1].percent.Text == "-4%" and shown[1].coins.Text == "8", "a held weapon's number counts up")
settle(2)

hit("bat", { who = me })
check(#Impact.shown() == 0, "somebody else's hit has no number")
hit("bat", { count = 0, share = 0, worth = 0 })
check(#Impact.shown() == 0, "nor does a hit that took nothing")
settle(2)

for i = 1, 60 do
	hit(if i % 2 == 0 then "nuke" else "bat")
	Mock.step(1 / 60, 1 / 60)
end
local stats = Impact.stats()
check(stats.numbers <= 5 and stats.made <= 80, "a storm of hits stays within the limits")
settle(3)
check(Impact.stats().running == 0, "and clears up")

-- a Colossal toy, and the camera swings round to its far side while the number is up
do
	local block = Mock.Instance.new("Part", body)
	block.Size, block.CFrame, block.Transparency = V.new(27, 28, 27), CF.new(0, 14, -13), 0
	local view = camera.CFrame
	hit("bat")
	Mock.step(1 / 60, 1 / 60)
	for _, eye in { V.new(0, 9, 28), V.new(34, 12, -13), V.new(4, 10, -50), V.new(-36, 8, -20) } do
		camera.CFrame = CF.lookAt(eye, V.new(0, 5, -13))
		Mock.step(1 / 60, 1 / 60)
		local number = Impact.shown()[1]
		local at, half = number.at.WorldPosition - block.Position, block.Size / 2
		check(math.abs(at.X) > half.X or math.abs(at.Y) > half.Y or math.abs(at.Z) > half.Z, "the number is never inside the toy")
		local towards = eye - number.at.WorldPosition
		check(Impacts.wayOut(number.at.WorldPosition, towards.Unit, block.Position - half, block.Position + half) == 0, "nor behind it")
		local a, b = camera:WorldToViewportPoint(number.spot), camera:WorldToViewportPoint(number.at.WorldPosition)
		check((a - b).Magnitude > 1 and math.abs(a.X - b.X) < 0.5 and math.abs(a.Y - b.Y) < 0.5, "and still points at the hit")
	end
	camera.CFrame = view
	block:Destroy()
	settle(2)
end

-- the SMASHED banner covers the top middle: a number there comes down from under it
local Popups = get(Arcade.client, "Popups")
local spotted = Popups.bannerSpot
hit("nuke")
settle(0.6)
local before = Impact.shown()[1].body.Position.Y.Offset
Popups.bannerSpot = function()
	return 360, 920, 330
end
settle(0.5)
local number = Impact.shown()[1]
local at = Mock.workspace.CurrentCamera:WorldToViewportPoint(number.spot)
check(number.body.Position.Y.Offset > before, "it moves down for the banner")
check(at.Y + number.body.Position.Y.Offset - number.tall / 2 >= 330, "until all of it is clear")
Popups.bannerSpot = spotted
settle(2)

-- the guide card covers the bottom middle: in a small window a number there stays above it
local Quest = get(Arcade.client, "Quest")
local carded = Quest.spot
hit("nuke")
settle(0.6)
number = Impact.shown()[1]
at = Mock.workspace.CurrentCamera:WorldToViewportPoint(number.spot)
local free = number.body.Position.Y.Offset
local top = at.Y + free + number.tall / 2 -- through the coins
Quest.spot = function()
	return at.X + 2000, at.X + 2400, top
end
Mock.step(1 / 60, 1 / 60)
check(math.abs(number.body.Position.Y.Offset - free) < 3, "a card off to the side moves nothing")
Quest.spot = function()
	return at.X - 200, at.X + 200, top
end
Mock.step(1 / 60, 1 / 60)
check(at.Y + number.body.Position.Y.Offset + number.tall * 1.05 <= top, "a number over the guide card moves up until all of it is clear")
Quest.spot = carded
settle(2)

Anim.setReducedMotion(true)
hit("bat")
Mock.step(1 / 60, 1 / 60)
check(Impact.shown()[1].scale.Scale == 1 and Impact.shown()[1].body.Rotation == 0, "Reduce Motion: the number just appears")
settle(2)
Anim.setReducedMotion(false)
Arcade.done("impacts")
