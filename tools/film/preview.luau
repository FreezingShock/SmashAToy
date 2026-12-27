-- lune run tools/film/preview <out folder> <shot>[:second,second] ...     (from the game folder)
-- Films shots of the film kit on the stand-in engine, to see what a camera shows before anybody records it:
-- the same director, camera and player as in Studio, at 1920x1080. Then
--   node tools/ui-preview/trail.mjs <out> 0,1,2          the numbers it printed
-- `--tall` as the last word gives the 9:16 picture of the short videos.
-- Shots with their own camera only. The HUD, particles and Roblox's lighting are left out.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Mock = require("../../tests/mock")
local Arcade = require("../../tests/arcade")
local write = require("../ui-preview/write")

local out = process.args[1]
local shots = table.move(process.args, 2, #process.args, 1, {})
local tall = shots[#shots] == "--tall"
if tall then
	table.remove(shots)
end
local view = if tall then { 540, 960 } else { 1920, 1080 }
local camera = Mock.workspace.CurrentCamera
camera.ViewportSize = roblox.Vector2.new(view[1], view[2])

local storage = Mock.game:GetService("ServerStorage")
storage:SetAttribute("TestSave", "film")
storage:SetAttribute("Dev", "menu")
Arcade.start()
Mock.step(1)
local ServerFilm = Mock.require(Arcade.server:FindFirstChild("Film"))
local FilmShots = Mock.require(Arcade.shared:FindFirstChild("FilmShots"))
local plot = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[Mock.localPlayer].plot.origin
ServerFilm.Settle, ServerFilm.Lead, ServerFilm.Tail, ServerFilm.Gap, ServerFilm.After = 2, 0.2, 0.2, 0.2, 0.5

local began, ended = false, false
Mock.onPrint = function(text)
	began = began or string.find(text, "name=start", 1, true) ~= nil
	ended = ended or string.find(text, "[Film] done", 1, true) ~= nil
	if string.find(text, "drop take", 1, true) then
		print(text)
	end
end

local frames = {}
for _, word in shots do
	local id, times = table.unpack(string.split(word, ":"))
	local shot = FilmShots.List[id]
	local wanted = {}
	for _, word in if times then string.split(times, ",") else { "0.1", tostring(shot.seconds / 2), tostring(shot.seconds - 0.2) } do
		table.insert(wanted, tonumber(word))
	end
	began, ended = false, false
	Mock.task.spawn(function()
		print(storage:FindFirstChild("DevBridge"):Invoke("film", { id }))
	end)
	for _ = 1, 60 * 90 do
		if began or ended then
			break
		end
		Mock.step(1 / 60)
	end
	local t = 0
	while wanted[1] and not ended do
		Mock.step(1 / 60)
		t += 1 / 60
		if t >= wanted[1] then
			local eye = camera.CFrame
			table.insert(frames, { parts = write.world(Mock.workspace, { at = plot.Position, far = 80 }), camera = write.round({ eye:GetComponents() }), fov = camera.FieldOfView })
			print(#frames - 1, id, table.remove(wanted, 1), #frames[#frames].parts, "parts")
		end
	end
	for _ = 1, 60 * 60 do
		if ended then
			break
		end
		Mock.step(1 / 60)
	end
end
fs.writeDir(out)
fs.writeFile(out .. "/film.json", serde.encode("json", { frames = frames, fps = 1, view = view }))
fs.writeFile(out .. "/world.json", '{"parts":[],"spots":[]}')
print("errors", #Mock.errors, Mock.errors[1])
process.exit(0)
