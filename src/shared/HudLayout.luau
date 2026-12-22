--!strict
-- Where everything on the play screen goes, on every screen size. Pure numbers, so the tests can
-- check nothing overlaps.
--
-- Units are design units: the HUD's root is scaled by `factor`, so a length here times `factor`
-- is real pixels. Top edges count down from the top of the screen, bottom edges up from the bottom.
--
--   top right      the coin counter with the settings gear beside it, boost timers under it
--   top centre     the toy's health bar, with the trait tag and smash meter; pop-ups go under it
--   left           the menu tray (SHOP, PRIZES, BOOK, ITEMS, MY ROOM), halfway down
--   bottom centre  the hotbar, then the tool's name, then the next step
--   top right      the coins, the gear beside them and the bag meter under them
--
-- Roblox's own buttons are at the top left. On touch screens the bottom corners stay empty too:
-- Roblox puts its thumbstick and jump button there. Pop-ups move to the bottom while a window is open.

local HudLayout = {}

export type Kind = "desktop" | "tablet" | "phone"

export type Layout = {
	kind: Kind,
	compact: boolean,
	factor: number,
	screen: { w: number, h: number },
	corner: { top: number, right: number, width: number, height: number, gear: number, gap: number,
		bag: { top: number, width: number, height: number } },
	-- `top` is only where a phone's tray starts; taller screens centre it
	dock: { left: number, top: number, button: number, gap: number, pad: number, room: number, width: number, height: number },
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
	local corner = {
		top = pick(14, 18, 8),
		right = pick(16, 20, 10),
		width = pick(230, 240, 140),
		height = pick(64, 68, 44),
		gear = pick(54, 60, 40),
		gap = pick(12, 14, 10),
		bag = { top = 0, width = 0, height = pick(72, 76, 48) },
	}
	-- the bag meter sits under the coins, as wide as they are
	corner.bag.top, corner.bag.width = corner.top + corner.height + 8, corner.width
	local button, gap, pad, room = pick(84, 88, 52), pick(12, 12, 8), pick(12, 12, 7), pick(56, 60, 36)
	local dockHeight = button * 2 + gap * 2 + room + pad * 2
	local dock = {
		left = pick(14, 18, 12),
		-- under Roblox's buttons, which keep their real size when the screen is scaled down
		top = if compact then math.max(62, 58 / factor) else math.floor((h - dockHeight) / 2),
		button = button,
		gap = gap,
		pad = pad,
		room = room,
		width = button * 2 + gap + pad * 2,
		height = dockHeight,
	}
	return {
		corner = corner,
		dock = dock,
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
			height = pick(44, 46, 30),
		},
	}
end

return HudLayout
