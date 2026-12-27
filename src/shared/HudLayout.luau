--!strict
-- Where everything on the play screen goes, on every screen size. Pure numbers, so the tests can
-- check nothing overlaps.
--
-- Units are design units: the HUD's root is scaled by `factor`, so a length here times `factor`
-- is real pixels. Top edges count down from the top of the screen, bottom edges up from the bottom.
--
--   top right      one column: the coin counter (the settings gear beside it), the bag under it, then claw
--                  tickets, capsules and fuses on plates of the same width, and the Cores carried. "+12" is left of the bag
--                  while parts fly in. Left of the column, under the gear: the one-use buys and running boosts
--   top left       the chat: its bar beside Roblox's own button, new messages down to the menu tray (on a phone
--                  beside the tray). Open, the tray slides down under it; on a phone it takes the tray's place (Chat.luau)
--   top centre     the toy's health bar, with the smash meter, toys waiting and trait; the big banner and pop-ups go under it
--   left           the menu tray (SHOP, UPGRADES, ODDS, BOOK, WORKERS, ITEMS, REWARDS, MY ARCADE), halfway down; under
--                  it, in Studio only, the test save label
--   bottom centre  the hotbar and bag as one group, then the tool's name, then the guide card
--   bottom right   the sprint bar; on touch screens a round button above Roblox's jump button. Over it the player list,
--                  which on a phone is one button beside the sprint bar until it is pressed
--
-- Roblox's own buttons are at the top left. On touch screens the bottom corners stay empty too:
-- Roblox puts its thumbstick and jump button there. Pop-ups move to the bottom while a window is open.

local HudLayout = {}

HudLayout.Touch = 44 -- real pixels: the smallest thing a thumb hits every time

-- that in layout units, for a button drawn smaller on a phone; 0 where nothing needs help
function HudLayout.reach(layout: any): number
	return if layout.compact then math.ceil(HudLayout.Touch / layout.factor) else 0
end

export type Kind = "desktop" | "tablet" | "phone"

export type Layout = {
	kind: Kind,
	compact: boolean,
	factor: number,
	screen: { w: number, h: number },
	corner: { top: number, right: number, width: number, height: number, gear: number, gap: number, bag: number },
	-- "+12" while parts fly in: level with the bag count and left of it, or under it on a phone
	gain: { top: number, right: number, width: number, height: number },
	-- under the bag count: a row each for the claw tickets, the capsules and the fuses, `gap` apart and as
	-- wide as the coins, then the Cores being carried (only while there are any)
	cores: { top: number, height: number },
	ticket: { top: number, width: number, height: number, gap: number },
	-- the one-use buys and running boosts: cards left of those rows, `per` in a column, then a second column
	boost: { top: number, right: number, width: number, height: number, gap: number, per: number },
	-- `bar` is the strip along the top, as tall as Roblox's; `news` is where messages show while playing, `open`
	-- is how far the open chat reaches under the bar. `tuck` is where the menu tray slides to and how small it gets,
	-- to stay in sight under the open chat; none on a phone, where the chat takes its place
	chat: { left: number, width: number, bar: number, open: number, news: { left: number, top: number, width: number, height: number },
		tuck: { top: number, scale: number }? },
	-- `top` is only where a phone's tray starts; taller screens centre it
	dock: { left: number, top: number, button: number, gap: number, pad: number, width: number, height: number },
	toy: { top: number, width: number, height: number, medal: number, meter: number, tag: number },
	bar: { bottom: number, maxWidth: number, slot: number, gap: number, height: number },
	test: { left: number, top: number, width: number, height: number },
	toolName: { bottom: number, height: number },
	-- the sprint button, from the bottom right corner: a bar with its name on a computer, `round` on touch screens
	sprint: { right: number, bottom: number, width: number, height: number, round: boolean },
	-- the player list, from the bottom right corner up; `row` is one player and `most` how many it holds.
	-- On a phone `chip` is the button that opens it, and `head` is 0: the button says how many are here
	players: { right: number, bottom: number, width: number, head: number, row: number, gap: number, pad: number, most: number,
		chip: { right: number, bottom: number, width: number, height: number }? },
	hint: { bottom: number, width: number, height: number, saving: number, strip: number, road: number, toggle: number },
	-- the small deal card. On the right, over the folded player list and the guide card, or on a phone in the guide card's place
	deal: { bottom: number, right: number?, width: number, height: number },
	pop: { width: number, height: number, medal: number, gap: number, max: number, bannerWidth: number, bannerHeight: number },
}

-- How far down, in design units, Roblox's own top-left buttons reach. They keep their real size, so a
-- screen scaled down needs more of its own units to get under them.
function HudLayout.underBar(factor: number): number
	return math.ceil(60 / factor)
end

