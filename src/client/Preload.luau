-- Loads every picture before it is needed, in the order of shared/Pictures, and keeps it loaded.
-- Roblox drops the texture of a picture nothing shows, even after PreloadAsync, so each one stays on
-- screen as a 2 pixel, nearly see-through dot. Nothing waits for this: a picture that is still on its
-- way shows a stand-in (Preload.cover), and opening a window moves its pictures to the front.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MemorySwitches = require(Shared:WaitForChild("MemorySwitches"))
local Pictures = require(Shared:WaitForChild("Pictures"))
local StoreIds = require(Shared:WaitForChild("StoreIds"))

local Pace = require(script.Parent.Pace)

local Preload = {}

local AT_ONCE = 10 -- downloads at a time: 4 took 1.5 to 2 s longer on a PC
local TRIES = 3
local LOAD_SECONDS = 8 -- how long one try may take to show up after its download

type Entry = Pictures.Picture & { label: ImageLabel? }

local queue: { Entry } = {}
local all: { Entry } = {}
local loaded: { [string]: boolean } = {}
local covered: { [string]: { () -> () } } = {} -- stand-ins to take away, by picture
local keeper: ScreenGui? = nil
local startedAt = 0
local urgent: { [string]: boolean } = {}
local later: { [string]: Entry } = {} -- not fetched until something draws it (MemorySwitches.MemPictures)
local place = 0 -- the last keeper label's place
local opened: { { window: string, at: number, needed: { [string]: boolean } } } = {}

local function pending(groups: { [string]: boolean }): boolean
	for _, entry in all do
		if not loaded[entry.image] then
			for group in entry.groups do
				if groups[group] then
					return true
				end
			end
		end
	end
	return false
end

-- numbers for the Studio check, read off the keeper's attributes
local function note(name: string, value: any)
	if keeper then
		keeper:SetAttribute(name, value)
	end
end

local function finish(entry: Entry)
	if loaded[entry.image] then
		return
	end
	loaded[entry.image] = true
	for _, uncover in covered[entry.image] or {} do
		uncover()
	end
	covered[entry.image] = nil
	local count = 0
	for _ in loaded do
		count += 1
	end
	note("Loaded", count)
	for group in entry.groups do
		if not pending({ [group] = true }) then
			note("Seconds_" .. group, math.floor((os.clock() - startedAt) * 100) / 100)
		end
	end
	for i = #opened, 1, -1 do
		local open = opened[i]
		if not pending(open.needed) then
			note("Wait_" .. open.window, math.floor((os.clock() - open.at) * 100) / 100)
			table.remove(opened, i)
		end
	end
end

-- the next picture to fetch: one an open window needs, or else the first in line
local function take(): Entry?
	for i, entry in queue do
		for group in entry.groups do
			if urgent[group] then
				return table.remove(queue, i)
			end
		end
	end
	return table.remove(queue, 1)
end

local function fetch(entry: Entry, place: number)
	local label = Instance.new("ImageLabel")
	label.Name = "Keep"
	label.BackgroundTransparency = 1
	label.ImageTransparency = 0.99 -- at 1 it would not count as shown
	label.Size = UDim2.fromOffset(2, 2)
	label.Position = UDim2.fromOffset(place * 2, 0)
	label.Image = entry.image
	label.Parent = keeper
	entry.label = label
	label:GetPropertyChangedSignal("IsLoaded"):Connect(function()
		if label.IsLoaded then
			finish(entry)
		end
	end)
	for try = 1, TRIES do
		pcall(function()
			ContentProvider:PreloadAsync({ label })
		end)
		local deadline = os.clock() + LOAD_SECONDS
		while not label.IsLoaded and os.clock() < deadline do
			task.wait(0.1)
		end
		if label.IsLoaded then
			finish(entry)
			return
		end
		-- ask again from the start
		label.Image = ""
		task.wait(try)
		label.Image = entry.image
	end
	warn("Picture did not load: " .. entry.image)
	note("Failed", ((keeper :: ScreenGui):GetAttribute("Failed") or 0) + 1)
