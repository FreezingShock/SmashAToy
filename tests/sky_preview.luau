-- lune run tests/sky_preview: the Studio plugin that shows the day sky in the edit view. It draws the real sky, keeps
-- its hands off Lighting, marks all it adds as not saved, and takes everything away again.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Mock = require("./mock")

local _, client, shared = Mock.loadProject(".")
local checks = 0
local function check(ok: any, what: string)
	assert(ok, "FAILED: " .. what)
	checks += 1
end

local game, world = Mock.game, Mock.workspace
local core = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
client.DayNight.Source = fs.readFile("src/client/DayNight.luau")
for _, name in { "DaySky", "DaySkyIds", "LightLooks", "SkyIds", "Winter" } do
	shared:FindFirstChild(name).Source = fs.readFile(`src/shared/{name}.luau`)
end
local starter = Mock.Instance.new("Folder", game:GetService("StarterPlayer"))
starter.Name = "StarterPlayerScripts"
client.Parent = starter

-- Studio's side of a plugin
local widget = Mock.Instance.new("Frame")
local saved: { [string]: any } = {}
local clicked, unload: any = nil, nil
local plugin = {
	GetSetting = function(_, key)
		return saved[key]
	end,
	SetSetting = function(_, key, value)
		saved[key] = value
	end,
	CreateToolbar = function()
		return {
			CreateButton = function()
				return {
					SetActive = function() end,
					Click = {
						Connect = function(_, act)
							clicked = act
						end,
					},
				}
			end,
		}
	end,
	CreateDockWidgetPluginGui = function()
		return widget
	end,
	Unloading = {
		Connect = function(_, act)
			unload = act
		end,
	},
}
rawget(widget, "_props").Enabled = false
rawget(widget, "_props").Title = ""
local script = Mock.Instance.new("Script")
script.Name = "SkyPreview"
local env = Mock.around(script)
env.plugin = plugin
env.DockWidgetPluginGuiInfo = { new = function() end }
env.getfenv = function()
	return env
end
env.loadstring = function(source: string, name: string)
	local own: any = nil
	return setmetatable({
		wear = function(new)
			own = new
		end,
	}, {
		__call = function()
			-- Lune copies the table it is given and does not look behind it, so all of it goes in
			local all = table.clone(env)
			for key, value in own do
				all[key] = value
			end
			return luau.load(source, { debugName = name, environment = all, injectGlobals = true })()
		end,
	})
end
env.setfenv = function(chunk, new)
	chunk.wear(new)
end
rawget(game:GetService("RunService"), "_props").IsEdit = function()
	return true
end
env.task.spawn(
	luau.load(
		fs.readFile("tools/studio-preview/SkyPreview.server.lua"),
		{ debugName = "SkyPreview", environment = env, injectGlobals = true }
	)
)
Mock.step(0.5)
assert(#Mock.warnings == 0, Mock.warnings[1])

local NAME = "SkyPreview (not saved)"
local before = {}
for _, key in { "Ambient", "OutdoorAmbient", "Brightness", "ClockTime" } do
	before[key] = Lighting[key]
end
local kids = #Lighting:GetChildren()
check(not world:FindFirstChild(NAME), "nothing shows before the button is pressed")

local function button(text: string): any
	for _, one in widget:GetDescendants() do
		if one.ClassName == "TextButton" and one.Text == text then
			return one
		end
	end
	error("no button " .. text)
end
clicked()
Mock.step(6)
assert(#Mock.warnings == 0, Mock.warnings[1])
local sky = world:FindFirstChild(NAME)
check(sky and sky.DaySky.Back_py.Paper.Picture.ImageTransparency == 0, "the real sky comes up")
check(sky.DaySky.Front_py.Sun.Enabled, "with the sun")
for _, home in { sky, core:FindFirstChild(NAME) } do
	check(home.Archivable == false, "what is added is not saved")
	for _, one in home:GetDescendants() do
		check(one.Archivable == false or home ~= sky, "nor is anything in it")
	end
end
local ids = Mock.require(shared.DaySkyIds)
local function shows(name: string): boolean
	local id = "rbxassetid://" .. (ids[name .. "_bright_px"] or ids[name .. "_px"])
	local paper = sky.DaySky
	return if paper.Front_px.Paper.Picture.ImageTransparency < 0.5
		then paper.Front_px.Paper.Picture.Image == id
		else paper.Back_px.Paper.Picture.Image == id
end
check(shows("noon"), "at noon the first time")
button("Midnight").Activated:Fire()
Mock.step(6)
check(
	shows("midnight") and sky.DaySky.Front_py.Moon.Enabled and not sky.DaySky.Front_py.Sun.Enabled,
	"a press takes it to midnight, with the moon"
)
button("Run the whole day").Activated:Fire()
Mock.step(60)
check(shows("noon") or shows("morning_to_noon"), "the day runs, noon after a minute")
button("Stop here").Activated:Fire()
Mock.step(1)

for key, value in before do
	check(Lighting[key] == value, `Lighting.{key} is left alone`)
end
check(#Lighting:GetChildren() == kids, "and nothing is added to it")
clicked()
Mock.step(1)
check(
	not world:FindFirstChild(NAME) and not core:FindFirstChild(NAME) and not world.CurrentCamera:FindFirstChild(NAME),
	"closing it takes everything away"
)
clicked()
Mock.step(1)
unload()
check(not world:FindFirstChild(NAME), "so does unloading the plugin")
print(`OK: {checks} sky preview checks`)
