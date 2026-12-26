-- lune run tests/film_crew
-- Each shot of the film kit starts clean: nothing left from the one before, and the workers are only
-- there when the shot is about them. The rest of the kit: tests/film.luau.
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check

-- a take, on a test save
local storage = Mock.game:GetService("ServerStorage")
storage:SetAttribute("TestSave", "film")
storage:SetAttribute("Dev", "menu")
Arcade.start()
storage:SetAttribute("TestSave", nil)
storage:SetAttribute("Dev", nil)
Mock.step(1)

local lines = {}
local ServerFilm = Mock.require(Arcade.server:FindFirstChild("Film"))
Mock.onPrint = function(text)
	table.insert(lines, text)
end
local bridge = storage:FindFirstChild("DevBridge")
local function run(name: string, argument: any): any
	local out
	Mock.task.spawn(function()
		out = bridge:Invoke(name, argument)
	end)
	for _ = 1, 200 do
		if out ~= nil then
			break
		end
		Mock.step(0.05)
	end
	return out
end
local function said(what: string): string?
	for _, line in lines do
		if string.find(line, what, 1, true) then
			return line
		end
	end
	return nil
end
-- shorter waits than a real recording needs
ServerFilm.Settle, ServerFilm.Lead, ServerFilm.Tail, ServerFilm.Gap, ServerFilm.After = 0.5, 0.2, 0.2, 0.2, 0.5
local function film(shots: any, longest: number)
	table.clear(lines)
	local answer = run("film", shots)
	check(string.find(tostring(answer), "^filming"), tostring(answer))
	for _ = 1, longest / 0.1 do
		if said("[Film] done") then
			return
		end
		Mock.step(0.1, 1 / 30)
	end
	error("the film never ended:\n" .. table.concat(lines, "\n"))
end

-- what the last shot left behind is gone, and the workers do not finish a toy before the player starts
run("queue", { "sir_quackers" })
film({ "W2" }, 60)
local late = Mock.require(Arcade.server:FindFirstChild("Sessions")).all[Mock.localPlayer]
check(#late.data.crew > 0, "a shot of the crew has a crew")
film({ "S4" }, 60)
check(#late.data.crew == 0 and #late.data.stash == 0, "and the next one does not")
check(said("name=hit") or said("name=finish"), "and the anvil lands on the toy that is on the pad")

-- the Worker Chute plays itself to the reveal, and the claw rebuilds into the next rarity
film({ "W1" }, 90)
check(said("value=reveal") and said("name=shown") and said("done takes=1"), "a whole ride is filmed:\n" .. table.concat(lines, "\n"))
film({ "U1" }, 60)
check(said("name=upgrade value=Divine"), "and the upgrade is marked:\n" .. table.concat(lines, "\n"))

-- an empty Arcade builds itself, with no signs or prompts over it
local Prompts = Mock.require(Arcade.client:FindFirstChild("Prompts"))
local quiet = false
Mock.task.spawn(function()
	while true do
		Mock.task.wait(0.2)
		quiet = quiet or (said("name=start") ~= nil and Prompts.quiet())
	end
end)
film({ "B1" }, 60)
check(late.data.built.claw and late.data.built.drop and late.data.built.zone4 and late.data.cannonTier > 0, "the whole row of machines is built:\n" .. table.concat(lines, "\n"))
check(said("done takes=1") and quiet, "and no prompt stands in the picture")
Mock.step(1)
check(not Prompts.quiet(), "the prompts come back after the shot")

Arcade.done("film crew")
