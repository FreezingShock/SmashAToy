-- The collection book: every toy, tool and machine on lit shelves, a showcase to turn them over in,
-- set rewards and the next one to aim for, and the traits and sizes with their odds.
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
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BookStage = require(script.Parent.BookStage)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Preload = require(script.Parent.Preload)
local Pixel = require(script.Parent.Pixel)
local Ring = require(script.Parent.Ring)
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

-- What the book has shown the player as found, so a new find can be celebrated the next time they
-- look. Kept for this visit only: the first state seen is what they already had.
local known: { [string]: boolean }? = nil

local function finds(state: any): { string }
	local out = {}
	for _, group in sets do
		for _, entry in group.entries do
			if Codex.has(state, group.category, entry.id) then
				table.insert(out, `{group.category}:{entry.id}`)
			end
		end
	end
	return out
end

local function remember(state: any)
	if not known then
		local first: { [string]: boolean } = {}
		for _, key in finds(state) do
			first[key] = true
		end
		known = first
	end
end

-- rewards waiting to be collected, for the side button's badge
function Book.waiting(state: any): number
	remember(state)
	return Codex.waiting(state, sets)
end

-- how many of everything has been found
local function totals(state: any): (number, number)
	local found, all = 0, 0
	for _, group in sets do
		found += Codex.count(state, group)
		all += #group.entries
	end
	return found, all
end

local function rarityColor(rarity: string?): Color3
	local info = rarity and Rarity.Info[rarity]
	return if info then Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]) else C.edge
end

-- a thing's color: its rarity's, else its page's
local function tint(group: Codex.Set, entry: Codex.Entry): Color3
	if entry.rarity then
		return rarityColor(entry.rarity)
	end
	return Theme.Faces[if group.category == "tools" then "orange" else "cyan"][1]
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

-- a model from a list of parts, moved so its middle is on the origin
local function fromParts(list: { any }): Model
	local model = Instance.new("Model")
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, spec in list do
		local at = Vector3.new(spec.pos[1], spec.pos[2], spec.pos[3])
		local half = Vector3.new(spec.size[1], spec.size[2], spec.size[3]) / 2
		low, high = low:Min(at - half), high:Max(at + half)
	end
	local middle = (low + high) / 2
	for _, spec in list do
		local rot = spec.rot or { 0, 0, 0 }
		local made = part(model, Vector3.new(spec.size[1], spec.size[2], spec.size[3]),
			CFrame.new(Vector3.new(spec.pos[1], spec.pos[2], spec.pos[3]) - middle)
				* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3])), spec.color)
		made.Transparency = spec.transparency or 0
		if spec.material then
			made.Material = (Enum.Material :: any)[spec.material]
		end
		if spec.shape then
			made.Shape = (Enum.PartType :: any)[spec.shape]
		end
	end
	return model
end

local function machineTemplate(id: string): Model
	local key = "machine " .. id
	templates[key] = templates[key] or fromParts(Catalog.get(id).parts)
	return templates[key]
end

local function toolTemplate(id: string): Model?
	local key = "tool " .. id
	local specs = ToolModels[id]
	if not templates[key] and specs then
		local list = {}
		for i, spec in specs do
			list[i] = { size = spec[1], pos = spec[2], color = spec[3], material = spec[4], shape = spec[5], rot = spec.rot }
		end
		templates[key] = fromParts(list)
	end
	return templates[key]
end

local function templateOf(category: string, id: string): (Model?, number)
	if category == "toys" then
		return ToyPreview.template(id), -1
	elseif category == "machines" then
		return machineTemplate(id), 1
	end
	return toolTemplate(id), -1
end

-- Makes every 3D preview ahead of time: toys from the first machine up, then the tools and the
-- machines. Phones leave the machines until their page is opened: they are most of the blocks.
function Book.warm(phone: boolean)
	local order = table.clone(toyList)
	table.sort(order, function(a, b)
		local first, second = table.find(Rarity.Order, a.rarity) :: number, table.find(Rarity.Order, b.rarity) :: number
		return if first == second then a.id < b.id else first < second
	end)
	for _, toy in order do
		ToyPreview.warm(toy.id)
	end
	for _, tool in Tools.List do
		Preload.model("tool " .. tool.id, function()
			toolTemplate(tool.id)
		end)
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
	if category == "tools" then
		-- the drawn icons read better than the tools' blocks at shelf size
		picture = Icons.new(id, size, parent)
	else
		local template, front = templateOf(category, id)
		picture = view(parent, id, template :: Model, front)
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
		}
		if found then
			table.insert(rows, { "Times won", tostring(state.won[entry.id] or 0) })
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

