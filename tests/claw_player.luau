-- Plays the claw machine the way a person does, through the real client: walk up, pay, hold the
-- arrow keys, press when the ring closes, skip through the reveal. Used by the other tests.
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local ClawPlayer = {}
ClawPlayer.__index = ClawPlayer

local V, CF = roblox.Vector3, roblox.CFrame
local BEGIN = roblox.Enum.UserInputState.Begin

function ClawPlayer.new(player: any, plot: any)
	local self = setmetatable({ player = player, plot = plot, last = {}, pit = nil :: any }, ClawPlayer)
	local storage = Mock.game:GetService("ReplicatedStorage")
	storage:FindFirstChild("ToClient").OnClientEvent:Connect(function(kind, payload)
		self.last[kind] = payload or true
		if kind == "pit" then
			self.pit = payload
		end
	end)
	-- the pit was sent on joining; walking in as a new client would get it again
	self.toServer = storage:FindFirstChild("ToServer")
	self.toServer:FireServer("ready")
	-- the arrows only move the claw in the tests that ask for some
	Mock.require(storage.Shared:FindFirstChild("Drift")).roll = function()
		return self.cards or table.create(4, { way = "none", gold = false })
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

-- lets the claw go over a toy and sees the arrows through: `how` is "brace", "half" (braces
-- every second card), "skip" or nothing
function ClawPlayer.drop(self, how: string?)
	self:press()
	self:arrows(how)
end

function ClawPlayer.arrows(self, how: string?)
	Mock.step(0.1)
	local drift = self.last.drift
	assert(drift and not self.last.grab, "the arrows come before the grab")
	if how == "skip" then
		Mock.step(0.8)
		self:press("F")
	elseif how == "brace" or how == "half" then
		for i, hit in drift.hits do
			while Mock.now < hit - 0.02 do
				Mock.step(1 / 60)
			end
			if drift.cards[i].way ~= "none" and (how == "brace" or i % 2 == 0) then
				self:press()
			end
		end
	end
	for _ = 1, 400 do
		if self.last.grab then
			break
		end
		Mock.step(1 / 60)
	end
	assert(self.last.grab, "the claw goes down after the arrows")
end

-- walks up, opens the menu and pays for a game
function ClawPlayer.start(self, tier: number?)
	self.last = {}
	local point = self:find("ClawMachine"):FindFirstChild("PromptPoint", true)
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("Claw").Triggered:Fire(self.player)
	Mock.step(0.3)
	assert(self.last.openMachine, "machine menu opens")
	self:gui("Shelf" .. (tier or 1)).Activated:Fire()
	Mock.step(0.1)
	-- Roblox wants every chance on show before a play
	local function button(text: string)
		for _, d in self.player:FindFirstChild("PlayerGui"):GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text == text then
				return d.Parent.Parent
			end
		end
		error("no button " .. text)
	end
	button("ODDS").Activated:Fire()
	Mock.step(0.1)
	assert(string.find(self:texts(), "Gold arrow", 1, true), "so are the arrow cards")
	assert(string.find(self:texts(), "1 in 4,000", 1, true) and string.find(self:texts(), "0.025%", 1, true) and string.find(self:texts(), "Chances are rounded", 1, true), "trait odds are one press away")
	button("TOYS").Activated:Fire()
	Mock.step(0.1)
	self:gui("Play").Activated:Fire()
	Mock.step(0.6)
	assert(self.last.aim, "aim phase starts")
	assert(self.player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "character is held still while playing")
end

-- walks up to Toy Drop and drops a capsule; the chute sweeps after it
function ClawPlayer.startDrop(self)
	self.last = {}
	local point = self:find("DropMachine"):FindFirstChild("PromptPoint", true)
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("Drop").Triggered:Fire(self.player)
	Mock.step(0.3)
	self:gui("Play").Activated:Fire()
	Mock.step(0.3)
	assert(self.last.dropAim, "the drop starts")
end

function ClawPlayer.startCannon(self)
	self.last = {}
	local point = self:find("CannonMachine"):FindFirstChild("PromptPoint", true)
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("Cannon").Triggered:Fire(self.player)
	Mock.step(0.3)
	self:gui("Play").Activated:Fire()
	Mock.step(0.3)
	assert(self.last.cannonAim, "the round starts")
end

-- holds the keys until the claw hangs over a spot of the machine
function ClawPlayer.steer(self, x: number, z: number)
	local trolley, origin = self:find("Trolley"), self:find("ClawMachine"):GetAttribute("Origin")
	for _ = 1, 900 do
		local at = origin:PointToObjectSpace(trolley.Position)
		local dx, dz = x - at.X, z - at.Z
		local near = math.abs(dx) <= 0.5 and math.abs(dz) <= 0.5
		if math.abs(dx) < 0.1 and math.abs(dz) < 0.1 then
			break
		end
		-- let go a little early, as the claw glides to a stop, then tap for the last bit
		local slack = if near then 0.08 else 0.5
		Mock.keys = { D = dx > slack, A = dx < -slack, S = dz > slack, W = dz < -slack }
		Mock.step(1 / 60)
		if near then
			Mock.keys = {}
			Mock.step(0.25)
		end
	end
	Mock.keys = {}
	Mock.step(0.3)
