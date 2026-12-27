-- The start of a suite: the game's modules, `check`, and one player to play with.
--   local Arcade = require("./arcade")
--   local check, load = Arcade.check, Arcade.load     -- enough for rules and data
--   local game = Arcade.start()                       -- server, client and a player on the title screen
--   game.enter()                                      -- past the title screen
--   Arcade.done("what this suite covers")
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ClawPlayer = require("./claw_player")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0

math.randomseed(7)
local server, client, shared = Mock.loadProject(root)

local Arcade = { root = root, server = server, client = client, shared = shared }

function Arcade.check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end
local check = Arcade.check

-- a private copy of a shared module; Mock.require gives the copy the game reads
function Arcade.load(name: string): any
	return Mock.run(shared:FindFirstChild(name))
end

-- prints the result, says what the game warned about, and ends the suite
function Arcade.done(what: string)
	for _, warning in Mock.warnings do
		print("warning: " .. warning)
	end
	print(`OK: {passed} {what} checks`)
	process.exit(0)
end

-- set before `start` to watch the room build itself in as the player joins; otherwise it just stands
Arcade.movingIn = false

-- set before `start` to keep claw tickets as the game has them
Arcade.tickets = false

-- the user id the player joins with, for `saves`
Arcade.USER = 42

function Arcade.start()
	local Config = Arcade.load("Config")
	-- prices are checked on plain toys unless a suite says otherwise; tests/traits.luau covers traits and sizes
	Mock.require(shared:FindFirstChild("Traits")).roll = function()
		return nil, nil
	end
	-- and on plays paid in coins: tests/tickets.luau covers claw tickets
	local tickets = Mock.require(shared:FindFirstChild("Economy")).Tickets
	if not Arcade.tickets then
		tickets.start, tickets.every, tickets.premium, tickets.chance = 0, 1e9, 1e9, { 0, 0, 0, 0, 0, 0, 0 }
	end
	-- nothing is fetched from Roblox here, so the built-in parts stand; tests/models.luau covers uploaded models
	local models = Mock.require(shared:FindFirstChild("ModelIds"))
	for name in models do
		models[name] = 0
	end
	Mock.workspace:SetAttribute("DayHour", 12) -- always noon: tests/day_sky covers the day and night
	Mock.run(server)
	if not Arcade.movingIn then -- client/Builds reads it
		local storage = Mock.game:GetService("ReplicatedStorage") -- added to the switches the server set, not over them
		storage:SetAttribute("DevFlags", `{storage:GetAttribute("DevFlags") or ""} movein`)
	end
	local players = Mock.game:GetService("Players")
	local player = Mock.Instance.new("Player")
	player.Name = "Tester"
	rawget(player, "_props").UserId = Arcade.USER
	player.DisplayName = "Tester"
	local gui = Mock.Instance.new("PlayerGui", player)
	local backpack = Mock.Instance.new("Backpack", player)
	Mock.localPlayer = player
	rawget(players, "_props").LocalPlayer = player
	Mock.mouse = { Hit = CF.new() }

	local character = Mock.Instance.new("Model", Mock.workspace)
	local rootPart = Mock.Instance.new("Part", character)
	rootPart.Name = "HumanoidRootPart"
	Mock.Instance.new("Attachment", rootPart).Name = "RootAttachment"
	local humanoid = Mock.Instance.new("Humanoid", character)
	player.Character = character

	player.Parent = players
	players.PlayerAdded:Fire(player)
	Mock.run(client)
	Mock.step(1)

	local plot
	for _, model in Mock.workspace.Factories:GetChildren() do
		if model:GetAttribute("Owner") == Arcade.USER then
			plot = model
		end
	end
	check(plot, "player was given a plot")
	check(character:FindFirstChild("Hammer") or backpack:FindFirstChild("Hammer"), "player has a hammer")

	local game = {
		players = players,
		player = player,
		gui = gui,
		backpack = backpack,
		character = character,
		rootPart = rootPart,
		humanoid = humanoid,
		plot = plot,
		toServer = Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToServer"),
		last = {} :: { [string]: any }, -- the newest message of each kind from the server
	}
	local last = game.last

	function game.find(name)
		for _, d in plot:GetDescendants() do
			if d.Name == name then
				return d
			end
		end
		error("no " .. name)
	end

	function game.goTo(position)
		rootPart.CFrame = CF.new(position + V.new(0, 2, 0))
	end

	function game.texts(): string
		local out = {}
		for _, d in gui:GetDescendants() do
			if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
				table.insert(out, d.Text)
			end
		end
		return table.concat(out, " | ")
	end

	-- arcade buttons keep their words in a label inside them
	function game.words(button): string
		local out = { button.Text }
		for _, d in button:GetDescendants() do
			local parent = d.Parent and d.Parent.Parent and d.Parent.Parent.Parent
			-- a key cap on a button's corner (Controls.badge) is not one of its words
			if d.ClassName == "TextLabel" and not (d.Name == "Key" and parent and parent.Name == "Badge_Key") then
				table.insert(out, d.Text)
			end
		end
		return table.concat(out, " ")
	end

	function game.findButton(pattern)
		for _, d in gui:GetDescendants() do
			-- a screen that is animating shut has its buttons switched off
			if d.ClassName == "TextButton" and d.Interactable ~= false and string.find(game.words(d), pattern) then
				return d
			end
		end
		return nil
	end

	function game.buttonNamed(pattern)
		return game.findButton(pattern) or error("no button " .. pattern .. " in: " .. game.texts())
	end

	function game.click(name: string)
		for _, d in gui:GetDescendants() do
			if d.ClassName == "TextButton" and d.Name == name then
				d.Activated:Fire()
				return
			end
		end
		error("no button named " .. name)
	end

	function game.shadowed(): boolean
		for _, d in gui:GetDescendants() do
			if d.ClassName == "UIShadow" then
				return true
			end
		end
		return false
	end

	function game.coins(): number
		Mock.step(0.6) -- coins roll up to their new value
		for _, d in gui:GetDescendants() do
			if d.Name == "Coins" then
				for _, label in d:GetDescendants() do
					if label.ClassName == "TextLabel" then
						if string.find(label.Text, "%a") then
							-- from a million the counter cuts short, so it must say what the server holds, and that is the exact count
							local held = Mock.state.coins
							assert(label.Text == Arcade.load("Numbers").amount(held), `the counter says {label.Text} for {held}`)
							return math.floor(held)
						end
						return tonumber((label.Text:gsub("[^%d]", ""))) :: number
					end
				end
			end
		end
		error("no coin label")
	end

	Mock.game:GetService("ReplicatedStorage"):FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
		last[kind] = if kind == "state" then Mock.state else payload or true
	end)

	-- one turn at the claw; returns every message it caused
	local clawPlayer = ClawPlayer.new(player, plot)
	function game.play(tier: number): { [string]: any }
		table.clear(last)
		last.result = clawPlayer:play(tier)
		return table.clone(last)
	end

	local toyFolder = game.find("Toy")
	local padPosition = game.find("PadTop").Position
	game.toyFolder, game.padPosition = toyFolder, padPosition

	local Loose = Mock.require(Arcade.server:FindFirstChild("Loose"))
	function game.smashAll()
		game.goTo(padPosition + V.new(0, 0, 9))
		for _ = 1, 400 do
			if #toyFolder:GetChildren() == 0 then
				return
			end
			Mock.mouse.Hit = CF.new(padPosition + V.new(math.random(-3, 3), math.random(1, 6), math.random(-3, 3)))
			local tool = character:FindFirstChild("Hammer")
			check(tool, "hammer is equipped")
			tool.Activated:Fire()
			tool.Deactivated:Fire()
			game.goTo(padPosition + V.new(0, 0, 9))
			Mock.step(0.6)
			check(Loose.count(player) <= Config.Debris.MaxPerPlayer + 1, "loose pieces stay within budget")
			if #toyFolder:GetChildren() > 0 then
				local hits: string? = nil
				for _, d in gui:GetDescendants() do
					hits = if d.Name == "HitsLeft" then d.Text else hits
				end
				check(hits and string.match(hits, "^%d+%+?$"), `the health bar counts the hits left after one, got {hits}`)
			end
		end
		error("toy never finished")
	end

	function game.collectAll()
		for _ = 1, 30 do
			Mock.step(1) -- the last ones land
			for _, piece in table.clone(Loose.list(player)) do
				game.goTo(piece.position + V.new(0, 1, 0))
				Mock.step(0.15)
			end
			if Loose.count(player) == 0 then
				break
			end
			local sellPoint = game.find("SellPoint")
			game.goTo(sellPoint.Position)
			sellPoint:FindFirstChild("Sell").Triggered:Fire(player)
			Mock.step(0.3)
		end
		check(Loose.count(player) == 0, "every piece could be collected")
		local sellPoint = game.find("SellPoint")
		game.goTo(sellPoint.Position)
		sellPoint:FindFirstChild("Sell").Triggered:Fire(player)
		Mock.step(5) -- long enough for the coins of the biggest sale to land
	end

	-- past the title screen, with moving pictures off so counters settle at once
	function game.enter()
		game.buttonNamed("^ PLAY$").Activated:Fire()
		Mock.step(0.4)
		local settings = Mock.require(client:FindFirstChild("Settings"))
		for id, value in { particles = 0, calm = 1, shake = 0, guide = 0 } do
			settings.set(id, value)
			Mock.step(0.1)
		end
	end

	-- leaves and comes back; `change` edits the save in between
	function game.rejoin(change: ((any) -> ())?)
		players.PlayerRemoving:Fire(player)
		Mock.step(0.5)
		if change then
			saves.edit(Arcade.USER, change)
		end
		players.PlayerAdded:Fire(player)
		Mock.step(1)
	end

	return game
end

-- The Fists are no Tool: they are the pointer held down with the hands empty. This stands in for a
-- Tool in suites that press every weapon.
function Arcade.fists(): any
	local input = { UserInputType = require("@lune/roblox").Enum.UserInputType.MouseButton1, KeyCode = require("@lune/roblox").Enum.KeyCode.F1,
		Position = require("@lune/roblox").Vector3.new(0, 0, 0) }
	local service = Mock.game:GetService("UserInputService")
	return {
		Name = "Fists",
		Activated = { Fire = function()
			service.InputBegan:Fire(input, false)
		end },
		Deactivated = { Fire = function()
			service.InputEnded:Fire(input, false)
		end },
	}
end

return Arcade
