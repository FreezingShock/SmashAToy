-- The First Smash Kit, shown once on a small card after a player's first sale. It waits until the sale's
-- show is over and nothing else is on screen, has no timer, and never opens Roblox's window by itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Store = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Store"))

local Anim = require(script.Parent.Anim)
local BookParts = require(script.Parent.BookParts)
local DealCard = require(script.Parent.DealCard)
local Shine = require(script.Parent.Shine)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local FirstDeal = {}

FirstDeal.Id = "first_smash"
local WIDTH, HEAD, PAD = 226, 40, 6
local GROW, SHRINK = 1.08, 0.8 -- the card is drawn between a computer's and a phone's size

-- `left` is where the menu tray ends and `middle` the height the card is centred on, in layout units
function FirstDeal.new(parent: Instance, compact: boolean, left: number, middle: number, state: any, now: number, actions: {
	buy: (string) -> (),
	more: () -> (),
	close: () -> (),
}): Frame
	local item = Store.get(FirstDeal.Id) :: any
	local view: DealCard.View = { compact = true, store = state.store, tools = state.tools, now = now, closed = false,
		open = actions.more, buy = actions.buy, inCart = function()
			return false
		end, carts = {} }
	local tall = DealCard.wideHeight(true, DealCard.rows(item, view))
	local height = HEAD + tall + PAD
	local root = Ui.clear({ Name = "FirstDeal", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(left, middle),
		Size = UDim2.fromOffset(WIDTH + PAD * 2, height), ZIndex = 6, Parent = parent })
	Ui.make("UIScale", { Scale = if compact then SHRINK else GROW, Parent = root })
	BookParts.panel({ Name = "Panel", Size = UDim2.fromScale(1, 1), Parent = root }, C.pink, C.card, 4, 2)
	Ui.text({ Name = "Title", Position = UDim2.fromOffset(PAD + 6, 5), Size = UDim2.fromOffset(WIDTH - 40, 17), TextSize = 15, TextColor3 = C.cream,
		FontFace = Theme.Fonts.button, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = "NICE FIRST SALE!", ZIndex = 3, Parent = root })
	Ui.text({ Name = "Sub", Position = UDim2.fromOffset(PAD + 6, 21), Size = UDim2.fromOffset(WIDTH - 40, 14), TextSize = 10.5, TextColor3 = C.soft,
		FontFace = Theme.Fonts.body, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Text = "Want a head start? It stays in the SHOP too.", ZIndex = 3, Parent = root })
	local close = Ui.button({ parent = root, face = "red", text = "X", glow = false, size = UDim2.fromOffset(28, 26), anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -PAD, 0, 7), textSize = 15 }, actions.close)
	close.root.Name, close.root.ZIndex = "CloseDeal", 5
	Ui.reach(close.root, close.body, 44, 44)
	local holder = Ui.clear({ Name = "Deal", Position = UDim2.fromOffset(PAD, HEAD), Size = UDim2.fromOffset(WIDTH, tall), ZIndex = 2, Parent = root })
	DealCard.wide(item, view, 0, WIDTH, tall, holder, Shine.group(root), 0)
	Anim.slide(root, Vector2.new(-60, 0))
	return root
end

return FirstDeal
