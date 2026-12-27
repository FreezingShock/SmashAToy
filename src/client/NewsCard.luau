-- One entry of NEWS: a card with its own picture, frame and moving part for every kind (Shared/ChatNews).
-- The backgrounds are rows of the picture sheet `news`, stretched, so a card fits any width; until it is
-- uploaded a plain color stands in. A phone's are a fifth smaller.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtSheet = require(Shared:WaitForChild("ArtSheet"))
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local ChatNews = require(Shared:WaitForChild("ChatNews"))
local IconSheet = require(Shared:WaitForChild("IconSheet"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local Anim = require(script.Parent.Anim)
local Art = require(script.Parent.Art)
local BookParts = require(script.Parent.BookParts)
local Icons = require(script.Parent.Icons)
local InlineTags = require(script.Parent.InlineTags)
local Pixel = require(script.Parent.Pixel)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local NewsCard = {}

NewsCard.Phone = 0.8

local SIDE = 0.19 -- the share of a card its slanted end takes, on the pictures too

type Text = { text: string, x: number, y: number, size: number, right: number, font: Font, color: Color3, name: string? }

-- until the sheet is there, or while it loads
local PLAIN: { [string]: Color3 } = {
	welcome = Color3.fromRGB(196, 106, 0), lucky = Color3.fromRGB(74, 24, 134), rebirth = Color3.fromRGB(48, 28, 136),
	owner = Color3.fromRGB(141, 15, 40), tip = Color3.fromRGB(14, 80, 160), problem = Color3.fromRGB(180, 52, 10),
	join = Color3.fromRGB(13, 138, 108), leave = Color3.fromRGB(63, 58, 99),
}
local TITLES: { [string]: Color3 } = {
	welcome = Color3.fromRGB(255, 243, 166), lucky = Color3.fromRGB(255, 182, 242), rebirth = Color3.fromRGB(220, 200, 255),
	owner = Color3.fromRGB(255, 217, 46), tip = Color3.fromRGB(255, 228, 92), problem = Color3.fromRGB(255, 224, 138),
}

local function picture(kind: string, parent: Instance)
	if not Art.ready("news") then
		return
	end
	local info = ArtSheet.news
	Art.new("news", { Name = "Back", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, ZIndex = 1,
		ImageRectOffset = Vector2.new(info.cells[kind][1], info.cells[kind][2]), ImageRectSize = Vector2.new(info.size[1], info.cell), Parent = parent })
end

-- a small head for who came or went, facing us
local function head(parent: Instance, size: number, color: Color3): Frame
	local unit = size / 15
	local root = Pixel.box({ Name = "Head", Size = UDim2.fromOffset(size, size), ZIndex = 3, Parent = parent }, color, math.max(1, math.floor(size / 15)))
	local function bit(x: number, y: number, w: number, h: number, tint: Color3)
		Ui.box({ Position = UDim2.fromOffset(math.floor(x * unit + 0.5), math.floor(y * unit + 0.5)),
			Size = UDim2.fromOffset(math.ceil(w * unit), math.ceil(h * unit)), BackgroundColor3 = tint, ZIndex = 4, Parent = root })
	end
	bit(3, 3.5, 9, 9.5, Color3.fromRGB(255, 217, 168))
	bit(3, 2, 9, 3, Color3.fromRGB(91, 58, 34))
	bit(5, 7, 1.5, 2, C.ink)
	bit(8.5, 7, 1.5, 2, C.ink)
	return root
end

-- the sign's lights chase each other for a while, then rest
local function bulbs(parent: Instance, z: number)
	local size, lit, dim = math.floor(8 * z + 0.5), Color3.new(1, 1, 1), Color3.fromRGB(255, 139, 31)
	local rows: { { Frame } } = { {}, {} }
	for row = 1, 2 do
		for i = 1, 17 do
			rows[row][i] = Ui.box({ Name = "Bulb", AnchorPoint = Vector2.new(0.5, row - 1), Position = UDim2.new((i - 0.5) / 17, 0, row - 1, if row == 1 then 2 else -2),
				Size = UDim2.fromOffset(size, size), BackgroundColor3 = if i % 2 == 0 then lit else dim, ZIndex = 2, Parent = parent })
		end
	end
	if Anim.reduced() then
		return
	end
	task.spawn(function()
		for turn = 1, 16 do
			task.wait(0.3)
			if not parent.Parent then
				return
			end
			for _, row in rows do
				for i, bulb in row do
					bulb.BackgroundColor3 = if (i + turn) % 2 == 0 then lit else dim
				end
			end
		end
	end)
end

-- Builds one entry into `parent`. `text` is its plain line, already safe to draw as rich text; `at` is when it came,
-- `width` about how wide the list is
function NewsCard.new(parent: Instance, kind: string, text: string, info: ChatNews.Info?, order: number, at: number, small: boolean, width: number): (Frame, TextLabel)
	local about, look = ChatNews.card(kind, text, info), ChatNews.Kinds[kind]
	local z = if small then NewsCard.Phone else 1
	local function px(n: number): number
		return math.floor(n * z + 0.5)
	end
	local block = if small then 2 else 3
	local rim = Theme.Faces[look.rim][1]
	local ticket = kind == "join" or kind == "leave"
	local root = Ui.clear({ Name = "Message", LayoutOrder = order, Size = UDim2.new(1, 0, 0, px(look.tall)), Parent = parent })
	local card = Ui.clear({ Name = "Card", Size = UDim2.fromScale(1, 1), Parent = root })
	local inner = card
	if ticket then
		if Art.ready("news") then
			picture(kind, card)
		else
			Ui.box({ Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = PLAIN[kind], Parent = card })
		end
	else
		Pixel.box({ Name = "Edge", Size = UDim2.fromScale(1, 1), Parent = card }, C.ink, block)
		Pixel.box({ Name = "Rim", Position = UDim2.fromOffset(block, block), Size = UDim2.new(1, -block * 2, 1, -block * 2), Parent = card }, rim, block)
		inner = Ui.box({ Name = "Face", Position = UDim2.fromOffset(block * 2, block * 2), Size = UDim2.new(1, -block * 4, 1, -block * 4),
			BackgroundColor3 = PLAIN[kind], ClipsDescendants = true, ZIndex = 2, Parent = card })
		picture(kind, inner)
		BookParts.corners(inner, rim, block, { "tl", "tr", "bl", "br" })
	end

	local function label(name: string, x: number, y: number, size: number, right: number, font: Font, color: Color3, words: string): TextLabel
		return Ui.text({ Name = name, Position = UDim2.fromOffset(px(x), px(y)), Size = UDim2.new(1, -px(x) - right, 0, px(size) + 2), FontFace = font, TextSize = px(size),
			TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, RichText = true, Text = words, ZIndex = 4, Parent = inner })
	end
	local function title(x: number, y: number, size: number, right: number): TextLabel
		local made = label("Title_" .. kind, x, y, size, right, Theme.Fonts.button, TITLES[kind], about.title)
		-- a long toy name gets smaller, never cut
		made.TextScaled = true
		Ui.make("UITextSizeConstraint", { MaxTextSize = px(size), MinTextSize = 10, Parent = made })
		Theme.outline(made, nil, 0.1)
		return made
	end
	-- a sentence, which may take a second line: the card grows with it
	local function sentence(x: number, y: number, right: number, words: string): TextLabel
		local made = label("Words", x, y, 15.5, right, Theme.Fonts.body, C.text, words)
		made.TextWrapped, made.AutomaticSize, made.TextYAlignment = true, Enum.AutomaticSize.Y, Enum.TextYAlignment.Top
		local function fit(tall: number)
			root.Size = UDim2.new(1, 0, 0, px(look.tall) + math.max(0, math.ceil(tall - made.TextSize * 1.5)))
		end
		-- a guess until Roblox has laid the words out
		local bare = string.gsub(words, "<[^>]*>", "")
		fit(made.TextSize * math.ceil((utf8.len(bare) or #bare) * made.TextSize * 0.5 / math.max(40, width - px(x) - right)))
		local function grow()
			local real, whole = made.AbsoluteSize, root.AbsoluteSize
			if real and whole and real.Y > 0 and whole.Y > 0 then
				-- measured in screen pixels, set in ours
				fit(real.Y * root.Size.Y.Offset / whole.Y)
			end
		end
		made:GetPropertyChangedSignal("AbsoluteSize"):Connect(grow)
		return made
	end
	local function icon(name: string, x: number, y: number): GuiObject
		local made = Icons.new(name, px(look.art), inner)
		made.Position, made.Rotation, made.ZIndex = UDim2.fromOffset(px(x), px(y)), look.turn or 0, 3
		return made
	end
	-- a name on a card wears its labels, like everywhere. A rebirth's number is on the card already
	local player = if info and info.user then Players:GetPlayerByUserId(info.user) else nil
	local specs = {}
	if player then
		for _, spec in PlayerTag.specs(PlayerTag.of(player), true) do
			if not (kind == "rebirth" and spec.tag == "rebirth") then
				table.insert(specs, spec)
			end
		end
	end
	local function wear(made: TextLabel)
		local size, bare = made.TextSize, made.Text
		InlineTags.new(inner, specs, made.Position - UDim2.fromOffset(0, math.floor((InlineTags.tall(size) - made.Size.Y.Offset) / 2)), size, made.FontFace, 5, size,
			function(lead)
				made.Text = lead .. bare
			end)
	end
	-- the big number on the slanted end
	local function big(words: string, size: number): TextLabel
		local made = Ui.text({ Name = "Side", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.new(SIDE, -px(8), 1, 0),
			FontFace = Theme.Fonts.button, TextSize = px(size), TextScaled = true, TextWrapped = false, Text = words, ZIndex = 4, Parent = inner })
		Ui.make("UITextSizeConstraint", { MaxTextSize = px(size), MinTextSize = 10, Parent = made })
		Theme.outline(made, nil, 0.08)
		return made
	end

	local words: TextLabel
	if kind == "welcome" then
		bulbs(inner, z)
		icon("star", 4, 13)
		title(62, 13, 29, px(8))
		if #specs > 0 and info and info.name then
			-- the labels and the name fill the line; OWNER's crown stands out over its label
			root.Size += UDim2.fromOffset(0, px(14))
			words = label("Words", 62, 53, 15.5, px(8), Theme.Fonts.body, C.text, ChatLog.safe(info.name))
			words.TextTruncate = Enum.TextTruncate.AtEnd
			wear(words)
		else
			words = sentence(62, 45, px(8), about.words or "")
		end
	elseif kind == "lucky" then
		local trait = if info and info.trait then "trait_" .. info.trait else ""
		local more = if #specs > 0 and about.lead then 14 else 0 -- room for the labels and OWNER's crown
		root.Size += UDim2.fromOffset(0, px(more))
		icon(if (IconSheet.Icons :: any)[trait] then trait else "luck", 1, 7 + more / 2)
		if about.lead then
			words = label("Words", 80, 6 + more * 0.6, 15.5, px(8), Theme.Fonts.body, C.text, about.lead)
			wear(words)
			title(80, 24 + more, 27, px(8))
		else
			title(80, 12, 27, px(8))
			words = sentence(80, 42, px(8), about.words or "")
		end
		if about.chip then
			local chip = Pixel.box({ Name = "Odds", Position = UDim2.fromOffset(px(80), px(55 + more)), Size = UDim2.fromOffset(px(#about.chip * 8.2 + 16), px(24)), ZIndex = 3,
				Parent = inner }, C.gold, 2)
			Ui.text({ Name = "OddsText", Size = UDim2.fromScale(1, 1), FontFace = Theme.Fonts.button, TextSize = px(18), TextColor3 = C.ink, TextWrapped = false,
				Text = about.chip, ZIndex = 4, Parent = chip })
			Anim.shimmer(chip, 2, 2.4)
		end
	elseif kind == "rebirth" then
		icon("level", 4, 5)
		title(60, 7, 28, px(6))
		words = label("Words", 60, 37, 15.5, 0, Theme.Fonts.body, C.text, about.words or "")
		words.Size = UDim2.new(1 - SIDE, -px(66), 0, px(18))
		words.TextTruncate = Enum.TextTruncate.AtEnd
		wear(words)
		big(tostring(info and info.count or ""), 50)
	elseif kind == "owner" then
		Anim.sway(icon("bell", 4, 15), 8, 1.6)
		title(58, 14, 24, px(8))
		words = sentence(58, 41, px(8), about.words or "")
	elseif kind == "tip" then
		icon("info", 4, 13)
		title(76, 7, 25, px(8))
		words = sentence(76, 35, px(8), about.words or "")
	elseif kind == "problem" then
		icon("timer", 3, 5)
		title(58, 5, 28, px(6)).Size = UDim2.new(1 - SIDE, -px(66), 0, px(30))
		words = sentence(58, 35, px(4), about.words or "")
		words.Size = UDim2.new(1 - SIDE, -px(62), 0, px(17))
		local wait = info and info.wait
		local side = big(if wait then "" else "!", 42)
		if wait then
			local well = Ui.box({ Name = "Wait", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, px(8)),
				BackgroundColor3 = C.ink, ZIndex = 5, Parent = inner })
			local bar = Ui.box({ Name = "Bar", Size = UDim2.fromScale(1, 1), BackgroundColor3 = TITLES.problem, ZIndex = 6, Parent = well })
			-- drawn again later, it goes on from where it was
			local function left(): number
				return math.max(0, wait - (os.clock() - at))
			end
			bar.Size = UDim2.fromScale(left() / wait, 1)
			if left() > 0 then
				Anim.tween(bar, left(), { Size = UDim2.fromScale(0, 1) }, Enum.EasingStyle.Linear)
			end
			task.spawn(function()
				while root.Parent and left() > 0 do
					side.Text = tostring(math.ceil(left()))
					Anim.punch(side, 1.2)
					task.wait(math.max(0.05, left() % 1))
				end
				side.Text = "GO!"
			end)
		end
	else
		local tone = if kind == "join" then Color3.fromRGB(180, 255, 230) else Color3.fromRGB(190, 185, 222)
		head(inner, px(30), Theme.Faces[look.rim][1]).Position = UDim2.fromOffset(px(16), px(5))
		words = label("Words", 56, 10, 17, 0, Theme.Fonts.body, if kind == "join" then C.text else Color3.fromRGB(213, 210, 234), about.words or "")
		words.Size = UDim2.new(1 - SIDE, -px(60), 0, px(20))
		words.TextTruncate = Enum.TextTruncate.AtEnd
		wear(words)
		Ui.text({ Name = "Way", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -px(33), 0.5, 0), Size = UDim2.new(SIDE, -px(26), 1, 0),
			FontFace = Theme.Fonts.button, TextSize = px(20), TextColor3 = tone, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false,
			Text = if kind == "join" then "IN" else "OUT", ZIndex = 4, Parent = inner })
		-- a stepped arrow, which goes the way they went
		local unit = math.max(2, px(3))
		local arrow = Ui.clear({ Name = "Arrow", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -px(20), 0.5, 0), Size = UDim2.fromOffset(unit * 3, unit * 5), ZIndex = 4, Parent = inner })
		for i = 0, 2 do
			Ui.box({ Position = UDim2.fromOffset(i * unit, i * unit), Size = UDim2.fromOffset(unit, (5 - i * 2) * unit), BackgroundColor3 = tone, ZIndex = 4, Parent = arrow })
		end
	end
	return root, words
end

return NewsCard
