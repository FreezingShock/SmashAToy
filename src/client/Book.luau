-- The collection book: every toy, tool and machine, set rewards and the next one to aim for.
-- It only draws what the server says the player has; claiming is a request.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CardPicture = require(Shared:WaitForChild("CardPicture"))
local Codex = require(Shared:WaitForChild("Codex"))
local Breaking = require(Shared:WaitForChild("Breaking"))
local Economy = require(Shared:WaitForChild("Economy"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Preload = require(script.Parent.Preload)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local ToyPreview = require(script.Parent.ToyPreview)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local Book = {}

-- what a thing looks like before it is found: a dim silhouette
local UNFOUND = Color3.fromRGB(92, 84, 134)

local toys: { [string]: any } = {}
local toyList: { any } = {}
for _, module in Shared:WaitForChild("Toys"):GetChildren() do
	local ok, toy = pcall(require, module)
	if ok and Rarity.Info[toy.rarity] then
		toys[toy.id] = toy
		table.insert(toyList, toy)
	end
end
local sets = Codex.build(Economy, toyList, Tools.List, Catalog.List)

local TABS = { { "toys", "TOYS", "violet", "toys" }, { "tools", "TOOLS", "orange", "hammer" }, { "machines", "MACHINES", "cyan", "machine" } }

-- rewards waiting to be collected, for the side button's badge
function Book.waiting(state: any): number
	return Codex.waiting(state, sets)
end

local function rarityColor(rarity: string?): Color3
	local info = rarity and Rarity.Info[rarity]
	return if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else C.edge
end

-- art ---------------------------------------------------------------------------

local templates: { [string]: Model } = {}

local function part(model: Model, size: Vector3, cframe: CFrame, color: { number }): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.Material = Enum.Material.SmoothPlastic
	made.Color = Color3.fromRGB(color[1], color[2], color[3])
	made.Size = size
	made.CFrame = cframe
	made.Parent = model
	return made
end

-- a machine from its parts list, centred on the origin, front towards +Z
local function machineModel(entry: any): Model
	local model = Instance.new("Model")
	local low, high = math.huge, -math.huge
	for _, spec in entry.parts do
		low = math.min(low, spec.pos[2] - spec.size[2] / 2)
		high = math.max(high, spec.pos[2] + spec.size[2] / 2)
	end
	for _, spec in entry.parts do
		local rot = spec.rot or { 0, 0, 0 }
		local made = part(model, Vector3.new(spec.size[1], spec.size[2], spec.size[3]),
			CFrame.new(spec.pos[1], spec.pos[2] - (low + high) / 2, spec.pos[3])
				* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])), spec.color)
		made.Transparency = spec.transparency or 0
		if spec.shape then
			made.Shape = (Enum.PartType :: any)[spec.shape]
		end
	end
	return model
end

local function machineTemplate(id: string): Model
	templates[id] = templates[id] or machineModel(Catalog.get(id))
	return templates[id]
end

-- Makes every 3D preview ahead of time: toys from the first machine up, then the machines. Phones
-- leave the machines until their page is opened: they are most of the blocks.
function Book.warm(phone: boolean)
	local order = table.clone(toyList)
	table.sort(order, function(a, b)
		local first, second = table.find(Rarity.Order, a.rarity) :: number, table.find(Rarity.Order, b.rarity) :: number
		return if first == second then a.id < b.id else first < second
	end)
	for _, toy in order do
		ToyPreview.warm(toy.id)
	end
	for _, entry in if phone then {} else Catalog.List do
		Preload.model("machine " .. entry.id, function()
			machineTemplate(entry.id)
		end)
	end
end

