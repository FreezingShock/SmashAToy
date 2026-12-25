-- One line of the chat, laid out like Roblox's own: a face, their labels, "Name: words" and the words wrapping
-- under the name. A line from the arcade has a picture and a color of its own (Shared/ChatNews).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local ChatNews = require(Shared:WaitForChild("ChatNews"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local Icons = require(script.Parent.Icons)
local Tag = require(script.Parent.Tag)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ChatLine = {}

export type Line = { root: Frame, words: TextLabel, name: TextButton?, paint: (ChatLog.Entry) -> () }

local CLEAR = 0.45 -- behind each line, so words read over any floor
local HARD_SPACE = "\u{A0}" -- a space that never ends a line
local GAP = 7

local function portrait(parent: Instance, size: number, info: PlayerTag.Info)
	local card = require(script.Parent.PlayerCard) :: any -- it needs the chat too
	local root, fill = card.portrait(parent, size, "AvatarHeadShot")
	fill(info)
	return root
end

-- how wide a hard space is, in the same on-screen pixels as `tags`
local function ruler(parent: Instance, size: number): () -> number
	local function probe(text: string): TextLabel
		return Ui.text({ Name = "Ruler", Visible = true, TextTransparency = 1, TextWrapped = false, AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 1), FontFace = Theme.Fonts.body, TextSize = size, Text = text, Parent = parent })
	end
	local long, short = probe("|" .. string.rep(HARD_SPACE, 20) .. "|"), probe("||")
	return function()
		local a, b = long.AbsoluteSize, short.AbsoluteSize
		return if a and b then (a.X - b.X) / 20 else 0
	end
end

function ChatLine.new(parent: Instance, entry: ChatLog.Entry, info: PlayerTag.Info?, small: boolean): Line
	local size, face = if small then 18 else 20, if small then 24 else 26
	local kind = ChatNews.Kinds[entry.news or "tip"]
	local tint = if entry.kind == "system" then Theme.hex(kind.color) elseif entry.kind == "whisper" then C.pink else nil
	local root = Ui.box({ Name = "Message", LayoutOrder = entry.seq, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = if entry.mention then C.window:Lerp(C.gold, 0.35) elseif tint then C.window:Lerp(tint, 0.16) else C.window,
		BackgroundTransparency = CLEAR, Parent = parent })
	if tint or entry.mention then
		Ui.box({ Name = "Edge", Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = tint or C.gold, Parent = root })
	end
	local body = Ui.clear({ Name = "Body", Position = UDim2.fromOffset(7, 0), Size = UDim2.new(1, -11, 0, face + 4), AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root })
	local words = Ui.text({ Name = "Words", Position = UDim2.fromOffset(face + GAP, math.floor((face + 4 - size) / 2)), Size = UDim2.new(1, -face - GAP, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, FontFace = Theme.Fonts.body, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, RichText = true, Parent = body })
	Ui.make("UIPadding", { PaddingBottom = UDim.new(0, 4), Parent = words })
	Theme.outline(words, nil, 0.1)

	local indent = 0
	local lead = ""
	local current = entry
	local function paint(new: ChatLog.Entry)
		current = new
		-- a line of our own may carry colors (Chat.note); a player's words never do
		local text = if new.kind == "system" then new.text else ChatLog.safe(new.text)
		if (new.count or 1) > 1 then
			text ..= ` <font color="#FFD92E">x{new.count}</font>`
		end
		words.Text = string.rep(HARD_SPACE, indent) .. (if indent > 0 then " " else "") .. lead .. text
		words.TextColor3 = if new.failed then C.red elseif new.kind == "system" then Theme.hex(kind.color)
			elseif new.kind == "whisper" then C.pink:Lerp(C.text, 0.6) elseif new.sending then C.muted else C.text
	end

	local name: TextButton? = nil
	if info then
		portrait(body, face, info).Position = UDim2.fromOffset(0, 2)
		lead = `{if entry.kind == "whisper" then '<font color="#FF4FD8">PRIVATE</font> ' else ""}{PlayerTag.rich(info)}: `
		local specs = PlayerTag.specs(info, true)
		if #specs > 0 then
			local tall = if small then 18 else 20
			-- the labels lie over the first line, which starts with as many hard spaces as they are wide
			local tags = Ui.clear({ Name = "Tags", Position = UDim2.fromOffset(face + GAP, math.floor((face + 4 - tall) / 2)), Size = UDim2.fromOffset(0, tall),
				AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = body })
			Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3), Parent = tags })
			local guess = 0
			for i, spec in specs do
				Tag.new(tags, spec :: any, if small then 11 else 12, tall).LayoutOrder = i
				guess += 34 + #spec.text * 6
			end
			local space = ruler(body, size)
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
		-- the face and the line with the name open their card
		name = Ui.make("TextButton", { Name = "PlayerName", Size = UDim2.new(1, 0, 0, face + 4), BackgroundTransparency = 1, AutoButtonColor = false,
			Selectable = false, Text = "", ZIndex = 5, Parent = body })
	else
		local icon = Icons.new(kind.icon, face - 2, body)
		icon.Position = UDim2.fromOffset(1, 3)
	end
	paint(entry)
	return { root = root, words = words, name = name, paint = paint }
end

return ChatLine
