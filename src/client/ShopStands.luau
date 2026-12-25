-- The walk-in shops as this player sees them. The server builds every stand once for everyone, so
-- what differs per player is written here: the words and prices on each stand's prompt card, and its
-- price board (OWNED, a level, or the price in gold while it can be bought and pale while it can't).
-- The sums are shared/ShopBuy's, the same the server does.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Bags = require(Shared:WaitForChild("Bags"))
local ShopBuy = require(Shared:WaitForChild("ShopBuy"))
local Store = require(Shared:WaitForChild("Store"))
local Icons = require(script.Parent.Icons)
local Prices = require(script.Parent.Prices)
local Ui = require(script.Parent.Ui)

local CAN = Color3.fromRGB(150, 255, 110) -- a price the coins cover
local CANT = Color3.fromRGB(255, 232, 90)
local OWNED = Color3.fromRGB(95, 240, 210)

local ShopStands = {}

-- a price for a button's small plate: millions and hundreds of thousands are cut short, rounded up so
-- the plate never says less than it costs (the big price above has every figure)
local function short(price: number): string
	for _, step in { { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local size = step[1] :: number
		if price >= size and price >= 1e5 then
			local tenths = math.ceil(price / size * 10)
			local text = if tenths >= 1000 or tenths % 10 == 0 then tostring(math.ceil(tenths / 10)) else `{tenths // 10}.{tenths % 10}`
			return text .. (step[2] :: string)
		end
	end
	return Ui.number(price)
end

-- set by the screen side: shows an item's page in the Robux SHOP
ShopStands.openShop = nil :: ((string) -> ())?
local opens: { [ProximityPrompt]: string } = {} -- a pass bag's button, and the item it shows

local prompts: { [ProximityPrompt]: boolean } = {}
local state: any = nil

-- what the card's lead prompt says above its buttons
local function head(prompt: ProximityPrompt, view: ShopBuy.View)
	prompt:SetAttribute("ShopBig", view.price)
	local status, note = view.status, view.note
	-- a pass says what it costs, from where the SHOP reads it; the words under it say which pass
	local item = view.pass and Store.get(view.pass)
	local robux = item ~= nil and Prices.sold(item) ~= false
	if robux then
		status, note = Store.Robux .. Ui.number(Prices.of(item)), view.status :: string
	end
	prompt:SetAttribute("ShopStatus", status)
	prompt:SetAttribute("ShopRobux", robux)
	if view.price and view.price > state.coins then
		note = `NEED {Ui.number(math.ceil(view.price - state.coins))} MORE`
	end
	prompt:SetAttribute("ShopNote", note)
	prompt:SetAttribute("ShopAfford", view.price == nil or view.price <= state.coins)
end

local function press(prompt: ProximityPrompt, one: ShopBuy.Press, withPrice: boolean)
	prompt.ActionText = one.text
	local price = one.price
	local can = one.act ~= nil and (price == nil or price <= state.coins)
	prompt:SetAttribute("PromptFace", if not can then "grey" elseif one.act == "max" then "yellow" elseif one.act == "wear" then "cyan" elseif one.act == "shop" then "pink" else "lime")
	opens[prompt] = if one.act == "shop" then one.item else nil
	if withPrice then
		prompt:SetAttribute("PromptPrice", if price then short(price) else nil)
		prompt:SetAttribute("PromptAfford", price == nil or price <= state.coins)
	end
end

-- the price board on the stand's front
local function board(stand: Instance?, view: ShopBuy.View)
	local tag = stand and stand:FindFirstChild("PriceTag")
	if not tag then
		return
	end
	local text = view.board or view.status
	local color = OWNED
	local priced = view.price ~= nil and not view.board
	if priced and view.price then
		text = Ui.number(view.price)
		color = if view.price <= state.coins then CAN else CANT
	end
	for _, gui in tag:GetChildren() do
		for _, label in gui:GetDescendants() do
			if label:IsA("TextLabel") and (label.Name == "Title" or label.Name == "Shade") then
				label.Text = text or ""
				label.TextScaled = true
				if label.Name == "Title" then
					label.TextColor3 = color
				end
			elseif label:IsA("ImageLabel") then
				label.Visible = priced
			end
		end
	end
end

local function write(prompt: ProximityPrompt)
	local point = prompt.Parent
	if not state or not point then
		return
	end
	local kind, id = point:GetAttribute("ShopKind"), point:GetAttribute("ShopItem")
	if prompt.Name == "ShopMaxAll" then
		local view = ShopBuy.station(state, kind)
		head(prompt, view)
		press(prompt, view.buy :: ShopBuy.Press, false)
		return
	end
	local view = ShopBuy.item(state, kind, id)
	if not view then
		return
	end
	if prompt.Name == "ShopBuy" then
		head(prompt, view)
		press(prompt, view.buy :: ShopBuy.Press, false)
		board(point.Parent, view)
	else
		-- nothing more to offer than the first button: the row and its key go
		local most = view.max
		prompt:SetAttribute("PromptGone", most == nil)
		prompt.Enabled = most ~= nil
		if most then
			press(prompt, most, true)
		end
	end
end

-- the picture on the card: the item's own icon
local function picture(prompt: ProximityPrompt)
	local point = prompt.Parent
	local id = point and point:GetAttribute("ShopItem")
	if not id then
		return
	end
	-- a weapon and a bag may share an id (blackhole)
	for _, bag in if (point :: Instance):GetAttribute("ShopKind") == "bag" then Bags.All else {} do
		if bag.id == id then
			prompt:SetAttribute("PromptIcon", Icons.bag(bag.index))
			return
		end
	end
	local own = prompt:GetAttribute("PromptIcon")
	if own and not Icons.ready(own) then
		prompt:SetAttribute("PromptIcon", "power")
	end
end

local function track(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and prompt:GetAttribute("PromptShop") then
		picture(prompt)
		prompts[prompt] = true
		prompt.Triggered:Connect(function()
			local item = opens[prompt]
			if item and ShopStands.openShop then
				ShopStands.openShop(item)
			end
		end)
		write(prompt)
	end
end

function ShopStands.setState(s: any)
	state = s
	for prompt in prompts do
		if prompt.Parent then
			write(prompt)
		else
			prompts[prompt] = nil
		end
	end
end

-- the planned price shows until Roblox has said what this player pays
Prices.load("shopStands", function()
	ShopStands.setState(state)
end)
for _, prompt in CollectionService:GetTagged(PromptStyles.Tag) do
	track(prompt)
end
CollectionService:GetInstanceAddedSignal(PromptStyles.Tag):Connect(track)

return ShopStands
