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
	Mock.step(0.2)
	assert(self.pit, "the server says what is in the machine")
	return self
end

function ClawPlayer.find(self, name: string): any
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

function ClawPlayer.press(_)
	Mock.bound.Claw("Claw", BEGIN)
end

-- walks up, opens the menu and pays for a game
function ClawPlayer.start(self, tier: number?)
	local skip = (tier or 1) - 1 -- the shelves are listed from Common up
	self.last = {}
	local point = self:find("PromptPoint")
	self.player.Character:FindFirstChild("HumanoidRootPart").CFrame = CF.new(point.Position + V.new(0, 2, 0))
	point:FindFirstChild("Claw").Triggered:Fire(self.player)
	Mock.step(0.3)
	assert(self.last.openMachine, "machine menu opens")
	assert(string.find(self:texts(), "1 in 3,000", 1, true), "trait odds are on show where you play")
	for _, d in self.player:FindFirstChild("PlayerGui"):GetDescendants() do
		if d.ClassName == "TextButton" then
			for _, label in d:GetDescendants() do
				if label.ClassName == "TextLabel" and string.find(label.Text or "", "^PLAY [%dF]") then
					skip -= 1
					if skip == -1 then
						d.Activated:Fire()
						Mock.step(0.6)
					end
				end
			end
		end
	end
	assert(self.last.aim, "aim phase starts")
	assert(self.player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 0, "character is held still while playing")
end

-- holds the keys until the claw hangs over a spot of the machine
function ClawPlayer.steer(self, x: number, z: number)
	local trolley, origin = self:find("Trolley"), self:find("ClawMachine"):GetAttribute("Origin")
	for _ = 1, 600 do
		local at = origin:PointToObjectSpace(trolley.Position)
		local dx, dz = x - at.X, z - at.Z
		if math.abs(dx) < 0.2 and math.abs(dz) < 0.2 then
			break
		end
		-- let go a little early, as the claw glides to a stop, then tap for the last bit
		local near = math.abs(dx) <= 0.5 and math.abs(dz) <= 0.5
		local slack = if near then 0.1 else 0.5
		Mock.keys = { D = dx > slack, A = dx < -slack, S = dz > slack, W = dz < -slack }
		Mock.step(1 / 60)
		if near then
			Mock.keys = {}
			Mock.step(1 / 60)
		end
	end
	Mock.keys = {}
	Mock.step(0.3)
end

-- presses on every target (`skill`) or never, until the server has graded the grab
function ClawPlayer.squeeze(self, skill: boolean)
	for _, target in self.last.grab.targets do
		while Mock.now < target - 0.005 do
			Mock.step(1 / 60)
		end
		if skill then
			self:press()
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
	self:press()
	Mock.step(0.2)
	assert(self.last.grab and self.last.grab.index == spot, "the claw takes the toy it is over")
	self:squeeze(skill)
	assert(self.last.result.id == prize.id, "the toy that was grabbed is the toy that is won")
	-- skip the flight, then leave
	self:press()
	Mock.step(0.8)
	assert(string.find(self:texts(), "Worth if fully smashed", 1, true), "the reveal says what the toy is worth")
	self:press()
	Mock.step(0.2)
	assert(not self:playing(), "a click after the reveal leaves the machine")
	assert(self.player.Character:FindFirstChildOfClass("Humanoid").WalkSpeed == 16, "controls are restored")
	assert(Mock.workspace.CurrentCamera.CameraType == roblox.Enum.CameraType.Custom, "the camera is given back")
	return self.last.result
end

return ClawPlayer
