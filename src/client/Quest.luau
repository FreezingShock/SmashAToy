-- The guide card above the tools: a prize ticket (Ticket.luau) with the step of the loop, how far
-- along it is and one button that helps. A tap opens the whole loop and the next unlock over it.
-- What it says is decided in shared/Goals; everything here is updated in place, never rebuilt, so
-- a press is not lost when the coins change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Badges = require(Shared:WaitForChild("Badges"))
local Config = require(Shared:WaitForChild("Config"))
local Goals = require(Shared:WaitForChild("Goals"))
local HudLayout = require(Shared:WaitForChild("HudLayout"))

local Amount = require(script.Parent.Amount)
local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Fx = require(script.Parent.Fx)
local Icons = require(script.Parent.Icons)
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
local function plaque(props: { [string]: any }): (Frame, ({ Color3 }) -> ())
	local plate = Ui.box(props, 6)
	if Art.ready("tag") then
		plate.BackgroundTransparency = 1
		local art = Art.new("tag", { Position = UDim2.fromOffset(-3, -3), Size = UDim2.new(1, 6, 1, 6), ZIndex = plate.ZIndex,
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
	local medal = if compact then height + 8 else math.min(height, 100)
	local buttonWidth, buttonHeight = if compact then 92 else 136, if compact then 36 else 60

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
	-- its rows, from the top: the four steps (not on a phone), the words, and the bar with its count inside
	local pipHeight, pipGap = 30, 6
	local wordsHeight = if compact then 17 else 26
	local barHeight = if compact then 14 else 22
	local rowGap = if compact then 6 else 4
	local top = math.floor((height - (if compact then 0 else pipHeight + rowGap) - wordsHeight - rowGap - barHeight) / 2)
	local pipMiddle = top + math.floor(pipHeight / 2)
	local wordsTop = if compact then top else top + pipHeight + rowGap
	local barTop = wordsTop + wordsHeight + rowGap
	local each = math.floor((textWidth - pipGap * (#Goals.Steps - 1)) / #Goals.Steps)
	local function pipX(place: number): number
		return left + (place - 1) * (each + pipGap) + each / 2
	end

	-- the four steps in a row; phones have no room and show them in the drawer
	local pips: { { frame: Frame, face: ({ Color3 }) -> (), label: TextLabel, tick: Frame } } = {}
	if not compact then
		for i, step in Goals.Steps do
			local pip, face = plaque({ Name = `Pip{i}`, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(pipX(i), pipMiddle), Size = UDim2.fromOffset(each, pipHeight - 3),
				ZIndex = 2, Parent = body })
			local label = plain(Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = 21, Text = step.name,
				ZIndex = 4, Parent = pip }))
			local tick = iconHolder(pip, 20, UDim2.new(0, 2, 0, 1), Vector2.new(0.5, 0.5))
			setIcon(tick, "check")
			tick.ZIndex = 5
			Tooltip.attach(pip, function()
				return Tips.step(i)
			end, { side = "top" })
			pips[i] = { frame = pip, face = face, label = label, tick = tick }
		end
	end

	local words = plain(Ui.text({ Name = "Words", Position = UDim2.fromOffset(left, wordsTop),
		Size = UDim2.fromOffset(textWidth, wordsHeight), FontFace = Theme.Fonts.body,
		TextSize = if compact then 17 else 22, TextScaled = true, ZIndex = 3, Parent = body }))
	Ui.make("UITextSizeConstraint", { MaxTextSize = if compact then 17 else 22, Parent = words })

	-- the bar fills the column, and its count is written large across the middle of it
	local track = Ui.clear({ Name = "Track", Position = UDim2.fromOffset(left, barTop),
		Size = UDim2.fromOffset(textWidth, barHeight), ZIndex = 3, Parent = body })
	local _, setBar = Ui.bar(track, UDim2.new(), UDim2.fromScale(1, 1), "yellow")
	local countRow, setCount, count = Amount.new(body, { size = if compact then 14 else 18, outline = 0.18,
		align = Enum.HorizontalAlignment.Center, props = { Name = "Tally", Position = UDim2.fromOffset(left, barTop),
			Size = UDim2.fromOffset(textWidth, barHeight), ZIndex = 5 } })
	count.Name = "Count"
	local seal, recolorSeal = Ticket.seal(root, Theme.Faces.cyan, medal, Badges.of({ step = Goals.Steps[1].id }))
	seal.Position = UDim2.new(0, medal / 2, 0.5, 0)
	local picture = iconHolder(seal, math.floor(medal * 0.62), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	local alert = Ui.badge(seal, if compact then 18 else 24, UDim2.fromScale(0.86, 0.14))

	-- what to save for, always in sight: a thin tab on top of the card -----------------
	local savingHeight = layout.hint.saving
	local savingWidth = if compact then 270 else 400
	local saving, savingBody = Anim.tile({ Name = "Saving", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 1),
		Size = UDim2.fromOffset(savingWidth, savingHeight), Visible = false, Parent = root }, { hover = 1.02, press = 0.97 })
	savingBody.BackgroundColor3 = C.window
	local savingSize = if compact then 12 else 17
	local savingIcon = iconHolder(savingBody, savingHeight - 2, UDim2.fromOffset(3, 1))
	local nameWidth = math.floor(savingWidth * 0.56)
	local savingName = plain(Ui.text({ Name = "SavingName", Position = UDim2.fromOffset(savingHeight + 4, 0),
		Size = UDim2.fromOffset(nameWidth, savingHeight), FontFace = Theme.Fonts.button, TextSize = savingSize,
		TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3, Parent = savingBody }))
	local barLeft = savingHeight + nameWidth + 10
	local savingTrack = Ui.clear({ Position = UDim2.fromOffset(barLeft, 3),
		Size = UDim2.fromOffset(savingWidth - barLeft - 4, savingHeight - 6), ZIndex = 3, Parent = savingBody })
	local _, setSavingBar = Ui.bar(savingTrack, UDim2.new(), UDim2.fromScale(1, 1), "yellow")
	local savingPrice = plain(Ui.text({ Name = "SavingPrice", Position = UDim2.fromOffset(barLeft, 0),
		Size = UDim2.fromOffset(savingWidth - barLeft - 4, savingHeight), FontFace = Theme.Fonts.value,
		TextSize = savingSize, TextColor3 = C.cream, ZIndex = 5, Parent = savingBody }))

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
		saving.Visible = not on and saving:GetAttribute("Wanted") == true -- the drawer says it in full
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

	saving.Activated:Connect(function()
		setOpen(true)
	end)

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
		local stamp, face = plaque({ Name = "Done", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, medal / 2 + 20, 0, -4),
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
		words.Position = UDim2.fromOffset(left, if alone then math.floor((wordsTop + barTop + barHeight - wordsHeight) / 2) else wordsTop)
		local order = Goals.order(s)
		local rank = table.find(order, new.step) :: number
		for i, pip in pips do
			local place = table.find(order, i) :: number
			pip.frame.Position = UDim2.fromOffset(pipX(place), pipMiddle)
			local kind = if i == new.step then "now" elseif place < rank then "done" else "later"
			pip.face(Theme.Faces[PIP_FACES[kind]])
			pip.tick.Visible = kind == "done"
			-- the current one stands taller than its neighbours
			pip.frame.Size = UDim2.fromOffset(each, if kind == "now" then pipHeight + 2 else pipHeight - 3)
			pip.label.TextSize = if kind == "now" then 23 else 21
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
		local goingFor = Goals.saving(s, new)
		saving:SetAttribute("Wanted", goingFor ~= nil)
		saving.Visible = goingFor ~= nil and not open
		if goingFor then
			setIcon(savingIcon, goingFor.icon)
			savingName.Text = goingFor.name
			setSavingBar(goingFor.progress, if goingFor.ready then "lime" else "yellow")
			savingPrice.Text = if goingFor.ready then "READY!" else `{Ui.number(s.coins)} / {Ui.number(goingFor.cost)}`
		end
		alert(if unlock and unlock.ready and not Goals.unplayed(s) then "!" else nil)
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
	local tab = root:FindFirstChild("Saving")
	local extra = if tab and tab:IsA("GuiObject") and tab.Visible then tab.AbsoluteSize.Y else 0
	return at.X, at.X + root.AbsoluteSize.X, at.Y - extra
end

return Quest
