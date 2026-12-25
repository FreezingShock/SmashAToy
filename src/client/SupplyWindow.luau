-- The Supply Counter: four things for coins, each with how many are left on the shelf, how many the
-- player has, and ODDS, which opens the chances of its machine before anything is bought. It only draws
-- the server's state; BUY sends a request. The rules: shared/Supplies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Supplies = require(Shared:WaitForChild("Supplies"))

local Anim = require(script.Parent.Anim)
local BuyButton = require(script.Parent.BuyButton)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local SupplyWindow = {}

local COLORS = { ticket = C.gold, capsule = C.pink, fuse = C.blue, worker = C.green }
local ABOUT = {
	ticket = "One go at the claw",
	capsule = "One drop at Toy Drop",
	fuse = "One round of the Toy Cannon",
	worker = "One ride down the Worker Chute",
}

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function SupplyWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local kit = Panels.kit
	local function pick<T>(phone: T, wide: T): T
		return if compact then phone else wide
	end
	local window, header = kit.frame(parent, compact, C.blue, "SUPPLIES", pick(300, 520))
	local coins = kit.closeAndCoins(header, compact, actions.close)
	local pad, top = pick(16, 28), pick(64, 100)
	local inner, tall = pick(804, 1120) - pad * 2, pick(350, 620) - top - pad
	local foot = pick(26, 40)
	local gap = pick(10, 16)
	local wide = (inner - gap * (#Supplies.List - 1)) / #Supplies.List
	local high = tall - foot

	local last: any = nil
	local function now(): number
		return Workspace:GetServerTimeNow()
	end
	local function restricted(state: any): boolean
		return state.store ~= nil and state.store.restricted == true
	end

	local cards: { [string]: any } = {}
	for i, item in Supplies.List do
		local color = COLORS[item.id]
		local card = Ui.card({ Name = "Item_" .. item.id, Position = UDim2.fromOffset(pad + (i - 1) * (wide + gap), top), Size = UDim2.fromOffset(wide, high), BackgroundColor3 = C.card, Parent = window }, color)
		local function words(name: string, y: number, height: number, size: number, font: Font, tint: Color3, text: string): TextLabel
			return Ui.text({ Name = name, Position = UDim2.fromOffset(6, y), Size = UDim2.new(1, -12, 0, height), FontFace = font, TextSize = size, TextColor3 = tint, Text = text, Parent = card })
		end
		words("ItemName", pick(6, 14), pick(20, 34), pick(15, 25), Theme.Fonts.heading, C.text, item.name)
		local art = pick(64, 150)
		local icon = Icons.new(item.icon, art, card)
		icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, pick(30, 56))
		local y = pick(30, 56) + art + pick(4, 14)
		words("About", y, pick(30, 48), pick(11, 17), Theme.Fonts.body, C.soft, ABOUT[item.id])
		local have = words("Have", y + pick(31, 52), pick(16, 28), pick(13, 21), Theme.Fonts.value, C.cream, "")
		local left = words("Left", y + pick(48, 82), pick(15, 26), pick(12, 18), Theme.Fonts.body, color, "")

		local button = pick(48, 76)
		local small = pick(30, 46)
		local buy = BuyButton.new({ parent = card, face = "lime", text = "BUY 1", size = UDim2.new(1, -pick(12, 24), 0, button), anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -small - pick(12, 22)), textSize = pick(17, 27) }, function()
			if not last then
				return
			end
			local why = Supplies.blocked(last, item.id, now(), Supplies.spendable(last, restricted(last)))
			if not why then
				actions.send("buySupply", item.id)
				return
			end
			local price = Supplies.price(last, item.id)
			if why == "coins" and last.coins < price then
				actions.warn("You still need", { kind = "broke", amount = math.ceil(price - last.coins) })
			elseif why == "coins" then
				actions.warn("Only coins you earned by playing work here.", { kind = "locked" })
			elseif why == "closed" then
				actions.warn(item.missing .. " first.", { kind = "locked" })
			elseif why == "full" then
				actions.warn("You have enough of those. Use some first.", { kind = "locked" })
			else
				actions.warn("Sold out. The shelf fills again soon.", { kind = "locked" })
			end
		end)
		buy.root.Name = "Buy"
		-- the chances, before any coin is spent
		local odds = Ui.button({ parent = card, face = "violet", text = "ODDS", glow = false, size = UDim2.new(1, -pick(12, 24), 0, small), anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, -pick(6, 12)), textSize = pick(14, 22) }, function()
			if last and Supplies.open(last, item.id) then
				actions.open(item.odds, if item.id == "worker" then { tab = "odds", item = "" } else nil)
			else
				actions.warn(item.missing .. " first.", { kind = "locked" })
			end
		end)
		odds.root.Name = "Odds"
		cards[item.id] = { buy = buy, have = have, left = left, body = card }
	end

	local note = Ui.text({ Name = "Refill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -pick(6, 14)), Size = UDim2.new(1, -pad * 2, 0, foot - pick(4, 8)),
		FontFace = Theme.Fonts.body, TextSize = pick(12, 19), TextColor3 = C.cream, Text = "", Parent = window })

	local shown = -1 -- the shelf's fill that is on screen
	local function footer(state: any)
		local text = `The shelf fills again in {clock(Supplies.refillIn(now()))}. You and your workers both play with these.`
		if restricted(state) and state.paidCoins > 0 then
			text ..= " Only coins you earned work here."
		end
		note.Text = text
	end

	local function draw(state: any)
		if not state then
			return
		end
		last = state
		shown = Supplies.window(now())
		Ui.setCoins(coins, state.coins)
		local spend = Supplies.spendable(state, restricted(state))
		for _, item in Supplies.List do
			local card = cards[item.id]
			local why = Supplies.blocked(state, item.id, now(), spend)
			local price = Supplies.price(state, item.id)
			local open = why ~= "closed"
			card.have.Text = if open then `You have {Supplies.held(state, item.id)} of {Supplies.hold(item.id)}` else item.missing
			card.left.Text = if not open then "" elseif why == "soldOut" then "SOLD OUT" else `{Supplies.left(state, item.id, now())} left`
			card.buy.price(if open then price else nil, spend >= price)
			card.buy.label.Text = if not open then "LOCKED" elseif why == "soldOut" then "SOLD OUT" elseif why == "full" then "FULL" else "BUY 1"
			card.buy.setFace(if why == nil or why == "coins" then "lime" else "grey")
		end
		footer(state)
	end

	task.spawn(function()
		while window.Parent do
			task.wait(1)
			if last and window.Parent then
				if Supplies.window(now()) ~= shown then
					draw(last)
				else
					footer(last)
				end
			end
		end
	end)

	Anim.stagger({ cards.ticket.body, cards.capsule.body, cards.fuse.body, cards.worker.body }, { from = 0.7 })

	-- on a phone pop-ups fit in the header between the name and the coins, clear of the buttons
	return { name = "supplies", root = window, draw = draw, notices = Panels.kit.notices(compact, 36) }
end

return SupplyWindow
