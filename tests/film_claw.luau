-- lune run tests/film_claw
-- The film kit plays a whole claw game by itself, up to the reveal, and leaves the machine free for the
-- next take. The rest of the kit: tests/film.luau.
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

film({ "C1" }, 200)
check(said("value=reveal") and said("name=shown"), "the claw plays itself to the reveal:\n" .. table.concat(lines, "\n"))
check(said("done takes=1"), "and the take is good")
for _ = 1, 100 do
	Mock.step(0.1, 1 / 30)
end
local Claw = Mock.require(Arcade.client:FindFirstChild("ClawGame"))
check(not Claw.phase(), "the machine's screen has closed")
check(not string.find(tostring(run("preset", "mid")), "ERROR", 1, true), "and the server knows the game is over")

-- the toy the claw won is the toy that gets smashed. The claw can win one far rarer than the machine, which
-- takes more hits than this shot has, so here such a toy is no tougher than the machine's own.
Mock.require(Arcade.shared:FindFirstChild("Economy")).Pool.ease = 1
film({ "C2", "S9" }, 200)
local prize = string.match(said("prize shot=C2") or "", "toy=([%w_]+)")
check(prize and prize ~= "none", "the claw says what it won:\n" .. table.concat(lines, "\n"))
check(said(`name=finish value={prize}`), "and the next shot smashes that one:\n" .. table.concat(lines, "\n"))

-- the dice shot hides the machine's own screen until the reveal
local ClawHud = Mock.require(Arcade.client:FindFirstChild("ClawHud"))
local dark, lit = false, false
Mock.task.spawn(function()
	while true do
		Mock.task.wait(0.1)
		local page, phase = ClawHud.page(), Claw.phase()
		if page and said("name=start") and not said("name=end") then
			dark = dark or (phase == "drift" and not page.Visible)
			lit = lit or (phase == "reveal" and page.Visible)
		end
	end
end)
film({ "C7" }, 200)
check(said("value=drift") and said("name=shown"), "the dice are thrown and the toy is shown:\n" .. table.concat(lines, "\n"))
check(dark and lit, "the panels are away for the dice and back for the reveal")

Arcade.done("claw film")