-- How far down a phone moves a window (`height` design units tall, plus the cabinet round it) from the
-- middle, to show under Roblox's buttons without leaving the bottom of the screen.
function HudLayout.windowDip(layout: Layout, height: number): number
	if not layout.compact then
		return 0
	end
	local above = (layout.screen.h - height) / 2 - 8 -- 8 is the cabinet's reach past the window
	return math.floor(math.clamp(HudLayout.underBar(layout.factor) - above, 0, math.max(0, above)))
end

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
	local side = pick(190, 230, 150)
	local slot = pick(66, 72, 46)
	local bar = {
		bottom = pick(16, 20, 8),
		-- (a phone's reaches a little further than its sides, so ten slots are each a thumb wide)
		maxWidth = math.min(pick(940, 860, 600), w - (if compact then math.max(130, math.ceil(95 / factor)) else side) * 2),
		slot = slot,
		gap = pick(8, 10, 6),
		height = slot + 12,
	}
	local toolName = { bottom = bar.bottom + bar.height + pick(4, 6, 2), height = pick(24, 26, 18) }
	local corner = {
		top = pick(14, 18, 8),
		right = pick(16, 20, 10),
		width = pick(230, 240, 172),
		height = pick(60, 66, 44),
		gear = pick(54, 60, 40),
		gap = pick(12, 14, 10),
		bag = pick(62, 64, 42),
	}
	-- two columns of four (Windows.Buttons)
	local gap, pad = pick(10, 10, 6), pick(11, 11, 5)
	-- under Roblox's buttons, which keep their real size when the screen is scaled down
	local under = math.max(62, 58 / factor)
	-- a thumb needs 44 real pixels; on a phone the tray may reach down to just above the tool's name
	local room = h - under - toolName.bottom - toolName.height - 8 - gap * 3 - pad * 2
	local button = pick(74, 78, math.max(48, math.min(math.ceil(HudLayout.Touch / factor), math.floor(room / 4))))
	local dockHeight = button * 4 + gap * 3 + pad * 2
	local dock = {
		left = pick(14, 18, 12),
		top = if compact then under else math.floor((h - dockHeight) / 2),
		button = button,
		gap = gap,
		pad = pad,
		width = button * 2 + gap + pad * 2,
		height = dockHeight,
	}
	local toyWidth = math.min(pick(460, 470, 300), w - 320)
	local hintWidth = math.min(pick(470, 490, 370), w - 24)
	local hintHeight = pick(60, 66, 34)
	local hintBottom = toolName.bottom + toolName.height + 2
	-- the strip on top of the card: the four steps and what is next, and from the first claw win the road under them
	local hintStrip = pick(32, 34, 26)
	local hintSaving = pick(110, 114, 80) -- the road panel over the card
	local toggle = pick(58, 62, 40) -- the button beside the card
	-- the road is wider than the card, so every rarity's name fits, but stays clear of the menu tray
	local road = math.min(pick(600, 640, 520), math.max(hintWidth, w - 2 * (dock.left + dock.width + 6)))

	-- the strip is as tall as Roblox's own bar, which keeps its real size
	local strip = math.ceil(58 / factor)
	local chatWidth = math.min(pick(340, 340, 248), math.floor((w - toyWidth) / 2) - 12 - dock.left)
	-- a phone's guide card steps aside for the open chat (Hud.luau). Elsewhere it may lie over the road, which hides
	-- with a press, but not over the card and its strip
	local floor = if not compact and dock.left + chatWidth > (w - hintWidth) / 2 - 8 then hintBottom + hintHeight + pick(58, 62, 46) else toolName.bottom + toolName.height
	local open = math.min(pick(440, 460, 260), math.floor(h - floor - 8) - strip)
	local tuck: { top: number, scale: number }? = nil
	if not compact and strip + open + 16 > dock.top then
		local scale = pick(0.8, 0.86, 1)
		-- down to the edge, or only to the hotbar where that reaches over the tray
		local clear = (w - bar.maxWidth) / 2 >= dock.left + dock.width * scale + 4
		local low = h - (if clear then 16 else bar.bottom + bar.height + 8) - math.ceil(dockHeight * scale)
		open = math.min(open, low - strip - 12)
		tuck = { top = math.min(low, math.max(dock.top, strip + open + 12)), scale = scale }
	end
	local chat = {
		left = dock.left,
		width = chatWidth,
		bar = strip,
		open = open,
		news = if compact
			-- between the toy's labels and the road; a pop-up passes in front of it
			then { left = dock.left + dock.width + 8, top = h - hintBottom - hintHeight - hintSaving - 66, width = 236, height = 62 }
			else { left = dock.left, top = strip, width = chatWidth, height = dock.top - strip - 8 },
		tuck = tuck,
	}
	-- bottom right. On touch screens a round button for the thumb, centred above Roblox's jump button,
	-- which keeps its real size (on a phone it reaches 90 pixels up and its middle is 60 in; on a tablet
	-- 210 and 110)
	local across = pick(0, 72, 64) -- real pixels
	local sprint = if touch
		then {
			right = (pick(0, 110, 60) - across / 2) / factor,
			bottom = pick(216, 216, 98) / factor,
			width = math.ceil(across / factor),
			height = math.ceil(across / factor),
			round = true,
		}
		else { right = corner.right, bottom = bar.bottom, width = pick(170, 150, 118), height = pick(56, 62, 46), round = false }
	local players = {
		right = sprint.right,
		bottom = sprint.bottom + sprint.height + pick(10, 4, 6),
		width = pick(250, 250, 214),
		head = pick(32, 30, 0),
		row = pick(40, 35, 32),
		gap = pick(3, 2, 3),
		pad = 4,
		most = 6, -- as many as there are Arcades
		chip = if compact
			-- level with the sprint button's middle
			then { right = sprint.right + sprint.width + 6, bottom = sprint.bottom + math.floor(math.max(0, sprint.height - 46) / 2), width = 48, height = 46 }
			else nil,
	}
	-- a narrow window has the guide card reaching under the list
	local reach = math.max(road, hintWidth + 2 * (toggle + 8)) -- the road, or the card and its button
	if not compact and w - players.right - players.width < (w + reach) / 2 + 8 then
		players.bottom = math.max(players.bottom, hintBottom + hintHeight + hintSaving + 8)
	end
	-- under the bag meter
	local below = corner.top + corner.height + 8 + corner.bag + pick(8, 8, 6)
	-- (a phone's rows are short, so all three end above the road)
	local ticket = { top = below, width = corner.width, height = pick(40, 42, 24), gap = pick(5, 5, 2) }
	-- `top` is under three rows; with no fuses yet they sit a row higher
	local cores = { top = below + 3 * (ticket.height + ticket.gap), height = pick(26, 28, 20) }
	local boostHeight, boostGap = pick(42, 46, 38), pick(4, 4, 3)
	-- a tablet holds the player list far in, so its boost cards stand over it instead of beside it, where the
	-- pop-ups are: only as many in a column as end above a full list
	local listTop = h - players.bottom - players.pad * 2 - players.head - players.most * (players.row + players.gap)
	return {
		sprint = sprint,
		players = players,
		chat = chat,
		corner = corner,
		gain = if compact
			then { top = corner.top + corner.height + 8, right = corner.right + corner.width + 6, width = 80, height = corner.bag }
			else { top = corner.top + corner.height + 8, right = corner.right + corner.width + 26, width = 128, height = corner.bag },
		cores = cores,
		ticket = ticket,
		boost = {
			top = below,
			-- (on a computer clear of a full player list too)
			right = math.max(corner.right + corner.width + pick(26, 6, 6), if kind == "desktop" then players.right + players.width + 6 else 0),
			width = pick(150, 150, 90),
			height = boostHeight,
			gap = boostGap,
			per = pick(6, math.clamp(math.floor((listTop - below) / (boostHeight + boostGap)), 1, 6), 2),
		},
		dock = dock,
		test = { left = dock.left, top = dock.top + dock.height + pick(8, 8, 6), width = math.min(dock.width, (w - bar.maxWidth) / 2 - dock.left), height = pick(58, 62, 40) },
		kind = kind,
		compact = compact,
		factor = factor,
		screen = { w = w, h = h },
		-- height is the ticket itself and `medal` its seal, which is a little taller; `meter` is what
		-- the smash meter adds under it, and the `tag` row (toys waiting, trait) hangs under it all
		toy = {
			top = pick(14, 18, 8),
			width = toyWidth,
			height = pick(70, 76, 52),
			medal = pick(82, 90, 60),
			meter = pick(22, 24, 15),
			tag = pick(36, 40, 24),
		},
		bar = bar,
		toolName = toolName,
		hint = {
			bottom = hintBottom,
			width = hintWidth,
			height = hintHeight,
			saving = hintSaving,
			strip = hintStrip,
			-- the road is wider than the card, so every rarity's name fits; its button stands right of the card
			road = road,
			toggle = toggle,
		},
		deal = if compact
			then { bottom = toolName.bottom + 2, width = math.min(380, w - 24), height = 62 }
			else { bottom = math.max(players.bottom + players.pad * 2 + players.head + 8, hintBottom + hintHeight + 4), right = players.right, width = 296, height = 158 },
		-- under the toy's health bar: the big banner, then the notices. `medal` is the icon's seal, which
		-- is taller than its notice; `max` notices at once, or one while the banner is up
		pop = {
			width = pick(360, 380, 290),
			height = pick(46, 50, 36),
			medal = pick(60, 66, 46),
			gap = pick(16, 18, 12),
			max = 2,
			bannerWidth = pick(390, 390, 300),
			bannerHeight = pick(78, 84, 46),
		},
	}
end

return HudLayout
