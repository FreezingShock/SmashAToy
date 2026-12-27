-- lune run tests/preload        (from the game folder)
-- Every picture the game draws is known to the preloader, loads in a sensible order, jumps the queue
-- when its window opens, and has something in its place until it is there.
local process = require("@lune/process")
local fs = require("@lune/fs")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local server, client, shared = Mock.loadProject(root)
local function load(name: string)
	return Mock.require(shared:FindFirstChild(name))
end
local function screen(name: string)
	return Mock.require(client:FindFirstChild(name))
end
local Pictures = load("Pictures")

-- no picture is unknown ----------------------------------------------------------
local known, groupsOf = {}, {}
for _, entry in Pictures.list() do
	check(not known[entry.image], entry.image .. " is listed once")
	known[entry.image] = true
	groupsOf[entry.image] = entry.groups
end
do
	-- not for the preloader: fonts, sounds, songs, 3D models (the server fetches those), skies (Lighting loads the
	-- one in use, and DayNight loads two times of day by itself; the rest would only cost memory), and what is sold for Robux
	local other = {}
	for _, name in { "SoundIds", "SongIds", "ModelIds", "SkyIds", "DaySkyIds" } do
		for _, id in load(name) do
			other[tostring(id)] = true
		end
	end
	for _, font in screen("Theme").Fonts do
		other[string.match(font.Family, "%d+$") or ""] = true
	end
	local ids = load("StoreIds")
	for _, group in { ids.passes, ids.products } do
		for _, id in group do
			other[tostring(id)] = true
		end
	end
	for _, id in load("WorkerLooks").assets() do -- catalog clothes, which Roblox loads with the avatar
		other[tostring(id)] = true
	end
	for _, character in load("Cast").List do -- and the characters' clothes, the same way
		for _, look in { character.look, character.snow } do
			other[tostring(look.shirt)], other[tostring(look.pants)] = true, true
		end
	end
	for _, folder in { shared, client, server } do
		for _, script in folder:GetDescendants() do
			-- the top bar add-on's own numbers are places, a badge and three small pictures that may load when first shown
			local source = if script:FindFirstAncestor("Vendor") then nil else Mock.source(script)
			if source and string.sub(source, 1, 1) ~= "{" then -- toys are data
				for line in string.gmatch(source, "[^\n]+") do
					local code = string.gsub(line, "%-%-.*$", "")
					for id in string.gmatch(code, "%f[%w]%d%d%d%d%d%d%d%d%d%d%d+%f[%W]") do
						check(other[id] or known["rbxassetid://" .. id],
							`{script.Name} has the picture {id}, which the preloader does not know: add its id file to src/shared/Pictures.luau`)
					end
				end
			end
		end
	end
	for name, id in load("ArtIds") do
		check(id == 0 or known["rbxassetid://" .. id], name .. " is preloaded")
	end
end
for _, group in Pictures.Groups do
	for _, name in group.art or {} do
		check(load("ArtIds")[name], `{group.id} asks for the art {name}`)
	end
	for _, name in group.icons or {} do
		check(load("IconSheet").Icons[name], `{group.id} asks for the icon {name}`)
	end
end

-- a player joins on a slow connection ----------------------------------------------
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 1
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = player
local gui = Mock.Instance.new("PlayerGui", player)
local Preload, Hud, Icons, DealCard = screen("Preload"), screen("Hud"), screen("Icons"), screen("DealCard")
local ids = load("StoreIds").sheets
local lost = "rbxassetid://" .. load("CardIds")[1]
Mock.pictures.seconds, Mock.pictures.broken[lost] = 0.5, true
Preload.start(screen("Theme").Fonts)
local keeper = gui:FindFirstChild("KeepLoaded")
local clock = Mock.now
Hud.init(function() end, function() end)
check(Mock.now == clock, "the title screen does not wait for pictures")

local function find(parent: any, name: string): any
	for _, d in parent:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
check(find(gui, "Art_logo"):FindFirstChild("Words"), "the logo has words in its place while it loads")

Mock.step(0.6)
local before = #Mock.pictures.order
for i = 1, before do
	local groups = groupsOf[Mock.pictures.order[i]]
	check(groups.title or groups.play, "the title and play screens load first")
end

-- opening the shop early
Preload.first("shop")
local page = Mock.Instance.new("Frame")
local art = DealCard.art("hot_combo", "red", "power", 200, 100, page)
check(art.ClassName == "ImageLabel" and art:FindFirstChild("Art"), "a deal shows its icon on its color while it loads")
Mock.step(0.6)
for i = before + 1, before + 4 do
	local groups = groupsOf[Mock.pictures.order[i]]
	check(groups.shop or groups.frame, "an open window's pictures go first")
end
Mock.step(4)
check(Preload.loaded("rbxassetid://" .. ids[6]), "the shop's pictures are loaded")
check(not art:FindFirstChild("Art"), "the stand-in goes when the picture arrives")
check((keeper:GetAttribute("Wait_shop") or 0) > 0, "the wait for the shop is written down")

-- one tint and fade for a picture and its stand-in
local card = Icons.card("trait_golden", 40, page)
local standIn = card:GetChildren()[1]
card.ImageTransparency = 0.5
card.ImageColor3 = screen("Theme").Colors.gold
check(standIn.ImageTransparency == 0.5 and standIn.ImageColor3 == card.ImageColor3, "a stand-in follows its picture")

-- everything arrives and stays, except the one that is lost: it keeps its stand-in and stops nothing
Mock.step(60)
local count = 0
for image in known do
	count += 1
	check(Preload.loaded(image) or image == lost, image .. " is loaded")
end
check(keeper:GetAttribute("Total") == count and keeper:GetAttribute("Loaded") == count - 1, "the counts are right")
check(keeper:GetAttribute("Failed") == 1 and card:GetChildren()[1], "a picture that never loads keeps its stand-in")
local kept = 0
for _, label in keeper:GetChildren() do
	if label.ClassName == "ImageLabel" then
		kept += 1
		check(label.ImageTransparency < 1 and label.Visible, "kept pictures count as shown")
	end
end
check(kept == count, "every picture is kept")
Preload.first("shop")
check(keeper:GetAttribute("Wait_shop") == 0, "a loaded window does not wait")
check(#Icons.new("coin", 20, page):GetChildren() == 0, "a loaded icon needs no stand-in")

-- the 3D previews are made ahead, with MemorySwitches.MemBook off (tests/memory.luau has it on)
Mock.game:GetService("ReplicatedStorage"):SetAttribute("MemBook", false)
local Book, ToyPreview = screen("Book"), screen("ToyPreview")
Book.warm(false)
Mock.step(4)
check(keeper:GetAttribute("Models"), "every 3D preview is made in the background")
check(ToyPreview.template("biscuit_bot"), "toys have their blocks")

print(`OK: {passed} preload checks passed`)
process.exit(0)