end

-- Starts loading in the background and returns at once. `fonts` are kept loaded the same way.
function Preload.start(fonts: { [string]: Font })
	if keeper then
		return
	end
	startedAt = os.clock()
	local gui = Instance.new("ScreenGui")
	gui.Name = "KeepLoaded"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -100
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	keeper = gui
	for name, font in fonts do
		local label = Instance.new("TextLabel")
		label.Name = "Font_" .. name
		label.BackgroundTransparency = 1
		label.TextTransparency = 0.99
		label.Size = UDim2.fromOffset(2, 2)
		label.TextSize = 1
		label.FontFace = font
		label.Text = "A"
		label.Parent = gui
	end
	all = Pictures.list() :: any
	queue = table.clone(all)
	note("Total", #all)
	note("Loaded", 0)
	if MemorySwitches.on("MemPictures") then
		local deals: { [string]: boolean } = {}
		for _, id in StoreIds.sheets do
			deals[`rbxassetid://{id}`] = true
		end
		for i = #queue, 1, -1 do
			local entry = queue[i]
			if deals[entry.image] then
				later[entry.image] = table.remove(queue, i)
			end
		end
	end
	for _ = 1, AT_ONCE do
		task.spawn(function()
			local entry = take()
			while entry do
				place += 1
				fetch(entry, place)
				entry = take()
			end
		end)
	end
end

function Preload.loaded(image: string): boolean
	return loaded[image] == true
end

-- a window is opening: what it needs goes to the front of the line
function Preload.first(window: string)
	if not keeper then
		return
	end
	urgent = Pictures.needed(window)
	if pending(urgent) then
		table.insert(opened, { window = window, at = os.clock(), needed = urgent })
	else
		note("Wait_" .. window, 0)
	end
end

-- While `label`'s picture is on its way, shows what `draw` makes inside it instead. `draw` gets the
-- label as parent. The stand-in follows the label's tint and fade, and goes when the picture arrives.
function Preload.cover(label: ImageLabel, draw: (ImageLabel) -> GuiObject)
	local image = label.Image
	if not keeper or loaded[image] then
		return
	end
	local waiting = later[image]
	if waiting then
		later[image] = nil
		place += 1
		task.spawn(fetch, waiting, place)
	end
	local standIn: any = draw(label)
	local flat = not (standIn:IsA("ViewportFrame") or standIn:IsA("ImageLabel"))
	local clear = if flat then standIn.BackgroundTransparency or 0 else 0
	local function follow()
		if flat then
			standIn.BackgroundTransparency = clear + (1 - clear) * (label.ImageTransparency or 0)
		else
			standIn.ImageColor3 = label.ImageColor3 or Color3.new(1, 1, 1)
			standIn.ImageTransparency = label.ImageTransparency or 0
		end
	end
	follow()
	local connections = {
		label:GetPropertyChangedSignal("ImageColor3"):Connect(follow),
		label:GetPropertyChangedSignal("ImageTransparency"):Connect(follow),
	}
	covered[image] = covered[image] or {}
	table.insert(covered[image], function()
		for _, connection in connections do
			connection:Disconnect()
		end
		standIn:Destroy()
	end)
end

-- 3D previews: building the blocks of one takes a few milliseconds, so they are made ahead, one a
-- frame, after the play screen's pictures and slower on a struggling device.
local models: { () -> () } = {}
local known: { [string]: boolean } = {}
local building = false

function Preload.model(key: string, build: () -> ())
	if known[key] or not keeper then
		return
	end
	known[key] = true
	table.insert(models, build)
	if building then
		return
	end
	building = true
	task.spawn(function()
		while pending({ title = true, play = true }) and os.clock() - startedAt < 20 do
			task.wait(0.2)
		end
		while #models > 0 do
			task.wait(if Pace.light() then 0.25 else 0)
			local job = table.remove(models, 1)
			if job then
				job()
			end
		end
		building = false
		note("Models", math.floor((os.clock() - startedAt) * 100) / 100)
	end)
end

return Preload
