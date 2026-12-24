-- The console's window: how far this run is, what a rebirth pays, and plainly what starts over and
-- what stays. The big button asks twice, because it can't be undone. With a rebirth behind them a
-- player can also go down just to spend Stars.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Prestige = require(Shared:WaitForChild("Prestige"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Music = require(script.Parent.Music)
local Panels = require(script.Parent.Panels)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RebirthWindow = {}

local SURE = 5 -- seconds the second press counts

type Row = { icon: string, text: string }

local function startsOver(state: any): { Row }
	local first = Economy.ToyTiers[math.min(1 + Prestige.perk(state, "startTier"), #Economy.ToyTiers)].rarity
	return {
		{ icon = "coin", text = "Your coins, and the parts in your bag" },
		{ icon = "machine", text = `The claw machine, back to {first}` },
		{ icon = "hammer", text = if Prestige.perk(state, "keepWeapons") > 0 then "Weapons, and half of their levels" else "Weapons and their levels" },
		{ icon = "magnet", text = "Gear upgrades, bags too" },
		{ icon = "gear", text = "Workers go back to level 1" },
	}
end

local function stays(state: any): { Row }
	return {
		{ icon = "star", text = "Stars and everything they bought" },
		{ icon = "book", text = "Your BOOK, and all it has earned" },
		{ icon = "toys", text = if (state.vault or 0) > 0 then `Stored toys; {state.vault} wait for a better machine` else "Stored toys; rare ones wait for a better machine" },
		{ icon = "ticket", text = "Tickets and boosts" },
		{ icon = "deal", text = "Everything bought with Robux" },
	}
end

function RebirthWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	Music.prepare() -- the trip may start in a moment
	local kit = Panels.kit
	local gold, pink = Prestige.Arms.core.color, Prestige.Arms.smash.color
	local window, header = kit.frame(parent, compact, Theme.Faces.violet[1], "REBIRTH", if compact then 220 else 400)
	local coins = kit.closeAndCoins(header, compact, actions.close)

	local wide, tall = if compact then 804 else 1120, if compact then 350 else 620
	local pad, top, gap = if compact then 16 else 28, if compact then 64 else 104, if compact then 8 else 16
	local foot = if compact then 54 else 88
	local high = tall - top - pad - foot - gap
	local left = math.floor((wide - pad * 2 - gap) * 0.44)
	local right = wide - pad * 2 - gap - left

	local function card(name: string, x: number, y: number, w: number, h: number, color: Color3, title: string): Frame
		local box = Ui.card({ Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.card, Parent = window }, color)
		local label = Ui.text({ Position = UDim2.fromOffset(if compact then 12 else 20, if compact then 6 else 12), Size = UDim2.new(1, -24, 0, if compact then 18 else 28), FontFace = Theme.Fonts.heading,
			TextSize = if compact then 14 else 22, TextColor3 = color:Lerp(C.text, 0.3), TextXAlignment = Enum.TextXAlignment.Left, Text = title, TextWrapped = false, ZIndex = 2, Parent = box })
		Theme.outline(label, nil, 0.12)
		return box
	end

	-- the run -----------------------------------------------------------------------------------------
	local icon, text = if compact then 24 else 44, if compact then 13 else 20
	local runHigh = math.floor(high * 0.58)
	local run = card("Run", pad, top, left, runHigh, C.blue, "THIS RUN")
	local inset, line = if compact then 12 else 20, if compact then 28 else 50
	local function goal(y: number, name: string): (Frame, TextLabel, Frame)
		local row = Ui.clear({ Position = UDim2.fromOffset(inset, y), Size = UDim2.new(1, -inset * 2, 0, icon), ZIndex = 2, Parent = run })
		Icons.new(name, icon, row)
		local words = Ui.text({ Position = UDim2.fromOffset(icon + 10, 0), Size = UDim2.new(1, -icon * 2 - 20, 1, 0), TextSize = text, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 2, Parent = row })
		local tick = Ui.clear({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(icon * 0.8, icon * 0.8), Visible = false, ZIndex = 2, Parent = row })
		Icons.new("check", math.floor(icon * 0.8), tick)
		return row, words, tick
	end
	local first = if compact then 28 else 50
	local _, machineText, machineTick = goal(first, "machine")
	local _, coinText, coinTick = goal(first + line, "coin")
	local barHigh = if compact then 18 else 30
	local bar, setBar = Ui.bar(run, UDim2.new(0, inset, 0, first + line * 2 + (if compact then 2 else 8)), UDim2.new(1, -inset * 2, 0, barHigh), "cyan")
	local barText = Ui.text({ Size = UDim2.fromScale(1, 1), TextSize = if compact then 13 else 20, Text = "", ZIndex = 5, Parent = bar })
	Ui.value(barText, if compact then 11 else 17)
	Theme.outline(barText)

	-- what it pays ------------------------------------------------------------------------------------
	local payHigh = high - runHigh - gap
	local pay = card("Pays", pad, top + runHigh + gap, left, payHigh, gold, "A REBIRTH PAYS")
	local payRow = Ui.clear({ Position = UDim2.fromOffset(inset, if compact then 24 else 46), Size = UDim2.new(1, -inset * 2, 1, if compact then -28 else -58), ZIndex = 2, Parent = pay })
	local art = if compact then 34 else 74
	local star = Icons.new("star", art, payRow)
	star.AnchorPoint, star.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
	Anim.breathe(star, 1.08, 1.6)
	local starText = Ui.text({ Position = UDim2.fromOffset(art + 14, 0), Size = UDim2.new(1, -art - 14, 0.52, 0), TextSize = if compact then 20 else 38, TextColor3 = C.cream,
		TextXAlignment = Enum.TextXAlignment.Left, Text = "", TextWrapped = false, ZIndex = 2, Parent = payRow })
	Theme.outline(starText)
	Ui.text({ Position = UDim2.new(0, art + 14, 0.54, 0), Size = UDim2.new(1, -art - 14, 0.44, 0), FontFace = Theme.Fonts.body, TextSize = if compact then 12 else 18, TextColor3 = C.soft,
		TextXAlignment = Enum.TextXAlignment.Left, Text = `and +{math.round(Prestige.SaleBonus * 100)}% coins from every sale, forever`, ZIndex = 2, Parent = payRow })

	-- what goes and what stays --------------------------------------------------------------------------
	local lists = {}
	local function list(name: string, x: number, w: number, color: Color3, title: string)
		lists[name] = { box = card(name, x, top, w, high, color, title), color = color }
	end
	local half = math.floor((right - gap) / 2)
	list("Over", pad + left + gap, half, C.red, "STARTS OVER")
	list("Stays", pad + left + gap + half + gap, half, C.green, "YOU KEEP")
	local function fill(name: string, rows: { Row })
		local box = lists[name].box
		local old = box:FindFirstChild("Rows")
		if old then
			old:Destroy()
		end
		local from = if compact then 28 else 52
		local each = (high - from - (if compact then 4 else 12)) / #rows
		local holder = Ui.clear({ Name = "Rows", Position = UDim2.fromOffset(0, from), Size = UDim2.new(1, 0, 1, -from), ZIndex = 2, Parent = box })
		local size = if compact then 22 else 42
		for i, row in rows do
			local place = Ui.clear({ Position = UDim2.fromOffset(if compact then 10 else 16, (i - 1) * each), Size = UDim2.new(1, if compact then -18 else -28, 0, each), Parent = holder })
			local picture = Icons.new(row.icon, size, place)
			picture.AnchorPoint, picture.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
			Ui.text({ Position = UDim2.fromOffset(size + (if compact then 8 else 12), 0), Size = UDim2.new(1, -size - (if compact then 8 else 12), 1, 0), FontFace = Theme.Fonts.body,
				TextSize = if compact then 12 else 18, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left, Text = row.text, Parent = place })
		end
	end

	-- the buttons ---------------------------------------------------------------------------------------
	local last: any = nil
	local sure = 0 -- until when a second press counts
	local go: Ui.Button
	local function dress()
		if not last then
			return
		end
		local ready = Prestige.ready(last)
		go.setFace(if not ready then "grey" elseif os.clock() < sure then "red" else "lime")
		go.label.Text = if not ready then "NOT YET" elseif os.clock() < sure then "PRESS AGAIN TO REBIRTH" else "REBIRTH"
	end
	local size = if compact then UDim2.fromOffset(330, 50) else UDim2.fromOffset(460, 82)
	go = Ui.button({ parent = window, face = "grey", text = "", icon = "star", size = size, anchor = Vector2.new(1, 1), position = UDim2.new(1, -pad, 1, -pad), textSize = if compact then 20 else 32 }, function()
		if not last then
			return
		end
		local ready, missing = Prestige.ready(last)
		if not ready then
			Anim.shake(go.body)
			if missing == "machine" then
				actions.warn(`Get the {Economy.ToyTiers[Prestige.Tier].rarity} claw machine first.`, { kind = "locked" })
			else
				actions.warn("This run still needs", { kind = "broke", amount = math.ceil(Prestige.goal(last.rebirths) - last.run), earn = true })
			end
			return
		end
		if os.clock() < sure then
			actions.close()
			actions.send("rebirth")
			return
		end
		sure = os.clock() + SURE
		actions.send("rebirthAsk")
		Fx.play("news_info")
		dress()
		Anim.punch(go.body, 1.08)
		task.delay(SURE + 0.05, function()
			if go.root.Parent then
				dress()
			end
		end)
	end)
	go.root.Name = "Rebirth"
	local visit = Ui.button({ parent = window, face = "violet", text = "SPEND STARS", icon = "skill", size = if compact then UDim2.fromOffset(230, 50) else UDim2.fromOffset(330, 82),
		anchor = Vector2.new(0, 1), position = UDim2.new(0, pad, 1, -pad), textSize = if compact then 18 else 28 }, function()
		actions.close()
		actions.send("dive")
	end)
	visit.root.Name = "Visit"
	local purse = Ui.clear({ Position = UDim2.new(0, pad + (if compact then 244 else 350), 1, -pad - foot + (if compact then 4 else 6)), Size = UDim2.fromOffset(if compact then 120 else 200, if compact then 50 else 82), Parent = window })
	local _, setPurse = Amount.new(purse, { unit = "star", text = "0", size = if compact then 20 else 34, color = gold })

	local changed = Panels.changes()
	local function draw(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		local want, has = Prestige.goal(state.rebirths), state.tier >= Prestige.Tier
		local earned = math.min(state.run, want)
		machineText.Text = `Get the {Economy.ToyTiers[Prestige.Tier].rarity} claw machine`
		machineText.TextColor3 = if has then C.green else C.text
		machineTick.Visible = has
		coinText.Text = `Earn {Ui.number(want)} coins`
		coinText.TextColor3 = if earned >= want then C.green else C.text
		coinTick.Visible = earned >= want
		setBar(state.run / want, if earned >= want then "lime" else "cyan")
		barText.Text = `{Ui.number(state.run)} / {Ui.number(want)}`
		local stars = Prestige.reward(state.rebirths, state.run)
		starText.Text = `+{stars} {if stars == 1 then "STAR" else "STARS"}`
		visit.root.Visible = state.rebirths > 0
		purse.Visible = state.rebirths > 0
		setPurse(tostring(state.stars))
		if changed("lists", state.vault, Prestige.perk(state, "startTier"), Prestige.perk(state, "keepWeapons")) then
			fill("Over", startsOver(state))
			fill("Stays", stays(state))
		end
		if changed("button", Prestige.ready(state)) then
			dress()
		end
	end
	Theme.glow(pay, pink, 18, 0.6)
	return { name = "rebirth", root = window, draw = draw }
end

return RebirthWindow
