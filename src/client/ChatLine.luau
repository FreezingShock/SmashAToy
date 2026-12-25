-- One line of the chat. A player's is plain, like Roblox's own: their labels, then "Name: words", wrapping under
-- itself. The arcade's own are bands across the whole chat, cut like the SHOP's section ribbons (Shared/ChatNews).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local ChatNews = require(Shared:WaitForChild("ChatNews"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local BookParts = require(script.Parent.BookParts)
local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ChatLine = {}

export type Line = { root: Frame, words: TextLabel, name: TextButton?, paint: (ChatLog.Entry) -> () }
export type Look = { small: boolean, scale: number, width: number }

local HARD_SPACE = "\u{A0}" -- a space that never ends a line

local function sizeOf(look: Look): number
	return math.floor((if look.small then 18 else 20) * look.scale + 0.5)
end

-- how wide a hard space is, in the same on-screen pixels as the labels
local function ruler(parent: Instance, size: number): () -> number
	local function probe(text: string): TextLabel
		return Ui.text({ Name = "Ruler", TextTransparency = 1, TextWrapped = false, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 1), FontFace = Theme.Fonts.body, TextSize = size, Text = text, Parent = parent })
	end
	local long, short = probe("|" .. string.rep(HARD_SPACE, 20) .. "|"), probe("||")
	return function()
		local a, b = long.AbsoluteSize, short.AbsoluteSize
		return if a and b then (a.X - b.X) / 20 else 0
	end
end

-- a band's words set its height; the drawn frame cannot follow by itself. Before Roblox has laid them out, a guess
local function follow(words: TextLabel, size: number, width: number, set: (tall: number) -> ())
	local bare = string.gsub(words.Text, "<[^>]*>", "")
	set(size * math.max(1, math.ceil((utf8.len(bare) or #bare) * size * 0.4 / width)))
	local function fit()
		local real = words.AbsoluteSize
		if real and real.X > 0 and real.Y > 0 then
			set(math.ceil(real.Y * width / real.X))
		end
	end
	words:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

local function band(parent: Instance, entry: ChatLog.Entry, kind: ChatNews.Kind, look: Look): Line
	local size, face = sizeOf(look), Theme.Faces[kind.face]
	local block = if look.small then 2 else 3
	local title = kind.title
	local heading = math.floor((if look.small then 16 else 20) * look.scale + 0.5)
	local root = Ui.clear({ Name = "Message", LayoutOrder = entry.seq, Size = UDim2.new(1, 0, 0, size + 10), Parent = parent })
	local panel = BookParts.panel({ Name = "Band", Size = UDim2.fromScale(1, 1), Parent = root }, face[1], face[3]:Lerp(C.ink, 0.25), block, block)
	local art = if title then (if look.small then 32 else 40) else size + 2
	local icon = Icons.new(kind.icon, art, panel.root)
	icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, block * 2 + 5, 0.5, -1), 4
	local left = art + block * 2 + 11
	local width = look.width - left - block * 2 - 5
	local top = block * 2 + 2
	if title then
		local name = Ui.text({ Name = "Heading", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(width, heading), FontFace = Theme.Fonts.heading,
			TextSize = heading, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = title, ZIndex = 4, Parent = panel.root })
		Theme.gradient(name, { C.text, face[2] })
		Theme.outline(name)
		top += heading + 1
	end
	local words = Ui.text({ Name = "Words", Position = UDim2.fromOffset(left, top), Size = UDim2.fromOffset(width, 0), AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = Theme.Fonts.body, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true, RichText = true, Text = entry.text, ZIndex = 4, Parent = panel.root })
	Theme.outline(words, nil, 0.12)
	follow(words, size, width, function(tall)
		root.Size = UDim2.new(1, 0, 0, top + tall + block * 3 + 3)
	end)
	return { root = root, words = words, name = nil, paint = function() end }
end

function ChatLine.new(parent: Instance, entry: ChatLog.Entry, info: PlayerTag.Info?, look: Look): Line
	local kind = if entry.kind == "system" and entry.news then ChatNews.Kinds[entry.news] else nil
	if kind then
		return band(parent, entry, kind, look)
	end
	local size = sizeOf(look)
	local mark = if entry.mention then C.gold elseif entry.kind == "whisper" then C.pink else nil
	local root = Ui.box({ Name = "Message", LayoutOrder = entry.seq, Size = UDim2.new(1, 0, 0, size + 4), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = mark or C.ink, BackgroundTransparency = if mark then 0.72 else 1, Parent = parent })
	local words = Ui.text({ Name = "Words", Position = UDim2.fromOffset(5, 1), Size = UDim2.new(1, -9, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, FontFace = Theme.Fonts.body, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, RichText = true, Parent = root })
	-- the outline alone carries the words where nothing is behind them
	Theme.outline(words, nil, 0.13)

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
		lead = `{if entry.kind == "whisper" then '<font color="#FF9BE9">PRIVATE</font> ' else ""}{PlayerTag.rich(info)}: `
		local specs = PlayerTag.specs(info, true)
		if #specs > 0 then
			-- the labels lie over the first line, which starts with as many hard spaces as they are wide
			local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(5, 1), Size = UDim2.fromOffset(0, size),
				AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = root })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), Parent = tags })
			local guess = 0
			for i, spec in specs do
				Tag.new(tags, spec :: any, math.floor(size * 0.58), size).LayoutOrder = i
				guess += size * (1.45 + #spec.text * 0.3)
			end
			local space = ruler(root, size)
			local function measure()
				local wide, one = tags.AbsoluteSize, space()
				local many = if wide and wide.X > 0 and one > 0 then math.ceil(wide.X / one) else math.ceil(guess / (size * 0.19))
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
		name = Ui.make("TextButton", { Name = "PlayerName", Size = UDim2.new(1, 0, 0, size + 4), BackgroundTransparency = 1, AutoButtonColor = false,
			Selectable = false, Text = "", ZIndex = 5, Parent = root })
	end
	paint(entry)
	return { root = root, words = words, name = name, paint = paint }
end

return ChatLine
