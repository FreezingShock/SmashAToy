-- The sign over a sell stand while walking up sells for this player: SELL INSTANTLY! in green, with the free ones left.
-- It is the stand's own prompt card, folded shut (Prompts, `PromptSign`). Without free ones or the pass nothing is set,
-- and the stand has the gold card and small beacon of its style.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InstantSell = require(Shared:WaitForChild("InstantSell"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))

local NOTICE, LIFT = 48, 4 -- the sign is seen from across the room, and hangs clear of the counter

local SellSign = {}

local view: InstantSell.View? = nil

local function write(prompt: Instance)
	if not view or not prompt:IsA("ProximityPrompt") or prompt:GetAttribute("PromptStyle") ~= "sell" then
		return
	end
	local on = view.on
	local words, count = InstantSell.sign(view)
	prompt:SetAttribute("PromptSign", words)
	prompt:SetAttribute("PromptSignTag", count)
	prompt:SetAttribute("PromptSignStays", if on then true else nil)
	prompt:SetAttribute("PromptFace", if on then "lime" else nil)
	prompt:SetAttribute("PromptIcon", if on then "sell_instantly" else nil)
	prompt:SetAttribute("PromptNotice", if on then NOTICE else nil)
	prompt:SetAttribute("PromptBeaconLift", if on then LIFT else nil)
end

function SellSign.setState(state: any)
	view = state.instant
	for _, prompt in CollectionService:GetTagged(PromptStyles.Tag) do
		write(prompt)
	end
end

CollectionService:GetInstanceAddedSignal(PromptStyles.Tag):Connect(write)

return SellSign
