-- The Worker Chute's screen, drawn on the claw game's page (ClawHud): what the floor brings at the top left,
-- what has been won so far under it, the fan at the right thumb, and SKIP. The tower keeps the middle.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local WorkerRoll = require(Shared:WaitForChild("WorkerRoll"))
local Workers = require(Shared:WaitForChild("Workers"))

local Anim = require(script.Parent.Anim)
local ClawHud = require(script.Parent.ClawHud)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local WorkerCard = require(script.Parent.WorkerCard)
local C = Theme.Colors

local ChuteHud = {}

local EVENT_COLORS: { [string]: Color3 } = { calm = C.edge, wind_left = C.blue, wind_right = C.blue, shift = C.pink, gold = C.gold, twin = Theme.Faces.violet[1] }

local live: any = nil

local function pick(phone: any, wide: any): any
	return if live.compact then phone else wide
end

function ChuteHud.rarityColor(rarity: number): Color3
	return WorkerCard.rgb(Rarity.Info[Economy.ToyTiers[rarity].rarity].trim)
end

function ChuteHud.open(actions: { fan: () -> (), skip: () -> () })
	ChuteHud.close()
	local page, compact, scale = ClawHud.page()
	if not page then
		return
	end
	live = { compact = compact, scale = scale }
	local layer = Ui.clear({ Name = "Chute", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = page })
	live.layer = layer
	local left, top = pick(22, 36), math.max(pick(10, 24), HudLayout.underBar(scale))
	-- this floor
	live.event = Ui.clear({ Name = "Event", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(pick(206, 340), pick(62, 104)), Parent = layer })
	-- so far
	live.sofar = Ui.clear({ Name = "SoFar", Position = UDim2.fromOffset(left, top + pick(72, 124)), Size = UDim2.fromOffset(pick(180, 280), pick(150, 260)), Parent = layer })
	live.pips = Ui.clear({ Name = "Floors", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, pick(-24, -46), 0.42, 0), Size = UDim2.fromOffset(pick(20, 34), pick(170, 300)), Parent = layer })
	live.pip = {}
	for i = 1, WorkerRoll.Floors do
		local size = pick(18, 30)
		local dot = Ui.box({ Name = "Pip" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, (i - 0.5) / WorkerRoll.Floors), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.well, Parent = live.pips }, 999)
		live.pip[i] = { dot = dot, rim = Ui.border(dot, 3, C.edge) }
	end
	live.skip = Ui.button({ parent = layer, face = "violet", text = "SKIP", size = pick(UDim2.fromOffset(96, 46), UDim2.fromOffset(150, 66)), anchor = Vector2.new(1, 0),
		position = pick(UDim2.new(1, -20, 0, 12), UDim2.new(1, -34, 0, 28)), textSize = pick(21, 32) }, actions.skip)
	live.fan = Ui.button({ parent = layer, face = "yellow", text = "FAN", icon = "fan", size = pick(UDim2.fromOffset(150, 70), UDim2.fromOffset(250, 104)), anchor = Vector2.new(1, 1),
		position = UDim2.new(1, pick(-26, -44), 1, pick(-22, -44)), textSize = pick(28, 46) }, actions.fan)
	live.fan.root.Name = "Fan"
	local _, set = Ui.bar(live.fan.body, UDim2.new(0, 10, 0, pick(-14, -22)), UDim2.new(1, -20, 0, pick(8, 14)), "cyan")
	live.time = set
	live.fan.root.Visible = false
end

function ChuteHud.close()
	if live then
		live.layer:Destroy()
		live = nil
	end
end

