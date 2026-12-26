-- What the sign over a sell stand says to this player: SELL INSTANTLY! while walking up sells, with the free ones
-- left, or plain SELL. The sign is the stand's own prompt card, folded shut (Prompts, `PromptSign`).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InstantSell = require(Shared:WaitForChild("InstantSell"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Controls = require(script.Parent.Controls)
local Icons = require(script.Parent.Icons)

local SellSign = {}

local view: InstantSell.View? = nil

local function write(prompt: Instance)
	if not view or not prompt:IsA("ProximityPrompt") or prompt:GetAttribute("PromptStyle") ~= "sell" then
		return
	end
	local press = if Controls.device() == "touch" then "TAP TO SELL!" else "PRESS TO SELL!"
	local words, count, stays = InstantSell.sign(view, press)
	prompt:SetAttribute("PromptSign", words)
	prompt:SetAttribute("PromptSignTag", count)
	prompt:SetAttribute("PromptSignStays", stays)
	prompt:SetAttribute("PromptFace", if view.on then "lime" else nil)
	prompt:SetAttribute("PromptIcon", if view.on and Icons.ready("sell_instantly") then "sell_instantly" else nil)
end

function SellSign.setState(state: any)
	view = state.instant
	for _, prompt in CollectionService:GetTagged(PromptStyles.Tag) do
		write(prompt)
	end
end

CollectionService:GetInstanceAddedSignal(PromptStyles.Tag):Connect(write)

return SellSign
