-- lune run tools/ui-preview/prompt_styles <out.json>     then: node tools/ui-preview/popups.mjs <out.json> <folder>
-- The weapon shop's prompt and the claw machine's, arriving, waiting and leaving, as a computer (left) and a phone (right) move them.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Arcade = require("../../tests/arcade")
local Mock = require("../../tests/mock")
local write = require("./write")
local V, CF = roblox.Vector3, roblox.CFrame

local FPS, SIZE = 60, { 1280, 960 }
local SHOWN, GONE = 2.4, 0.7

local images = write.images(function(name)
	return Mock.require(Arcade.shared:FindFirstChild(name))
end, true)
local game = Arcade.start()
game.enter()
local service = Mock.game:GetService("ProximityPromptService")
local gui = game.player:FindFirstChildOfClass("PlayerGui")
local root = game.player.Character:FindFirstChild("HumanoidRootPart")
Mock.require(Arcade.client:FindFirstChild("Settings")).set("guide", 0)

local function promptNamed(place: any, name: string): any
	for _, one in place:GetDescendants() do
		if one.ClassName == "ProximityPrompt" and one.Name == name then
			return one
		end
	end
	error("no prompt " .. name)
end
local function claws(): any
	return promptNamed(game.find("ClawMachine"), "Claw")
end
local function shop(): any
	return promptNamed(Mock.workspace, "ToolShop")
end

local function film(prompt: any, phone: boolean): { any }
	local point, keys = prompt.Parent, {}
	local device = rawget(Mock.game:GetService("UserInputService"), "_props")
	device.TouchEnabled, device.KeyboardEnabled = phone, not phone
	for _, one in point:GetChildren() do
		if one.ClassName == "ProximityPrompt" then
			table.insert(keys, one)
		end
	end
	root.CFrame = CF.new(point.Position + V.new(0, 500, 0))
	Mock.step(1)
	root.CFrame = CF.new(point.Position + V.new(0, 0, 3))
	Mock.workspace.CurrentCamera.CFrame = CF.lookAt(point.Position + V.new(0, 3, 14), point.Position)
	Mock.step(0.5)
	local shots = {}
	local function run(seconds: number)
		for _ = 1, seconds * FPS do
			Mock.step(1 / FPS, 1 / FPS)
			local seen = nil
			for _, view in gui:GetChildren() do
				if view.Name == "Prompt" and view.Adornee == point and view.Card.Visible then
					seen = write.gui(view)
				end
			end
			table.insert(shots, seen or false)
		end
	end
	for _ = 1, 2 do
		run(0.3)
		for _, one in keys do
			service.PromptShown:Fire(one, roblox.Enum.ProximityPromptInputType.Keyboard)
		end
		run(SHOWN)
		for _, one in keys do
			service.PromptHidden:Fire(one)
		end
		run(GONE)
	end
	return shots
end

local cells = {}
for row, prompt in { shop(), claws() } do
	for column, phone in { false, true } do
		table.insert(cells, { x = (column - 1) * 640, y = 80 + (row - 1) * 440, shots = film(prompt, phone) })
	end
end
local frames = {}
for i = 1, #cells[1].shots do
	local children = {}
	for _, cell in cells do
		local shot = cell.shots[i]
		if shot then
			shot.class, shot.Size, shot.Position, shot.BackgroundTransparency = "Frame", { 1, 0, 1, 0 }, { 0, 0, 0, 0 }, 1
			table.insert(children, { class = "Frame", BackgroundTransparency = 1, Position = { 0, cell.x, 0, cell.y }, Size = { 0, 640, 0, 440 }, children = { shot } })
		end
	end
	frames[i] = { class = "Frame", BackgroundTransparency = 1, Size = { 1, 0, 1, 0 }, children = children }
end
fs.writeFile(process.args[1], serde.encode("json", { images = images, frames = frames, marks = { shown = 18 }, size = SIZE, fps = FPS }))
print(`{#frames} frames`)
process.exit(0)
