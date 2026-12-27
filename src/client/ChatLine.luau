-- One line of the chat. A player's is plain, like Roblox's own: their labels, then "Name: words", wrapping under
-- itself. While playing, each has a dark rounded back of its own, as wide as its words; on the open page the page
-- is their back. What the arcade says is a card instead (NewsCard.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local ChatNews = require(Shared:WaitForChild("ChatNews"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local NewsCard = require(script.Parent.NewsCard)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ChatLine = {}

-- `float` puts the dark back behind the words or takes it away
export type Line = { root: Frame, words: TextLabel, name: TextButton?, paint: (ChatLog.Entry) -> (), dress: (float: boolean) -> () }
export type Look = { small: boolean, scale: number, width: number }

local HARD_SPACE = "\u{A0}" -- a space that never ends a line

local PAD = 9 -- left and right of the words
local BACK = Color3.fromRGB(18, 18, 21) -- the same as the top bar's buttons

local function sizeOf(look: Look): number
	return math.floor((if look.small then 18 else 19) * look.scale + 0.5)
end

-- how wide a hard space is, in the same on-screen pixels as the labels
local function ruler(parent: Instance, size: number): () -> number
	local function probe(text: string): TextLabel
		return Ui.text({ Name = "Ruler", TextTransparency = 1, TextWrapped = false, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 1), FontFace = Theme.Fonts.chat, TextSize = size, Text = text, Parent = parent })
	end
	local long, short = probe("|" .. string.rep(HARD_SPACE, 20) .. "|"), probe("||")
	return function()
		local a, b = long.AbsoluteSize, short.AbsoluteSize
		return if a and b then (a.X - b.X) / 20 else 0
	end
end

-- a player's label: OWNER, the Premium gem's word or their rebirths
local CHIPS: { [string]: Color3 } = { owner = Color3.fromRGB(255, 176, 46), premium = Color3.fromRGB(127, 214, 255), rebirth = Color3.fromRGB(255, 216, 74) }
local function chip(parent: Instance, spec: PlayerTag.Spec, size: number, order: number)
	local plate = Ui.box({ Name = "Chip_" .. spec.tag, LayoutOrder = order, Size = UDim2.fromOffset(0, size), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = CHIPS[spec.tag] or C.gold, Parent = parent }, 5)
	Ui.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5), Parent = plate })
	Ui.text({ Name = "Label", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, FontFace = Theme.Fonts.chat, TextSize = math.floor(size * 0.74),
		TextColor3 = C.ink, TextWrapped = false, RichText = true, ZIndex = 3,
		Text = `<b>{if spec.tag == "rebirth" then "★ " .. spec.text elseif spec.tag == "premium" then "PLUS" else string.upper(spec.text)}</b>`, Parent = plate })
end

function ChatLine.new(parent: Instance, entry: ChatLog.Entry, info: PlayerTag.Info?, look: Look): Line
	if entry.kind == "system" and entry.news and ChatNews.Kinds[entry.news] then
		local card, words = NewsCard.new(parent, entry.news, entry.text, entry.info, entry.seq, entry.at, look.small, look.width)
		return { root = card, words = words, name = nil, paint = function() end, dress = function() end }
	end
	local size = sizeOf(look)
	local mark = if entry.mention then C.gold elseif entry.kind == "whisper" then C.pink else nil
	local root = Ui.clear({ Name = "Message", LayoutOrder = entry.seq, Size = UDim2.new(1, 0, 0, size + 8), AutomaticSize = Enum.AutomaticSize.Y, Parent = parent })
	local back = Ui.box({ Name = "LineBack", Size = UDim2.fromScale(1, 1), BackgroundColor3 = if mark then BACK:Lerp(mark, 0.35) else BACK,
		BackgroundTransparency = 0.28, Parent = root }, 9)
	local words = Ui.text({ Name = "Words", Position = UDim2.fromOffset(PAD, 3), Size = UDim2.new(1, -PAD * 2, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = Theme.Fonts.chat, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
		RichText = true, LineHeight = 1.08, ZIndex = 2, Parent = root })
	Ui.make("UIPadding", { PaddingBottom = UDim.new(0, 4), Parent = words })
	-- the back is as wide as the longest line of the words, as a share of the whole width, so no scale matters
	local function hug()
		local bounds, whole = words.TextBounds, root.AbsoluteSize
		if bounds and whole and bounds.X > 0 and whole.X > 0 then
			back.Size = UDim2.new(math.min(1, bounds.X / whole.X), if bounds.X >= whole.X * 0.97 then 0 else PAD * 2, 1, 0)
		end
	end
	words:GetPropertyChangedSignal("TextBounds"):Connect(hug)
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(hug)
	hug()
	local function dress(float: boolean)
		back.Visible = float or mark ~= nil
	end
	dress(false)

	local indent, lead, current = 0, "", entry
	local function paint(new: ChatLog.Entry)
		current = new
		-- a line of our own may carry colors (Chat.note); a player's words never do
		local text = if new.kind == "system" then new.text else ChatLog.safe(new.text)
		if (new.count or 1) > 1 then
			text ..= ` <font color="#FFD92E">x{new.count}</font>`
		end
		words.Text = string.rep(HARD_SPACE, indent) .. (if indent > 0 then " " else "") .. lead .. text
		words.TextColor3 = if new.failed then C.red elseif new.kind == "system" then C.soft
			elseif new.kind == "whisper" then C.pink:Lerp(C.text, 0.6) elseif new.sending then C.muted else C.text
	end

	local name: TextButton? = nil
	if info then
		lead = `{if entry.kind == "whisper" then '<font color="#FF9BE9">PRIVATE</font> ' else ""}<b>{PlayerTag.rich(info)}:</b> `
		local specs = PlayerTag.specs(info, true)
		if #specs > 0 then
			-- the labels lie over the first line, which starts with as many hard spaces as they are wide
			local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(PAD, 4), Size = UDim2.fromOffset(0, size),
				AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = root })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), Parent = tags })
			local guess = 0
			for i, spec in specs do
				chip(tags, spec, size, i)
				guess += 15 + size * 0.52 * (if spec.tag == "rebirth" then #spec.text + 1.6 elseif spec.tag == "premium" then 4 else #spec.text)
			end
			local space = ruler(root, size)
			local function measure()
				local wide, one = tags.AbsoluteSize, space()
				local many = if wide and wide.X > 0 and one > 0 then math.ceil(wide.X / one) else math.ceil(guess / (size * 0.24))
				many = math.min(many, 60)
				if many ~= indent then
					indent = many
					paint(current)
				end
			end
			tags:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
			measure()
			task.defer(function()
				if root.Parent then
					measure()
				end
			end)
		end
		-- the line with the name opens their card
		name = Ui.make("TextButton", { Name = "PlayerName", Size = UDim2.new(1, 0, 0, size + 8), BackgroundTransparency = 1, AutoButtonColor = false,
			Selectable = false, Text = "", ZIndex = 5, Parent = root })
	end
	paint(entry)
	return { root = root, words = words, name = name, paint = paint, dress = dress }
end

return ChatLine
