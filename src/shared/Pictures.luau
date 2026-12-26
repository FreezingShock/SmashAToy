-- Every uploaded picture the game draws, in the order players need them. Pure: Preload.luau does the loading.
-- A new sheet or a new name in IconIds, ArtIds, CardIds, ParticleIds or StoreIds.sheets is picked up by
-- itself and loads last; name it in Groups to load it sooner. A new id FILE goes in `sources` below:
-- tests/preload.luau fails on any picture id in the code that is not listed here.
local Shared = script.Parent

local Pictures = {}

-- `window` is the Hud.open name a group belongs to: opening it brings the group to the front.
-- `art` names ArtIds, `icons` any icon on the sheet, `deals` any deal on the sheet.
Pictures.Groups = {
	{ id = "title", art = { "button", "logo", "crest_shop", "crest_upgrades", "crest_prizes", "crest_book", "crest_items",
		"crest_settings", "burst" }, icons = { "play", "info", "help", "trophy", "gear", "quests" } },
	{ id = "play", art = { "card", "wallet", "coinpile", "dock", "bar", "notch", "tag", "badge", "chevron", "notice", "seal", "stripes", "marquee",
		"marquee_a", "marquee_b", "badges", "badges_face" },
		icons = { "coin", "hammer", "gear", "check", "anvil", "bag_1" } },
	-- the frame every window shares
	{ id = "frame", art = { "cabinet", "tube", "tube_core", "cap", "bulbs", "carpet", "rays" }, shared = true },
	{ id = "upgrades", window = "upgrades", art = { "stage" }, icons = { "hammer", "up", "anvil" } },
	{ id = "items", window = "items", art = { "stage" }, icons = { "bag_1", "plus", "lock", "hammer" }, cards = true },
	-- the shop opens on QUICK BUYS, then DEALS, BUNDLES, PASSES and BOOSTS
	{ id = "shop", window = "shop", deals = { "confetti_pop", "mini_nuke", "first_smash", "hot_combo", "arcade_starter", "double_coins", "vip", "boost_double" } },
	{ id = "effects", particles = true },
	{ id = "machine", window = "machine", art = { "stage", "shelf" }, icons = { "claw_common", "lock" }, cards = true },
	{ id = "claw", icons = { "drift_none", "drift_up" } },
	{ id = "book", window = "book", art = { "burst" }, icons = { "badge" }, cards = true },
	{ id = "rewards", window = "rewards", art = { "burst", "stripes" }, icons = { "gift", "timer", "gem", "ticket", "deal", "friends", "plus", "check" } },
	{ id = "daily", window = "daily", art = { "burst" }, icons = { "coin", "ticket", "toys", "double", "potion_luck", "potion_power", "check" } },
	{ id = "changelog", window = "changelog", icons = { "update_1" } },
} :: { any }

local function load(name: string): any
	return (require :: any)(Shared:WaitForChild(name))
end

export type Picture = { image: string, groups: { [string]: boolean } }

-- where the ids are: each gives { key = id }, 0 or "" when not uploaded
local function sources(): { [string]: { [any]: any } }
	local particles = {}
	for name, entry in load("ParticleIds") do
		particles[name] = entry.id
	end
	return { art = load("ArtIds"), icons = load("IconIds"), cards = load("CardIds"), deals = load("StoreIds").sheets, particles = particles }
end

local function address(id: any): string?
	if type(id) == "number" then
		return if id ~= 0 then `rbxassetid://{id}` else nil
	end
	return if id ~= "" then id else nil
end

-- one entry for each picture, first needed first
function Pictures.list(): { Picture }
	local from = sources()
	local list: { Picture }, byImage: { [string]: Picture } = {}, {}
	local function add(id: any, group: string)
		local image = address(id)
		if not image then
			return
		end
		local entry = byImage[image]
		if not entry then
			entry = { image = image, groups = {} }
			byImage[image] = entry
			table.insert(list, entry)
		end
		entry.groups[group] = true
	end
	local sheetOf = { icons = load("IconSheet").Icons, deals = load("DealSheet") }
	for _, group in Pictures.Groups do
		for _, name in group.art or {} do
			add(from.art[name], group.id)
		end
		for kind, sheets in sheetOf do
			for _, name in group[kind] or {} do
				add(from[kind][sheets[name][1]], group.id)
			end
		end
		for _, kind in { "cards", "particles" } do
			if group[kind] then
				for _, id in from[kind] do
					add(id, group.id)
				end
			end
		end
	end
	for _, ids in from do
		for _, id in ids do
			local image = address(id)
			if image and not byImage[image] then
				add(id, "rest")
			end
		end
	end
	return list
end

-- the groups a window needs, by its Hud.open name
function Pictures.needed(window: string): { [string]: boolean }
	local needed = {}
	for _, group in Pictures.Groups do
		if group.shared or group.window == window then
			needed[group.id] = true
		end
	end
	return needed
end

return Pictures