end

-- where the board's first circle or knob is on the page, and how many pixels a board unit is
local function spot(): (any, number)
	local K, screen = Mock.require(Mock.game:GetService("ReplicatedStorage").Shared:FindFirstChild("Config")).Claw, nil
	for _, d in Mock.localPlayer:FindFirstChild("PlayerGui"):GetDescendants() do
		screen = if d.Name == "Grip" then d else screen
	end
	assert(screen, "the board is up")
	local first = assert(screen:FindFirstChild("Dot1") or screen:FindFirstChild("Knob"), "something to press")
	local view = Mock.workspace.CurrentCamera.ViewportSize
	local unit = if view.Y < 500 then K.BoardUnit.compact else K.BoardUnit.wide
	return first.Position, unit
end

function ClawPlayer.touch(self, kind: string, at: any)
	local Enum = roblox.Enum
	self.finger = if kind == "Began" then { UserInputType = Enum.UserInputType.MouseButton1 } else self.finger
	local scale = 1
	for _, d in self.player:FindFirstChild("PlayerGui"):GetDescendants() do
		scale = if d.ClassName == "UIScale" and d.Name ~= "AnimScale" and d.Parent.ClassName ~= "TextButton" then d.Scale else scale
	end
	self.finger.Position = V.new(at.X * scale, at.Y * scale, 0)
	if kind == "Began" then
		self:gui("Zone").InputBegan:Fire(self.finger)
	else
		Mock.game:GetService("UserInputService")["Input" .. kind]:Fire(self.finger)
	end
end

function ClawPlayer.gui(self, name: string): any
	for _, d in self.player:FindFirstChild("PlayerGui"):GetDescendants() do
		if d.Name == name then
			return d
		end
	end
	error("no " .. name .. " on screen")
end

local function waitUntil(time: number)
	while Mock.now < time do
		Mock.step(1 / 60)
	end
end

local Play = {}
-- `pace` is how long each circle takes, or how fast the drag goes in board units a second
function Play.rings(self, grab)
	for _, target in grab.targets do
		waitUntil(target - 0.005)
		self:press()
	end
end
function Play.dots(self, grab, pace: number?)
	waitUntil(grab.begins + 0.02)
	local home, unit = spot()
	for _, dot in grab.dots do
		waitUntil(Mock.now + (pace or 0.5))
		local x = home.X.Offset + (dot[1] - grab.dots[1][1]) * unit
		local y = home.Y.Offset + (dot[2] - grab.dots[1][2]) * unit
		self:touch("Began", roblox.Vector2.new(x, y))
		Mock.step(1 / 60)
		self:touch("Ended", roblox.Vector2.new(x, y))
	end
end
function Play.path(self, grab, pace: number?)
	waitUntil(grab.begins + 0.3)
	local home, unit = spot()
	local first = grab.path[1]
	local function at(point)
		return roblox.Vector2.new(home.X.Offset + (point[1] - first[1]) * unit, home.Y.Offset + (point[2] - first[2]) * unit)
	end
	self:touch("Began", at(first))
	Mock.step(1 / 60)
	for i = 2, #grab.path do
		local a, b = grab.path[i - 1], grab.path[i]
		local length = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
		local steps = math.max(1, math.round(length / (pace or 2) * 60))
		for n = 1, steps do
			self:touch("Changed", at({ a[1] + (b[1] - a[1]) * n / steps, a[2] + (b[2] - a[2]) * n / steps }))
			Mock.step(1 / 60)
		end
	end
	self:touch("Ended", at(grab.path[#grab.path]))
end

-- plays the timing game well (`skill`) or not at all, until the server has graded the grab
function ClawPlayer.squeeze(self, skill: boolean, pace: number?)
	local grab = self.last.grab
	if skill then
		Play[grab.kind](self, grab, pace)
	else
		local ends = { rings = 1.2, dots = grab.count * 1.6 + 0.5, path = 9 }
		-- stop as soon as the server has graded it, or a short round's reveal plays out before the skip
		local last = (grab.targets[#grab.targets] or grab.begins) + ends[grab.kind]
		while Mock.now < last and not self.last.result do
			Mock.step(1 / 60)
		end
	end
	Mock.step(1.6)
	assert(self.last.result, "round ends with a result")
end

-- one whole game; returns the server's result
function ClawPlayer.play(self, tier: number, skill: boolean): any
	self:start(tier)
	assert(self.pit.tier == tier, "the machine holds the rarity that was picked")
	local spot = 8
	local prize = self.pit.toys[spot]
	self:steer(prize.x, prize.z)
	self:drop()
	assert(self.last.grab and self.last.grab.index == spot, "the claw takes the toy it is over")
	self:squeeze(skill)
	assert(self.last.result.id == prize.id, "the toy that was grabbed is the toy that is won")
	-- skip the flight, then leave. A short reveal may already be over, and then one press would leave.
	if not string.find(self:texts(), "TO CONTINUE", 1, true) then
		self:press()
		Mock.step(0.8)
	end
	assert(string.find(self:texts(), "If fully smashed", 1, true), "the reveal says what the toy is worth")
	self:press()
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