-- the floor's event, turned up like a card
function ChuteHud.event(id: string, floor: number, sure: boolean)
	if not live then
		return
	end
	local event = WorkerRoll.event(id)
	local color = EVENT_COLORS[id] or C.edge
	local holder = live.event
	holder:ClearAllChildren()
	local card = Ui.card({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = holder }, color)
	Ui.make("UIGradient", { Color = ColorSequence.new(color:Lerp(C.window, 0.4), C.window), Parent = card })
	local art = pick(48, 80)
	local icon = Icons.new(event.icon, art, card)
	icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, pick(8, 12), 0.5, 0), 2
	local x = art + pick(16, 24)
	local function line(y: number, high: number, size: number, font: Font, tint: Color3, text: string)
		Ui.text({ Position = UDim2.new(0, x, y, 0), Size = UDim2.new(1, -x - 8, high, 0), FontFace = font, TextSize = size, TextColor3 = tint, TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false, Text = text, ZIndex = 2, Parent = card })
	end
	line(0.08, 0.24, pick(10, 15), Theme.Fonts.button, C.soft, `FLOOR {floor} OF {WorkerRoll.Floors}`)
	line(0.3, 0.36, pick(18, 31), Theme.Fonts.heading, C.text, event.name)
	line(0.68, 0.24, pick(10, 16), Theme.Fonts.body, C.cream, if sure and id == "calm" then "This ride ends Rare or better" else event.about)
	Anim.open(card, { from = 0.7 })
	if id ~= "calm" then
		Fx.play(if id == "gold" then "arrow_gold" else "arrow_stop", 1 + floor * 0.05)
	end
end

-- what the worker has won until now
function ChuteHud.sofar(ride: { rarity: number, stars: number, sparks: number, level: number }, changed: string?)
	if not live then
		return
	end
	local holder = live.sofar
	holder:ClearAllChildren()
	Ui.make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, pick(5, 9)), Parent = holder })
	local size = pick(13, 21)
	local function chip(order: number, door: string, spec: any)
		local tag = Tag.new(holder, spec, size)
		tag.LayoutOrder = order
		if door == changed then
			Anim.punch(tag, 1.35)
		end
	end
	chip(1, "up", Tag.rarity(Economy.ToyTiers[ride.rarity].rarity))
	chip(2, "star", { text = if ride.stars == 1 then "1 star" else `{ride.stars} stars`, icon = "star", color = C.gold })
	if ride.sparks > 0 then
		chip(3, "spark", { text = if ride.sparks == 1 then "Trait" else `Best of {ride.sparks} traits`, icon = "shiny", color = C.pink, sparkle = true })
	end
	if ride.level > 1 then
		chip(4, "coffee", { text = `Level {math.min(ride.level, Workers.MaxLevel)}`, icon = "xp", color = C.blue })
	end
end

function ChuteHud.pip(floor: number, color: Color3?)
	local pip = live and live.pip[floor]
	if pip then
		pip.dot.BackgroundColor3 = color or C.well
		pip.rim.Color = C.text
		if color then
			Anim.punch(pip.dot, 1.5)
		end
	end
end

-- the fan's button with the time left to use it, 1 to 0; nil hides it
function ChuteHud.fan(left: number?)
	if live then
		live.fan.root.Visible = left ~= nil
		if left then
			live.time(left)
		end
	end
end

function ChuteHud.hint(fan: boolean)
	local last = UserInputService:GetLastInputType()
	local pad = last ~= nil and string.find(last.Name, "Gamepad") ~= nil
	if fan then
		ClawHud.tip(if pad then "X for the fan: up again, once a ride. A goes on." elseif UserInputService.TouchEnabled then "FAN rolls this floor again, once a ride. Tap to go on."
			else "F for the fan: up again, once a ride. Click to go on.")
	else
		ClawHud.tip(if pad then "Press A to go faster" elseif UserInputService.TouchEnabled then "Tap to go faster" else "Click to go faster")
	end
end

-- a word that jumps up from a place in the world
function ChuteHud.floater(text: string, color: Color3, at: Vector3)
	if not live then
		return
	end
	local seen = Workspace.CurrentCamera:WorldToViewportPoint(at)
	local x, y = seen.X / live.scale, seen.Y / live.scale
	local label = Ui.text({ Name = "Word", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(500, 60), FontFace = Theme.Fonts.hit,
		TextSize = pick(28, 50), TextWrapped = false, TextColor3 = color, Text = text, ZIndex = 9, Parent = live.layer })
	Theme.outline(label, nil, 0.12)
	Anim.tween(label, 0.26, { Position = UDim2.fromOffset(x, y - pick(30, 54)) }, Enum.EasingStyle.Back)
	task.delay(0.7, function()
		label:Destroy()
	end)
end

function ChuteHud.hide()
	if live then
		live.layer.Visible = false
	end
end

return ChuteHud
