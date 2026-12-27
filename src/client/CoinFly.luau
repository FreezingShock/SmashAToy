-- The coins that burst out, rain down and fly into the counter after a sale. The paths are in
-- shared/CoinFlight; this draws them with a pool of coin icons that are used again and again, moved by
-- one connection. Hud.luau puts the layer under the counter, so coins slide in behind it.
--
-- A sale is a queue: each coin gets a picture only when its turn comes. When frames run slow, or too
-- many are on screen, a coin whose turn it is hands its worth to the next one instead of appearing. So
-- the show thins out while it runs, and the counter still ends on the exact total.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinFlight = require(Shared:WaitForChild("CoinFlight"))

local Icons = require(script.Parent.Icons)

local CoinFly = {}

local SLOW_FRAME, FAST_FRAME = 1 / 38, 1 / 52 -- average frames that thin the show, and that fill it again
local LEAST = 0.3 -- of the live limit, however slow it gets

type Flying = { coin: CoinFlight.Coin, icon: GuiObject, started: number, w: number, h: number }

local layer: Frame? = nil
local coins: { Flying } = {}
local queue: { CoinFlight.Coin } = {} -- not on screen yet, in order
local turn = 1 -- the next one in the queue
local opens = 0 -- the clock when the queue's sale began
local carry = 0 -- worth handed on by coins that never appeared
local spare: { GuiObject } = {}
local clock = 0
local frame = 1 / 60 -- seconds, smoothed
local room = 1 -- share of the live limit in use
local live = CoinFlight.Desktop.live
local size = 44
local connection: RBXScriptConnection? = nil

-- called with what the coins that just landed are worth, and whether they were the last
local landed: (number, boolean) -> () = function() end

local function put(icon: GuiObject)
	icon.Visible = false
	table.insert(spare, icon)
end

local function show(coin: CoinFlight.Coin, started: number)
	local icon = table.remove(spare)
	if not icon then
		icon = Icons.new("coin", size, layer)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
	end
	-- further coins are darker and behind
	icon.ZIndex = if coin.depth < 0.75 then 1 else 2
	if icon:IsA("ImageLabel") then
		local light = math.min(1, 0.62 + 0.45 * coin.depth)
		icon.ImageColor3 = Color3.new(light, light, light)
	end
	icon.Position = UDim2.fromOffset(coin.x0, coin.y0)
	icon.Size = UDim2.fromOffset(0, 0)
	icon.Visible = true
	table.insert(coins, { coin = coin, icon = icon, started = started, w = 0, h = 0 })
end

local function start()
	local limit = math.floor(live * room)
	while turn <= #queue do
		local coin = queue[turn]
		local at = opens + coin.born
		if at > clock then
			return
		end
		turn += 1
		-- the last one always shows, with everything that was handed on
		if #coins >= limit and turn <= #queue then
			carry += coin.share
		else
			coin.share += carry
			carry = 0
			show(coin, at)
		end
	end
end

local function step(dt: number)
	frame += (math.min(dt, 0.2) - frame) * 0.1
	if CoinFly.flying() == 0 then
		return
	end
	clock += dt
	if frame > SLOW_FRAME then
		room = math.max(LEAST, room - dt * 1.5)
	elseif frame < FAST_FRAME then
		room = math.min(1, room + dt * 0.5)
	end
	start()
	local worth, any = 0, false
	for i = #coins, 1, -1 do
		local flying = coins[i]
		local age = clock - flying.started
		if age >= flying.coin.arrives then
			worth += flying.coin.share
			any = true
			put(flying.icon)
			coins[i] = coins[#coins]
			coins[#coins] = nil
		else
			local x, y, scale, wide = CoinFlight.at(flying.coin, age)
			flying.icon.Position = UDim2.fromOffset(x, y)
			-- a new size costs a layout, so only in steps of two pixels
			local h = math.floor(size * scale / 2 + 0.5) * 2
			local w = math.floor(size * scale * wide / 2 + 0.5) * 2
			if w ~= flying.w or h ~= flying.h then
				flying.w, flying.h = w, h
				flying.icon.Size = UDim2.fromOffset(w, h)
			end
		end
	end
	if any then
		landed(worth, CoinFly.flying() == 0)
	end
end

-- a new layer for a new screen build. `onLand` hears about coins reaching the counter.
function CoinFly.make(parent: Instance, zindex: number, onLand: (number, boolean) -> ())
	CoinFly.cancel()
	table.clear(spare) -- they belonged to the old layer
	layer = Instance.new("Frame")
	local made = layer :: Frame
	made.Name = "Coinflight"
	made.BackgroundTransparency = 1
	made.Size = UDim2.fromScale(1, 1)
	made.ZIndex = zindex
	made.Parent = parent
	landed = onLand
	if not connection then
		connection = RunService.RenderStepped:Connect(step)
	end
end

-- coins on screen and still to come
function CoinFly.flying(): number
	return #coins + #queue - turn + 1
end

function CoinFly.visible(): number
	return #coins
end

export type Throw = {
	screen: Vector2, -- the layer's size, in its own units
	to: Vector2, -- the counter
	phone: boolean,
	size: number, -- 0 to 1, from CoinFlight.size
	share: number, -- the Particles setting: below 1 throws fewer
	wait: number, -- seconds before the first coin
}

-- Throws coins worth `amount`. Returns what they are worth, which is 0 when nothing could be thrown.
function CoinFly.throw(amount: number, how: Throw): number
	if not layer or amount < 1 then
		return 0
	end
	-- what an earlier sale still had waiting comes with this one's first coin
	for i = turn, #queue do
		carry += queue[i].share
	end
	local limits = if how.phone then CoinFlight.Phone else CoinFlight.Desktop
	live = math.max(8, math.floor(limits.live * how.share))
	if #coins == 0 then
		room = if frame > SLOW_FRAME then 0.5 else 1
	end
	size = if how.phone then 32 else 50
	local count = CoinFlight.count(amount, how.size, math.max(8, math.floor(limits.total * how.share)))
	queue = CoinFlight.plan(amount, how.size, count, live, how.screen.X, how.screen.Y, how.to.X, how.to.Y, math.random)
	turn = 1
	opens = clock + how.wait
	return math.floor(amount)
end

-- drops every coin; the caller shows the real total
function CoinFly.cancel()
	for _, flying in coins do
		put(flying.icon)
	end
	table.clear(coins)
	queue, turn, carry = {}, 1, 0
end

return CoinFly
