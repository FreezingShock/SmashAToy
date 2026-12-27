-- Plays claw games through the real client and server and prints how long each stage lasts and what was pressed.
-- lune run tools/claw/times [first|watch|skip] [tier=N] [kind=1..9] [dice=3..7]
-- first: a new player's first play. watch: no presses but the ones a play needs. skip: a press the moment each stage takes one.
-- The time a player spends choosing is not in it: the pick is made half a second after it opens.
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ClawPlayer = require("../../tests/claw_player")
local Mock = require("../../tests/mock")
local saves = require("../../tests/saves")

local mode = process.args[1] or "watch"
local args: { [string]: string } = {}
for i = 2, #process.args do
	local key, value = string.match(process.args[i], "^(%w+)=(.+)$")
	args[key or process.args[i]] = value or "yes"
end
math.randomseed(tonumber(args.seed or "4") :: number)
local server, client, shared = Mock.loadProject(".")
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
rawget(player, "_props").UserId = 9
player.Name, player.DisplayName = "Player", "Player"
Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
Mock.mouse = { Hit = roblox.CFrame.new() }
local character = Mock.Instance.new("Model", Mock.workspace)
local root = Mock.Instance.new("Part", character)
root.Name = "HumanoidRootPart"
Mock.Instance.new("Attachment", root).Name = "RootAttachment"
Mock.Instance.new("Humanoid", character)
player.Character = character
local won: { [string]: number } = {}
for _, module in if mode == "first" then {} else shared:FindFirstChild("Toys"):GetChildren() do
	won[module.Name] = 3 -- somebody who has seen them all
end
local tier = tonumber(args.tier or "1") :: number
saves.put(
	9,
	{
		Data = {
			version = Mock.require(shared:FindFirstChild("Rules")).VERSION,
			coins = 5e6,
			starter = true,
			grabs = if mode == "first" then 0 else 100,
			diceKind = tonumber(args.kind or "1"),
			diceCount = tonumber(args.dice or "3"),
			tier = tier,
			clawStage = 1,
			tickets = if mode == "first" then 3 else 0,
			won = won,
			upgrades = {},
			stash = {},
		},
		MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} },
		GlobalUpdates = { 0, {} },
	}
)
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(1)
local plot
for _, model in Mock.workspace.Factories:GetChildren() do
	plot = if model:GetAttribute("Owner") == 9 then model else plot
end
local claw = ClawPlayer.new(player, plot)
local Game = Mock.require(client:FindFirstChild("ClawGame"))
local Reveal = Mock.require(client:FindFirstChild("Reveal"))
local point = claw:find("ClawMachine"):FindFirstChild("PromptPoint", true)
root.CFrame = roblox.CFrame.new(point.Position + roblox.Vector3.new(0, 2, 0))
claw.toServer:FireServer("play", tier)

local stages, presses, last, since = {}, 0, nil, Mock.now
local began, pressed = Mock.now, 0
while Mock.now - began < 60 do
	Mock.step(1 / 60)
	local phase = Game.phase()
	if phase == "done" and Reveal.finished() then
		phase = "read"
	end
	if phase ~= last then
		if last then
			table.insert(stages, { last, Mock.now - since })
		end
		last, since, pressed = phase, Mock.now, 0
		if not phase and #stages > 0 then
			break
		end
	end
	local here = Mock.now - since
	local need = phase == "aim" and here > 0.5 or phase == "read" and here > 1
	local skip = mode == "skip" and phase and phase ~= "aim"
	if (need or skip) and Mock.now - pressed > 0.1 then
		pressed = Mock.now
		local before = Game.phase()
		Game.press()
		if Game.phase() ~= before or need then
			presses += 1
		end
	end
end
local total = 0
for _, stage in stages do
	print(string.format("%-8s %5.2f s", stage[1], stage[2]))
	total += stage[2]
end
print(string.format("total %.1f s, %d presses that did something", total, presses))
