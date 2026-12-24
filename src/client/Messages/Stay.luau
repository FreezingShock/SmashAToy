-- The leaving offer. A game cannot see someone leaving, only Roblox's menu opening and shutting, so that
-- is when the server is asked (server/Features/Stay) and StayWindow plays.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarity = require(Shared:WaitForChild("Rarity"))

local Client = script.Parent.Parent
local Hud = require(Client.Hud)
local Icons = require(Client.Icons)
local Panorama = require(Client.Panorama)
local PurchaseReveal = require(Client.PurchaseReveal)
local StayWindow = require(Client.StayWindow)
local Tag = require(Client.Tag)
local Teleport = require(Client.Teleport)
local Theme = require(Client.Theme)
local ToyPreview = require(Client.ToyPreview)

local toServer = ReplicatedStorage:WaitForChild("ToServer") :: RemoteEvent

-- never over a game, a conversation, the title screen, a trip or another window
local function clear(): boolean
	return Hud.free() and not Hud.isPanelOpen() and not Panorama.active() and not Teleport.active()
end

-- the free toy as the server rolled it (ClawGame.free): `toy` is its id, `name` carries its trait and size
type Won = { toy: string, name: string, rarity: string, trait: string?, size: string? }

-- the shared full-screen reveal: a wrapped box drops in, then the toy and what it rolled
local function reveal(won: Won)
	PurchaseReveal.put(function(_compact: boolean)
		local info = Rarity.Info[won.rarity]
		local prizes = {}
		local function card(id: string, name: string, spec: any)
			if spec then
				table.insert(prizes, { id = id, icon = spec.icon, name = name, value = spec.text, color = spec.color })
			end
		end
		card("rarity", "Rarity", Tag.rarity(won.rarity))
		card("size", "Size", Tag.size(won.size))
		card("trait", "Trait", Tag.trait(won.trait))
		return {
			name = won.name,
			hidden = "A free toy!",
			color = Color3.fromRGB(info.trim[1], info.trim[2], info.trim[3]),
			strength = math.min(1, table.find(Rarity.All, won.rarity) :: number / #Rarity.Order),
			auto = 1.1,
			quick = false,
			prizes = prizes,
			note = "It is waiting for your pad",
			tag = { tag = "new", text = "Yours", icon = "check", color = Theme.Colors.gold },
			thing = function(holder: Frame, side: number)
				local box = Icons.new("gift", math.floor(side * 0.72), holder)
				box.AnchorPoint, box.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52)
				local toy = ToyPreview.new(won.toy, holder, won.trait)
				toy.Name, toy.AnchorPoint = "Won", Vector2.new(0.5, 0.5)
				toy.Position, toy.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(side, side)
				toy.Visible = false
				return { opened = function()
					box.Visible, toy.Visible = false, true
				end }
			end,
		}
	end)
end

GuiService.MenuOpened:Connect(function()
	if clear() then
		toServer:FireServer("stayAsk")
	end
end)

GuiService.MenuClosed:Connect(StayWindow.back)

return {
	stayOffer = function(offer)
		-- an open one is replaced: what it offered is gone
		if clear() or StayWindow.isOpen() then
			StayWindow.set(offer)
			Hud.open("leaving")
		end
	end,
	stayGiven = function(data)
		if data.kind == "smash" then
			Hud.closePanel() -- the toy bursting on the pad is the show
			Hud.toast("Smashed! Your parts are waiting on the pad.", "good", { kind = "stay" })
		else
			Hud.closePanel()
			reveal(data.toy)
		end
	end,
} :: { [string]: (any) -> () }
