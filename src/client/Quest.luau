-- The guide card above the tools: a prize ticket (Ticket.luau) with the step of the loop, how far
-- along it is and one button that helps. It is kept small (Nate): a tap opens the whole loop and the next unlock over it.
-- What it says is decided in shared/Goals; everything here is updated in place, never rebuilt, so
-- a press is not lost when the coins change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared:WaitForChild("Badges"))
local Builds = require(Shared:WaitForChild("Builds"))
local Config = require(Shared:WaitForChild("Config"))
local Goals = require(Shared:WaitForChild("Goals"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))
local Road = require(Shared:WaitForChild("Road"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
local RoadBar = require(script.Parent.RoadBar)
local Theme = require(script.Parent.Theme)
local Ticket = require(script.Parent.Ticket)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local Ui = require(script.Parent.Ui)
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
}

export type Quest = {
	root: Frame,
	draw: (state: any, away: boolean?, cart: boolean?) -> (), -- as in Goals.now
	near: (distance: number?) -> (), -- studs to the target, every frame
	setVisible: (on: boolean) -> (),
	close: () -> (),
}

local function plain(label: TextLabel)
	Theme.outline(label, nil, 0.14)
	return label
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
	-- steps of the loop, each in its own equal slot, then what is next on the road, and under them the road
	-- itself (RoadBar). Nothing in it touches the rim or a neighbor (Nate): the step to do now is told by
	-- its color, not by its size. Until the first claw win there is no road, and the strip is one row
	local bare, rise = layout.hint.strip, layout.hint.saving -- how far the strip stands above the card
	local stripHeight = rise + 2
	local strip = Ui.clear({ Name = "Strip", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, medal / 2, 0, 2),
		Size = UDim2.fromOffset(ticketWidth, bare + 2), Parent = root })
	local _, recolorStrip = Ticket.body(Ui.clear({ Size = UDim2.fromScale(1, 1), Parent = strip }), ticketWidth, stripHeight, Theme.Faces.cyan)
	local slot = bare - (if compact then 10 else 12)
	local slotGap = if compact then 3 else 5
	local inset = math.floor(bare * 0.14) + 4 -- past the drawn rim
	local pipMiddle = math.floor(bare / 2) + 1
	local function pipX(place: number): number
		return inset + (place - 1) * (slot + slotGap) + slot / 2
	end
	local pips: { { frame: Frame, face: ({ Color3 }) -> (), icon: Frame, tick: Frame } } = {}
	for i, step in Goals.Steps do
		local pip, face = plaque({ Name = `Pip{i}`, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(pipX(i), pipMiddle), Size = UDim2.fromOffset(slot, slot), ZIndex = 4, Parent = strip }, 0)
		local icon = iconHolder(pip, slot - 6, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		setIcon(icon, step.icon)
		icon.ZIndex = 5
		-- a finished step shows a check in place of its picture
		local tick = iconHolder(pip, slot - 8, UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
		setIcon(tick, "check")
		tick.ZIndex = 6
		Tooltip.attach(pip, function()
			return Tips.step(i)
		end, { side = "top" })
		pips[i] = { frame = pip, face = face, icon = icon, tick = tick }
	end

	-- what is next on the road, on a dark plate beside the steps; a press opens the whole road
	local plateLeft = inset + #Goals.Steps * (slot + slotGap) + 3
	local plateWidth = ticketWidth - plateLeft - inset
	local nextPlate, nextBody = Anim.tile({ Name = "UpNext", Position = UDim2.fromOffset(plateLeft, pipMiddle - slot / 2),
		Size = UDim2.fromOffset(plateWidth, slot), Visible = false, ZIndex = 4, Parent = strip }, { hover = 1.02, press = 0.97 })
	nextBody.BackgroundColor3 = C.window
	local nextSize = if compact then 13 else 17
	local priceWidth = math.floor(plateWidth * 0.34)
	local nextWords = plain(Ui.text({ Name = "NextWords", Position = UDim2.fromOffset(6, 0),
		Size = UDim2.fromOffset(plateWidth - 12, slot), FontFace = Theme.Fonts.button, TextSize = nextSize,
		TextColor3 = C.cream, TextScaled = true, ZIndex = 3, Parent = nextBody }))
	Ui.make("UITextSizeConstraint", { MaxTextSize = nextSize, Parent = nextWords })
	local priceRow, setNextPrice = Amount.new(nextBody, { size = nextSize, outline = 0.14, align = Enum.HorizontalAlignment.Right,
		props = { Name = "NextPrice", Position = UDim2.fromOffset(plateWidth - priceWidth - 6, 0),
			Size = UDim2.fromOffset(priceWidth, slot), ZIndex = 5 } })
	local barHeightRoad = rise - bare - (if compact then 3 else 6)
	local road = RoadBar.new(strip, UDim2.fromOffset(inset, bare - (if compact then 0 else 1)), ticketWidth - inset * 2, barHeightRoad)
	road.root.Visible = false
	local overRoad = Ui.make("TextButton", { Name = "RoadButton", Text = "", BackgroundTransparency = 1, Visible = false, ZIndex = 9,
		Position = UDim2.fromOffset(0, bare - 3), Size = UDim2.new(1, 0, 1, -bare + 3), Parent = strip })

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
		local size = tileHeight - (if compact then 8 else 14)
		setIcon(iconHolder(tile, size, UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5)), step.icon)
		plain(Ui.text({ Position = UDim2.fromOffset(size + 10, 0), Size = UDim2.new(1, -size - 14, 1, 0),
			FontFace = Theme.Fonts.button, TextSize = if compact then 15 else 23, Text = step.name, Parent = tile }))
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
	local unlockTrack = Ui.clear({ Position = UDim2.fromOffset(rowHeight + 8, rowHeight / 2 + 4),
		Size = UDim2.fromOffset(unlockWidth - 100, if compact then 10 else 16), Parent = row })
	local _, setUnlockBar = Ui.bar(unlockTrack, UDim2.new(), UDim2.fromScale(1, 1), "yellow")
	local _, setUnlockPrice, unlockPrice = Amount.new(row, { size = if compact then 13 else 18, outline = 0.14,
		props = { Name = "Price", AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(94, 20),
			Position = UDim2.fromOffset(rowHeight + unlockWidth - 84, rowHeight / 2 + (if compact then 9 else 12)) } })
	unlockPrice.Name = "UnlockPrice"

	local unlock: Goals.Unlock? = nil
	local goal: Goals.Goal? = nil
	local anywhere = false -- they own ROLL ANYWHERE: PLAY wherever they stand
	local shownStep: number? = nil
	local distance: number? = nil
	local open = false
	local mode = ""

	local function setOpen(on: boolean)
		if open == on then
			return
		end
		open = on
		strip.Visible = not on -- the drawer says it in full
		if on then
			drawer.Visible = true
		else
			Anim.hide(drawer)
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
		local stamp, face = plaque({ Name = "Done", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, medal / 2 + 20, 0, -layout.hint.saving - 4),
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
			local finished = shownStep and new.step == shownStep % #Goals.Steps + 1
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
		setCount(said, if string.match(said, "^PLAY %d") or string.match(said, "^UPGRADE %d") then "coins" elseif string.match(said, "^BAG %d") then "bag"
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
			setUnlockPrice(if unlock.ready then "READY!" else `{Ui.number(s.coins)} / {Ui.number(unlock.cost)}`, if unlock.ready then "" else "coins")
			unlockButton.label.Text = if not unlock.focus then "SHOW ME" elseif unlock.ready then "BUY IT" else "LOOK"
			unlockButton.setFace(if unlock.ready then "lime" else "grey")
		end
		-- the road arrives with the first claw win
		local onRoad = not Goals.unplayed(s) and Builds.has(s, "claw")
		road.root.Visible, overRoad.Visible, nextPlate.Visible = onRoad, onRoad, onRoad
		strip.Size = UDim2.fromOffset(ticketWidth, if onRoad then stripHeight else bare + 2)
		if onRoad then
			local at = Road.of(s)
			road.draw(at)
			nextWords.Text = at.next
			nextWords.TextColor3 = if at.ready then C.green else C.cream
			priceRow.Visible = at.coins ~= nil
			nextWords.Size = UDim2.fromOffset(plateWidth - 12 - (if at.coins then priceWidth else 0), slot)
			if at.coins then
				setNextPrice(Road.short(at.coins), "coins")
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
		close = function()
			setOpen(false)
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
	local tab = root:FindFirstChild("Strip")
	local extra = if tab and tab:IsA("GuiObject") and tab.Visible then tab.AbsoluteSize.Y * 0.85 else 0
	return at.X, at.X + root.AbsoluteSize.X, at.Y - extra
end

return Quest
