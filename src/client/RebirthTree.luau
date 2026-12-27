-- The rebirth area's screen: every upgrade of the tree as a pixel button hanging in the room, the
-- Stars at the top, what the picked one does at the bottom, and the way back up. The room is
-- client/Cosmos; client/Rebirth owns the camera and asks this where it should be.
--
-- A button is drawn where its place in the room is on the screen, so moving the camera moves the
-- tree and everything behind it together. Drag, pinch, wheel, or walk through it with a gamepad.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Prestige = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Prestige"))

local Controls = require(script.Parent.Controls)
local Anim = require(script.Parent.Anim)
local Cosmos = require(script.Parent.Cosmos)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Icons = require(script.Parent.Icons)
local Motion = require(script.Parent.Motion)
local Particles = require(script.Parent.Particles)
local Pixel = require(script.Parent.Pixel)
local RebirthSound = require(script.Parent.RebirthSound)
local RebirthTitle = require(script.Parent.RebirthTitle)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local RebirthTree = {}

RebirthTree.Fov = 50
RebirthTree.Dim = 0.32 -- how much darker the room is behind the buttons
local SIDE, BIG = 62, 86 -- pixels of a button when the whole tree fits the screen
local PER_STUD = 12.4 -- pixels a stud of the tree takes then, on a 720 high screen
local NEAR, FARTHEST = 30, 66 -- how close and how far the camera gets
local REACH = Vector2.new(5.6 * Cosmos.Column, 3 * Cosmos.Row) -- it stays over the tree

local STEPS = { 2, 1 } -- the corner of every button and plate here
local RUN, GATHER = 0.5, 0.42 -- seconds: the light along the branch, then the voxels coming together
RebirthTree.Times = { run = RUN, gather = GATHER, open = 0.35 }

local SHADE = Theme.hex("0D0822")

type Knob = {
	node: Prestige.Node, holder: Frame, zoom: UIScale, button: TextButton, body: Frame, halo: Frame,
	setRim: (Color3) -> (), setFace: (Color3) -> (), setTop: (Color3) -> (), setLip: (Color3) -> (),
	icon: GuiObject, price: Frame, priceText: TextLabel, setPrice: (Color3) -> (),
	state: string?, side: number,
}

-- a plate with stepped corners: an outer rim, a face inside it, a light upper edge and a dark lower one
local function plate(parent: Instance, block: number, layer: number): (Frame, (Color3) -> (), (Color3) -> (), (Color3) -> (), (Color3) -> ())
	local _, setInk = Pixel.box({ Size = UDim2.new(1, block * 2, 1, block * 2), Position = UDim2.fromOffset(-block, -block), ZIndex = layer, Parent = parent }, C.ink, block, STEPS)
	setInk(C.ink)
	local _, setRim = Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = layer, Parent = parent }, C.edge, block, STEPS)
	local inner = Ui.clear({ Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), ZIndex = layer, Parent = parent })
	local _, setLip = Pixel.box({ Size = UDim2.fromScale(1, 1), ZIndex = layer, Parent = inner }, SHADE, block, STEPS)
	local _, setTop = Pixel.box({ Size = UDim2.new(1, 0, 1, -block), ZIndex = layer, Parent = inner }, SHADE, block, STEPS)
	local _, setFace = Pixel.box({ Position = UDim2.fromOffset(0, block), Size = UDim2.new(1, 0, 1, -block * 2), ZIndex = layer, Parent = inner }, SHADE, block, STEPS)
	return inner, setRim, setFace, setTop, setLip
end

local function star(parent: Instance, size: number, order: number?): GuiObject
	local icon = Icons.new("star", size, parent)
	icon.LayoutOrder = order or 0
	return icon
end

