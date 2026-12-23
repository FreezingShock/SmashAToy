-- The changelog window and the list it is built from.
local Arcade = require("./arcade")
local Mock = require("./mock")

local client, check, load = Arcade.client, Arcade.check, Arcade.load

local data = load("ChangelogData")
check(data[#data].changes[#data[#data].changes][1] == "0.0.1", "the list starts at 0.0.1")
for i, release in data do
	check(release.version == release.changes[1][1], release.name .. " is at its newest change")
	if i > 1 then
		check(release.major == data[i - 1].major - 1, release.name .. " is one major update before the next")
	end
end
local sheet, drawn = load("IconSheet"), Mock.require(client:FindFirstChild("Icons")).Art
for n = 1, 10 do
	check(sheet.Icons["update_" .. n] and drawn["update_" .. n], `update_{n} is on a sheet and drawn until it is uploaded`)
end

local Changelog = Mock.require(client:FindFirstChild("Changelog"))
local nothing = function() end
local home = 0
local root = Mock.Instance.new("Frame")
local panel = Changelog.panel(root, false, { menu = function()
	home += 1
end, send = nothing } :: any)
local function find(name: string): any
	for _, d in panel.root:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	return nil
end
local function shown(): number
	local count = 0
	for _, d in panel.root:GetDescendants() do
		if d.Name == "Changes" and d.Visible then
			count += 1
		end
	end
	return count
end

check(shown() == 1, "the newest release starts open")
local header = find("Release_" .. data[1].major):FindFirstChild("Header")
header.Activated:Fire()
check(shown() == 0, "its header shuts it")
header.Activated:Fire()
check(shown() == 1, "and opens it again")
find("OpenAll").Activated:Fire()
check(shown() == #data, "OPEN ALL opens every release")
find("OpenAll").Activated:Fire()
check(shown() == 0, "and then shuts them all")
find("Close").Activated:Fire()
check(home == 1, "X goes back to the title screen")

Arcade.done("changelog")
