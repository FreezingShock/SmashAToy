-- lune run tests/hud_grow      (from the game folder)
-- Some phones report a tiny window while joining. The play screen must still be laid out for the
-- real one when it arrives.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check, load = Arcade.check, Arcade.load

local HudLayout = load("HudLayout")
local camera = Mock.workspace.CurrentCamera
local function resize(width: number, height: number)
	camera.ViewportSize = roblox.Vector2.new(width, height)
	Mock.step(0.5)
end

camera.ViewportSize = roblox.Vector2.new(1, 1)
local game = Arcade.start()
game.enter()

local function widths(at: string, width: number, height: number)
	local layout = HudLayout.get(width, height, false)
	local hud = game.player.PlayerGui.FactoryHud
	for name, wanted in { Next = layout.hint.width, ToyHealth = layout.toy.width } do
		local found = hud:FindFirstChild(name, true)
		check(found, `{at}: no {name}`)
		check(found.Size.X.Offset == wanted, `{at}: {name} is {found.Size.X.Offset} wide, not {wanted}`)
	end
	-- the menu buttons as they are drawn, in real pixels
	if height < 500 then
		local pixels = hud:FindFirstChild("Side_rewards", true).Size.X.Offset * layout.factor
		local drawn = hud:FindFirstChild("Grid", true):FindFirstChildOfClass("UIGridLayout").CellSize.X.Offset * layout.factor
		check(pixels >= 44 and drawn >= 44, `{at}: menu buttons are {drawn} pixels, too small for a thumb`)
	end
end

for _, view in { { 844, 390 }, { 666, 374 }, { 844, 390 }, { 667, 375 }, { 1280, 720 }, { 700, 720 }, { 1280, 720 } } do
	resize(view[1], view[2])
	widths(`{view[1]}x{view[2]} after joining at 1x1`, view[1], view[2])
end

Arcade.done("tiny-window-first")
