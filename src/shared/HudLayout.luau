--!strict
-- Where the toy health bar, the tool hotbar and the bag go on every screen. Pure numbers, so the
-- tests can check nothing overlaps.
--
-- Units are design units: the HUD's root is scaled by `factor`, so a length here times `factor`
-- is real pixels. Top edges count down from the top of the screen, bottom edges up from the bottom.
--
--   top centre     the toy's health bar, with the trait tag and smash meter; pop-ups go under it
--   bottom centre  the hotbar and bag as one group, then the tool's name, then the hint
--   left           coins and side buttons (Hud.luau)
--   right          the settings gear only
--
-- On touch screens the bottom corners stay empty: Roblox puts its thumbstick and jump button there.

local HudLayout = {}

export type Kind = "desktop" | "tablet" | "phone"

export type Layout = {
	kind: Kind,
	compact: boolean,
	factor: number,
	screen: { w: number, h: number },
	toy: { top: number, width: number, height: number, meter: number, tag: number },
	bar: { bottom: number, maxWidth: number, slot: number, gap: number, height: number },
	toolName: { bottom: number, height: number },
	hint: { bottom: number, width: number, height: number },
}

-- `width` and `height` are the camera's ViewportSize; `touch` is UserInputService.TouchEnabled
function HudLayout.get(width: number, height: number, touch: boolean): Layout
	local compact = height < 500
	local factor = if compact then math.min(width / 844, height / 390) else math.min(width / 1280, height / 720)
	factor = math.clamp(factor, 0.5, 1.6)
	local w, h = width / factor, height / factor
	local kind: Kind = if compact then "phone" elseif touch then "tablet" else "desktop"

	local function pick<T>(desktop: T, tablet: T, phone: T): T
		return if kind == "desktop" then desktop elseif kind == "tablet" then tablet else phone
	end

	-- kept clear at each side of the bottom group
	local side = pick(190, 230, 180)
	local slot = pick(66, 72, 46)
	local bar = {
		bottom = pick(16, 20, 8),
		maxWidth = math.min(pick(940, 860, 490), w - side * 2),
		slot = slot,
		gap = pick(8, 10, 6),
		height = slot + 12,
	}
	local toolName = { bottom = bar.bottom + bar.height + pick(4, 6, 2), height = pick(24, 26, 18) }
	return {
		kind = kind,
		compact = compact,
		factor = factor,
		screen = { w = w, h = h },
		-- height is the card itself; `meter` is added while the smash meter shows, and `tag`
		-- hangs under the card for a toy with a trait or size
		toy = {
			top = pick(14, 18, 8),
			width = math.min(pick(540, 580, 350), w - 320),
			height = pick(96, 104, 66),
			meter = pick(30, 32, 20),
			tag = pick(40, 42, 26),
		},
		bar = bar,
		toolName = toolName,
		hint = {
			bottom = toolName.bottom + toolName.height + 2,
			width = math.min(pick(640, 640, 440), w - 24),
			height = pick(28, 30, 20),
		},
	}
end

return HudLayout
