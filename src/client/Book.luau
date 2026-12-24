-- The collection book: every toy, tool and machine on lit shelves, the charms (BookCharms), a showcase to turn them over in,
-- set rewards and the next one to aim for, and the traits and sizes with their odds.
-- It only draws what the server says the player has; claiming is a request.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CardPicture = require(Shared:WaitForChild("CardPicture"))
local Codex = require(Shared:WaitForChild("Codex"))
local Breaking = require(Shared:WaitForChild("Breaking"))
local Economy = require(Shared:WaitForChild("Economy"))
local Pool = require(Shared:WaitForChild("Pool"))
local Rarity = require(Shared:WaitForChild("Rarity"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tools = require(Shared:WaitForChild("Tools"))
local Traits = require(Shared:WaitForChild("Traits"))
local Catalog = require(Shared:WaitForChild("Models"):WaitForChild("Catalog"))
local ToolModels = require(Shared:WaitForChild("Models"):WaitForChild("ToolModels"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BookCharms = require(script.Parent.BookCharms)
local BookParts = require(script.Parent.BookParts)
local BookStage = require(script.Parent.BookStage)
local Icons = require(script.Parent.Icons)
local Panels = require(script.Parent.Panels)
local Preload = require(script.Parent.Preload)
local Pixel = require(script.Parent.Pixel)
local Ring = require(script.Parent.Ring)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Tips = require(script.Parent.Tips)
local Tooltip = require(script.Parent.Tooltip)
local TooltipCard = require(script.Parent.TooltipCard)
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

local TABS = { { "toys", "TOYS", "violet", "toys" }, { "tools", "TOOLS", "orange", "hammer" }, { "machines", "MACHINES", "cyan", "machine" }, { "charms", "CHARMS", "yellow", "star" } }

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

local function benefit(label: string, value: string, icon: string, hue: string): BookParts.Benefit
	return { label = label, value = value, icon = icon, hue = hue }
end

local function share(part: number): string
	return `{math.round(part * 100)}%`
end

local function seconds(time: number): string
	return `{math.round(time * 10) / 10}s`
end

-- what a whole toy of a shelf pays for its parts, before any upgrade or bonus
local function worth(tier: number): number
	return math.floor(Economy.ToyTiers[tier].value * Economy.Worth)
end

-- how often the player's claw machine puts out a toy of this rarity
local function chanceOf(state: any, tier: number): string
	local at = state.tier or 1
	local mine = state.tiers and state.tiers[at]
	return Pool.said(Pool.odds(Economy, at, mine and mine.stage or 1, { luck = state.luck ~= nil and state.luck.other > 1 })[tier] / 100)
end

-- the sentence under an entry's name, what it gives, and the button that leads to it
local function about(state: any, group: Codex.Set, entry: Codex.Entry, found: boolean): (string, { BookParts.Benefit }, string?, string?)
	if group.category == "toys" then
		local rarity, tier = entry.rarity :: string, group.tier
		local won = state.won[entry.id] or 0
		local list = {
			benefit("Parts pay", Ui.number(worth(tier)), "coin_bag", "yellow"),
			benefit("Sell bonus", `+{percent(rarity)}%`, "up", "lime"),
			benefit("Toughness", Ui.number(Breaking.power(toys[entry.id], tier)), "heart", "red"),
			benefit("Ticket drop", share(Economy.Tickets.chance[tier]), "ticket", "pink"),
			benefit("Your odds", chanceOf(state, tier), "luck", "cyan"),
			benefit("Times won", Ui.number(won), "trophy", "orange"),
		}
		if found then
			return "Yours for good. The bonus counts on every sale.", list, nil, nil
		elseif tier > state.tier then
			return `Unlock the {rarity} shelf to win it.`, list, "PRIZES", "machine"
		end
		return `Win it on the {rarity} claw shelf.`, list, "PRIZES", "machine"
	elseif group.category == "tools" then
		local tool = Tools.get(entry.id) :: any
		local level = Rules.toolLevel(state, tool.id)
		local double, left = Rules.toolPerk(Economy, tool, level)
		local list = {
			benefit("Damage", Ui.number(Rules.shownDamage(Economy, state, tool)), "power", "red"),
			benefit("Hits a second", tostring(math.round(10 / math.max(tool.interval, 0.1)) / 10), "speed", "cyan"),
			if tool.cooldown > 0
				then benefit("Recharge", seconds(tool.cooldown * left), "timer", "violet")
				else benefit("Double hit", share(double), "double", "violet"),
			benefit("Parts a hit", Ui.number(tool.pieces), "scrap", "orange"),
			benefit("Level", `{level} of {#Economy.Weapon.cost}`, "level", "lime"),
			benefit("Price", if tool.cost == 0 then "Free" else Ui.number(tool.cost), "coin", "yellow"),
		}
		return if found then tool.about else "Buy it with coins.", list, "UPGRADES", "upgrades"
	end
	local tier = if entry.rarity then table.find(Rarity.Order, entry.rarity) :: number else 1
	local inside, have = 0, 0
	for _, toy in toyList do
		if toy.rarity == Rarity.Order[tier] then
			inside += 1
			have += if (state.won[toy.id] or 0) > 0 then 1 else 0
		end
	end
	local list = {
		benefit("Toys inside", Ui.number(inside), "toys", "violet"),
		benefit("You have", `{have} of {inside}`, "book", "lime"),
		benefit("Your odds", chanceOf(state, tier), "luck", "cyan"),
		benefit("Toy pays", Ui.number(worth(tier)), "coin_bag", "yellow"),
		benefit("Arrow push", `x{1 + Economy.Drift.tierGrow * (tier - 1)}`, "drift_right", "orange"),
		benefit("Ticket drop", share(Economy.Tickets.chance[tier]), "ticket", "pink"),
	}
	local line = if found then "You have seen this one up close." else "Walk up to it out in the arcade hall."
	return line, list, "PRIZES", "machine"
end

-- the same, for the pointer resting on its card
local function tipOf(state: any, group: Codex.Set, entry: Codex.Entry): TooltipCard.Tip
	local found = Codex.has(state, group.category, entry.id)
	local text, list = about(state, group, entry, found)
	local rows: { TooltipCard.Row } = {}
	for i = 1, math.min(4, #list) do
		rows[i] = { icon = list[i].icon, name = list[i].label, value = list[i].value }
	end
	local toy = group.category == "toys"
	return { title = entry.name, kicker = if found then (if toy then `{entry.rarity} toy` else "In your book") else "Not found yet",
		toy = if toy then { id = entry.id, unknown = not found } else nil, icon = if toy then nil elseif group.category == "tools" then entry.id else "machine",
		rarity = entry.rarity, color = tint(group, entry), text = text, rows = rows }
end

-- panel -------------------------------------------------------------------------

-- where everything goes, for the desktop window and for the short one on phones
local LAYOUT = {
	desktop = { width = 1120, height = 620, pad = 28, top = 96, rail = 172, side = 312, gap = 14, footer = 36,
		header = 76, button = Vector2.new(130, 52), cell = Vector2.new(131, 158), space = 8, picture = 108, lip = 34,
		ring = 84, block = 3, stage = 166, benefit = 46 },
	phone = { width = 804, height = 350, pad = 16, top = 60, rail = 112, side = 216, gap = 8, footer = 24,
		header = 40, button = Vector2.new(90, 34), cell = Vector2.new(136, 114), space = 5, picture = 76, lip = 28,
		ring = 56, block = 2, stage = 76, benefit = 38 },
}

-- the drawers beside the tools and machines
local FILTERS = { { "all", "All", "violet" }, { "owned", "Owned", "lime" }, { "missing", "Missing", "grey" } }

local TRAIT_PAGES = { { "trait_", "TRAITS" }, { "size_", "SIZES" } }

-- the tabs the window has now: the traits page is only there once its cards are uploaded
local function shownTabs(): { { string } }
	local shown = table.clone(TABS)
	for _, trait in Traits.List do
		if CardPicture.ready("trait_" .. trait.id) then
			table.insert(shown, { "traits", "TRAITS", "pink", "star" })
			break
		end
	end
	return shown
end

function Book.tabs(): { string }
	local ids = {}
	for _, entry in shownTabs() do
		table.insert(ids, entry[1])
	end
	return ids
end

-- `start` is the tab to open on
function Book.panel(parent: Instance, compact: boolean, actions: Panels.Actions, start: string?, show: string?): Panels.Panel
	local L = if compact then LAYOUT.phone else LAYOUT.desktop
	local window, header = Panels.frame(parent, compact, Theme.Faces.violet[1], "BOOK")
	local coins = Panels.closeAndCoins(header, compact, actions.close)
	-- over the flying coins (ZIndex 30), so they slip in behind the balance and never cover it
	header.ZIndex = 31
	local bodyHeight = L.height - L.top - L.footer - (if compact then 6 else 16)
	local mid = L.width - L.pad * 2 - L.rail - L.side - L.gap * 2
	local midLeft = L.pad + L.rail + L.gap

	local tab = "toys"
	local setId: string? = nil
	local page = "trait_"
	local filter = "all"
	local shownGroup = ""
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
	local seenCharms: { [string]: boolean } = {}

	local shown = shownTabs()
	if start and table.find(Book.tabs(), start) then
		tab = start
	end
	-- opened from a toy on the collection shelves: that toy's set and page
	for _, group in sets do
		for _, entry in group.entries do
			if group.category == "toys" and entry.id == show then
				tab, setId, selected[group.id] = "toys", group.id, entry.id
			end
		end
	end
	local four = #shown > 3
	local tabs = {}
	for i, entry in shown do
		local width = if four then (if compact then 90 else 112) else (if compact then 108 else 150)
		local button = Ui.button({ parent = header, face = entry[3], text = entry[2], glow = false,
			icon = if compact or four then nil else entry[4],
			size = UDim2.fromOffset(width, if compact then 40 else 54),
			position = UDim2.fromOffset((if compact then 118 else 224) + (i - 1) * (width + (if compact then 6 else 8)), 2),
			textSize = if compact then 16 else 21 }, function()
			tab, setId, filter = entry[1], nil, "all"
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
		CellPadding = UDim2.fromOffset(L.space, L.space), HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })

	-- the right: the showcase. The stage is kept; only the words under it are written again
	local detailBox, setDetailRim = Ui.card({ Name = "DetailBox", AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = C.dark,
		Position = UDim2.new(1, -L.pad, 0, L.top), Size = UDim2.fromOffset(L.side, bodyHeight), Parent = window }, C.blue)
	local stageHeight = L.stage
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
	if compact then -- shrinks a long line to fit, never grows past the size of the other small print
		Ui.make("UITextSizeConstraint", { MaxTextSize = nextLine.TextSize, MinTextSize = 8, Parent = nextLine })
	end
	local claimAll = Ui.button({ parent = window, face = "yellow", text = "CLAIM ALL", icon = "coin",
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

	-- the charms have the whole window under the header to themselves
	local charmAt = Vector2.new(L.pad - 3, L.top)
	local charms = BookCharms.new(window, compact, UDim2.fromOffset(charmAt.X, charmAt.Y), Vector2.new(L.width - L.pad * 2 + 6, bodyHeight), function(id: string)
		actions.send("claim", id)
	end)

	local function pickSet(id: string)
		tab, setId = string.match(id, "^%a+") :: string, id
		draw(last)
	end

	-- coins hop from a reward to the wallet when the server has paid it
	local function burst(from: Vector2)
		if Anim.reduced() then
			return
		end
		-- inside the balance's pill however short the number is
		local to = Vector2.new(L.width - L.pad - (if compact then 50 else 58) - 18 - 50, if compact then 34 else 52)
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

	-- the ring of the whole book, with its share in the middle
	local function ringAt(found: number, all: number)
		local size = L.ring
		local ring = Ring.new(rail, size, C.gold)
		ring.root.Position = UDim2.fromOffset(math.floor((L.rail - size) / 2), 0)
		ring.set(found / math.max(1, all))
		Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.value, TextSize = math.floor(size * 0.24), ZIndex = 6,
			Text = `{math.floor(found / math.max(1, all) * 100)}%`, Parent = ring.root })
	end

	-- one drawer: a pixel panel with a name, a count and, for a set, how full it is
	local function drawer(name: string, y: number, height: number, color: Color3, on: boolean, words: string, count: string,
		icon: string?, filled: number?, press: () -> ()): Frame
		local button, body = Anim.tile({ Name = name, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(L.rail, height),
			Parent = rail }, { hover = 1.05, press = 0.94 })
		body.BackgroundTransparency = 1
		local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if on then C.text else color,
			color:Lerp(C.ink, if on then 0.4 else 0.74), if compact then 6 else 9, 2)
		if on then
			Theme.glow(panel.root, color, 14, 0.35)
		end
		local left = 9
		if icon and Icons.ready(icon) then
			local size = height - (if compact then 9 else 14)
			local picture = Icons.new(icon, size, body)
			picture.Name = "Icon_" .. icon
			picture.Position = UDim2.fromOffset(5, math.floor((height - size) / 2) - 2)
			picture.ZIndex = 3
			left = size + 8
		end
		local tall = height - (if compact then 9 else 14)
		Ui.text({ Position = UDim2.fromOffset(left, 2), Size = UDim2.new(1, -left - 8, 0, tall), FontFace = Theme.Fonts.button,
			TextSize = if compact then 13 else 18, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = words,
			ZIndex = 3, Parent = body })
		Ui.text({ Position = UDim2.fromOffset(left, 2), Size = UDim2.new(1, -left - 9, 0, tall), FontFace = Theme.Fonts.value,
			TextSize = if compact then 11 else 16, TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Right,
			Text = count, ZIndex = 3, Parent = body })
		if filled then
			local back = Ui.box({ Position = UDim2.new(0, left, 1, -(if compact then 9 else 13)),
				Size = UDim2.new(1, -left - 10, 0, if compact then 3 else 5), BackgroundColor3 = C.ink, ZIndex = 3, Parent = body })
			Ui.box({ Size = UDim2.fromScale(filled, 1), BackgroundColor3 = color, ZIndex = 4, Parent = back })
		end
		button.Activated:Connect(press)
		return body
	end

	local function drawRail(state: any, current: Codex.Set?)
		local marks = {}
		for _, group in sets do
			table.insert(marks, Codex.count(state, group))
			for _, milestone in group.milestones do
				table.insert(marks, if Codex.ready(state, group, milestone) then "!" else "")
			end
		end
		if not changed("rail", tab, if current then current.id else page, filter, table.concat(marks, ",")) then
			return
		end
		Panels.clear(rail)

		local top = 0
		if not compact then
			local found, all = totals(state)
			ringAt(found, all)
			top = L.ring + 8
		end
		local gap = if compact then 3 else 4
		local rows = if tab == "toys" then #Rarity.Order elseif tab == "traits" then #TRAIT_PAGES else #FILTERS
		local height = math.min(if compact then 46 else 58, math.floor((bodyHeight - top - (rows - 1) * gap) / rows))
		local y = top

		if tab == "traits" then
			for _, entry in TRAIT_PAGES do
				local list = if entry[1] == "trait_" then Traits.List :: { any } else Traits.Sizes :: { any }
				drawer("Page_" .. entry[2], y, height, Theme.Faces.pink[1], page == entry[1], entry[2], tostring(#list), nil, nil,
					function()
						page = entry[1]
						draw(last)
					end)
				y += height + gap
			end
		elseif tab == "toys" then
			for _, group in sets do
				if group.category ~= "toys" then
					continue
				end
				local found = Codex.count(state, group)
				-- a drawer with a reward waiting shows a present in place of its shard
				local ready = false
				for _, milestone in group.milestones do
					ready = ready or Codex.ready(state, group, milestone)
				end
				local body = drawer("Set_" .. group.id, y, height, rarityColor(group.rarity), group == current,
					group.rarity :: string, if found == #group.entries then "ALL" else `{found}/{#group.entries}`,
					if ready then "gift" else "shard_" .. string.lower(group.rarity :: string), found / #group.entries, function()
						pickSet(group.id)
					end)
				y += height + gap
				local present = ready and body:FindFirstChild("Icon_gift")
				if present then
					present.Name = "Ready"
					Anim.breathe(present, 1.18)
				end
			end
		elseif current then
			local found, all = Codex.count(state, current), #current.entries
			local counts = { all = all, owned = found, missing = all - found }
			for _, entry in FILTERS do
				drawer("Filter_" .. entry[1], y, height, Theme.Faces[entry[3]][1], filter == entry[1], entry[2],
					tostring((counts :: any)[entry[1]]), nil, nil, function()
						filter = entry[1]
						draw(last)
					end)
				y += height + gap
			end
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
		-- with every reward claimed there are no buttons, and the bar has the whole row
		local used = if claimed == #group.milestones then 0 else (button.X + (if compact then 6 else 10)) * #group.milestones
		Ui.text({ Size = UDim2.new(1, -used, 0, if compact then 18 else 30), TextSize = if compact then 12 else 19,
			TextScaled = compact, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.cream,
			Text = `{found} of {#group.entries} {group.name} found`, Parent = rewards })
		local barWidth = mid - used - (if used == 0 then 0 elseif compact then 8 else 12)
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
		-- a full set is stamped, over the count and the bar; see-through, so both still read
		if found >= #group.entries then
			local height = if compact then 26 else 48
			local stamp = Ui.box({ Name = "Stamp", AnchorPoint = Vector2.new(0.5, 0.5),
				-- centred on the bar and never wider than it, so it stops short of the claim buttons;
				-- low enough to stay off the tabs
				Position = UDim2.fromOffset(barWidth / 2, if compact then 20 else 32),
				Size = UDim2.fromOffset(math.min(if compact then 140 else 240, barWidth - 32), height), BackgroundColor3 = C.ink,
				BackgroundTransparency = 0.4, Rotation = -7, ZIndex = 8, Parent = rewards }, 2)
			local red = Theme.Faces.red[1]
			Ui.border(stamp, if compact then 3 else 5, red).Transparency = 0.2
			Ui.text({ Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.heading, TextSize = if compact then 20 else 36,
				TextColor3 = red, TextTransparency = 0.15, Text = "COMPLETE", ZIndex = 9, Parent = stamp })
			Anim.punch(stamp, 1.4)
		end
		for i, milestone in group.milestones do
			if state.claimed[milestone.id] then
				continue
			end
			local amount = Ui.number(milestone.coins)
			local label, face = `{amount} AT {milestone.need}`, "grey"
			if found >= milestone.need then
				label, face = `CLAIM {amount}`, "yellow"
			end
			local reward = Ui.button({ parent = rewards, face = face, text = label, icon = "coin", glow = face == "yellow",
				size = UDim2.fromOffset(button.X, button.Y), anchor = Vector2.new(1, 0),
				position = UDim2.new(1, -(#group.milestones - i) * (button.X + (if compact then 6 else 10)), 0, if compact then 2 else 6),
				textSize = if compact then 14 else 22 }, function()
				if face == "yellow" then
					actions.send("claim", milestone.id)
				else
					Anim.shake(rewards)
				end
			end)
			reward.root.Name = "Reward_" .. milestone.id
		end
	end

	-- the entries the drawers let through
	local function visible(state: any, group: Codex.Set): { Codex.Entry }
		if group.category == "toys" or filter == "all" then
			return group.entries
		end
		local out = {}
		for _, entry in group.entries do
			if Codex.has(state, group.category, entry.id) == (filter == "owned") then
				table.insert(out, entry)
			end
		end
		return out
	end

	-- a cell of the grid with its own panel, the name on the darker bar
	local function card(name: string, order: number, color: Color3, on: boolean, found: boolean, label: string): (TextButton, Frame)
		local button, cell = Anim.tile({ Name = name, LayoutOrder = order, Parent = grid }, { hover = 1.05, press = 0.94 })
		cell.BackgroundTransparency = 1
		local border = if on then C.text elseif found then color else C.edge
		local face = if found or on then color:Lerp(C.ink, if on then 0.45 else 0.7) else C.card:Lerp(C.ink, 0.45)
		local panel = BookParts.panel({ Name = "Frame", Size = UDim2.fromScale(1, 1), Parent = cell }, border, face, L.lip, L.block)
		if on then
			Theme.glow(panel.root, color, 14, 0.35)
		end
		local item = Ui.text({ Name = "ItemName", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, L.block * 2 + 2, 1, -L.block * 2),
			Size = UDim2.new(1, -L.block * 4 - 4, 0, L.lip), TextSize = if compact then 10 else 14,
			TextColor3 = if found then C.text else C.muted, Text = label, ZIndex = 3, Parent = cell })
		if compact then
			-- as large as fits: a long name shrinks, never below what a phone can read
			item.TextSize, item.TextScaled = 16, true
			Ui.make("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12, Parent = item })
		end
		return button, cell
	end

	local function drawShelves(state: any, group: Codex.Set, list: { Codex.Entry }, pick: Codex.Entry?)
		local flags = {}
		for i, entry in list do
			local key = `{group.category}:{entry.id}`
			flags[i] = entry.id .. (if Codex.has(state, group.category, entry.id) then "1" else "0") .. (if fresh[key] then "n" else "")
		end
		if not changed("grid", group.id, filter, if pick then pick.id else "", table.concat(flags)) then
			return
		end
		local arriving: { GuiObject } = {}
		local scroll = grid.CanvasPosition
		Panels.clear(grid)
		local size = L.picture
		for i, entry in list do
			local found = Codex.has(state, group.category, entry.id)
			local button, cell = card("Entry_" .. entry.id, i, tint(group, entry), pick ~= nil and entry.id == pick.id, found,
				entry.name)
			table.insert(arriving, cell)
			local picture = art(cell, group.category, entry.id, size, found)
			picture.Position = UDim2.new(0.5, -size / 2, 0, L.block * 2 + 2)
			picture.ZIndex = 3
			if not found then
				local mark = Ui.text({ Name = "Unknown", Position = UDim2.fromOffset(0, L.block * 2),
					Size = UDim2.new(1, 0, 0, size), FontFace = Theme.Fonts.heading, TextSize = math.floor(size * 0.36),
					TextColor3 = C.soft, Text = "?", ZIndex = 4, Parent = cell })
				Theme.outline(mark, nil, 0.08)
			end
			if fresh[`{group.category}:{entry.id}`] then
				local holder = Ui.clear({ Position = UDim2.fromOffset(L.block * 2, L.block * 2 + 1),
					Size = UDim2.new(1, -L.block * 4 - 2, 0, if compact then 14 else 18), ZIndex = 5, Parent = cell })
				Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Right, Parent = holder })
				local tag = Tag.new(holder, { tag = "new", text = "New", sparkle = false }, if compact then 8 else 10,
					if compact then 14 else 18)
				Anim.stamp(tag, 2.4, 16, 0.25 + i * 0.03)
			end
			Tooltip.attach(button, function()
				return tipOf(last, group, entry)
			end)
			button.Activated:Connect(function()
				selected[group.id] = entry.id
				fresh[`{group.category}:{entry.id}`] = nil
				draw(last)
			end)
		end
		if #list == 0 then
			local empty = Ui.clear({ Name = "Empty", Parent = grid })
			Ui.text({ Size = UDim2.fromScale(1, 1), TextSize = if compact then 12 else 17, TextColor3 = C.soft,
				Text = if filter == "owned" then "None yet" else "You have them all", Parent = empty })
		end
		grid.CanvasPosition = scroll
		if shownSet ~= group.id .. filter then
			shownSet = group.id .. filter
			grid.CanvasPosition = Vector2.zero
			Anim.stagger(arriving)
		end
	end

	local function words(y: number, height: number, size: number, color: Color3, text: string, font: Font?): TextLabel
		return Ui.text({ Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 0, height), TextSize = size,
			FontFace = font or Theme.Fonts.name, TextColor3 = color, Text = text, Parent = detail })
	end

	-- what it gives, two panels to a row
	local function benefits(y: number, list: { BookParts.Benefit })
		local space = if compact then 3 else 4
		local width = math.floor((L.side - 16 - space) / 2)
		for i, info in list do
			BookParts.benefit(detail, UDim2.fromOffset(8 + (i - 1) % 2 * (width + space),
				y + (i - 1) // 2 * (L.benefit + space)), width, L.benefit, info)
		end
	end

	-- the name and label of what is on show; returns where the benefits start
	local function heading(name: string, color: Color3, spec: any, line: string): number
		words(0, if compact then 16 else 28, if compact then 14 else 22, color, name).TextScaled = compact
		if compact then
			return 19
		end
		if spec then
			local holder = Ui.clear({ Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 26), Parent = detail })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
			Tag.new(holder, spec, 14, 26)
		end
		words(if spec then 58 else 34, if spec then 34 else 52, 14, C.soft, line, Theme.Fonts.body)
		return 94
	end

	local function action(label: string, goes: string, press: () -> ())
		Ui.button({ parent = detail, face = if goes == "upgrades" then "yellow" elseif goes == "traits" then "pink" else "cyan",
			text = label, icon = if goes == "upgrades" then "up" elseif goes == "traits" then "star" else "claw",
			size = UDim2.new(1, -20, 0, if compact then 30 else 46), anchor = Vector2.new(0, 1),
			position = UDim2.new(0, 10, 1, -(if compact then 4 else 6)), textSize = if compact then 17 else 24 }, press)
	end

	local function drawDetail(state: any, group: Codex.Set, entry: Codex.Entry)
		local found = Codex.has(state, group.category, entry.id)
		local color = tint(group, entry)
		local template, front = templateOf(group.category, entry.id)
		stage.show(`{group.category}:{entry.id}:{found}`, { template = template, icon = entry.id, front = front, found = found,
			color = color })
		setDetailRim(color)
		local line, list, label, goes = about(state, group, entry, found)
		local facts = {}
		for i, info in list do
			facts[i] = info.value
		end
		-- one name for everything written under the stage, so no page leaves its words on another
		if not changed("detail", group.id, entry.id, found, line, table.concat(facts, ",")) then
			return
		end
		Panels.clear(detail)
		local y = heading(entry.name, if found then C.cream else C.muted, if entry.rarity then Tag.rarity(entry.rarity) else nil,
			line)
		benefits(y, list)
		-- a toy that is yours can be tried on in every trait and size
		if not label and group.category == "toys" and tabs.traits then
			label, goes = "TRY TRAITS", "traits"
		end
		if label then
			action(label, goes :: string, function()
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

		if changed("detail", page, pick.id, toy.id) then
			Panels.clear(detail)
			local spec = (if sized then Tag.size(pick.id) else Tag.trait(pick.id)) :: any
			spec.value = nil
			local y = heading(pick.name, color, spec, `How it looks on your {toy.name}.`)
			local tier = table.find(Rarity.Order, toy.rarity) :: number
			local info = (if sized then Economy.Sizes else Economy.Traits)[pick.id]
			local change = math.round((info.health - 1) * 100)
			benefits(y, {
				benefit("Chance", `1 in {Ui.number(pick.oneIn)}`, "luck", "lime"),
				benefit("Sells for", `x{pick.value}`, "coin", "yellow"),
				benefit("Tougher", if change == 0 then "Same" else `{if change > 0 then "+" else ""}{change}%`, "heart", "red"),
				benefit("Your toy pays", Ui.number(math.floor(worth(tier) * pick.value)), "coin_bag", "orange"),
				if sized
					then benefit("Size", `x{pick.scale}`, "expand", "cyan")
					else benefit("Your toy HP", Ui.number(Breaking.power(toy, tier, pick.id)), "power", "cyan"),
				if sized
					then benefit("Bag space", if pick.id == "colossal" then `x{Economy.ColossalBulk}` else "Normal", "bag", "violet")
					else benefit("Stacks with", "A size", "plus", "violet"),
			})
		end

		if not changed("grid", page, pick.id) then
			return
		end
		Panels.clear(grid)
		local arriving: { GuiObject } = {}
		for i, entry in list do
			local hue = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
			local button, cell = card("Entry_" .. page .. entry.id, i, hue, entry == pick, true, `1 in {Ui.number(entry.oneIn)}`)
			table.insert(arriving, cell)
			local size = L.picture - (if compact then 4 else 6)
			local picture = Icons.card(page .. entry.id, size, cell)
			if picture then
				picture.Position = UDim2.new(0.5, -size / 2, 0, L.block * 2 + 1)
				picture.ZIndex = 3
			end
			-- the trait's own label, as everywhere else it is named
			local holder = Ui.clear({ Position = UDim2.fromOffset(0, size + L.block * 2 + 3),
				Size = UDim2.new(1, 0, 0, if compact then 17 else 23), ZIndex = 4, Parent = cell })
			Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = holder })
			local spec = (if page == "size_" then Tag.size(entry.id) else Tag.trait(entry.id)) :: any
			spec.value = nil
			spec.icon = "" -- the card above is its picture already
			Tag.new(holder, spec, if compact then 9 else 14, if compact then 17 else 22)
			local kind = if page == "size_" then "size" else "trait"
			Tooltip.attach(button, function()
				return Tips.variant(kind, entry.id)
			end)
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
					local list = visible(last, group)
					if #list > 0 then
						selected[group.id] = after(list, selected[group.id]).id
						fresh[`{group.category}:{selected[group.id]}`] = nil
					end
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
						local row = if tab == "charms" then charms.spot(group.id) else nil
						burst(if row then charmAt + row else Vector2.new(x, y))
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
		cells.CellSize = UDim2.fromOffset(L.cell.X, L.cell.Y + (if tab == "traits" then (if compact then 22 else 26) else 0))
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
		nextLine.Text = if next then goal(next) else ""

		rewards.Visible = tab ~= "traits" and tab ~= "charms"
		grid.Visible, rail.Visible, detailBox.Visible, charms.root.Visible = tab ~= "charms", tab ~= "charms", tab ~= "charms", tab == "charms"
		if tab == "charms" then
			nextLine.Text = `1 in {math.round(1 / Economy.Charms.chance)} Cores of toys you win holds a charm. Its rarity picks the row.`
			charms.draw(state, fresh)
			for key in fresh do -- seen now: the tags stay until the page is drawn again
				if string.sub(key, 1, 7) == "charms:" then
					seenCharms[key] = true
				end
			end
			shownGroup = ""
			celebrate(state)
			return
		end
		for key in seenCharms do
			fresh[key] = nil
		end
		if tab == "traits" then
			shownGroup, fresh = "", {}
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

		-- NEW stays for one look at a page: turn away and it has been seen
		if shownGroup ~= group.id then
			for _, other in sets do
				if other.id == shownGroup then
					for _, entry in other.entries do
						fresh[`{other.category}:{entry.id}`] = nil
					end
				end
			end
			shownGroup = group.id
		end

		-- a new find is shown off first, else what was picked here before
		local list = visible(state, group)
		local pool = if #list > 0 then list else group.entries
		local pick: Codex.Entry = pool[1]
		for _, entry in pool do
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
		drawShelves(state, group, list, pick)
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