-- a viewport looking at a model from its front, a little from above and the side
local function view(parent: Instance, key: string, template: Model, front: number): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Art_" .. key
	frame.BackgroundTransparency = 1
	frame.Ambient = Color3.fromRGB(165, 165, 180)
	frame.LightColor = Color3.fromRGB(255, 250, 240)
	frame.LightDirection = Vector3.new(-0.3, -1, -0.6 * front)

	local model = template:Clone()
	model.Parent = frame
	local reach = 1
	for _, child in model:GetChildren() do
		local piece = child :: BasePart
		reach = math.max(reach, piece.Position.Magnitude + piece.Size.Magnitude / 4)
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	local eye = Vector3.new(0.45, 0.35, front).Unit * (reach / math.sin(math.rad(10)))
	camera.CFrame = CFrame.lookAt(eye, Vector3.zero)
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return frame
end

local function art(parent: Instance, category: string, id: string, size: number, found: boolean): GuiObject
	local picture: any
	if category == "toys" then
		picture = view(parent, id, ToyPreview.template(id) :: Model, -1)
	elseif category == "machines" then
		picture = view(parent, id, machineTemplate(id), 1)
	else
		picture = Icons.new(id, size, parent)
	end
	picture.Size = UDim2.fromOffset(size, size)
	picture.ImageColor3 = if found then Color3.new(1, 1, 1) else UNFOUND
	return picture
end

-- words -------------------------------------------------------------------------

local function percent(rarity: string): number
	return math.round(Economy.ToyBonus[rarity] * 1000) / 10
end

local function goal(next: Codex.Next): string
	local coins = Ui.number(next.milestone.coins)
	local group = next.set
	if next.missing == 0 then
		return `Reward ready: {next.milestone.need} {group.name}. Claim {coins} coins!`
	end
	local noun = group.name
	if next.missing == 1 then
		noun = (string.gsub(noun, "s$", ""))
	end
	local verb = if group.category == "tools" then "unlock" elseif group.category == "machines" then "find" else "win"
	return `Next reward: {verb} {next.missing} more {noun} for {coins} coins`
end

-- the sentence under an entry's name, its facts, and the button that leads to it
local function about(state: any, group: Codex.Set, entry: Codex.Entry, found: boolean): (string, { { string } }, string?, string?)
	if group.category == "toys" then
		local rarity = entry.rarity :: string
		local rows = {
			{ "Sell bonus", `+{percent(rarity)}%` },
			{ "Breaking power", Ui.number(Breaking.power(toys[entry.id], group.tier)) },
			{ "Times won", tostring(state.won[entry.id] or 0) },
		}
		if found then
			return "Yours for good. The bonus counts on every sale.", rows, nil, nil
		elseif group.tier > state.tier then
			return `Unlock the {rarity} shelf to win it.`, rows, "PRIZES", "machine"
		end
		return `Win it on the {rarity} claw shelf.`, rows, "PRIZES", "machine"
	elseif group.category == "tools" then
		local tool = Tools.get(entry.id) :: any
		local rows = {
			{ "Price", if tool.cost == 0 then "Free" else Ui.number(tool.cost) },
			{ "Damage", Ui.number(Rules.shownDamage(Economy, state, tool)) },
		}
		if found then
			return tool.about, rows, nil, nil
		end
		return "Buy it with coins.", rows, "UPGRADES", "upgrades"
	end
	local rows = { { "Kind", if entry.rarity then entry.rarity .. " claw machine" else "Claw machine" } }
	if found then
		return "You have seen this one up close.", rows, nil, nil
	end
	return "Walk up to it out in the arcade hall.", rows, nil, nil
end

-- panel -------------------------------------------------------------------------

