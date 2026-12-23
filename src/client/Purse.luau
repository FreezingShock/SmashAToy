-- The coin counter in the top right corner: it counts up as sold coins land on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local CoinFly = require(script.Parent.CoinFly)
local Fx = require(script.Parent.Fx)
local HudParts = require(script.Parent.HudParts)
local Particles = require(script.Parent.Particles)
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
local thrown = 0 -- what the running show started with, to know how far it is
local show = 0 -- how big it is, 0 to 1
local lastTick, lastSpark = 0, 0

-- the counter's coin pile, worked out from the layout so a sliding counter does not matter
local function pileAt(width: number): Vector2
	local corner = layout.corner
	return Vector2.new(width - corner.right - corner.width + corner.height * 0.7, corner.top + corner.height / 2)
end

local function spark(name: string, scale: number)
	local at = pileAt(0)
	Particles.screen(name, page, UDim2.new(1, at.X, 0, at.Y), { scale = scale })
end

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
		spark("purse_full", 0.7 + 0.8 * show)
		thrown = 0
		landed()
	elseif now - lastTick >= 0.06 then
		lastTick = now
		Anim.punch(wallet, 1.07)
		Fx.play("coin_tick", 1 + 0.6 * (1 - pending / math.max(1, thrown)))
		if now - lastSpark >= 0.18 then
			lastSpark = now
			spark("purse_coin", 1)
		end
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
	pending, thrown = 0, 0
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

export type Sale = {
	size: number, -- how big a show, 0 to 1 (CoinFlight.size)
	wait: number, -- seconds before the first coin
	share: number, -- the Particles setting
	scale: number, -- the screen's UIScale
}

-- Coins burst from the middle of the screen, rain down, and the counter ticks up as they land.
-- Returns true if any coins were thrown.
function Purse.throw(earned: number, total: number?, sale: Sale): boolean
	local camera = Workspace.CurrentCamera.ViewportSize
	local real = if page.AbsoluteSize.X > 0 then page.AbsoluteSize else camera
	local screen = Vector2.new(real.X / sale.scale, real.Y / sale.scale)
	local worth = CoinFly.throw(earned, { screen = screen, to = pileAt(screen.X), phone = compact, size = sale.size, share = sale.share, wait = sale.wait })
	if worth <= 0 then
		return false
	end
	known = total or known + earned
	pending += worth
	thrown, show = pending, sale.size
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	return true
end

return Purse
