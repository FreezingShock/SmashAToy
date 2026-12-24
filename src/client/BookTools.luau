-- The BOOK's TOOLS page: every weapon by what it does, and what opens when one is pressed: the weapon turning
-- at any of its six tiers, how far its levels are, and its numbers there. Buying and levelling are in UPGRADES.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Codex = require(Shared:WaitForChild("Codex"))
local Economy = require(Shared:WaitForChild("Economy"))
local Prestige = require(Shared:WaitForChild("Prestige"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local Tools = require(Shared:WaitForChild("Tools"))

local Anim = require(script.Parent.Anim)
local BookDeck = require(script.Parent.BookDeck)
local BookModels = require(script.Parent.BookModels)
local BookPage = require(script.Parent.BookPage)
local BookParts = require(script.Parent.BookParts)
local BookView = require(script.Parent.BookView)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local C = Theme.Colors

local BookTools = {}

local KINDS = {
	{ "smashers", "Smashers", "orange", "hammer", { "fists", "hammer", "nunchucks", "bat" } },
	{ "cutters", "Cutters", "cyan", "saw", { "drill", "saw", "disc", "chompers" } },
	{ "shooters", "Shooters", "lime", "blaster", { "blaster", "zapper", "rocket" } },
	{ "boomers", "Boomers", "red", "dynamite", { "dynamite", "anvil", "blackhole", "nuke" } },
}

local MAX = #Economy.Weapon.cost

local function rgb(color: { number }): Color3
	return Color3.fromRGB(color[1], color[2], color[3])
end

local function round(value: number): string
	return tostring(math.round(value * 100) / 100)
end

-- `upgrades` opens that window on a weapon
function BookTools.new(parent: Instance, compact: boolean, position: UDim2, size: Vector2, claims: BookDeck.Claims, upgrades: (id: string) -> ()): BookDeck.Page
	local sections: { BookPage.Section } = {}
	local listed: { [string]: boolean } = {}
	for i, kind in KINDS do
		local items = {}
		for j, id in kind[5] :: { string } do
			items[j], listed[id] = { id = id, name = (Tools.get(id) :: any).name }, true
		end
		sections[i] = { id = kind[1] :: any, title = kind[2] :: any, color = Theme.Faces[kind[3] :: any][1], icon = kind[4] :: any, items = items }
	end
	for _, tool in Tools.List do -- one that nobody sorted yet still shows
		if not listed[tool.id] then
			table.insert(sections[1].items, { id = tool.id, name = tool.name })
		end
	end
	local M = if compact
		then { tier = 66, picture = 42, bar = 12, space = 4, lip = 17, label = 12 }
		else { tier = 106, picture = 64, bar = 18, space = 6, lip = 26, label = 16 }
	local picked: number? = nil -- the tier on the stage, when one was pressed

	local function damage(state: any, tool: any, level: number): number
		return Rules.toolDamage(Economy, tool, level) * (1 + Prestige.perk(state, "damage"))
	end

	-- the six looks side by side, over a block for each level
	local function drawTiers(holder: Frame, width: number, tool: any, level: number, owned: boolean, on: number, color: Color3, again: () -> ())
		local tier = Tiers.of(level, MAX)
		local y = BookView.heading(holder, compact, 0, width, "SIX TIERS", color, if owned then `LEVEL {level}/{MAX}` else "NOT YOURS YET")
		local each = math.floor((width - M.space * 5) / 6)
		local block = if compact then 2 else 3
		for i, look in Tiers.List do
			local this = i - 1
			local reached = owned and this <= tier
			local glow = rgb(look.glow)
			local x = this * (each + M.space)
			local button, body = Anim.tile({ Name = "Tier_" .. look.name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(each, M.tier), Parent = holder }, { hover = 1.05, press = 0.94 })
			body.BackgroundTransparency = 1
			local border, face = BookPage.shades(glow, reached)
			local panel = BookParts.panel({ Size = UDim2.fromScale(1, 1), Parent = body }, if this == on then C.text else border, face, M.lip, block)
			if this == on then
				Theme.glow(panel.root, glow, 14, 0.35)
			end
			local wide = math.min(M.picture, each - block * 4)
			local picture = BookModels.picture(body, BookModels.tool(tool.id, this), -1, wide)
			picture.ImageColor3 = if reached then Color3.new(1, 1, 1) else BookPage.shadow(glow)
			picture.Position, picture.ZIndex = UDim2.new(0.5, -wide / 2, 0, block * 2 + (M.picture - wide) / 2 + (if compact then 0 else 4)), 3
			local name = Ui.text({ Name = "TierName", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -block * 2), Size = UDim2.new(1, -8, 0, M.lip), FontFace = Theme.Fonts.button, TextSize = M.label,
				TextWrapped = false, TextScaled = true, TextColor3 = if reached then glow:Lerp(C.text, 0.35) else glow:Lerp(C.text, 0.4), Text = look.name, ZIndex = 4, Parent = body })
			Ui.make("UITextSizeConstraint", { MaxTextSize = M.label, MinTextSize = 8, Parent = name })
			Theme.outline(name, nil, 0.1)
			button.Activated:Connect(function()
				Ui.onPress()
				picked = this
				again()
			end)
		end
		y += M.tier + M.space
		local bar = Ui.box({ Name = "Levels", Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(width, M.bar), BackgroundColor3 = C.ink, Parent = holder })
		local step = (width - 3) / MAX
		for i = 1, MAX do
			local from = math.floor(3 + (i - 1) * step)
			local lit = owned and i <= level
			local hue = rgb(Tiers.get(Tiers.of(i, MAX)).glow)
			Ui.box({ Name = "Level", Position = UDim2.fromOffset(from, 3), Size = UDim2.fromOffset(math.floor(3 + i * step) - from - 3, M.bar - 6),
				BackgroundColor3 = if lit then hue else hue:Lerp(C.ink, 0.78), ZIndex = 2, Parent = bar })
		end
	end
	local tall = (if compact then 18 else 26) + M.tier + M.space + M.bar

	return BookDeck.new(parent, compact, position, size, "ToolPage", {
		kind = "tools",
		noun = "TOOLS",
		sections = sections,
		columns = { 4, 4 },
		lines = 1,
		art = function(holder, item, wide)
			return Icons.new(item.id, wide, holder) -- the drawn icons read better than the blocks at this size
		end,
		status = function(state, item)
			local tool = Tools.get(item.id) :: any
			local found = Codex.has(state, "tools", item.id)
			local level = Rules.toolLevel(state, item.id)
			return { found = found, corner = if found then `LV {level}` else nil, lines = { if found
				then { icon = "power", text = Ui.number(damage(state, tool, level)), color = C.cream }
				else { icon = "coin", text = Ui.number(tool.cost), color = if state.coins >= tool.cost then C.green else C.gold } } }
		end,
		tip = function(state, item, section)
			local tool = Tools.get(item.id) :: any
			local found, level = Codex.has(state, "tools", item.id), Rules.toolLevel(state, item.id)
			return { title = tool.name, kicker = if found then `Level {level} of {MAX}` else "Not yours yet", icon = item.id, color = section.color, text = tool.about,
				rows = { { icon = "power", name = "Damage", value = Ui.number(damage(state, tool, level)) },
					if tool.cooldown > 0 then { icon = "timer", name = "Recharge", value = `{tool.cooldown}s` } else { icon = "speed", name = "Hits a second", value = round(1 / math.max(tool.interval, 0.1)) } } }
		end,
		-- one set, so its reward waits in the first section
		waiting = function(state, section)
			return if section == sections[1] then claims.waiting(state) else nil
		end,
		claim = claims.claim,
		opened = function()
			picked = nil
		end,
		view = function(state, item, section, again)
			local tool = Tools.get(item.id) :: any
			local found = Codex.has(state, "tools", item.id)
			local level = Rules.toolLevel(state, item.id)
			local own = Tiers.of(level, MAX)
			local tier = picked or own
			local at = if tier == own then level else Tiers.start(tier, MAX) -- another tier shows what it starts with
			local double, left = Rules.toolPerk(Economy, tool, at)
			local look = Tiers.get(tier)
			local color = rgb(look.glow)
			return {
				key = `tools:{item.id}:{tier}`,
				stage = { template = BookModels.tool(item.id, tier), front = -1, found = found or picked ~= nil, color = color, dark = BookPage.shadow(section.color) },
				title = tool.name, color = section.color, found = found,
				tags = { { tag = "plain", text = look.name, color = color }, { tag = "plain", text = `Level {at}`, color = section.color, icon = "level" } },
				line = tool.about,
				stats = {
					{ label = "Damage", value = Ui.number(damage(state, tool, at)), icon = "power", hue = "red" },
					{ label = "Speed", value = `{round(1 / math.max(tool.interval, 0.1))} a second`, icon = "speed", hue = "cyan" },
					if tool.cooldown > 0 then { label = "Recharge", value = `{round(tool.cooldown * left)}s`, icon = "timer", hue = "violet" }
						else { label = "Double hit", value = `{math.round(double * 100)}%`, icon = "double", hue = "violet" },
					{ label = "Parts a hit", value = Ui.number(tool.pieces), icon = "scrap", hue = "orange" },
					{ label = "Works from", value = `{tool.reach} studs`, icon = "expand", hue = "lime" },
					{ label = "Price", value = if tool.cost == 0 then "Free" else Ui.number(tool.cost), icon = "coin", hue = "yellow" },
				},
				button = { text = if found then "LEVEL IT UP" else "GET IT", face = "orange", icon = "up", press = function()
					upgrades(item.id)
				end },
				extra = { mark = `{item.id}:{level}:{found}:{tier}`, height = tall, draw = function(holder, width)
					drawTiers(holder, width, tool, level, found, tier, section.color, again)
				end },
			}
		end,
	})
end

return BookTools
