-- The coins that burst out after a sale and fly into the counter. The paths are in
-- shared/CoinFlight; this draws them with a pool of coin icons that are used again and again,
-- moved by one connection. Hud.luau puts the layer under the counter, so coins slide in behind it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CoinFlight = require(Shared:WaitForChild("CoinFlight"))

local Icons = require(script.Parent.Icons)

local CoinFly = {}

local SLOW_FRAME = 1 / 38 -- an average frame longer than this halves the shower

type Flying = { coin: CoinFlight.Coin, icon: GuiObject, age: number }

local layer: Frame? = nil
local coins: { Flying } = {}
local spare: { GuiObject } = {}
local frame = 1 / 60 -- seconds, smoothed
local size = 44
local connection: RBXScriptConnection? = nil

-- called with what the coins that just landed are worth, and whether they were the last
local landed: (number, boolean) -> () = function() end

local function put(icon: GuiObject)
	icon.Visible = false
	table.insert(spare, icon)
end

local function step(dt: number)
	frame += (math.min(dt, 0.2) - frame) * 0.1
	if #coins == 0 then
		return
	end
	local worth, any = 0, false
	for i = #coins, 1, -1 do
		local flying = coins[i]
		flying.age += dt
		if flying.age >= flying.coin.arrives then
			worth += flying.coin.share
			any = true
			put(flying.icon)
			table.remove(coins, i)
		else
			local x, y, scale, wide = CoinFlight.at(flying.coin, flying.age)
			local side = size * scale
			flying.icon.Position = UDim2.fromOffset(x, y)
			flying.icon.Size = UDim2.fromOffset(side * wide, side)
		end
	end
	if any then
		landed(worth, #coins == 0)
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

function CoinFly.flying(): number
	return #coins
end

-- Throws coins worth `amount` from `from` into `to`, both in the layer's own units. Returns what
-- they are worth, which is 0 when nothing could be thrown. `share` below 1 throws fewer coins.
function CoinFly.throw(amount: number, from: Vector2, to: Vector2, phone: boolean, reach: number, share: number): number
	if not layer then
		return 0
	end
	local cap = if phone then CoinFlight.MAX_PHONE else CoinFlight.MAX
	if frame > SLOW_FRAME then
		cap = math.floor(cap / 2)
	end
	-- a second sale mid-flight shares the same limit
	cap = math.max(4, math.min(math.floor(cap * share), cap - #coins))
	size = if phone then 30 else 46
	local plan = CoinFlight.plan(amount, cap, from.X, from.Y, to.X, to.Y, reach, math.random)
	local worth = 0
	for _, coin in plan do
		local icon = table.remove(spare)
		if not icon then
			icon = Icons.new("coin", size, layer)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		icon.Position = UDim2.fromOffset(from.X, from.Y)
		icon.Size = UDim2.fromOffset(0, 0)
		icon.Visible = true
		table.insert(coins, { coin = coin, icon = icon, age = 0 })
		worth += coin.share
	end
	return worth
end

-- drops every coin in the air; the caller shows the real total
function CoinFly.cancel()
	for _, flying in coins do
		put(flying.icon)
	end
	table.clear(coins)
end

return CoinFly