function Book.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local window, header = Panels.frame(parent, compact, Theme.Faces.violet[1], "BOOK")
	local coins = Panels.closeAndCoins(header, compact, actions.close)
	local pad = if compact then 16 else 28
	local side = if compact then 214 else 290
	local chipsTop = if compact then 62 else 96
	local chipsHeight = if compact then 28 else 42
	local rewardHeight = if compact then 40 else 62
	local footer = if compact then 20 else 30

	local tab = "toys"
	local setId: string? = nil
	local selected: { [string]: string } = {}
	local last: any = nil
	local draw: (any) -> ()
	local changed = Panels.changes()
	-- what was last on screen, so only new things animate
	local shownSet, shownPick = "", ""

	-- the traits page is only there once its cards are uploaded
	local shown = table.clone(TABS)
	if CardPicture.ready("trait_" .. Traits.List[1].id) then
		table.insert(shown, { "traits", "TRAITS", "pink", "star" })
	end
	local four = #shown > 3
	local tabs = {}
	for i, entry in shown do
		local width = if four then (if compact then 100 else 134) else (if compact then 108 else 165)
		local button = Ui.button({ parent = header, face = entry[3], text = entry[2], glow = false,
			icon = if compact or four then nil else entry[4],
			size = UDim2.fromOffset(width, if compact then 40 else 54),
			position = UDim2.fromOffset((if compact then 140 else 250) + (i - 1) * (width + (if compact then 10 else 14)), 2),
			textSize = if compact then 16 else 22 }, function()
			tab, setId = entry[1], nil
			draw(last)
		end)
		tabs[entry[1]] = { button = button, face = entry[3] }
	end

	-- the toy sets, one chip per rarity
	local chips = Ui.clear({ Name = "Chips", Position = UDim2.fromOffset(pad, chipsTop),
		Size = UDim2.new(1, -pad * 2, 0, chipsHeight), Parent = window })
	Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, if compact then 6 else 10), Parent = chips })

	local rewards = Ui.clear({ Name = "Rewards", Size = UDim2.new(1, -pad * 2, 0, rewardHeight), Parent = window })
	local grid = Panels.scroller({ Parent = window })
	local cell = if compact then Vector2.new(98, 106) else Vector2.new(134, 158)
	Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(if compact then 10 else 14, if compact then 10 else 14),
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	-- its contents are cleared for each entry, so the rim sits on a frame around it
	local detailBox, setDetailRim = Ui.card({ Name = "DetailBox", AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = C.dark,
		Parent = window }, C.blue)
	local detail = Ui.clear({ Name = "Detail", Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = detailBox })

	local nextLine = Ui.text({ Name = "Next", FontFace = Theme.Fonts.body, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pad, 1, -6),
		Size = UDim2.new(1, -pad * 2 - (if compact then side + 8 else 0), 0, footer),
		TextSize = if compact then 13 else 19, TextScaled = compact, TextColor3 = C.cream, Text = "", Parent = window })

	local function drawChips(state: any, current: Codex.Set)
		chips.Visible = tab == "toys"
		if tab ~= "toys" then
			return
		end
		local progress = {}
		for _, group in sets do
			table.insert(progress, Codex.count(state, group))
			for _, milestone in group.milestones do
				table.insert(progress, if Codex.ready(state, group, milestone) then "!" else "")
			end
		end
		if not changed("chips", current.id, table.concat(progress, ",")) then
			return
		end
		Panels.clear(chips)
		local order = 0
		for _, group in sets do
			if group.category ~= "toys" then
				continue
			end
			order += 1
			local on = group == current
			local color = rarityColor(group.rarity)
			local button, chip = Anim.tile({ Name = "Set_" .. group.id, LayoutOrder = order,
				Size = UDim2.new(1 / 7, if compact then -6 else -9, 1, 0), Parent = chips }, { hover = 1.06, press = 0.93 })
			chip.BackgroundColor3 = if on then color else C.card
			chip.BackgroundTransparency = 0
			Ui.round(8, chip)
			Ui.rim(chip, color)
			local light = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B > 0.45
			Ui.text({ Position = UDim2.fromOffset(3, 0), Size = UDim2.new(1, -6, 1, 0),
				TextSize = if compact then 10 else 15, TextColor3 = if on and light then C.ink else C.text,
				Text = `{group.rarity}  {Codex.count(state, group)}/{#group.entries}`, Parent = chip })
			for _, milestone in group.milestones do
				if Codex.ready(state, group, milestone) then
					local dot = Ui.box({ Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -3, 0, 3),
						Size = UDim2.fromOffset(12, 12), BackgroundColor3 = C.red, ZIndex = 3, Parent = chip }, 2)
					Ui.border(dot, 2)
					Anim.breathe(dot, 1.3)
					break
				end
			end
			button.Activated:Connect(function()
				setId = group.id
				draw(last)
			end)
		end
	end

	-- how full the set is, and its two rewards
	local function drawRewards(state: any, group: Codex.Set)
		local found = Codex.count(state, group)
		local claimed = 0
		for _, milestone in group.milestones do
			claimed += if state.claimed[milestone.id] then 1 else 0
		end
		if not changed("rewards", group.id, found, claimed) then
			return
		end
		Panels.clear(rewards)
		local buttonWidth = if compact then 116 else 190
		local barWidth = -(buttonWidth + 10) * #group.milestones - 10
		Ui.text({ Size = UDim2.new(1, barWidth, 0, if compact then 18 else 28), TextSize = if compact then 13 else 21,
			TextXAlignment = Enum.TextXAlignment.Left, Text = `{found} of {#group.entries} {group.name} found`,
			Parent = rewards })
		local _, fill = Ui.bar(rewards, UDim2.fromOffset(3, if compact then 24 else 38),
			UDim2.new(1, barWidth - 6, 0, if compact then 10 else 16), "violet")
		fill(found / #group.entries, if found >= #group.entries then "lime" else nil)
		if found >= #group.entries and Icons.ready("badge") then
			local size = if compact then 28 else 48
			Icons.new("badge", size, rewards).Position = UDim2.new(1, barWidth - size, 0, -4)
		end
		for i, milestone in group.milestones do
			local amount = Ui.number(milestone.coins)
			local label, face, icon = `{amount} AT {milestone.need}`, "grey", "gift"
			if state.claimed[milestone.id] then
				label, icon = "CLAIMED", "check"
			elseif found >= milestone.need then
				label, face, icon = `CLAIM {amount}`, "yellow", "coin"
			end
			local button = Ui.button({ parent = rewards, face = face, text = label, glow = face == "yellow",
				icon = if compact then nil else icon,
				size = UDim2.fromOffset(buttonWidth, if compact then 36 else 54), anchor = Vector2.new(1, 0),
				position = UDim2.new(1, -(#group.milestones - i) * (buttonWidth + 10), 0, 2),
				textSize = if compact then 15 else 23 }, function()
				if face == "yellow" then
					actions.send("claim", milestone.id)
				elseif label ~= "CLAIMED" then
					Anim.shake(rewards)
				end
			end)
			button.root.Name = "Reward_" .. milestone.id
		end
	end

	local function drawDetail(state: any, group: Codex.Set, entry: Codex.Entry)
		local found = Codex.has(state, group.category, entry.id)
		local line, rows, label, goes = about(state, group, entry, found)
		if not changed("detail", group.id, entry.id, found, line, state.won[entry.id]) then
			return
		end
		Panels.clear(detail)
		local size = if compact then 62 else 108
		setDetailRim(if entry.rarity then rarityColor(entry.rarity) else C.blue)
		if found and Art.ready("burst") then
			local rays = size * 2
			Art.new("burst", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, size / 2 + 6),
				Size = UDim2.fromOffset(rays, rays), ImageColor3 = if entry.rarity then rarityColor(entry.rarity) else C.blue,
				ImageTransparency = 0.5, ZIndex = 0, Parent = detail })
		end
		local picture = art(detail, group.category, entry.id, size, found)
		picture.Position = UDim2.new(0.5, -size / 2, 0, if compact then 2 else 6)
		local y = if compact then 64 else size + 10
		Ui.text({ Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, if compact then 18 else 30),
			TextSize = if compact then 14 else 23, TextScaled = compact, TextColor3 = if found then C.cream else C.muted,
			Text = entry.name, Parent = detail })
		y += if compact then 19 else 34
		if entry.rarity and not compact then
			local holder = Ui.clear({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 28), Parent = detail })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
			Tag.new(holder, Tag.rarity(entry.rarity), 14, 28)
			y += 34
		end
		Ui.text({ Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, if compact then 30 else 42),
			FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 15, TextColor3 = C.soft, Text = line,
			Parent = detail })
		y += if compact then 32 else 46
		local rowHeight = if compact then 18 else 30
		for i, row in rows do
			-- a short window has room for the first row only when there is also a button
			if compact and label and i > 1 then
				break
			end
			local back = Ui.box({ Position = UDim2.fromOffset(10, y + (i - 1) * (rowHeight + 4)),
				Size = UDim2.new(1, -20, 0, rowHeight), Parent = detail }, 8)
			for column, text in row do
				Ui.text({ Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), FontFace = Theme.Fonts.body,
					TextSize = if compact then 11 else 15, TextColor3 = if column == 1 then C.muted else C.text,
					TextXAlignment = if column == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
					Text = text, Parent = back })
			end
		end
		if label then
			Ui.button({ parent = detail, face = if goes == "upgrades" then "yellow" else "cyan", text = label,
				icon = if goes == "upgrades" then "up" else "claw",
				size = UDim2.new(1, -24, 0, if compact then 30 else 52), anchor = Vector2.new(0, 1),
				position = UDim2.new(0, 12, 1, -6), textSize = if compact then 17 else 26 }, function()
				actions.open(goes :: string)
			end)
		end
	end

	-- every trait and size with its card, odds and what it does to the value
	local function drawTraits()
		Panels.clear(grid)
		local order = 0
		for kind, list in { trait_ = Traits.List :: { any }, size_ = Traits.Sizes :: { any } } do
			for i, entry in list do
				order = i + (if kind == "size_" then #Traits.List else 0)
				local color = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
				local card = Ui.box({ Name = "Entry_" .. kind .. entry.id, LayoutOrder = order, BackgroundColor3 = C.card,
					Parent = grid }, if compact then 10 else 16)
				Ui.border(card, 3, color)
				local size = if compact then 70 else 108
				local picture = Icons.card(kind .. entry.id, size, card)
				if picture then
					picture.Position = UDim2.new(0.5, -size / 2, 0, 4)
				end
				local holder = Ui.clear({ Position = UDim2.fromOffset(0, size + 2), Size = UDim2.new(1, 0, 0, if compact then 18 else 24), Parent = card })
				Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
				local spec = (if kind == "trait_" then Tag.trait(entry.id) else Tag.size(entry.id)) :: any
				spec.value = nil
				Tag.new(holder, spec, if compact then 10 else 14, if compact then 18 else 24)
				local effect = if entry.value ~= 1 then `x{entry.value}` else "faster"
				Ui.text({ Position = UDim2.fromOffset(2, size + (if compact then 21 else 30)),
					Size = UDim2.new(1, -4, 0, if compact then 12 else 18), FontFace = Theme.Fonts.body,
					TextSize = if compact then 9 else 12, TextColor3 = C.soft,
					Text = `1 in {Ui.number(entry.oneIn)} • {effect}`, Parent = card })
			end
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		Ui.setCoins(coins, state.coins)
		for name, entry in tabs do
			entry.button.setFace(if name == tab then entry.face else "grey")
		end

		local reference = tab == "traits"
		rewards.Visible, detailBox.Visible, nextLine.Visible = not reference, not reference, not reference
		if reference then
			chips.Visible = false
			grid.Position = UDim2.fromOffset(pad - 8, chipsTop - 8)
			grid.Size = UDim2.new(1, -pad * 2 + 16, 1, -chipsTop - pad + 16)
			if changed("grid", "traits") then
				drawTraits()
			end
			return
		end

		-- the first time: a toy set with a reward waiting, else the highest shelf the player has open
		if not setId and tab == "toys" then
			for _, group in sets do
				for _, milestone in group.milestones do
					if not setId and group.category == tab and Codex.ready(state, group, milestone) then
						setId = group.id
					end
				end
			end
		end
		local current: Codex.Set? = nil
		for _, group in sets do
			if group.category == tab then
				if group.id == setId then
					current = group
					break
				elseif not current or (not setId and group.tier <= state.tier) then
					current = group
				end
			end
		end
		local group = current :: Codex.Set
		setId = group.id

		drawChips(state, group)

		local rewardTop = if tab == "toys" then chipsTop + chipsHeight + (if compact then 6 else 14) else chipsTop
		rewards.Position = UDim2.fromOffset(pad, rewardTop)
		local top = rewardTop + rewardHeight + (if compact then 4 else 12)
		local bottom = footer + 10
		grid.Position = UDim2.fromOffset(pad - 8, top - 8)
		grid.Size = UDim2.new(1, -pad * 2 - side - 4, 1, -top - bottom + 14)
		-- on the short window the detail runs to the bottom, beside the next-reward line
		detailBox.Position = UDim2.new(1, -pad, 0, top)
		detailBox.Size = UDim2.new(0, side, 1, -top - (if compact then 6 else bottom))
		drawRewards(state, group)

		local pick: Codex.Entry = group.entries[1]
		for _, entry in group.entries do
			if entry.id == selected[group.id] then
				pick = entry
			end
		end
		selected[group.id] = pick.id

		local arriving: { GuiObject } = {}
		local flags = {}
		for i, entry in group.entries do
			flags[i] = if Codex.has(state, group.category, entry.id) then "1" else "0"
		end
		if changed("grid", group.id, pick.id, table.concat(flags)) then
			local scroll = grid.CanvasPosition
			Panels.clear(grid)
			for i, entry in group.entries do
				local found = Codex.has(state, group.category, entry.id)
				local on = entry.id == pick.id
				local color = if entry.rarity then rarityColor(entry.rarity) else C.green
				local button, card = Anim.tile({ Name = "Entry_" .. entry.id, LayoutOrder = i, Parent = grid },
					{ hover = 1.05, press = 0.94 })
				card.BackgroundColor3 = if found then C.card else C.well
				card.BackgroundTransparency = 0
				table.insert(arriving, card)
				Ui.round(9, card)
				Ui.rim(card, if on then C.text elseif found then color else C.edge)
				if on then
					Theme.glow(card, color, 16, 0.3)
				end
				local size = if compact then 70 else 108
				local picture = art(card, group.category, entry.id, size, found)
				picture.Position = UDim2.new(0.5, -size / 2, 0, 4)
				Ui.text({ Position = UDim2.new(0, 4, 0, size + 4), Size = UDim2.new(1, -8, 1, -size - 8),
					TextSize = if compact then 10 else 15, TextColor3 = if found then C.text else C.muted,
					Text = entry.name, Parent = card })
				button.Activated:Connect(function()
					selected[group.id] = entry.id
					draw(last)
				end)
			end
			grid.CanvasPosition = scroll
		end
		drawDetail(state, group, pick)
		if shownSet ~= group.id then
			shownSet = group.id
			Anim.stagger(arriving)
		end
		if shownPick ~= group.id .. pick.id then
			shownPick = group.id .. pick.id
			local picture = detail:FindFirstChild("Art_" .. pick.id) or detail:FindFirstChildOfClass("ViewportFrame")
			if picture then
				Anim.slide(picture :: GuiObject, Vector2.new(0, 14))
			end
		end

		local next = Codex.next(state, sets, state.tier)
		nextLine.Text = if next then goal(next) else "Every reward collected. Your book is complete!"
	end

	return { name = "book", root = window, draw = draw }
end

return Book
