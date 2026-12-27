-- What a sale looks like in the world: the parts leave the player's bag in the colors they were picked
-- up in, land on the counter, and coins burst out of it and fly back to the player, with coins falling
-- round them while the screen's own rain (CoinFly) runs. Only the seller sees it, and nothing here stops them walking.
-- One loop, only while something flies; its parts are used again and again and moved together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinFlight = require(Shared:WaitForChild("CoinFlight"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)

local SaleShow = {}

local GOODS, COINS = 26, 40 -- the most parts in the air on a computer; phones get half
local THROW, BACK = 0.34, 0.55 -- seconds a part takes to the counter, and a coin back to the player
local GOLD = { Color3.fromRGB(255, 205, 66), Color3.fromRGB(255, 184, 40), Color3.fromRGB(255, 226, 120) }
local REMEMBERED = 24 -- colors of the parts picked up last
local FAR = 60 -- studs: a counter further off than this is not in view, so nothing flies to it
local PARKED = CFrame.new(0, -220, 0)

type Flier = { part: Part, coin: boolean, from: Vector3, starts: number, length: number, high: number, side: Vector3, turn: Vector3 }

local colors: { Color3 } = {}
local nextColor = 1
local fliers: { Flier } = {}
local spareGoods: { Part }, spareCoins: { Part } = {}, {}
local clock = 0
local counter = Vector3.zero -- where goods land
local landings = 0
local aura: Particles.Handle? = nil
local auraEnds = 0
local bursts: { { at: number, scale: number, first: boolean } } = {}
local connection: RBXScriptConnection? = nil
local folder: Folder? = nil

-- a part went into the bag; the sale throws these colors
function SaleShow.saw(color: Color3)
	colors[nextColor] = color
	nextColor = nextColor % REMEMBERED + 1
end

local function rootPart(): BasePart?
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function take(coin: boolean): Part
	local spare = if coin then spareCoins else spareGoods
	local part = table.remove(spare)
	if not part then
		local made = Instance.new("Part")
		made.Name = if coin then "SaleCoin" else "SalePart"
		made.Anchored, made.CanCollide, made.CanTouch, made.CanQuery, made.CastShadow = true, false, false, false, false
		made.TopSurface, made.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if coin then
			made.Shape = Enum.PartType.Cylinder
			made.Size = Vector3.new(0.16, 0.8, 0.8)
			made.Material, made.Reflectance = Enum.Material.SmoothPlastic, 0.12
		end
		part = made
	end
	if not folder or not folder.Parent then
		local home = Instance.new("Folder")
		home.Name = "SaleShow"
		home.Parent = Workspace
		folder = home
	end
	local out = part :: Part
	out.CFrame = PARKED
	out.Parent = folder
	return out
end

local function drop(flier: Flier)
	flier.part.Parent = nil
	table.insert(if flier.coin then spareCoins else spareGoods, flier.part)
end

local function throw(coin: boolean, from: Vector3, starts: number)
	local part = take(coin)
	if coin then
		part.Color = GOLD[math.random(#GOLD)]
	else
		part.Color = if #colors > 0 then colors[math.random(#colors)] else GOLD[1]
		part.Size = Vector3.one * (0.45 + math.random() * 0.4)
	end
	table.insert(fliers, {
		part = part, coin = coin, from = from, starts = starts,
		length = (if coin then BACK else THROW) * (0.85 + math.random() * 0.35),
		high = if coin then 4 + math.random() * 5 else 2 + math.random() * 2.5,
		side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * (if coin then 9 else 3),
		turn = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 24,
	})
end

local function stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

local function landedOne(flier: Flier, at: Vector3)
	if flier.coin then
		Particles.play("sale_catch", at)
		return
	end
	landings += 1
	if landings % 2 == 1 then
		Particles.play("sale_part", at, { color = flier.part.Color })
		Fx.play("pickup", math.min(1.9, 0.9 * 2 ^ (landings / 14)), nil, 0.7)
	end
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function step(dt: number)
	clock += dt
	local root = rootPart()
	local player = if root then root.Position else counter
	table.clear(parts)
	table.clear(frames)
	for i = #fliers, 1, -1 do
		local flier = fliers[i]
		local p = (clock - flier.starts) / flier.length
		if p < 0 then
			continue
		end
		-- a coin follows the player, who may be walking off
		local to = if flier.coin then player else counter
		if p >= 1 then
			landedOne(flier, to)
			drop(flier)
			fliers[i] = fliers[#fliers]
			fliers[#fliers] = nil
			continue
		end
		local arc = 4 * p * (1 - p)
		local s = if flier.coin then p * p * (3 - 2 * p) else p
		local at = flier.from:Lerp(to, s) + Vector3.new(0, flier.high * arc, 0) + flier.side * arc
		local turn = flier.turn * p
		table.insert(parts, flier.part)
		table.insert(frames, CFrame.new(at) * CFrame.Angles(turn.X, turn.Y, turn.Z))
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for i = #bursts, 1, -1 do
		local burst = bursts[i]
		if clock >= burst.at then
			table.remove(bursts, i)
			Particles.play(if burst.first then "sale_burst" else "sale_fountain", counter, { scale = burst.scale })
			if burst.first then
				Fx.shake(0.35 * burst.scale)
			end
		end
	end
	if aura and clock >= auraEnds then
		aura.stop(aura)
		aura = nil
	end
	if #fliers == 0 and #bursts == 0 and not aura then
		stop()
	end
end

-- Shows a sale. `at` is where the parts go, `size` is from CoinFlight.size. Returns the seconds until the
-- counter pays out, when the coins on screen should start.
function SaleShow.play(at: Vector3?, size: number): number
	local setting = Settings.get("particles")
	local root = rootPart()
	if not root or setting <= 0 or size <= 0 then
		return 0
	end
	local here = root.Position
	if not at or (at - here).Magnitude > FAR then
		Particles.play("sale_catch", here)
		return 0
	end
	-- onto the counter, not into the prompt in front of it
	local way = (at - here) * Vector3.new(1, 0, 1)
	counter = at + Vector3.new(0, 0.6, 0) + (if way.Magnitude > 0.1 then way.Unit * 1.5 else Vector3.zero)
	if Anim.reduced() then
		Particles.play("sale_burst", counter, { scale = 0.7 })
		return 0
	end
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local share = setting * (if phone then 0.5 else 1)
	landings = 0
	-- a sale on top of a running one keeps to the same limits
	local free = math.max(0, math.floor((GOODS + COINS) * share) - #fliers)
	local goods = math.min(free, math.ceil((5 + (GOODS - 5) * size) * share))
	if goods > 0 then
		Fx.play("sale_pour")
	end
	for i = 1, goods do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2
		throw(false, here + Vector3.new(0, 0.6, 0) + jitter, clock + (i - 1) / goods * (0.12 + 0.3 * size))
	end
	local pays = THROW * 0.85
	local lasts = CoinFlight.rainTime(size)
	local coins = math.min(free - goods, math.ceil((6 + (COINS - 6) * size) * share))
	for i = 1, coins do
		throw(true, counter, clock + pays + (i - 1) / coins * lasts * 0.7)
	end
	table.clear(bursts)
	table.insert(bursts, { at = clock + pays, scale = 0.7 + 0.6 * size, first = true })
	for i = 1, math.floor(size * 5) do -- a big sale keeps gushing
		table.insert(bursts, { at = clock + pays + i * 0.4, scale = 0.8 + 0.3 * size, first = false })
	end
	if aura then
		aura.stop(aura)
	end
	aura = Particles.attach("sale_rain", root, { amount = (0.35 + 0.65 * size) * (if phone then 0.5 else 1) })
	auraEnds = clock + pays + lasts
	if not connection then
		connection = RunService.RenderStepped:Connect(step)
	end
	return pays
end

-- parts in the air, for the tests
function SaleShow.flying(): number
	return #fliers
end

return SaleShow
