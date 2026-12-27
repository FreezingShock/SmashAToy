-- One line of the chat. A player's is plain, like Roblox's own: the labels they wear over their head, then "Name: words", wrapping under
-- itself. While playing, each has a dark rounded back of its own, as wide as its words; on the open page the page
-- is their back. What the arcade says is a card instead (NewsCard.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChatLog = require(Shared:WaitForChild("ChatLog"))
local ChatNews = require(Shared:WaitForChild("ChatNews"))
local PlayerTag = require(Shared:WaitForChild("PlayerTag"))

local InlineTags = require(script.Parent.InlineTags)
local NewsCard = require(script.Parent.NewsCard)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local ChatLine = {}

-- `float` puts the dark back behind the words or takes it away
export type Line = { root: Frame, words: TextLabel, name: TextButton?, paint: (ChatLog.Entry) -> (), dress: (float: boolean) -> () }
export type Look = { small: boolean, scale: number, width: number }

local PAD = 9 -- left and right of the words
local BACK = Color3.fromRGB(18, 18, 21) -- the same as the top bar's buttons

local function sizeOf(look: Look): number
	return math.floor((if look.small then 18 else 19) * look.scale + 0.5)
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

	local indent, lead, current = "", "", entry
	local function paint(new: ChatLog.Entry)
		current = new
		-- a line of our own may carry colors (Chat.note); a player's words never do
		local text = if new.kind == "system" then new.text else ChatLog.safe(new.text)
		if (new.count or 1) > 1 then
			text ..= ` <font color="#FFD92E">x{new.count}</font>`
		end
		words.Text = indent .. lead .. text
		words.TextColor3 = if new.failed then C.red elseif new.kind == "system" then C.soft
			elseif new.kind == "whisper" then C.pink:Lerp(C.text, 0.6) elseif new.sending then C.muted else C.text
	end

	local name: TextButton? = nil
	local first = size + 8 -- the height of the line with the name
	if info then
		lead = `{if entry.kind == "whisper" then '<font color="#FF9BE9">PRIVATE</font> ' else ""}<b>{PlayerTag.rich(info)}:</b> `
		local specs = PlayerTag.specs(info, true)
		local crown = if info.owner then InlineTags.Crown else 0
		local high = math.floor(size * 1.7)
		InlineTags.new(root, specs, UDim2.fromOffset(PAD, 1 + crown), size, Theme.Fonts.chat, 3, high, function(spaces)
			indent = spaces
			paint(current)
		end)
		if #specs > 0 then
			first = InlineTags.tall(size) + 4 + crown
			-- letters stand on the line's foot, so the small ones are about in the middle of the labels
			words.Position = UDim2.fromOffset(PAD, 2 + crown + math.floor(InlineTags.tall(size) / 2 - high * 0.82 + size * 0.33 + 3.5))
		end
		-- the line with the name opens their card
		name = Ui.make("TextButton", { Name = "PlayerName", Size = UDim2.new(1, 0, 0, first), BackgroundTransparency = 1, AutoButtonColor = false,
			Selectable = false, Text = "", ZIndex = 5, Parent = root })
	end
	paint(entry)
	return { root = root, words = words, name = name, paint = paint, dress = dress }
end

return ChatLine
