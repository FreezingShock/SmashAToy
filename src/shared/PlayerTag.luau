--!strict
-- Who a player is, the same everywhere they are named: the leaderboard, the plate over their head, their
-- card and the chat. It only reads attributes that the server sets (server/Features/People.luau), so
-- nothing here can be faked by a client:
--   Rebirth    how often they have started over
--   Room       the number of their own Arcade
--   At         the Arcade they are standing in, 0 in the hall
--   GameOwner  true for whoever owns the game
--   Premium    true with Roblox Premium, or Roblox Plus, which replaced it
local ArcadeColors = require(script.Parent.ArcadeColors)

local PlayerTag = {}

export type Info = {
	userId: number,
	name: string, -- the display name
	user: string, -- the @name
	rebirth: number,
	owner: boolean,
	premium: boolean,
	room: number?,
	at: number?, -- nil until the server has seen them stand somewhere
	color: Color3, -- their Arcade's
}
-- what client/Tag.luau draws
export type Spec = { tag: string, text: string, value: string?, theme: string? }

PlayerTag.Attributes = { "Rebirth", "Room", "At", "GameOwner", "Premium" }

local NOBODY = Color3.fromRGB(143, 107, 255) -- before they have an Arcade

function PlayerTag.of(player: Player): Info
	local room = player:GetAttribute("Room")
	return {
		userId = player.UserId,
		name = if player.DisplayName ~= "" then player.DisplayName else player.Name,
		user = player.Name,
		rebirth = player:GetAttribute("Rebirth") or 0,
		owner = player:GetAttribute("GameOwner") == true,
		premium = player:GetAttribute("Premium") == true,
		room = room,
		at = player:GetAttribute("At"),
		color = if room then ArcadeColors.of(room) else NOBODY,
	}
end

-- calls `fn` whenever something above changes; returns what stops it
function PlayerTag.changed(player: Player, fn: () -> ()): () -> ()
	local connections = {}
	for _, name in PlayerTag.Attributes do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(fn))
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

-- "Sky Arcade", and its color; 0 is the hall
function PlayerTag.place(at: number): (string, Color3)
	if at == 0 then
		return "Arcade Hall", Color3.fromRGB(216, 208, 255)
	end
	local entry = ArcadeColors.List[(at - 1) % #ArcadeColors.List + 1]
	return entry.name .. " Arcade", entry.color
end

-- their labels in order, for Tag.new. `short` is for rows: the gem alone, and the number beside its star
function PlayerTag.specs(info: Info, short: boolean?): { Spec }
	local specs: { Spec } = {}
	if info.owner then
		table.insert(specs, { tag = "owner", text = "Owner", theme = "owner" })
	end
	if info.premium then
		table.insert(specs, { tag = "premium", text = if short then "" else "Premium", theme = "premium" })
	end
	if info.rebirth > 0 then
		table.insert(specs, if short then { tag = "rebirth", text = tostring(info.rebirth), theme = "rebirth" }
			else { tag = "rebirth", text = "Rebirth", value = tostring(info.rebirth), theme = "rebirth" })
	end
	return specs
end

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }

-- the name in their Arcade's color, for a RichText label. Lightened, so all six read on a dark back
function PlayerTag.rich(info: Info): string
	local color = info.color:Lerp(Color3.new(1, 1, 1), 0.3)
	return `<font color="#{color:ToHex()}">{(string.gsub(info.name, `[&<>"']`, ESCAPES))}</font>`
end

return PlayerTag
