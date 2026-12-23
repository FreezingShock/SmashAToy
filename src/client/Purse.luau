-- The coin counter in the top right corner: it counts up as sold coins land on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local CoinFly = require(script.Parent.CoinFly)
local Fx = require(script.Parent.Fx)
local HudParts = require(script.Parent.HudParts)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)

local Purse = {}

local coins: TextLabel
local wallet: Frame
local page: Frame
local layout: HudLayout.Layout
local compact = false
local landed: () -> () = function() end
local known = 0 -- the coins the server last told us about
local pending = 0 -- of those, the coins still in the air, not on the counter yet
local lastTick = 0

-- coins reaching the counter: it ticks up, bumps and clinks, higher as the shower goes on
local function onCoins(worth: number, last: boolean)
	pending = if last then 0 else math.max(0, pending - worth)
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	local now = os.clock()
	if last then
		Anim.punch(wallet, 1.16)
		local pile = coins.Parent and coins.Parent:FindFirstChildOfClass("ImageLabel")
		if pile then
			Anim.wiggle(pile)
		end
		Fx.play("coin_total")
		landed()
	elseif now - lastTick >= 0.06 then
		lastTick = now
		Anim.punch(wallet, 1.07)
		Fx.play("coin_tick", 1 + 0.47 * (1 - pending / math.max(1, known)))
	end
end

-- builds the corner on `parent`; `onLanded` runs when the last coin of a sale is in
function Purse.make(parent: Frame, fitted: HudLayout.Layout, small: boolean, onLanded: () -> ()): Frame
	page, layout, compact, landed = parent, fitted, small, onLanded
	local corner = layout.corner
	local purse = Ui.clear({ Name = "Corner", ZIndex = 28, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -corner.right, 0, corner.top),
		Size = UDim2.fromOffset(corner.width + corner.gap + corner.gear, corner.height), Parent = page })
	CoinFly.make(page, 27, onCoins)
	wallet, coins = HudParts.wallet(purse, layout)
	wallet.AnchorPoint = Vector2.new(1, 0)
	wallet.Position = UDim2.fromScale(1, 0)
	Tooltip.attach(wallet, Tips.coins, { side = "bottom", tap = true })
	return purse
end

-- the coin counter itself; the settings gear beside it always shows
function Purse.show(on: boolean)
	wallet.Visible = on
end

function Purse.draw(total: number)
	known = total
	if CoinFly.flying() > 0 then
		Anim.set(coins, math.max(0, known - pending), Ui.number)
	else
		Ui.setCoins(coins, known)
	end
end

-- drops the coins in the air: before the screen is rebuilt
function Purse.reset()
	CoinFly.cancel()
	pending = 0
end

-- the counter is about to be covered, so flying coins count at once
function Purse.settle()
	if CoinFly.flying() > 0 then
		Purse.reset()
		Anim.set(coins, known, Ui.number)
	end
end

function Purse.flying(): boolean
	return CoinFly.flying() > 0
end

-- Coins burst from the middle of the screen and the counter ticks up as they land.
-- `scale` is the screen's UIScale. Returns true if any coins were thrown.
function Purse.throw(earned: number, total: number?, amount: number, scale: number): boolean
	local camera = Workspace.CurrentCamera.ViewportSize
	local real = if page.AbsoluteSize.X > 0 then page.AbsoluteSize else camera
	local width, height = real.X / scale, real.Y / scale
	local corner = layout.corner
	-- the counter's coin pile, worked out from the layout so a sliding counter does not matter
	local to = Vector2.new(width - corner.right - corner.width + corner.height * 0.7, corner.top + corner.height / 2)
	local thrown = CoinFly.throw(earned, Vector2.new(width / 2, height / 2), to, compact, height * 0.42, amount)
	if thrown <= 0 then
		return false
	end
	known = total or known + earned
	pending += thrown
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	return true
end

return Purse
