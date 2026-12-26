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
local Pixel = require(script.Parent.Pixel)
local PriceTag = require(script.Parent.PriceTag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)

local C = Theme.Colors

local Purse = {}

local coins: TextLabel
local wallet: GuiObject
local page: Frame
local layout: HudLayout.Layout
local compact = false
local landed: () -> () = function() end
local known = 0 -- the coins the server last told us about
local pending = 0 -- of those, the coins still in the air, not on the counter yet
local held: number? = nil -- the number stays at this until the coins it waits for are thrown
local thrown = 0 -- what the running show started with, to know how far it is
local show = 0 -- how big it is, 0 to 1
local lastTick, lastSpark = 0, 0
local plate: any
local seen = false -- the first total is not news
-- "+500" or "-120" on the counter's top edge
local chip: any
local change, changed = 0, 0 -- what it adds up to, and the newest change

-- the counter's coin pile, worked out from the layout so a sliding counter does not matter
local function pileAt(width: number): Vector2
	local corner = layout.corner
	return Vector2.new(width - corner.right - corner.width + corner.height / 2, corner.top + corner.height / 2)
end

local function spark(name: string, scale: number)
	local at = pileAt(0)
	Particles.screen(name, page, UDim2.new(1, at.X, 0, at.Y), { scale = scale })
end

-- beside the counter, not in it: what is in "Coins" is read as the number
local function makeChip(purse: Frame, left: number, height: number)
	local small = height < 50
	local high = if small then 16 else 22
	-- on the counter's top edge; a phone has no room above it, so there it hangs under the gear
	local root = Ui.clear({ Name = "Change", AnchorPoint = if small then Vector2.new(1, 0) else Vector2.new(0, 0.5),
		Position = if small then UDim2.fromOffset(left - 2, height) else UDim2.fromOffset(left + height - 4, 3),
		Size = UDim2.fromOffset(0, high), ZIndex = 9, Visible = false, Parent = purse })
	Pixel.box({ Size = UDim2.fromScale(1, 1), Parent = root }, C.ink, 2)
	local _, set = Pixel.box({ Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), Parent = root }, C.green, 2, { 1 })
	local words = Ui.text({ Name = "Delta", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value,
		TextSize = if small then 13 else 18, ZIndex = 3, Text = "", Parent = root })
	Theme.outline(words, nil, 0.18)
	chip = { root = root, set = set, words = words, high = high, letter = if small then 7 else 10, short = small }
end

-- shows what the counter is moving by; changes close together add up
local function note(by: number)
	if by == 0 or not chip or not wallet.Visible then
		return
	end
	local now = os.clock()
	if not chip.root.Visible or (by > 0) ~= (change > 0) then
		change = 0
	end
	change += by
	changed = now
	chip.words.Text = (if change > 0 then "+" else "-") .. (if chip.short then PriceTag.short else Ui.number)(math.abs(change))
	-- as wide as what it says
	chip.root.Size = UDim2.fromOffset(#chip.words.Text * chip.letter + 16, chip.high)
	chip.set(if change > 0 then Theme.Faces.lime[3] else Theme.Faces.red[3])
	chip.root.Visible = true
	Anim.punch(chip.root, 1.3)
	task.delay(1.8, function()
		if changed == now then
			chip.root.Visible = false
		end
	end)
end

-- coins reaching the counter: it ticks up, bumps and clinks, higher as the shower goes on
local function onCoins(worth: number, last: boolean)
	pending = if last then 0 else math.max(0, pending - worth)
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	local now = os.clock()
	if last then
		Anim.punch(wallet, 1.16)
		plate.glint()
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
function Purse.make(parent: Frame, fitted: HudLayout.Layout, small: boolean, onLanded: () -> (), open: () -> ()): Frame
	page, layout, compact, landed = parent, fitted, small, onLanded
	local corner = layout.corner
	local purse = Ui.clear({ Name = "Corner", ZIndex = 28, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -corner.right, 0, corner.top),
		Size = UDim2.fromOffset(corner.width + corner.gap + corner.gear, corner.height), Parent = page })
	CoinFly.make(page, 27, onCoins)
	wallet, coins, plate = HudParts.wallet(purse, layout, open)
	makeChip(purse, corner.gap + corner.gear, corner.height)
	wallet.AnchorPoint = Vector2.new(1, 0)
	wallet.Position = UDim2.fromScale(1, 0)
	Tooltip.attach(wallet, Tips.coins, { side = "bottom" })
	return purse
end

-- the coin counter itself; the settings gear beside it always shows
function Purse.show(on: boolean)
	wallet.Visible = on
	if not on then
		chip.root.Visible = false
	end
end

function Purse.draw(total: number)
	if seen then
		note(total - known)
		if total > known and CoinFly.flying() == 0 then
			plate.glint()
		end
	end
	seen = true
	known = total
	if CoinFly.flying() > 0 then
		Anim.set(coins, math.min(held or math.huge, math.max(0, known - pending)), Ui.number)
	else
		Ui.setCoins(coins, math.min(held or math.huge, known))
	end
end

-- Coins are on their way that the server may count before they are thrown: the number does not pass `most`
-- until Purse.throw or Purse.release.
function Purse.hold(most: number)
	held = most
end

function Purse.release()
	if held then
		held = nil
		if seen then
			Purse.draw(known)
		end
	end
end

-- drops the coins in the air: before the screen is rebuilt
function Purse.reset()
	CoinFly.cancel()
	pending, thrown = 0, 0
	held = nil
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
	if total ~= known then -- else the state got here first and has said it
		note(earned)
	end
	known = total or known + earned
	held = nil
	pending += worth
	thrown, show = pending, sale.size
	Anim.set(coins, math.max(0, known - pending), Ui.number)
	return true
end

return Purse
