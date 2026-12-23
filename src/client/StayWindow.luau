-- HEADING OUT?: the free gifts offered when a player opens Roblox's menu (server/Features/Stay decides
-- which; client/Messages/Stay says when). One press takes a gift, one press shuts it, and nothing counts
-- down. Roblox's menu lies over this, so `back` plays the entrance again once the menu has gone.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Particles = require(script.Parent.Particles)
local Shine = require(script.Parent.Shine)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local StayWindow = {}

export type Toy = { id: string, name: string, rarity: string, trait: string?, size: string? }
-- the free toy as the server rolled it (ClawGame.free): `toy` is its id, `name` carries its trait and size
export type Won = { toy: string, name: string, rarity: string, trait: string?, size: string? }
export type Offer = { gifts: { string }, toy: Toy?, tier: number, rarity: string }

local ROLL = 0.45 -- seconds each toy shows while the free one is rolling

local GIFTS = {
	smash = { title = "INSTANT SMASH", face = "orange", icon = "hammer", button = "SMASH IT!" },
	toy = { title = "FREE TOY", face = "cyan", icon = "claw", button = "ROLL IT!" },
}

local offer: Offer = { gifts = {}, tier = 1, rarity = "Common" }
-- what the open window does when the server answers, or Roblox's menu shuts
local open: { root: Frame, show: (Won) -> (), back: () -> () }? = nil

function StayWindow.set(new: Offer)
	offer = new
end

function StayWindow.isOpen(): boolean
	return open ~= nil and open.root.Parent ~= nil
end

-- the free toy arrived: shows it, or says false when the window has been shut
function StayWindow.won(toy: Won): boolean
	local now = open
	if not now or not now.root.Parent then
		return false
	end
	now.show(toy)
	return true
end

-- Roblox's menu has shut: whoever is still here sees it arrive
function StayWindow.back()
	local now = open
	if now and now.root.Parent then
		now.back()
	end
end

-- a toy turning up in a box of its own
local function picture(parent: Instance, id: string, trait: string?, size: number): ViewportFrame
	local view = ToyPreview.new(id, parent, trait)
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position, view.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(size, size)
	view.ZIndex = 4
	return view
end