-- where everything goes, for the desktop window and for the short one on phones
local LAYOUT = {
	desktop = { width = 1120, height = 620, pad = 28, top = 96, rail = 172, side = 312, gap = 14, footer = 36,
		header = 76, button = Vector2.new(130, 52), cell = Vector2.new(134, 150), picture = 100, ring = 84 },
	phone = { width = 804, height = 350, pad = 16, top = 60, rail = 112, side = 216, gap = 8, footer = 24,
		header = 40, button = Vector2.new(90, 34), cell = Vector2.new(104, 102), picture = 68, ring = 56 },
}

local TRAIT_PAGES = { { "trait_", "TRAITS" }, { "size_", "SIZES" } }

function Book.panel(parent: Instance, compact: boolean, actions: Panels.Actions): Panels.Panel
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local window, header = Panels.frame(parent, compact, Theme.Faces.violet[1], "BOOK")
	local coins = Panels.closeAndCoins(header, compact, actions.close)
	local bodyHeight = L.height - L.top - L.footer - (if compact then 6 else 16)
	local mid = L.width - L.pad * 2 - L.rail - L.side - L.gap * 2
	local midLeft = L.pad + L.rail + L.gap

	local tab = "toys"
	local setId: string? = nil
	local page = "trait_"
	local selected: { [string]: string } = {}
	local looking: { [string]: string } = { trait_ = Traits.List[1].id, size_ = Traits.Sizes[1].id }
	local last: any = nil
	local draw: (any) -> ()
	local step: (number) -> ()
	local changed = Panels.changes()
	-- what was last on screen, so only new things animate
	local shownSet, shownPick = "", ""
	-- found since the last visit, and rewards this window has already seen paid
	local fresh: { [string]: boolean } = {}
	local paid: { [string]: boolean }? = nil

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

	-- the left column: how full the book is, and the shelves to pick from
	local rail = Ui.clear({ Name = "Rail", Position = UDim2.fromOffset(L.pad, L.top),
		Size = UDim2.fromOffset(L.rail, bodyHeight), Parent = window })

	-- the middle: the set's rewards, then its shelves
	local rewards = Ui.clear({ Name = "Rewards", Position = UDim2.fromOffset(midLeft, L.top),
		Size = UDim2.fromOffset(mid, L.header), Parent = window })
	local gridTop = L.top + L.header + (if compact then 4 else 10)
	local grid = Panels.scroller({ Name = "Shelves", Parent = window })
	local cells = Ui.make("UIGridLayout", { CellSize = UDim2.fromOffset(L.cell.X, L.cell.Y),
		CellPadding = UDim2.fromOffset(0, if compact then 4 else 10), HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })

	-- the right: the showcase. The stage is kept; only the words under it are written again
	local detailBox, setDetailRim = Ui.card({ Name = "DetailBox", AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = C.dark,
		Position = UDim2.new(1, -L.pad, 0, L.top), Size = UDim2.fromOffset(L.side, bodyHeight), Parent = window }, C.blue)
	local stageHeight = if compact then 112 else 208
	local stage = BookStage.new(detailBox, UDim2.fromOffset(6, 6), L.side - 12, stageHeight, function(way: number)
		step(way)
	end)
	local detail = Ui.clear({ Name = "Detail", Position = UDim2.fromOffset(0, stageHeight + 6),
		Size = UDim2.new(1, 0, 1, -stageHeight - 6), ClipsDescendants = true, Parent = detailBox })

	-- the bottom line: what to aim for, and every waiting reward in one press
	local claimAllWidth = if compact then 150 else 230
	local nextLine = Ui.text({ Name = "Next", FontFace = Theme.Fonts.body, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, L.pad, 1, -(if compact then 4 else 10)),
		Size = UDim2.new(1, -L.pad * 2 - claimAllWidth - 10, 0, L.footer), TextSize = if compact then 13 else 19,
		TextScaled = compact, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Text = "", Parent = window })
	local claimAll = Ui.button({ parent = window, face = "yellow", text = "CLAIM ALL",
		size = UDim2.fromOffset(claimAllWidth, L.footer), anchor = Vector2.new(1, 1),
		position = UDim2.new(1, -L.pad, 1, -(if compact then 4 else 10)), textSize = if compact then 15 else 22 }, function()
		local sent = 0
		for _, group in sets do
			for _, milestone in group.milestones do
				if Codex.ready(last, group, milestone) then
					-- spaced out: the server ignores presses that come too close together
					task.delay(sent * 0.15, function()
						actions.send("claim", milestone.id)
					end)
					sent += 1
				end
			end
		end
	end)
	claimAll.root.Name = "ClaimAll"

	local function pickSet(id: string)
		tab, setId = string.match(id, "^%a+") :: string, id
		draw(last)
	end

	-- coins hop from a reward to the wallet when the server has paid it
	local function burst(from: Vector2)
		if Anim.reduced() then
			return
		end
		local to = Vector2.new(L.width - L.pad - (if compact then 150 else 190), if compact then 34 else 52)
		local size = if compact then 24 else 36
		for i = 1, 9 do
			local coin = Icons.new("coin", size, window)
			coin.Name = "Flying"
			coin.AnchorPoint = Vector2.new(0.5, 0.5)
			coin.ZIndex = 30
			coin.Position = UDim2.fromOffset(from.X, from.Y)
			local out = from + Vector2.new(math.cos(i * 0.7) * 60, math.sin(i * 0.7) * 36 - 20)
			Anim.tween(coin, 0.22, { Position = UDim2.fromOffset(out.X, out.Y) })
			task.delay(0.22 + i * 0.03, function()
				if coin.Parent then
					Anim.tween(coin, 0.4, { Position = UDim2.fromOffset(to.X, to.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end)
			task.delay(0.66 + i * 0.03, function()
				coin:Destroy()
			end)
		end
	end

	-- a progress bar with a small name over it, in the rail
	local function meter(y: number, height: number, name: string, found: number, all: number, face: string, open: () -> ())
		local button, body = Anim.tile({ Name = "Jump_" .. string.lower(name), Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(L.rail, height), Parent = rail }, { hover = 1.04, press = 0.95 })
		body.BackgroundTransparency = 1
		Ui.rim(Ui.box({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card, Parent = body }, 9), Theme.Faces[face][1])
		Ui.text({ Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -16, 0, height * 0.55), TextSize = if compact then 12 else 17,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = name, ZIndex = 2, Parent = body })
		Ui.text({ Position = UDim2.fromOffset(8, 3), Size = UDim2.new(1, -16, 0, height * 0.55), FontFace = Theme.Fonts.value,
			TextSize = if compact then 12 else 17, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right,
			Text = `{found}/{all}`, ZIndex = 2, Parent = body })
		local _, fill = Ui.bar(body, UDim2.fromOffset(9, height - (if compact then 10 else 15)),
			UDim2.new(1, -18, 0, if compact then 5 else 8), face)
		fill(found / math.max(1, all))
		button.Activated:Connect(open)
	end

	local function count(state: any, category: string): (number, number)
		local found, all = 0, 0
		for _, group in sets do
			if group.category == category then
				found += Codex.count(state, group)
				all += #group.entries
			end
		end
		return found, all
	end

	-- the ring of the whole book, with its share in the middle
	local function ringAt(y: number, size: number, found: number, all: number)
		local ring = Ring.new(rail, size, C.gold)
		ring.root.Position = UDim2.fromOffset(math.floor((L.rail - size) / 2), y)
		ring.set(found / math.max(1, all))
		Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = math.floor(size * 0.24), ZIndex = 6,
			Text = `{math.floor(found / math.max(1, all) * 100)}%`, Parent = ring.root })
	end

	local function drawRail(state: any, current: Codex.Set?)
		local marks = {}
		for _, group in sets do
			table.insert(marks, Codex.count(state, group))
			for _, milestone in group.milestones do
				table.insert(marks, if Codex.ready(state, group, milestone) then "!" else "")
			end
		end
		if not changed("rail", tab, if current then current.id else page, table.concat(marks, ",")) then
			return
		end
		Panels.clear(rail)

		if tab == "traits" then
			for i, entry in TRAIT_PAGES do
				local list = if entry[1] == "trait_" then Traits.List :: { any } else Traits.Sizes :: { any }
				Ui.button({ parent = rail, face = if page == entry[1] then "pink" else "grey", text = `{entry[2]} {#list}`,
					glow = false, size = UDim2.fromOffset(L.rail, if compact then 44 else 62),
					position = UDim2.fromOffset(0, (i - 1) * (if compact then 52 else 74)),
					textSize = if compact then 16 else 24 }, function()
					page = entry[1]
					draw(last)
				end)
			end
			Ui.text({ Position = UDim2.fromOffset(2, if compact then 110 else 160), Size = UDim2.new(1, -4, 0, if compact then 90 else 130),
				FontFace = Theme.Fonts.body, TextSize = if compact then 11 else 15, TextColor3 = C.soft,
				Text = "A toy you win can roll one trait and one size. Pick a card to see it on your toy.", Parent = rail })
			return
		end

		if tab == "toys" then
			local top = 0
			if not compact then
				local found, all = totals(state)
				ringAt(0, L.ring, found, all)
				top = L.ring + 6
			end
			local rows = 0
			for _, group in sets do
				rows += if group.category == "toys" then 1 else 0
			end
			local gap = if compact then 3 else 4
			local height = math.floor((bodyHeight - top - (rows - 1) * gap) / rows)
			local order = 0
			for _, group in sets do
				if group.category ~= "toys" then
					continue
				end
				local on = group == current
				local color = rarityColor(group.rarity)
				local found = Codex.count(state, group)
				local button, chip = Anim.tile({ Name = "Set_" .. group.id, Position = UDim2.fromOffset(0, top + order * (height + gap)),
					Size = UDim2.fromOffset(L.rail, height), Parent = rail }, { hover = 1.05, press = 0.94 })
				chip.BackgroundTransparency = 1
				order += 1
				local plate = Ui.box({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = if on then color:Lerp(C.ink, 0.35) else C.card,
					Parent = chip }, 9)
				Ui.rim(plate, color)
				if on then
					Theme.glow(plate, color, 14, 0.3)
				end
				local shard = "shard_" .. string.lower(group.rarity :: string)
				local left = 7
				if Icons.ready(shard) then
					local size = height - (if compact then 8 else 12)
					local picture = Icons.new(shard, size, chip)
					picture.Position = UDim2.fromOffset(4, math.floor((height - size) / 2))
					picture.ZIndex = 2
					left += size
				end
				Ui.text({ Position = UDim2.fromOffset(left, 2), Size = UDim2.new(1, -left - 4, 0, height - (if compact then 10 else 17)),
					TextSize = if compact then 11 else 15, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false,
					Text = group.rarity :: string, ZIndex = 2, Parent = chip })
				Ui.text({ Position = UDim2.fromOffset(left, 2), Size = UDim2.new(1, -left - 7, 0, height - (if compact then 10 else 17)),
					FontFace = Theme.Fonts.value, TextSize = if compact then 11 else 15, TextColor3 = C.cream,
					TextXAlignment = Enum.TextXAlignment.Right, Text = if found == #group.entries then "ALL" else `{found}/{#group.entries}`,
					ZIndex = 2, Parent = chip })
				-- its own little bar along the bottom
				local back = Ui.box({ Position = UDim2.new(0, left, 1, -(if compact then 8 else 12)),
					Size = UDim2.new(1, -left - 8, 0, if compact then 4 else 6), BackgroundColor3 = C.well, ZIndex = 2, Parent = chip })
				Ui.box({ Size = UDim2.fromScale(found / #group.entries, 1), BackgroundColor3 = color, ZIndex = 3, Parent = back })
				for _, milestone in group.milestones do
					if Codex.ready(state, group, milestone) then
						local dot = Ui.box({ Name = "Dot", Position = UDim2.fromOffset(1, 1),
							Size = UDim2.fromOffset(if compact then 9 else 12, if compact then 9 else 12), BackgroundColor3 = C.red, ZIndex = 4, Parent = chip }, 2)
						Ui.border(dot, 2)
						Anim.breathe(dot, 1.3)
						break
					end
				end
				button.Activated:Connect(function()
					pickSet(group.id)
				end)
			end
			return
		end

		-- tools and machines are one set each: the ring, then a way to every page
		local found, all = totals(state)
		local size = if compact then L.ring + 12 else 120
		ringAt(0, size, found, all)
		Ui.text({ Position = UDim2.fromOffset(0, size + 2), Size = UDim2.new(1, 0, 0, if compact then 16 else 24),
			TextSize = if compact then 12 else 17, TextColor3 = C.cream, Text = `{found} of {all} in your book`,
			TextScaled = compact, Parent = rail })
		local y = size + (if compact then 24 else 40)
		local height = if compact then 36 else 56
		for _, entry in TABS do
			local have, total = count(state, entry[1])
			meter(y, height, entry[2], have, total, entry[3], function()
				tab, setId = entry[1], nil
				draw(last)
			end)
			y += height + (if compact then 6 else 10)
		end
		if not compact then
			local bonus = 0
			for _, toy in toyList do
				bonus += if (state.won[toy.id] or 0) > 0 then Economy.ToyBonus[toy.rarity] else 0
			end
			Ui.text({ Position = UDim2.fromOffset(0, y + 4), Size = UDim2.new(1, 0, 0, 44), FontFace = Theme.Fonts.body,
				TextSize = 15, TextColor3 = C.soft, Text = `Your toys add +{math.round(bonus * 1000) / 10}% to every sale.`,
				Parent = rail })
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
		local button = L.button
		local used = (button.X + (if compact then 6 else 10)) * #group.milestones
		Ui.text({ Size = UDim2.new(1, -used, 0, if compact then 18 else 30), TextSize = if compact then 12 else 19,
			TextScaled = compact, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.cream,
			Text = `{found} of {#group.entries} {group.name} found`, Parent = rewards })
		local barWidth = mid - used - (if compact then 8 else 12)
		local barTop, barHeight = if compact then 24 else 40, if compact then 10 else 16
		local _, fill = Ui.bar(rewards, UDim2.fromOffset(3, barTop), UDim2.fromOffset(barWidth - 6, barHeight), "violet")
		fill(found / #group.entries, if found >= #group.entries then "lime" else nil)
		-- where each reward sits along the bar
		for _, milestone in group.milestones do
			local size = if compact then 16 else 28
			local share = milestone.need / #group.entries
			local marker = Icons.new(if state.claimed[milestone.id] then "check" else "gift", size, rewards)
			marker.ZIndex = 5
			marker.Position = UDim2.fromOffset(math.floor(3 + (barWidth - 6) * share) - (if share >= 1 then size - 4 else size / 2),
				barTop + barHeight / 2 - size / 2)
		end
		for i, milestone in group.milestones do
			local amount = Ui.number(milestone.coins)
			local label, face = `{amount} AT {milestone.need}`, "grey"
			if state.claimed[milestone.id] then
				label = "CLAIMED"
			elseif found >= milestone.need then
				label, face = `CLAIM {amount}`, "yellow"
			end
			local reward = Ui.button({ parent = rewards, face = face, text = label, glow = face == "yellow",
				size = UDim2.fromOffset(button.X, button.Y), anchor = Vector2.new(1, 0),
				position = UDim2.new(1, -(#group.milestones - i) * (button.X + (if compact then 6 else 10)), 0, if compact then 2 else 6),
				textSize = if compact then 14 else 22 }, function()
				if face == "yellow" then
					actions.send("claim", milestone.id)
				elseif label ~= "CLAIMED" then
					Anim.shake(rewards)
				end
			end)
			reward.root.Name = "Reward_" .. milestone.id
		end
		-- a finished set gets its stamp over the bar's end
		if found >= #group.entries then
			local holder = Ui.clear({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(barWidth - (if compact then 20 else 34), barTop - 4),
				Size = UDim2.fromOffset(if compact then 100 else 150, if compact then 18 else 28), ZIndex = 6, Parent = rewards })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = holder })
			local tag = Tag.new(holder, { tag = "best", text = "Complete" }, if compact then 10 else 15, if compact then 18 else 28)
			Anim.stamp(tag, 2.2, -12, 0.15)
		end
	end

	local function drawShelves(state: any, group: Codex.Set, pick: Codex.Entry)
		local flags = {}
		for i, entry in group.entries do
			flags[i] = if Codex.has(state, group.category, entry.id) then "1" else "0"
		end
		if not changed("grid", group.id, pick.id, table.concat(flags)) then
			return
		end
		local arriving: { GuiObject } = {}
		local scroll = grid.CanvasPosition
		Panels.clear(grid)
		local size = L.picture
		local shelf = size + (if compact then 2 else 6)
		for i, entry in group.entries do
			local found = Codex.has(state, group.category, entry.id)
			local on = entry.id == pick.id
			local color = tint(group, entry)
			local button, cell = Anim.tile({ Name = "Entry_" .. entry.id, LayoutOrder = i, Parent = grid },
				{ hover = 1.06, press = 0.94 })
			cell.BackgroundTransparency = 1
			table.insert(arriving, cell)
			if on then
				local lit = Ui.box({ Name = "Picked", Position = UDim2.fromOffset(5, 2), Size = UDim2.new(1, -10, 1, -4),
					BackgroundColor3 = color:Lerp(C.ink, 0.72), Parent = cell }, 9)
				Ui.rim(lit, color)
				Theme.glow(lit, color, 16, 0.35)
			end
			-- the shelf runs the whole width of its cell, so a row of them reads as one board
			Ui.box({ Name = "Shelf", Position = UDim2.fromOffset(0, shelf), Size = UDim2.new(1, 0, 0, if compact then 3 else 4),
				BackgroundColor3 = if found then color else C.edge, ZIndex = 2, Parent = cell })
			Ui.box({ Name = "Under", Position = UDim2.fromOffset(0, shelf + (if compact then 3 else 4)),
				Size = UDim2.new(1, 0, 0, if compact then 4 else 6), BackgroundColor3 = C.well, ZIndex = 2, Parent = cell })
			local picture = art(cell, group.category, entry.id, size, found)
			picture.Position = UDim2.new(0.5, -size / 2, 0, if compact then 1 else 4)
			picture.ZIndex = 3
			if not found then
				local mark = Ui.text({ Name = "Unknown", Size = UDim2.new(1, 0, 0, size), FontFace = Theme.Fonts.heading,
					TextSize = math.floor(size * 0.36), TextColor3 = C.soft, Text = "?", ZIndex = 4, Parent = cell })
				Theme.outline(mark, nil, 0.08)
			end
			Ui.text({ Position = UDim2.fromOffset(4, shelf + (if compact then 8 else 12)),
				Size = UDim2.new(1, -8, 1, -shelf - (if compact then 9 else 14)), TextSize = if compact then 10 else 14,
				TextColor3 = if found then C.text else C.muted, Text = entry.name, ZIndex = 3, Parent = cell })
			if fresh[`{group.category}:{entry.id}`] then
				local holder = Ui.clear({ Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 18), ZIndex = 5, Parent = cell })
				Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = holder })
				local tag = Tag.new(holder, { tag = "new", text = "New" }, 10, 18)
				Anim.stamp(tag, 2.4, 16, 0.25 + i * 0.03)
			end
			button.Activated:Connect(function()
				selected[group.id] = entry.id
				draw(last)
			end)
		end
		grid.CanvasPosition = scroll
		if shownSet ~= group.id then
			shownSet = group.id
			grid.CanvasPosition = Vector2.zero
			Anim.stagger(arriving)
		end
	end

	local function words(y: number, height: number, size: number, color: Color3, text: string, font: Font?): TextLabel
		return Ui.text({ Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, height), TextSize = size,
			FontFace = font or Theme.Fonts.name, TextColor3 = color, Text = text, Parent = detail })
	end

	local function factRows(y: number, rows: { { string } })
		local rowHeight = if compact then 17 else 28
		for i, row in rows do
			local back = Ui.box({ Position = UDim2.fromOffset(10, y + (i - 1) * (rowHeight + (if compact then 2 else 4))),
				Size = UDim2.new(1, -20, 0, rowHeight), Parent = detail }, 8)
			for column, text in row do
				Ui.text({ Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), FontFace = Theme.Fonts.body,
					TextSize = if compact then 11 else 15, TextColor3 = if column == 1 then C.muted else C.text,
					TextXAlignment = if column == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right,
					Text = text, Parent = back })
			end
		end
	end

	local function drawDetail(state: any, group: Codex.Set, entry: Codex.Entry)
		local found = Codex.has(state, group.category, entry.id)
		local color = tint(group, entry)
		local template, front = templateOf(group.category, entry.id)
		stage.show(`{group.category}:{entry.id}:{found}`, { template = template, icon = entry.id, front = front, found = found,
			color = color })
		setDetailRim(color)
		local line, rows, label, goes = about(state, group, entry, found)
		if not changed("detail", group.id, entry.id, found, line, state.won[entry.id], rows[2] and rows[2][2]) then
			return
		end
		Panels.clear(detail)
		words(0, if compact then 18 else 30, if compact then 14 else 23, if found then C.cream else C.muted, entry.name).TextScaled =
			compact
		local y = if compact then 19 else 33
		if entry.rarity and not compact then
			local holder = Ui.clear({ Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 28), Parent = detail })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
			Tag.new(holder, Tag.rarity(entry.rarity), 14, 28)
			y += 32
		end
		words(y, if compact then 26 else 36, if compact then 11 else 15, C.soft, line, Theme.Fonts.body)
		y += if compact then 27 else 38
		if compact and (label or group.category == "toys") then
			rows = { rows[1], rows[2] }
		end
		factRows(y, rows)
		-- a toy that is yours can be tried on in every trait and size
		if not label and group.category == "toys" and tabs.traits then
			label, goes = "TRY TRAITS", "traits"
		end
		if label then
			Ui.button({ parent = detail, face = if goes == "upgrades" then "yellow" elseif goes == "traits" then "pink" else "cyan",
				text = label, icon = if goes == "upgrades" then "up" elseif goes == "traits" then "star" else "claw",
				size = UDim2.new(1, -24, 0, if compact then 30 else 48), anchor = Vector2.new(0, 1),
				position = UDim2.new(0, 12, 1, -6), textSize = if compact then 17 else 25 }, function()
				if goes == "traits" then
					tab = "traits"
					draw(last)
				else
					actions.open(goes :: string)
				end
			end)
		end
	end

	-- the toy the trait and size cards are tried on: the last one looked at that has been won
	local function model(state: any): any
		local best: any = nil
		for _, group in sets do
			local id = selected[group.id]
			if group.category == "toys" and id and (state.won[id] or 0) > 0 then
				best = toys[id]
				if group.id == setId then
					break
				end
			end
		end
		for _, group in sets do
			for _, entry in group.entries do
				if not best and group.category == "toys" and (state.won[entry.id] or 0) > 0 then
					best = toys[entry.id]
				end
			end
		end
		return best or toys[sets[1].entries[1].id]
	end

	local function traitList(): { any }
		return if page == "trait_" then Traits.List :: { any } else Traits.Sizes :: { any }
	end

	-- every trait or size with its card, odds and what it does to the value
	local function drawTraits(state: any)
		local list = traitList()
		local pick = list[1]
		local biggest = 1
		for _, entry in list do
			pick = if entry.id == looking[page] then entry else pick
			biggest = math.max(biggest, entry.scale or 1)
		end
		local toy = model(state)
		local color = Color3.fromRGB(pick.color[1], pick.color[2], pick.color[3])
		local sized = page == "size_"
		stage.show(`{page}:{pick.id}:{toy.id}`, { template = ToyPreview.template(toy.id, if sized then nil else pick.id),
			front = -1, found = true, color = color, scale = if sized then pick.scale else nil,
			room = if sized then biggest * 0.82 else nil })
		setDetailRim(color)

		if changed("traits", page, pick.id, toy.id) then
			Panels.clear(detail)
			local holder = Ui.clear({ Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, if compact then 20 else 30), Parent = detail })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
			local spec = (if sized then Tag.size(pick.id) else Tag.trait(pick.id)) :: any
			spec.value = nil
			Tag.new(holder, spec, if compact then 12 else 18, if compact then 20 else 30)
			local y = if compact then 26 else 40
			words(y, if compact then 28 else 44, if compact then 11 else 15, C.soft, `How it looks on your {toy.name}.`,
				Theme.Fonts.body)
			y += if compact then 32 else 52
			factRows(y, {
				{ "Chance", `1 in {Ui.number(pick.oneIn)}` },
				{ "Sells for", if pick.value ~= 1 then `x{pick.value}` else "the same" },
			})
		end

		if not changed("grid", page, pick.id) then
			return
		end
		Panels.clear(grid)
		local arriving: { GuiObject } = {}
		for i, entry in list do
			local tint = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
			local on = entry == pick
			local button, cell = Anim.tile({ Name = "Entry_" .. page .. entry.id, LayoutOrder = i, Parent = grid },
				{ hover = 1.06, press = 0.94 })
			cell.BackgroundTransparency = 1
			table.insert(arriving, cell)
			local card = Ui.box({ Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4),
				BackgroundColor3 = if on then tint:Lerp(C.ink, 0.7) else C.card, Parent = cell }, 9)
			Ui.rim(card, if on then C.text else tint)
			local size = L.picture
			local picture = Icons.card(page .. entry.id, size, cell)
			if picture then
				picture.Position = UDim2.new(0.5, -size / 2, 0, 4)
				picture.ZIndex = 2
			end
			-- the trait's own label, as everywhere else it is named
			local holder = Ui.clear({ Position = UDim2.fromOffset(0, size + (if compact then 3 else 4)),
				Size = UDim2.new(1, 0, 0, if compact then 17 else 23), ZIndex = 2, Parent = cell })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
			local spec = (if page == "size_" then Tag.size(entry.id) else Tag.trait(entry.id)) :: any
			spec.value = nil
			spec.icon = "" -- the card above is its picture already
			Tag.new(holder, spec, if compact then 9 else 14, if compact then 17 else 22)
			Ui.text({ Position = UDim2.fromOffset(2, size + (if compact then 28 else 36)),
				Size = UDim2.new(1, -4, 0, if compact then 12 else 18), FontFace = Theme.Fonts.value,
				TextSize = if compact then 11 else 15, TextColor3 = C.soft, Text = `1 in {Ui.number(entry.oneIn)}`, ZIndex = 4,
				Parent = cell })
			button.Activated:Connect(function()
				looking[page] = entry.id
				draw(last)
			end)
		end
		if shownSet ~= page then
			shownSet = page
			grid.CanvasPosition = Vector2.zero
			Anim.stagger(arriving)
		end
	end

	-- the arrows beside the showcase
	step = function(way: number)
		if not last then
			return
		end
		local function after(list: { any }, id: string?): any
			local at = 1
			for i, entry in list do
				at = if entry.id == id then i else at
			end
			return list[(at - 1 + way) % #list + 1]
		end
		if tab == "traits" then
			looking[page] = after(traitList(), looking[page]).id
		elseif setId then
			for _, group in sets do
				if group.id == setId then
					selected[group.id] = after(group.entries, selected[group.id]).id
				end
			end
		end
		draw(last)
	end

	-- coins for anything paid since the last draw
	local function celebrate(state: any)
		local first = paid == nil
		local seen: { [string]: boolean } = paid or {}
		paid = seen
		for _, group in sets do
			for i, milestone in group.milestones do
				if state.claimed[milestone.id] and not seen[milestone.id] then
					seen[milestone.id] = true
					if not first then
						local x = if group.id == setId
							then midLeft + mid - (#group.milestones - i) * (L.button.X + 10) - L.button.X / 2
							else L.width - L.pad - claimAllWidth / 2
						local y = if group.id == setId then L.top + L.button.Y / 2 else L.height - 30
						burst(Vector2.new(x, y))
					end
				end
			end
		end
	end

	draw = function(state: any)
		if not state then
			return
		end
		last = state
		-- a trait card carries a label and its odds under the picture, so it stands taller
		cells.CellSize = UDim2.fromOffset(L.cell.X, L.cell.Y + (if tab == "traits" then (if compact then 12 else 10) else 0))
		Ui.setCoins(coins, state.coins)
		for name, entry in tabs do
			entry.button.setFace(if name == tab then entry.face else "grey")
		end

		remember(state)
		for _, key in finds(state) do
			local have = known :: { [string]: boolean }
			if not have[key] then
				have[key], fresh[key] = true, true
			end
		end

		-- what is waiting, and what to aim for next
		local waiting, worth = 0, 0
		for _, group in sets do
			for _, milestone in group.milestones do
				if Codex.ready(state, group, milestone) then
					waiting += 1
					worth += milestone.coins
				end
			end
		end
		claimAll.root.Visible = waiting > 1 and tab ~= "traits"
		claimAll.label.Text = `CLAIM ALL {Ui.number(worth)}`
		nextLine.Visible = tab ~= "traits"
		local next = Codex.next(state, sets, state.tier)
		nextLine.Text = if next then goal(next) else "Every reward collected. Your book is complete!"

		rewards.Visible = tab ~= "traits"
		if tab == "traits" then
			grid.Position = UDim2.fromOffset(midLeft - 8, L.top - 8)
			grid.Size = UDim2.fromOffset(mid + 18, L.height - L.top - (if compact then 4 else 12))
			drawRail(state, nil)
			drawTraits(state)
			celebrate(state)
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

		grid.Position = UDim2.fromOffset(midLeft - 8, gridTop - 8)
		grid.Size = UDim2.fromOffset(mid + 18, L.top + bodyHeight - gridTop + 8)

		-- a new find is shown off first, else what was picked here before
		local pick: Codex.Entry = group.entries[1]
		for _, entry in group.entries do
			if entry.id == selected[group.id] then
				pick = entry
				break
			elseif not selected[group.id] and fresh[`{group.category}:{entry.id}`] then
				pick = entry
				break
			end
		end
		selected[group.id] = pick.id

		drawRail(state, group)
		drawRewards(state, group)
		drawShelves(state, group, pick)
		drawDetail(state, group, pick)
		celebrate(state)
		if shownPick ~= group.id .. pick.id then
			shownPick = group.id .. pick.id
			local label = detail:FindFirstChildOfClass("TextLabel")
			if label then
				Anim.punch(label, 1.12)
			end
		end
	end

	return { name = "book", root = window, draw = draw }
end

return Book