-- `room` is the Cosmos. `buy` asks the server for an upgrade, `leave` starts the way back up.
function RebirthTree.new(room: any, buy: (string) -> (), leave: () -> (), rest: (() -> ())?)
	local parent, compact, scaler = Hud.stage()
	local layer = Ui.clear({ Name = "RebirthTree", Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = parent })
	local sky = Ui.make("TextButton", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Selectable = false, Active = true, ZIndex = 1, Parent = layer })
	local knobs: { Knob } = {}
	local byId: { [string]: Knob } = {}
	local state: any = nil
	local picked: string? = nil
	local busy: { [string]: boolean } = {} -- bought, and still being shown
	local waiting: string? = nil -- asked for, not answered yet
	local shown, left = false, false
	local gone = false

	-- the camera over the tree ---------------------------------------------------------------------

	local size = Workspace.CurrentCamera.ViewportSize
	local slope = math.tan(math.rad(RebirthTree.Fov / 2))
	-- far enough to see the whole tree, but never so far that a button gets too small for a thumb
	local whole = (REACH.X + 6) / (slope * size.X / math.max(size.Y, 1))
	local home = math.clamp(math.max(whole, 57), NEAR, if compact then 40 else FARTHEST)
	local at, goal = Vector2.zero, Vector2.zero
	local away, awayGoal = home, home
	local shove = 0 -- the camera's jolt toward an upgrade that arrives

	local function setGoal(x: number, y: number)
		-- the closer it is, the further it may go
		local slack = math.clamp((FARTHEST - awayGoal) / (FARTHEST - NEAR), 0, 1)
		goal = Vector2.new(math.clamp(x, -REACH.X * slack, REACH.X * slack), math.clamp(y, -REACH.Y * slack, REACH.Y * slack))
	end
	local function zoomTo(distance: number)
		awayGoal = math.clamp(distance, NEAR, math.max(home, FARTHEST))
		setGoal(goal.X, goal.Y)
	end

	-- the top and the bottom ------------------------------------------------------------------------

	local top = Ui.clear({ Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 6 else 14),
		Size = UDim2.fromOffset(if compact then 420 else 640, if compact then 58 else 98), ZIndex = 8, Parent = layer })
	-- the words of the dive end up here
	local titleSize, titleAt = if compact then 48 else 92, if compact then 16 else 32
	local title: any = nil
	local words = ""
	local purse, row = Ui.pill({ Name = "Stars", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if compact then 41 else 78), ZIndex = 8, Parent = top },
		if compact then 24 else 34, Prestige.Arms.core.color, C.window)
	star(row, if compact then 18 else 26, 1)
	local stars = Ui.text({ FontFace = Theme.Fonts.value, TextSize = if compact then 16 else 22, TextColor3 = C.cream, Size = UDim2.fromOffset(0, if compact then 16 else 22),
		AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, LayoutOrder = 2, Text = "0", ZIndex = 9, Parent = row })

	local block = if compact then 3 else 4
	local cardSize = if compact then Vector2.new(440, 66) else Vector2.new(640, 96)
	local card = Ui.clear({ Name = "Card", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if compact then -10 else -20),
		Size = UDim2.fromOffset(cardSize.X, cardSize.Y), Active = true, ZIndex = 8, Parent = layer })
	local inside, setCardRim, setCardFace, setCardTop = plate(card, block, 8)
	setCardFace(C.window)
	local pad = if compact then 8 else 14
	local art = if compact then 40 else 60
	local picture: GuiObject? = nil
	local nameLabel = Ui.text({ Name = "Title", Position = UDim2.fromOffset(art + pad * 2, if compact then 5 else 10), Size = UDim2.new(1, -art - pad * 3 - (if compact then 120 else 180), 0, if compact then 20 else 30),
		TextSize = if compact then 19 else 28, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 10, Parent = inside })
	Theme.outline(nameLabel)
	local lineLabel = Ui.text({ Name = "Line", Position = UDim2.fromOffset(art + pad * 2, if compact then 26 else 42), Size = UDim2.new(1, -art - pad * 3 - (if compact then 120 else 180), 0, if compact then 28 else 38),
		FontFace = Theme.Fonts.body, TextSize = if compact then 13 else 17, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 10, Parent = inside })

	local function ask(id: string)
		local node = Prestige.get(id)
		if not node or not state or not shown or busy[id] or waiting then
			return
		end
		local knob = byId[id]
		if Prestige.stateOf(state, node) ~= "open" or state.stars < node.cost then
			Fx.play("news_no")
			Anim.shake(knob.body)
			return
		end
		waiting = id
		Fx.play("button")
		buy(id)
	end

	local action = Ui.button({ parent = inside, face = "lime", text = "", anchor = Vector2.new(1, 0.5), position = UDim2.new(1, -pad, 0.5, 0),
		size = if compact then UDim2.fromOffset(112, 40) else UDim2.fromOffset(168, 58), textSize = if compact then 16 else 24 }, function()
		if picked then
			ask(picked)
		end
	end)
	action.root.ZIndex = 10
	local back = Ui.button({ parent = layer, face = "violet", text = "GO BACK UP", icon = "up", anchor = Vector2.new(1, 1),
		position = UDim2.new(1, if compact then -10 else -22, 1, if compact then -10 else -22),
		size = if compact then UDim2.fromOffset(132, 42) else UDim2.fromOffset(196, 58), textSize = if compact then 15 else 22 }, function()
		if shown then
			leave()
		end
	end)
	back.root.ZIndex = 9
	Controls.badge(back, "back", { press = function()
		if shown then
			leave()
		end
	end })

	-- drawing -------------------------------------------------------------------------------------

	local function drawCard()
		local node = Prestige.get(picked)
		if not node or not state then
			return
		end
		local arm = Prestige.Arms[node.arm]
		local now = Prestige.stateOf(state, node)
		setCardRim(if now == "locked" then C.edge else arm.color)
		setCardTop(if now == "locked" then C.card else C.card:Lerp(arm.color, 0.25))
		if not picture or picture:GetAttribute("Node") ~= node.id then
			if picture then
				picture:Destroy()
			end
			local new = Icons.new(node.icon, art, inside)
			new.AnchorPoint, new.Position, new.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, pad, 0.5, 0), 10
			new:SetAttribute("Node", node.id)
			picture = new
		end
		nameLabel.Text, nameLabel.TextColor3 = node.name, if now == "locked" then C.muted else arm.color:Lerp(C.text, 0.35)
		lineLabel.Text = node.line
		if now == "owned" then
			action.setFace("violet")
			action.label.Text = "OWNED"
		elseif now == "locked" then
			action.setFace("grey")
			action.label.Text = "LOCKED"
			local missing = {}
			for _, id in node.from do
				if not state.tree[id] then
					table.insert(missing, (Prestige.get(id) :: any).name)
				end
			end
			lineLabel.Text = `{node.line}. Needs {table.concat(missing, " and ")}`
		else
			action.setFace(if state.stars >= node.cost then "lime" else "grey")
			action.label.Text = `{node.cost} {if node.cost == 1 then "STAR" else "STARS"}`
		end
	end

	local function drawKnob(knob: Knob)
		if left then
			return -- it is fading out, and a new picture would bring it back
		end
		local node = knob.node
		local color = Prestige.Arms[node.arm].color
		local now: string = Prestige.stateOf(state, node)
		if busy[node.id] then
			now = "open" -- it is lit when its animation gets there
		end
		local ready = now == "open" and state.stars >= node.cost
		knob.setRim(if now == "owned" then C.text elseif now == "locked" then Theme.hex("3A3168") else color:Lerp(SHADE, if ready then 0 else 0.4))
		knob.setFace(if now == "owned" then color:Lerp(SHADE, 0.32) elseif now == "locked" then SHADE else C.card:Lerp(color, 0.12))
		knob.setTop(if now == "owned" then color:Lerp(C.text, 0.4) elseif now == "locked" then Theme.hex("1D1640") else C.card:Lerp(color, 0.45))
		knob.setLip(if now == "owned" then color:Lerp(SHADE, 0.62) elseif now == "locked" then Theme.hex("070414") else SHADE)
		local dim = if now == "locked" then 0.62 elseif ready or now == "owned" then 0 else 0.25
		if knob.icon:IsA("ImageLabel") then
			(knob.icon :: ImageLabel).ImageTransparency = dim
			;(knob.icon :: ImageLabel).ImageColor3 = if now == "locked" then Theme.hex("8A80C0") else C.text
		end
		knob.halo.Visible = now ~= "locked"
		knob.halo.BackgroundTransparency = 1
		knob.price.Visible = now == "open" and not busy[node.id]
		knob.setPrice(if ready then color else C.edge)
		knob.priceText.TextColor3 = if ready then C.cream else C.muted
		if ready and not busy[node.id] and shown then
			Anim.breathe(knob.halo, 1.1, 1.3)
		else
			Anim.stop(knob.halo)
		end
		knob.state = now
	end

	local function pick(id: string)
		if picked == id then
			return
		end
		picked = id
		for _, knob in knobs do
			local ring = knob.holder:FindFirstChild("Picked") :: Frame
			ring.Visible = knob.node.id == id
		end
		if state then
			drawCard()
		end
	end

	for i, node in Prestige.Tree do
		if rest then
			rest()
		end
		local side = if node.big then BIG else SIDE
		local holder = Ui.clear({ Name = node.id, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(side, side), ZIndex = 3, Parent = layer })
		local zoom = Ui.make("UIScale", { Parent = holder })
		-- four corner marks round the picked one
		local ring = Ui.clear({ Name = "Picked", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 26, 1, 26), Visible = false, ZIndex = 3, Parent = holder })
		for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			for _, long in { true, false } do
				Ui.box({ AnchorPoint = corner, Position = UDim2.fromScale(corner.X, corner.Y), Size = if long then UDim2.fromOffset(16, 4) else UDim2.fromOffset(4, 16),
					BackgroundColor3 = C.text, ZIndex = 3, Parent = ring })
			end
		end
		local button, body = Anim.tile({ Name = "Button", Size = UDim2.fromScale(1, 1), ZIndex = 4, LayoutOrder = i, Parent = holder }, { hover = 1.1, press = 0.9 })
		body.BackgroundTransparency = 1
		body.ZIndex = 4
		button.SelectionImageObject = Ui.clear({ Visible = false })
		local halo = Ui.clear({ Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -8, 1, -8), ZIndex = 3, Parent = body })
		Theme.glow(halo, Prestige.Arms[node.arm].color, 26, 0.35)
		local face, setRim, setFace, setTop, setLip = plate(body, 4, 4)
		local pic = math.floor(side * 0.68)
		local icon = Icons.new(node.icon, pic, face)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, -1), 5
		-- the price hangs over the lower edge
		local price, priceRim = Tag.price({ Name = "Price", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 3), Size = UDim2.fromOffset(48, 22), ZIndex = 6, Parent = body })
		local priceIn = price
		local function setPrice(color: Color3) -- grey while the Stars are short
			priceRim(if color == C.edge then Theme.Faces.grey[1] else nil)
		end
		local coin = star(priceIn, 16)
		coin.AnchorPoint, coin.Position, coin.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, 3, 0.5, 0), 7
		local priceText = Ui.text({ Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -23, 1, 0), FontFace = Theme.Fonts.value, TextSize = 15, Text = tostring(node.cost), ZIndex = 7, Parent = priceIn })
		local knob: Knob = { node = node, holder = holder, zoom = zoom, button = button, body = body, halo = halo, setRim = setRim, setFace = setFace, setTop = setTop,
			setLip = setLip, icon = icon, price = price, priceText = priceText, setPrice = setPrice, state = nil, side = side }
		table.insert(knobs, knob)
		byId[node.id] = knob
		-- one press shows what it does, a second one buys it
		button.Activated:Connect(function()
			if picked == node.id then
				ask(node.id)
			else
				Ui.onPress()
				pick(node.id)
			end
		end)
		button.SelectionGained:Connect(function()
			pick(node.id)
			local place = Cosmos.place(node)
			setGoal(place.X, place.Y)
		end)
	end

	-- where every button is on the screen now
	local seenFrom: CFrame? = nil
	local function hang()
		local camera = Workspace.CurrentCamera
		if camera.CFrame == seenFrom then
			return
		end
		seenFrom = camera.CFrame
		local scale = scaler.Scale
		for _, knob in knobs do
			local spot = camera:WorldToViewportPoint((Cosmos.Origin * CFrame.new(Cosmos.place(knob.node))).Position)
			knob.holder.Position = UDim2.fromOffset(spot.X / scale, spot.Y / scale)
			local stud = camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)) * math.max(spot.Z, 1)) / scale
			knob.zoom.Scale = stud / PER_STUD
		end
	end

	-- hands and sticks -----------------------------------------------------------------------------

	local dragging: InputObject? = nil
	local dragFrom, dragGoal = Vector2.zero, Vector2.zero
	local pinching: number? = nil
	sky.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			dragFrom, dragGoal = Vector2.new(input.Position.X, input.Position.Y), goal
		end
	end)
	sky.TouchPinch:Connect(function(_, scale, _, phase)
		if phase == Enum.UserInputState.Begin or not pinching then
			pinching = awayGoal
		end
		dragging = nil
		zoomTo((pinching :: number) / math.max(scale, 0.1))
		if phase == Enum.UserInputState.End then
			pinching = nil
		end
	end)
	local moved = UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel and shown then
			zoomTo(awayGoal - 5 * input.Position.Z)
		end
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local perStud = Workspace.CurrentCamera.ViewportSize.Y / (2 * slope * away)
			local by = (Vector2.new(input.Position.X, input.Position.Y) - dragFrom) / perStud
			setGoal(dragGoal.X - by.X, dragGoal.Y + by.Y)
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = nil
		end
	end)

	-- the screen ------------------------------------------------------------------------------------

	local tree = {}

	-- where the camera belongs, in the room. `x` and `y` carry it round the tree, in studs: the buttons
	-- stay, and the galaxy behind them moves
	function tree.view(x: number?, y: number?): CFrame
		-- a little low, so the tree clears the card at the bottom
		local middle = CFrame.new(at.X, at.Y - away * (if compact then 0.075 else 0.03), 0)
		return middle * CFrame.Angles(-(y or 0) / away, (x or 0) / away, 0) * CFrame.new(0, 0, away - shove)
	end

	function tree.draw(new: any)
		state = new
		if left then
			return
		end
		local says = if new.rebirths > 0 then `REBIRTH {new.rebirths}` else "REBIRTH"
		if says ~= words then
			words = says
			if title then
				title.stop()
				title.root:Destroy()
			end
			title = RebirthTitle.new(top, says, titleSize, 8)
			title.root.Position = UDim2.new(0.5, 0, 0, titleAt)
		end
		Anim.count(stars, new.stars, Ui.number)
		local lit = new
		if next(busy) then
			-- what is still being shown is not lit yet
			local owned = table.clone(new.tree)
			for id in busy do
				owned[id] = nil
			end
			lit = { tree = owned, stars = new.stars }
		end
		if not next(busy) then
			room:paint(lit)
		end
		for _, knob in knobs do
			drawKnob(knob)
		end
		if not picked then
			pick((Prestige.nextUp(new) or Prestige.Tree[1]).id)
		end
		drawCard()
	end

	-- the buttons pop up from the middle outward
	-- `flying` is the card of the dive, if it is still on the screen: its words become the title
	function tree.show(flying: any)
		shown = true
		layer.Visible = true
		seenFrom = nil
		hang()
		for _, knob in knobs do
			drawKnob(knob)
			local ring = math.sqrt(knob.node.x ^ 2 + knob.node.y ^ 2)
			Anim.open(knob.body, { from = 0, rise = 0, seconds = 0.4, delay = ring * 0.09 })
		end
		if flying then
			title.root.Visible = false
			flying.dock(UDim2.new(0.5, 0, 0, top.Position.Y.Offset + titleAt), titleSize, function()
				if not gone then
					title.root.Visible = true
				end
			end)
			Anim.open(purse, { from = 0, rise = 0, delay = 0.7 })
		else
			Anim.slide(top, Vector2.new(0, -140))
		end
		Anim.slide(card, Vector2.new(0, 160), 0.15)
		Anim.slide(back.root, Vector2.new(0, 160), 0.25)
		if UserInputService.GamepadEnabled and picked then
			GuiService.SelectedObject = byId[picked].button
		end
	end

	-- for good: the player is on the way back up
	function tree.hide()
		shown, left = false, true
		dragging = nil
		goal, awayGoal = Vector2.zero, home
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(layer) then
			GuiService.SelectedObject = nil
		end
		for _, knob in knobs do
			Anim.stop(knob.halo)
			local ring = knob.holder:FindFirstChild("Picked") :: Frame
			ring.Visible = false
			Anim.close(knob.body, function() end)
		end
		for _, object in { top :: GuiObject, card, back.root } do
			Anim.close(object, function()
				layer.Visible = false
			end)
		end
	end

	-- the server said yes: light runs up the branch, voxels rush together, the button bursts open
	function tree.bought(id: string)
		waiting = nil
		local knob = byId[id]
		if not knob or not state then
			return
		end
		local node = knob.node
		local color = Prestige.Arms[node.arm].color
		local spot = Cosmos.place(node)
		local function finish()
			busy[id] = nil
			if gone then
				return
			end
			room:paint(state)
			for _, each in knobs do
				drawKnob(each)
			end
			drawCard()
		end
		if Anim.reduced() then
			RebirthSound.play(RebirthSound.star(node))
			finish()
			return
		end
		busy[id] = true
		drawKnob(knob)
		task.spawn(function()
			local ways = {}
			for _, link in room.links do
				if link.to == id then
					table.insert(ways, link)
				end
			end
			if #ways > 0 then
				local note = 0
				Motion.over(RUN, function(t)
					if gone then
						return
					end
					for _, link in ways do
						local head = t * (#link.parts + 3)
						for i in link.parts do
							local behind = head - i
							room:bead(link, i, if behind < 0 then 0.4 elseif behind < 3 then 2 - behind / 3 else 1)
						end
					end
					if math.floor(t * 7) > note then
						note += 1
						RebirthSound.play("star_run", 0.8 + note * 0.12)
					end
				end)
			end
			if gone then
				return
			end
			RebirthSound.play("star_gather")
			room:gather(spot, color, GATHER)
			local scale = Anim.scale(knob.body)
			Motion.over(GATHER, function(t)
				if gone then
					return
				end
				shove = 3 * Motion.smooth(t)
				scale.Scale = 1 - 0.32 * t + math.sin(t * 60) * 0.03 * t
			end)
			if gone then
				return
			end
			finish()
			room:burst(spot, color, node.big == true)
			room.speed = if node.big then 26 else 14
			RebirthSound.play(RebirthSound.star(node))
			Fx.shake(if node.big then 0.5 else 0.3)
			scale.Scale = 1.7
			Anim.tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
			Particles.screen("tierup", knob.holder, UDim2.fromScale(0.5, 0.5), { color = color, scale = if compact then 0.7 else 1 })
			-- a square of light opens round it
			local flash = Ui.clear({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = knob.holder })
			local stroke = Ui.border(flash, 8, color:Lerp(C.text, 0.4))
			stroke.LineJoinMode = Enum.LineJoinMode.Miter
			Anim.tween(flash, 0.55, { Size = UDim2.fromScale(3.4, 3.4) }, Enum.EasingStyle.Quart)
			Anim.tween(stroke, 0.55, { Transparency = 1, Thickness = 1 })
			task.delay(0.6, function()
				flash:Destroy()
			end)
			Anim.punch(card, 1.05)
			-- what it opened wakes up
			local step = 0
			for _, child in knobs do
				if table.find(child.node.from, id) and child.state == "open" then
					step += 1
					task.delay(0.22 + step * 0.13, function()
						if not gone then
							RebirthSound.play("star_wake", 0.9 + step * 0.15)
							Anim.punch(child.body, 1.5)
						end
					end)
				end
			end
			Motion.over(0.5, function(t)
				shove = 3 * (1 - Motion.out(t))
			end)
		end)
	end

	-- the server said no
	function tree.refused()
		waiting = nil
	end

	function tree.update(dt: number)
		local ease = Motion.follow(if dragging then 22 else 7, dt)
		at += (goal - at) * ease
		away += (awayGoal - away) * ease
		if shown then
			hang()
		end
	end

	function tree.destroy()
		gone, shown = true, false
		moved:Disconnect()
		ended:Disconnect()
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(layer) then
			GuiService.SelectedObject = nil
		end
		layer:Destroy()
	end

	Theme.glow(purse, Prestige.Arms.core.color, 16, 0.6)
	layer.Visible = false
	return tree
end

return RebirthTree
