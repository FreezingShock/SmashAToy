-- The guide card above the tools: a prize ticket (Ticket.luau) with the step of the loop, how far
-- along it is and one button that helps. It is kept small (Nate): a tap opens the whole loop and the next unlock over it.
-- What it says is decided in shared/Goals; everything here is updated in place, never rebuilt, so
-- a press is not lost when the coins change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared:WaitForChild("Badges"))
local Builds = require(Shared:WaitForChild("Builds"))
local Config = require(Shared:WaitForChild("Config"))
local Goals = require(Shared:WaitForChild("Goals"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Road = require(Shared:WaitForChild("Road"))

local Device = require(script.Parent.Device)
local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local KeyCap = require(script.Parent.KeyCap)
local RoadBar = require(script.Parent.RoadBar)
local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Theme)
local Ticket = require(script.Parent.Ticket)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
local Numbers = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Numbers"))
local C = Theme.Colors

local Quest = {}

local current: Frame? = nil -- the one on the screen, for Quest.spot

-- further than this from the target, the button offers the way home instead of pointing
local FAR = 120

export type Actions = {
	show: (target: string?) -> (), -- point the camera and the trail at the target, or at `target`
	home: () -> (), -- back to the player's room
	open: (window: string, focus: { tab: string, item: string }?) -> (),
	play: () -> (), -- a turn on the claw, standing at it
	opened: ((on: boolean) -> ())?, -- the drawer has opened or shut
}

export type Quest = {
	root: Frame,
	draw: (state: any, away: boolean?, cart: boolean?) -> (), -- as in Goals.now
	near: (distance: number?) -> (), -- studs to the target, every frame
	setVisible: (on: boolean) -> (),
	aside: (on: boolean) -> (), -- the road tucks away for a phone's open chat; the saved choice stays
	close: () -> (),
	drawerTop: () -> number?, -- where the open drawer begins, down from the top of the screen
	roadTop: () -> number?, -- the same for the road, while it shows
}

local function plain(label: TextLabel)
	Theme.outline(label, nil, 0.14)
	return label
end

-- one line, shrunk to its box if need be: a name never breaks in two
local function oneLine(label: TextLabel, size: number)
	label.TextWrapped, label.TextScaled, label.TextSize = false, true, size
	Ui.make("UITextSizeConstraint", { MaxTextSize = size, Parent = label })
end

local function setIcon(holder: Frame, name: string)
	if holder:GetAttribute("Icon") ~= name then
		holder:SetAttribute("Icon", name)
		holder:ClearAllChildren()
		Icons.new(name, holder.Size.X.Offset, holder)
	end
end

local function iconHolder(parent: Instance, size: number, position: UDim2, anchor: Vector2?): Frame
	return Ui.clear({ Name = "Icon", Size = UDim2.fromOffset(size, size), Position = position,
		AnchorPoint = anchor or Vector2.zero, ZIndex = 3, Parent = parent })
end

-- A stamped pixel plate (the "tag" picture, as on rarity names). Returns it and a setter for its face.
-- `outset` is how far the picture reaches past the frame: 0 where it has neighbors.
local function plaque(props: { [string]: any }, outset: number?): (Frame, ({ Color3 }) -> ())
	local out = outset or 3
	local plate = Ui.box(props, 6)
	if Art.ready("tag") then
		plate.BackgroundTransparency = 1
		local art = Art.new("tag", { Position = UDim2.fromOffset(-out, -out), Size = UDim2.new(1, out * 2, 1, out * 2), ZIndex = plate.ZIndex,
			Parent = plate }, 0.8)
		return plate, function(face)
			art.ImageColor3 = face[1]
		end
	end
	local rim = Ui.border(plate, 3)
	return plate, function(face)
		plate.BackgroundColor3, rim.Color = face[1], face[3]
	end
end

-- a finished step, the one to do now, and one still to come
local PIP_FACES = { done = "lime", now = "yellow", later = "violet" }

function Quest.new(parent: Instance, layout: HudLayout.Layout, actions: Actions): Quest
	local compact = layout.compact
	local width, height = layout.hint.width, layout.hint.height
	local medal = height - 4 -- inside the card's height, so it never reaches into the strip above
	local buttonWidth, buttonHeight = if compact then 80 else 100, if compact then 30 else 40

	local root = Ui.clear({ Name = "Next", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -layout.hint.bottom),
		Size = UDim2.fromOffset(width, height), Visible = false, Parent = parent })
	current = root

	-- the card -----------------------------------------------------------------
	local card, body = Anim.tile({ Name = "Card", Position = UDim2.fromOffset(medal / 2, 0), Size = UDim2.new(1, -medal / 2, 1, 0),
		Parent = root }, { hover = 1.015, press = 0.98 })
	body.BackgroundTransparency = 1
	local ticketWidth = width - medal / 2
	local shape = Ui.clear({ Name = "Ticket", Size = UDim2.fromScale(1, 1), Parent = body })
	local _, recolor = Ticket.body(shape, ticketWidth, height, Theme.Faces.cyan)

	local left = medal / 2 + (if compact then 6 else 10)
	local textWidth = ticketWidth - left - buttonWidth - (if compact then 16 else 26)
	-- two rows: the words, and the bar with its count inside. The four steps are on the strip above
	local wordsHeight = if compact then 14 else 22
	local barHeight = if compact then 10 else 16
	local rowGap = if compact then 2 else 5
	local wordsTop = math.floor((height - wordsHeight - rowGap - barHeight) / 2)
	local barTop = wordsTop + wordsHeight + rowGap

	local words = plain(Ui.text({ Name = "Words", Position = UDim2.fromOffset(left, wordsTop),
		Size = UDim2.fromOffset(textWidth, wordsHeight), FontFace = Theme.Fonts.body,
		TextSize = if compact then 15 else 17, TextScaled = true, ZIndex = 3, Parent = body }))
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 15 else 17, Parent = words })

	-- the bar fills the column, and its count is written large across the middle of it
	local track = Ui.clear({ Name = "Track", Position = UDim2.fromOffset(left, barTop),
		Size = UDim2.fromOffset(textWidth, barHeight), ZIndex = 3, Parent = body })
	local _, setBar = Ui.bar(track, UDim2.new(), UDim2.fromScale(1, 1), "yellow")
	local countRow, setCount, count = Amount.new(body, { size = if compact then 12 else 14, outline = 0.18,
		align = Enum.HorizontalAlignment.Center, props = { Name = "Tally", Position = UDim2.fromOffset(left, barTop),
			Size = UDim2.fromOffset(textWidth, barHeight), ZIndex = 5 } })
	count.Name = "Count"
	local seal, recolorSeal = Ticket.seal(root, Theme.Faces.cyan, medal, Badges.of({ step = Goals.Steps[1].id }))
	seal.Position = UDim2.new(0, medal / 2, 0.5, 0)
	local picture = iconHolder(seal, math.floor(medal * 0.62), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local alert = Ui.badge(seal, if compact then 14 else 18, UDim2.fromScale(0.14, 0.82)) -- low, clear of the strip and the words

	-- the strip on top of the card, in the same frame and color so the two read as one piece: the four
	-- steps of the loop, each in an equal slot with its picture and name in the middle. The step to do now
	-- is told by its color. The road takes the strip's place while it is shown
	local bare, rise = layout.hint.strip, layout.hint.saving -- how far the strip and the road stand above the card
	local strip = Ui.clear({ Name = "Strip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, medal / 2, 0, 2),
		Size = UDim2.fromOffset(ticketWidth, bare + 2), Parent = root })
	local _, recolorStrip = Ticket.body(Ui.clear({ Size = UDim2.fromScale(1, 1), Parent = strip }), ticketWidth, bare + 2, Theme.Faces.cyan)
	local slot = bare - (if compact then 8 else 10)
	local slotGap = if compact then 4 else 6
	local inset = math.floor(bare * 0.14) + 4 -- past the drawn rim
	local pipMiddle = math.floor(bare / 2) + 1
	local pipWidth = math.floor((ticketWidth - inset * 2 - slotGap * (#Goals.Steps - 1)) / #Goals.Steps)
	local function pipX(place: number): number
		return inset + (place - 1) * (pipWidth + slotGap) + pipWidth / 2
	end
	local pips: { { frame: Frame, face: ({ Color3 }) -> (), icon: Frame, tick: Frame } } = {}
	for i, step in Goals.Steps do
		local pip, face = plaque({ Name = `Pip{i}`, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(pipX(i), pipMiddle), Size = UDim2.fromOffset(pipWidth, slot), ZIndex = 4, Parent = strip }, 0)
		local icon = iconHolder(pip, slot - 2, UDim2.new(0, 3, 0.5, 0), Vector2.new(0, 0.5))
		setIcon(icon, step.icon)
		icon.ZIndex = 5
		-- a finished step shows a check in place of its picture
		local tick = iconHolder(pip, slot - 4, UDim2.new(0, 4, 0.5, 0), Vector2.new(0, 0.5))
		setIcon(tick, "check")
		tick.ZIndex = 6
		oneLine(Ui.text({ Name = "StepName", Position = UDim2.fromOffset(slot, 0), Size = UDim2.new(1, -slot - 3, 1, 0),
			FontFace = Theme.Fonts.button, TextColor3 = C.ink, Text = step.name, ZIndex = 5, Parent = pip }),
			if compact then 14 else 18)
		Tooltip.attach(pip, function()
			return Tips.step(i)
		end, { side = "top" })
		pips[i] = { frame = pip, face = face, icon = icon, tick = tick }
	end

	-- the road: a panel of its own over the card, wider than it, with what is next in big letters over
	-- the bar (RoadBar). A press opens the whole road
	local roadWidth, roadHeight = layout.hint.road, rise - 2
	local panelPad = if compact then 5 else 7
	local headHeight = if compact then 20 else 28
	local panel = Ui.box({ Name = "RoadPanel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2),
		Size = UDim2.fromOffset(roadWidth, roadHeight), BackgroundColor3 = C.window, Active = true, Visible = false, Parent = root }, 9)
	Ui.rim(panel, C.gold)
	Theme.glow(panel, C.gold, 16, 0.6)
	local nextPlate, nextBody = Anim.tile({ Name = "UpNext", Position = UDim2.fromOffset(panelPad, panelPad - 2),
		Size = UDim2.fromOffset(roadWidth - panelPad * 2, headHeight), ZIndex = 4, Parent = panel }, { hover = 1.02, press = 0.97 })
	nextBody.BackgroundColor3 = C.text
	Theme.gradient(nextBody, { C.card, C.well })
	local nextSize = if compact then 16 else 21
	local priceWidth = if compact then 78 else 104
	local nextWords = Ui.text({ Name = "NextWords", Position = UDim2.fromOffset(priceWidth, 0),
		Size = UDim2.new(1, -priceWidth * 2, 1, 0), FontFace = Theme.Fonts.button, TextSize = nextSize,
		TextColor3 = C.cream, TextScaled = true, ZIndex = 3, Parent = nextBody })
	Ui.make("UITextSizeConstraint", { MaxTextSize = nextSize, Parent = nextWords })
	local priceRow, setNextPrice = Amount.new(nextBody, { size = nextSize, outline = 0.14, align = Enum.HorizontalAlignment.Right,
		props = { Name = "NextPrice", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0),
			Size = UDim2.new(0, priceWidth - 8, 1, 0), ZIndex = 5 } })
	local barTopRoad = panelPad + headHeight + (if compact then 1 else 4)
	local road = RoadBar.new(panel, UDim2.fromOffset(panelPad, barTopRoad), roadWidth - panelPad * 2, roadHeight - barTopRoad - panelPad)
	local overRoad = Ui.make("TextButton", { Name = "RoadButton", Text = "", BackgroundTransparency = 1, ZIndex = 9,
		Position = UDim2.fromOffset(0, barTopRoad - 3), Size = UDim2.new(1, 0, 1, -barTopRoad + 3), Parent = panel })

	-- beside the card: shows and hides the road, and the choice is saved
	local side = layout.hint.toggle
	local toggle = Ui.button({ parent = root, face = "violet", text = "", size = UDim2.fromOffset(side, side),
		anchor = Vector2.new(0, 1), position = UDim2.new(1, if compact then 5 else 8, 1, 0) }, function()
		Settings.set("road", if Settings.on("road") then 0 else 1)
	end)
	toggle.root.Name, toggle.root.Visible = "RoadToggle", false
	local star = iconHolder(toggle.body, math.floor(side * 0.56), UDim2.new(0.5, 0, 0, 2), Vector2.new(0.5, 0))
	setIcon(star, "star")
	local word = plain(Ui.text({ Name = "Word", Position = UDim2.new(0, 0, 0.56, 0), Size = UDim2.new(1, 0, 0.32, 0), FontFace = Theme.Fonts.button,
		TextSize = if compact then 13 else 17, Text = "ROAD", ZIndex = 5, Parent = toggle.body }))
	word.TextColor3 = C.cream

	-- declared before the key that reads them: below it they were empty globals there, and V did nothing
	local onRoad = false -- the road arrives with the first upgrade
	local roadUp: boolean? = nil -- nil until first drawn, which does not animate
	local tucked = false -- a phone's chat is open over that side

	-- its key (V, or R3 on a gamepad), shown while keys or a gamepad are what is in use
	local cap = KeyCap.new({ parent = toggle.root, text = "V", size = 34, anchor = Vector2.new(0.5, 0.5),
		position = UDim2.new(1, -2, 0, 2), zIndex = 8 })
	local function dressKey()
		local now = Device.current()
		cap.root.Visible = now ~= "touch"
		if now ~= "touch" then
			cap.set(if now == "pad" then "R3" else "V", now :: any)
		end
	end
	Device.watch(cap.root, dressKey)
	local function key(input: InputObject)
		if input.KeyCode ~= Enum.KeyCode.V and input.KeyCode ~= Enum.KeyCode.ButtonR3 then
			return
		end
		local hud = root.Parent
		if not UserInputService:GetFocusedTextBox() and onRoad and not tucked and root.Visible and hud and (hud :: GuiObject).Visible then
			cap.tap()
			Settings.set("road", if Settings.on("road") then 0 else 1)
		end
	end
	local links = { UserInputService.InputBegan:Connect(key) }
	root.Destroying:Connect(function()
		for _, link in links do
			link:Disconnect()
		end
	end)

	-- the drawer: the whole loop and what to save for -------------------------------
	local drawerHeight = if compact then 112 else 160
	-- the game's arcade cabinet, which pops in by itself each time it is shown
	local drawer = Ui.window({ Name = "Drawer", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -16),
		Size = UDim2.fromOffset(width, drawerHeight), Active = true, Visible = false, Parent = root }, C.gold, 14)

	local tiles: { { face: ({ Color3 }) -> (), tick: Frame, frame: Frame } } = {}
	local tileWidth, tileHeight = math.floor((width - 16 - 3 * 6) / 4), if compact then 34 else 54
	for i, step in Goals.Steps do
		-- the same stamped plates and faces as the ticket's steps
		local tile, face = plaque({ Name = `Step{i}`, Position = UDim2.fromOffset(8 + (i - 1) * (tileWidth + 6), 8),
			Size = UDim2.fromOffset(tileWidth, tileHeight), Parent = drawer })
		-- picture over name: beside it, the longest names broke in two
		local size, wordHeight = if compact then 19 else 30, if compact then 13 else 20
		setIcon(iconHolder(tile, size, UDim2.new(0.5, 0, 0, if compact then 1 else 2), Vector2.new(0.5, 0)), step.icon)
		oneLine(plain(Ui.text({ Name = "StepName", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 3, 1, -1),
			Size = UDim2.new(1, -6, 0, wordHeight), FontFace = Theme.Fonts.button, Text = step.name, Parent = tile })),
			if compact then 13 else 19)
		local tick = iconHolder(tile, if compact then 16 else 22, UDim2.fromScale(0.96, 0.08), Vector2.new(0.5, 0.5))
		setIcon(tick, "check")
		Tooltip.attach(tile, function()
			return Tips.step(i)
		end, { side = "top", tap = true })
		tiles[i] = { face = face, tick = tick, frame = tile }
	end

	local tip = plain(Ui.text({ Name = "Tip", Position = UDim2.fromOffset(10, tileHeight + 12),
		Size = UDim2.new(1, -20, 0, if compact then 18 else 26), TextSize = if compact then 13 else 19, TextScaled = true,
		TextColor3 = C.soft, Parent = drawer }))
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 13 else 19, Parent = tip })

	local rowTop = tileHeight + (if compact then 34 else 44)
	local rowHeight = drawerHeight - rowTop - 6
	local row = Ui.clear({ Name = "Unlock", Position = UDim2.fromOffset(8, rowTop), Size = UDim2.new(1, -16, 0, rowHeight),
		Parent = drawer })
	Tooltip.attach(row, Tips.unlock, { side = "top", tap = true })
	local unlockIcon = iconHolder(row, rowHeight, UDim2.new())
	local unlockWidth = width - 16 - rowHeight - buttonWidth - 20
	local unlockName = plain(Ui.text({ Name = "UnlockName", Position = UDim2.fromOffset(rowHeight + 8, 0),
		Size = UDim2.fromOffset(unlockWidth, rowHeight / 2), FontFace = Theme.Fonts.name, TextSize = if compact then 13 else 18,
		TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = row }))
	local priceWide = if compact then 124 else 164 -- "999,999 / 999,999" and its coin
	local unlockTrack = Ui.clear({ Position = UDim2.fromOffset(rowHeight + 8, rowHeight / 2 + 4),
		Size = UDim2.fromOffset(unlockWidth - priceWide - 8, if compact then 10 else 16), Parent = row })
	local _, setUnlockBar = Ui.bar(unlockTrack, UDim2.new(), UDim2.fromScale(1, 1), "yellow")
	local _, setUnlockPrice, unlockPrice = Amount.new(row, { size = if compact then 13 else 18, outline = 0.14,
		align = Enum.HorizontalAlignment.Right,
		props = { Name = "Price", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(priceWide, 20),
			Position = UDim2.fromOffset(rowHeight + 8 + unlockWidth, rowHeight / 2 + (if compact then 9 else 12)) } })
	unlockPrice.Name = "UnlockPrice"

	local unlock: Goals.Unlock? = nil
	local goal: Goals.Goal? = nil
	local anywhere = false -- they own ROLL ANYWHERE: PLAY wherever they stand
	local shownStep: number? = nil
	local distance: number? = nil
	local open = false
	local mode = ""

	local function placeRoad()
		local up = onRoad and Settings.on("road") and not tucked
		toggle.root.Visible = onRoad and not tucked
		strip.Visible = not open and not up -- the drawer says it in full
		panel.Visible = panel.Visible and not open
		if open then
			return
		elseif up and roadUp == false then
			Anim.show(panel, { rise = 30, from = 0.7, seconds = 0.3 })
			Anim.slide(toggle.body, Vector2.new(0, 6))
		elseif up then
			panel.Visible = true
		elseif roadUp then
			Anim.hide(panel)
			Anim.slide(strip, Vector2.new(0, 10))
		end
		roadUp = up
	end

	-- where a "DONE!" stamp stands: over the strip or the road, and over the drawer while that is open
	local function stampAt(): UDim2
		local over = if open then drawerHeight + 16 elseif roadUp then rise else bare
		return UDim2.new(0, medal / 2 + 20, 0, -over - 4)
	end

	local function setOpen(on: boolean)
		if open == on then
			return
		end
		open = on
		if on then
			drawer.Visible = true
		else
			Anim.hide(drawer)
		end
		placeRoad()
		if actions.opened then
			actions.opened(on)
		end
		for _, child in root:GetChildren() do
			if child.Name == "Done" then -- two can be up at once
				(child :: any).Position = stampAt()
			end
		end
	end

	local unlockButton = Ui.button({ parent = row, face = "grey", size = UDim2.fromOffset(buttonWidth, math.min(rowHeight, buttonHeight)),
		anchor = Vector2.new(1, 0.5), position = UDim2.fromScale(1, 0.5), text = "LOOK" }, function()
		if unlock then
			setOpen(false)
			if unlock.focus then
				actions.open("upgrades", unlock.focus)
			else
				actions.show("clawUp") -- only the claw machine is not sold in UPGRADES
			end
		end
	end)
	unlockButton.root.Name = "UnlockButton"

	local function openRoad()
		actions.open("progress")
	end
	nextPlate.Activated:Connect(openRoad)
	overRoad.Activated:Connect(openRoad)

	-- what the card's one button does right now
	local button = Ui.button({ parent = body, face = "lime", size = UDim2.fromOffset(buttonWidth, buttonHeight),
		anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -(if compact then 8 else 12), 0.5, 0), text = "SHOW ME" }, function()
		if mode == "PLAY" then
			actions.play()
		elseif mode == "ITEMS" then
			actions.open("items")
		elseif mode == "MY ARCADE" then
			actions.home()
		elseif mode == "UPGRADE" then
			actions.open("clawpath")
		else
			actions.show()
		end
	end)
	button.root.Name = "QuestButton"
	button.root.ZIndex = 4

	local function paintButton()
		if not goal then
			return
		end
		local d = distance
		local new = if goal.action == "items" then "ITEMS"
			elseif goal.action == "home" then "MY ARCADE"
			elseif anywhere and goal.target == "claw" then "PLAY"
			elseif d and d > FAR then "MY ARCADE"
			elseif goal.target == "claw" and d and d <= Config.Claw.PlayRange then "PLAY"
			elseif goal.action == "upgrade" and d and d <= Config.Claw.PlayRange then "UPGRADE"
			elseif d and d <= 9 then "HERE!"
			else "SHOW ME"
		if new ~= mode then
			mode = new
			button.label.Text = new
			button.setFace(if new == "PLAY" or new == "UPGRADE" then "lime" elseif new == "HERE!" then "grey" else "yellow")
			if new == "PLAY" or new == "UPGRADE" then
				Anim.punch(button.root, 1.1)
			end
		end
	end

	local function celebrate(done: string)
		local stamp, face = plaque({ Name = "Done", AnchorPoint = Vector2.new(0.5, 1), Position = stampAt(),
			Size = UDim2.fromOffset(if compact then 96 else 130, if compact then 24 else 32), ZIndex = 6, Parent = root })
		face(Theme.Faces.lime)
		plain(Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = if compact then 13 else 18,
			Text = `{done} DONE!`, ZIndex = 7, Parent = stamp }))
		Anim.stamp(stamp, 1.8, -12)
		Anim.punch(seal, 1.25)
		Fx.play("news_good")
		task.delay(1.2, function()
			if stamp.Parent then
				Anim.close(stamp)
			end
		end)
	end

	card.Activated:Connect(function()
		setOpen(not open)
	end)

	local function draw(s: any, away: boolean?, cart: boolean?)
		local new = Goals.now(s, away, cart)
		if not new then
			goal = nil
			setOpen(false)
			return
		end
		goal = new
		anywhere = s.store ~= nil and s.store.passes.roll_anywhere == true
		local step = Goals.Steps[new.step]
		local moved = shownStep ~= new.step
		if moved then
			-- only the loop going round in order counts as finishing a step
			-- (selling with nothing to upgrade yet goes straight back to winning)
			local finished = shownStep and (new.step == shownStep % #Goals.Steps + 1 or (shownStep == 3 and new.step == 1))
			if finished then
				celebrate(Goals.Steps[shownStep :: number].name)
				Anim.slide(body, Vector2.new(0, 10))
			end
			shownStep = new.step
		end
		if moved then
			recolor(Theme.Faces[step.face])
			recolorSeal(Theme.Faces[step.face], Badges.of({ step = step.id }))
			recolorStrip(Theme.Faces[step.face])
		end
		setIcon(picture, step.icon)
		words.Text = if compact then new.short else new.words
		track.Visible = new.progress ~= nil
		if new.progress then
			setBar(new.progress)
		end
		local said = new.count or ""
		setCount(said, if string.match(said, "^PLAY %d") or string.match(said, "^UPGRADE %d") or string.match(said, "TO UPGRADE$") then "coins" elseif string.match(said, "^BAG %d") then "bag"
			elseif string.match(said, "TICKETS?$") then "ticket" else "")
		-- with neither a bar nor a count, the words take the middle of the space
		local alone = new.progress == nil and said == ""
		words.Position = UDim2.fromOffset(left, if alone then math.floor((height - wordsHeight) / 2) else wordsTop)
		local order = Goals.order(s)
		local rank = table.find(order, new.step) :: number
		for i, pip in pips do
			local place = table.find(order, i) :: number
			local kind = if i == new.step then "now" elseif place < rank then "done" else "later"
			pip.frame.Position = UDim2.fromOffset(pipX(place), pipMiddle)
			pip.face(Theme.Faces[if kind == "later" then "grey" else PIP_FACES[kind]])
			pip.icon.Visible = kind ~= "done"
			pip.tick.Visible = kind == "done"
			if moved and kind == "now" then
				Anim.punch(pip.frame)
			end
		end
		for i, tile in tiles do
			local place = table.find(order, i) :: number
			tile.frame.Position = UDim2.fromOffset(8 + (place - 1) * (tileWidth + 6), 8)
			tile.face(Theme.Faces[PIP_FACES[if i == new.step then "now" elseif place < rank then "done" else "later"]])
			tile.tick.Visible = place < rank
			if moved and i == new.step then
				Anim.punch(tile.frame)
			end
		end
		tip.Text = step.tip

		unlock = Goals.unlock(s)
		row.Visible = unlock ~= nil
		if unlock then
			setIcon(unlockIcon, unlock.icon)
			unlockName.Text = `NEXT UNLOCK: {unlock.name}`
			setUnlockBar(unlock.progress, if unlock.ready then "lime" else "yellow")
			setUnlockPrice(if unlock.ready then "READY!" else `{Ui.coinText(s.coins)} / {Ui.priceText(unlock.cost)}`, if unlock.ready then "" else "coins")
			unlockButton.label.Text = if not unlock.focus then "SHOW ME" elseif unlock.ready then "BUY IT" else "LOOK"
			unlockButton.setFace(if unlock.ready then "lime" else "grey")
		end
		-- the road arrives with the first upgrade, so the four steps stay up until the loop has gone round once
		onRoad = not Goals.unplayed(s) and Builds.has(s, "claw") and Goals.upgraded(s)
		road.root.Visible, nextPlate.Visible = onRoad, onRoad
		toggle.setFace(if Settings.on("road") then "yellow" else "violet")
		placeRoad()
		if onRoad then
			local at = Road.of(s)
			road.draw(at)
			nextWords.Text = at.next
			nextWords.TextColor3 = if at.ready then C.green else C.cream
			priceRow.Visible = at.coins ~= nil
			if at.coins then
				setNextPrice(Numbers.short(at.coins, true), "coins")
			end
		end
		-- the "!" is for what can be bought that the strip does not name: the machine's own step it does
		alert(if unlock and unlock.ready and not Goals.unplayed(s) and (new.target == "clawUp" or unlock.focus or not onRoad) then "!" else nil)
		paintButton()
	end

	return {
		root = root,
		draw = draw,
		near = function(studs: number?)
			distance = studs
			paintButton()
		end,
		setVisible = function(on: boolean)
			local show = on and goal ~= nil
			if show and not root.Visible then
				root.Visible = true
				Anim.slide(body, Vector2.new(0, 16))
			elseif not show then
				root.Visible = false
				setOpen(false)
			end
		end,
		aside = function(on: boolean)
			if tucked ~= on then
				tucked = on
				placeRoad()
			end
		end,
		close = function()
			setOpen(false)
		end,
		drawerTop = function(): number?
			local hint = layout.hint
			return if open then layout.screen.h - hint.bottom - hint.height - 16 - drawerHeight else nil
		end,
		roadTop = function(): number?
			local hint = layout.hint
			return if roadUp and not open then layout.screen.h - hint.bottom - hint.height - rise else nil
		end,
	}
end

-- Where the card is, in pixels from the very top of the screen: its left, right and top. nil while it is hidden.
function Quest.spot(): (number?, number, number)
	local root = current
	local gui = root and root:FindFirstAncestorOfClass("ScreenGui")
	local hud = root and root.Parent
	if not root or not gui or not root.Visible or (hud and hud:IsA("GuiObject") and not hud.Visible) then
		return nil, 0, 0
	end
	local at = root.AbsolutePosition - gui.AbsolutePosition
	local left, right, top = at.X, at.X + root.AbsoluteSize.X, at.Y
	for _, name in { "Strip", "RoadPanel", "RoadToggle" } do
		local part = root:FindFirstChild(name)
		if part and part:IsA("GuiObject") and part.Visible then
			local from = part.AbsolutePosition - gui.AbsolutePosition
			left, right = math.min(left, from.X), math.max(right, from.X + part.AbsoluteSize.X)
			top = math.min(top, from.Y)
		end
	end
	return left, right, top
end

return Quest