function StayWindow.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local view = Workspace.CurrentCamera.ViewportSize
	local dip = if compact then HudLayout.windowDip(HudLayout.get(view.X, view.Y, true), 350) else 0
	local now = offer
	local wide, tall = if compact then 620 else 900, if compact then 350 else 590
	local window = Ui.window({ Name = "Leaving", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, dip),
		Size = UDim2.fromOffset(wide, tall), Active = true, ZIndex = 10, Parent = parent }, Theme.Faces.pink[1], if compact then 20 else 30)
	local shine = Shine.group(window)
	if Art.ready("burst") then
		local rays = Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromOffset(tall, tall), ImageColor3 = Theme.Faces.pink[1], ImageTransparency = 0.75, ZIndex = 0, Parent = window })
		Anim.drift(rays, 40, { Rotation = 360 })
	end

	local title = Ui.text({ Name = "Title", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 8 else 18),
		Size = UDim2.new(1, -140, 0, if compact then 40 else 70), FontFace = Theme.Fonts.sign, TextSize = if compact then 32 else 58,
		TextWrapped = false, Text = "HEADING OUT?", ZIndex = 3, Parent = window })
	Theme.neon(title, Theme.Faces.pink[1])
	Anim.flicker(title)
	local line = Ui.text({ Name = "Line", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 48 else 92),
		Size = UDim2.new(1, -40, 0, if compact then 22 else 32), FontFace = Theme.Fonts.button, TextSize = if compact then 18 else 28,
		TextColor3 = C.cream, TextWrapped = false, ZIndex = 3, Parent = window,
		Text = if #now.gifts > 1 then "Grab a free gift first. Pick one!" else "Grab a free gift first!" })
	Theme.outline(line, nil, 0.12)

	local x = if compact then 42 else 56
	Ui.button({ parent = window, face = "red", text = "X", size = UDim2.fromOffset(x, x), anchor = Vector2.new(1, 0),
		position = UDim2.new(1, if compact then -10 else -20, 0, if compact then 10 else 20), textSize = if compact then 22 else 30 }, actions.close).root.Name = "Close"

	-- the gifts, side by side
	local top = if compact then 74 else 138
	local foot = if compact then 50 else 92
	local cw, ch = if compact then 270 else 372, tall - top - foot
	local gap = if compact then 18 else 30
	local cards = Ui.clear({ Name = "Gifts", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, ch), ZIndex = 2, Parent = window })
	local buttons: { GuiButton } = {}
	local roller: thread? = nil
	for i, kind in now.gifts do
		local gift = GIFTS[kind :: "smash"]
		local color = Theme.Faces[gift.face][1]
		local left = (wide - #now.gifts * cw - (#now.gifts - 1) * gap) / 2 + (i - 1) * (cw + gap)
		local cell = Ui.clear({ Name = "Cell_" .. kind, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(left + cw / 2, ch / 2), Size = UDim2.fromOffset(cw, ch), Parent = cards })
		local card = Ui.card({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.text, Parent = cell }, color)
		Ui.make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color:Lerp(C.window, 0.35), C.card), Parent = card })

		local head = if compact then 30 else 48
		local name = Ui.text({ Name = "Gift", Position = UDim2.fromOffset(0, if compact then 6 else 10), Size = UDim2.new(1, 0, 0, head),
			FontFace = Theme.Fonts.heading, TextSize = if compact then 19 else 30, TextWrapped = false, Text = gift.title, ZIndex = 5, Parent = card })
		Theme.outline(name)

		local art = if compact then 108 else 200
		local stage = Ui.clear({ Name = "Stage", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, head + (if compact then 6 else 14)),
			Size = UDim2.fromOffset(art, art), ZIndex = 4, Parent = card })
		shine.motes(stage, { count = 10, color = color, size = if compact then 5 else 8 })
		shine.sparkles(stage, { count = 4, color = C.cream, size = if compact then 12 else 20 })
		local about: string
		if kind == "smash" and now.toy then
			local toy = now.toy
			local shown = picture(stage, toy.id, toy.trait, art)
			Anim.breathe(shown, 1.07, 0.9)
			about = `Your {toy.name} bursts into parts right now`
		else
			-- what could come: the toys of the newest machine, one after another
			local box = Ui.clear({ Name = "Rolling", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = stage })
			local mark = Ui.text({ Name = "Mark", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -4), Size = UDim2.fromOffset(art * 0.3, art * 0.4),
				FontFace = Theme.Fonts.hit, TextSize = if compact then 40 else 76, TextColor3 = C.gold, Text = "?", ZIndex = 6, Parent = stage })
			Theme.outline(mark)
			Anim.sway(mark, 14, 0.7)
			about = `A surprise {now.rarity} toy from your claw machine`
			roller = task.spawn(function()
				local turn = math.random(1, 100)
				while box.Parent do
					local ids = StayWindow.pool
					if #ids > 0 then
						turn += 1
						box:ClearAllChildren()
						local shown = picture(box, ids[turn % #ids + 1], nil, art)
						shown.ImageColor3 = C.text
						Anim.punch(box, 1.1)
					end
					task.wait(ROLL)
				end
			end)
		end
		local words = Ui.text({ Name = "About", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -50 else -90),
			Size = UDim2.new(1, -20, 0, if compact then 30 else 46), FontFace = Theme.Fonts.body, TextSize = if compact then 13 else 19,
			TextColor3 = C.cream, Text = about, ZIndex = 5, Parent = card })
		local take = Ui.button({ parent = card, face = "lime", text = gift.button, icon = gift.icon, anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, if compact then -8 else -14), size = UDim2.fromOffset(cw - (if compact then 40 else 70), if compact then 40 else 66),
			textSize = if compact then 22 else 34 }, function()
			actions.send("stayTake", kind)
		end)
		take.root.Name, take.root.ZIndex = "Take_" .. kind, 6
		Anim.breathe(take.body, 1.05, 0.8 + i * 0.1)
		table.insert(buttons, take.root)
		shine.glint(card, { every = 2.4, delay = i * 0.5 })
		Anim.enter(cell, { offset = Vector2.new(0, 70), from = 0.5, delay = 0.1 + i * 0.1, seconds = 0.45 })
	end

	local no = Ui.button({ parent = window, face = "grey", text = "NO THANKS", anchor = Vector2.new(0.5, 1),
		position = UDim2.new(0.5, 0, 1, if compact then -8 else -20), size = UDim2.fromOffset(if compact then 180 else 250, if compact then 36 else 54),
		textSize = if compact then 18 else 26 }, actions.close)
	no.root.Name = "NoThanks"

	local function party()
		local at = UDim2.fromScale(0.5, 0.25)
		Particles.screen("confetti", window, at, { color = Theme.Faces.pink[1], accent = C.gold, scale = if compact then 0.6 else 1 })
		Fx.play("news_win")
	end
	local function select()
		if buttons[1] and buttons[1].Parent then
			Ui.select(buttons[1])
		end
	end
	-- behind Roblox's menu nobody sees the party, and a gamepad is still busy in that menu
	if not GuiService.MenuIsOpen then
		party()
		select()
	end

	-- the free toy, big, in place of the two cards
	local function reveal(toy: Won)
		if roller then
			task.cancel(roller)
			roller = nil
		end
		cards:ClearAllChildren()
		no.root.Visible = false
		title.Text = "YOU GOT IT!"
		line.Text = `{toy.name} is waiting for your pad`
		local art = if compact then 150 else 280
		local stage = Ui.clear({ Name = "Won", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0),
			Size = UDim2.fromOffset(art, art), ZIndex = 4, Parent = cards })
		shine.motes(stage, { count = 16, color = C.gold, size = if compact then 6 else 10 })
		picture(stage, toy.toy, toy.trait, art)
		Anim.enter(stage, { from = 0.1, turn = -20, seconds = 0.55 })
		local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(0, art + 2), Size = UDim2.new(1, 0, 0, 34), ZIndex = 5, Parent = cards })
		Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8), Parent = tags })
		local size = if compact then 11 else 17
		Tag.new(tags, Tag.rarity(toy.rarity), size)
		Tag.new(tags, Tag.size(toy.size), size)
		Tag.new(tags, Tag.trait(toy.trait), size)
		local done = Ui.button({ parent = window, face = "lime", text = "AWESOME!", anchor = Vector2.new(0.5, 1),
			position = UDim2.new(0.5, 0, 1, if compact then -10 else -24), size = UDim2.fromOffset(if compact then 200 else 320, if compact then 44 else 70),
			textSize = if compact then 24 else 36 }, actions.close)
		done.root.Name = "Done"
		Anim.punch(window, 1.04)
		Particles.screen("tierup", window, UDim2.fromScale(0.5, 0.45), { color = C.gold, accent = Theme.Faces.pink[1], scale = if compact then 0.6 else 1 })
		Fx.play("reveal_land")
		party()
		Ui.select(done.root)
	end

	open = { root = window, show = reveal, back = function()
		Anim.open(window, { from = 0.5, rise = 80, seconds = 0.4 })
		party()
		select()
	end }

	return { name = "leaving", root = window, draw = function(state)
		if state and state.tiers and state.tiers[now.tier] then
			local ids = {}
			for _, toy in state.tiers[now.tier].toys do
				table.insert(ids, toy.id)
			end
			StayWindow.pool = ids
		end
	end }
end

StayWindow.pool = {} :: { string }

return StayWindow
