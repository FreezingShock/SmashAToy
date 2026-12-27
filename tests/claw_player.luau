-- Plays the claw machine the way a person does, through the real client: walk up, pay, hold the
-- arrow keys, let the claw go, watch the dice or skip them, click through the reveal. Used by the other tests.
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local ClawPlayer = {}
ClawPlayer.__index = ClawPlayer

-- until the ticket, coin, capsule or fuse is in the machine and the game is on
local function inserted()
	Mock.step(Mock.require(Mock.game:GetService("ReplicatedStorage").Shared:FindFirstChild("Config")).Insert.Time)
end

local V, CF = roblox.Vector3, roblox.CFrame
local BEGIN = roblox.Enum.UserInputState.Begin

function ClawPlayer.new(player: any, plot: any)
	local self = setmetatable({ player = player, plot = plot, last = {}, pit = nil :: any }, ClawPlayer)
	local storage = Mock.game:GetService("ReplicatedStorage")
	storage:FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
		self.last[kind] = if kind == "state" then Mock.state else payload or true
		if kind == "pit" then
			self.pit = payload
		end
	end)
	-- the pit was sent on joining; walking in as a new client would get it again
	self.toServer = storage:FindFirstChild("ToServer")
	self.toServer:FireServer("ready")
	-- the dice only do something in the tests that ask for it
	Mock.require(storage.Shared:FindFirstChild("Drift")).roll = function(_, _, _, _, set)
		local cards = table.clone(self.cards or {})
		while #cards < set.count do
			table.insert(cards, 1, { id = "none" })
		end
		assert(#cards == set.count, "more cards asked for than dice: set save.diceCount")
		return cards
	end
	-- the light stops on the toy that was picked, unless a test asks for another: `self.light`
	local Claw = Mock.require(storage.Shared:FindFirstChild("Claw"))
	Claw.lit = function(shares)
		return self.light or table.find(shares, math.max(table.unpack(shares)))
	end
	Mock.step(0.2)
	assert(self.pit, "the server says what is in the machine")
	return self
end

function ClawPlayer.find(self, name: string): any
	-- the rarity machines along the walls have the same part names, so look in the played one first
	local machine = self.plot:FindFirstChild("ClawMachine")
	for _, d in if machine and name ~= "ClawMachine" then machine:GetDescendants() else {} do
		if d.Name == name then
			return d
		end
	end
	for _, d in self.plot:GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no " .. name)
end

-- every word on screen
function ClawPlayer.texts(self): string
	local out = {}
	for _, d in self.player:FindFirstChild("PlayerGui"):GetDescendants() do
		if d.ClassName == "TextLabel" or d.ClassName == "TextButton" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end

function ClawPlayer.playing(_): boolean
	return Mock.bound.Claw ~= nil
end

function ClawPlayer.press(_, key: string?)
	Mock.bound.Claw("Claw", BEGIN, if key then { KeyCode = roblox.Enum.KeyCode[key] } else nil)
end

-- waits until a paid play can be grabbed: its odds are on screen
function ClawPlayer.ready(self)
	Mock.step(1 / 30) -- the screen catches up with what was just lit
	for _ = 1, 2400 do -- five rare rolls take half a minute
		if not string.find(self:texts(), "ODDS...", 1, true) then
			return
		end
		Mock.step(1 / 30)
	end
	error("the odds never showed")
end

-- lets the claw go over a toy and sees the cards through, or skips them ("skip")
function ClawPlayer.drop(self, how: string?)
	Mock.step(0.5)
	self:ready()
	self:press()
	self:cardsHit(how)
end

function ClawPlayer.cardsHit(self, how: string?)
	Mock.step(0.1)
	assert(self.last.drift and not self.last.grab, "the cards come before the grab")
	if how == "skip" then
		Mock.step(0.4)
		self:press("F") -- quicker
		Mock.step(0.5)
		self:press("F") -- and on to the win
	end
	for _ = 1, 2400 do -- five rare rolls take half a minute
		if self.last.grab then
			break
		end
		Mock.step(1 / 60)
	end
	assert(self.last.grab, "the claw goes down after the cards")
end

-- walks up, opens the ODDS window from the stand and plays from it
function ClawPlayer.start(self, _tier: number?)
	self.last, self.picked = {}, nil
	local point = self:find("ClawMachine"):FindFirstChild("PromptPoint", true)
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("ClawOdds").Triggered:Fire(self.player)
	Mock.step(0.3)
	assert(self.last.openMachine, "machine menu opens")
	-- Roblox wants every chance on show before a play: each is behind one of the window's three tabs
	assert(string.find(self:texts(), "Chances are rounded", 1, true), "the window says how they are rounded")
	self:gui("Tab_dice").Activated:Fire()
	Mock.step(0.5)
	assert(string.find(self:texts(), "Pocket Change", 1, true), "so are the dice faces") -- every kind of die has it
	self:gui("Tab_traits").Activated:Fire()
	Mock.step(0.5)
	if Mock.state.luck.claw.trait > 1 then -- a potion or the rebirth tree
		assert(string.find(self:texts(), "Your luck is up", 1, true) and not string.find(self:texts(), "1 in 8,000", 1, true), "with this player's own chances")
	else
		assert(string.find(self:texts(), "1 in 8,000", 1, true), "with the rarest trait spelled out")
	end
	self:gui("Play").Activated:Fire()
	Mock.step(0.3)
	inserted()
	assert(self.last.aim, "aim phase starts")
	assert(self.player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "character is held still while playing")
end

-- walks up to Toy Drop and drops a capsule; the chute sweeps after it
function ClawPlayer.startDrop(self)
	self.last = {}
	local point = self:find("DropMachine"):FindFirstChild("PromptPoint", true)
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("DropOdds").Triggered:Fire(self.player)
	Mock.step(0.3)
	self:gui("Play").Activated:Fire()
	Mock.step(0.3)
	inserted()
	assert(self.last.dropAim, "the drop starts")
end

function ClawPlayer.startCannon(self)
	self.last = {}
	local point = self:find("CannonMachine"):FindFirstChild("PromptPoint", true)
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("CannonOdds").Triggered:Fire(self.player)
	Mock.step(0.3)
	self:gui("Play").Activated:Fire()
	Mock.step(0.3)
	inserted()
	assert(self.last.cannonAim, "the round starts")
end

-- walks the lit pick, with the keys, to the toy nearest a spot of the machine
function ClawPlayer.steer(self, x: number, z: number)
	local Claw = Mock.require(Mock.game:GetService("ReplicatedStorage").Shared:FindFirstChild("Claw"))
	local toys = self.pit.toys
	local want = Claw.nearest(toys, x, z)
	-- the shortest way there from the toy that is lit
	self.picked = self.picked or Claw.favorite(Mock.require(Mock.game:GetService("ReplicatedStorage").Shared:FindFirstChild("Economy")), toys, self.pit.tier)
	local keys = { W = { 0, -1 }, S = { 0, 1 }, A = { -1, 0 }, D = { 1, 0 } }
	local paths, open = { [self.picked] = {} }, { self.picked }
	while #open > 0 and not paths[want] do
		local from = table.remove(open, 1)
		for key, way in keys do
			local to = Claw.step(toys, from, way[1], way[2])
			if not paths[to] then
				paths[to] = table.clone(paths[from])
				table.insert(paths[to], key)
				table.insert(open, to)
			end
		end
	end
	for _, key in paths[want] do
		self:press(key)
		Mock.step(0.05)
	end
	self.picked = want
	Mock.step(0.5)
end

-- the mouse over a place in the world
function ClawPlayer.hover(_, at: any)
	local point = Mock.workspace.CurrentCamera:WorldToScreenPoint(at)
	Mock.game:GetService("UserInputService").InputChanged:Fire({
		UserInputType = roblox.Enum.UserInputType.MouseMovement,
		Position = V.new(point.X, point.Y, 0),
	})
end

function ClawPlayer.gui(self, name: string): any
	for _, d in self.player:FindFirstChild("PlayerGui"):GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no " .. name .. " on screen")
end

-- a left click on a place in the world
function ClawPlayer.click(self, at: any)
	local point = Mock.workspace.CurrentCamera:WorldToScreenPoint(at)
	local input = { UserInputType = roblox.Enum.UserInputType.MouseButton1, Position = V.new(point.X, point.Y, 0) }
	self:gui("Zone").InputBegan:Fire(input)
	Mock.game:GetService("UserInputService").InputEnded:Fire(input)
end

-- the claw goes down, bites and lifts the toy
function ClawPlayer.lift(self)
	assert(self.last.result, "the toy is won as soon as the claw goes down")
	Mock.step(2)
end

-- client/ClawGame, however the test loaded the client
function ClawPlayer.game(self): any
	local Game = Mock.require(Mock.client:FindFirstChild("ClawGame"))
	return Game
end

-- on to the reveal in the claw's hand, once all its words stand
function ClawPlayer.shown(self)
	local Game = ClawPlayer.game(self)
	for _ = 1, 200 do
		if Game.revealed() then
			return
		end
		Mock.step(0.05)
	end
	error("the won toy was never shown")
end

-- one whole game; returns the server's result
function ClawPlayer.play(self, tier: number): any
	self:start(tier)
	local spot = 8
	local prize = self.pit.toys[spot]
	self:steer(prize.x, prize.z)
	self:drop()
	assert(self.last.grab and self.last.grab.index == spot, "the claw takes the toy that was picked")
	self:shown()
	assert(self.last.result.id == prize.id, "the toy that was grabbed is the toy that is won")
	assert(string.find(self:texts(), "Smash Value", 1, true), "the reveal says what the toy is worth")
	Mock.step(0.35)
	self:press() -- it goes to its place by itself; this sends it off sooner
	-- the claw takes the toy to its place first
	for _ = 1, 100 do
		if not self:playing() then
			break
		end
		Mock.step(0.05)
	end
	assert(not self:playing(), "a click after the reveal leaves the machine")
	assert(self.player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16, "controls are restored")
	assert(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Custom, "the camera is given back")
	return self.last.result
end

return ClawPlayer
