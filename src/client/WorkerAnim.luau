-- Plays Roblox's own R6 animations on a worker: the ones every R6 player walks, stands and dances with.
-- Attacks are laid over these by client/Attack, as they are on a player.
--
--   local anim = WorkerAnim.new(model)     the model has to be in Workspace already
--   anim:play("walk", 1.2)                 an act of server/Crew, and how fast
--   anim:hold(true)                        an arm out for the weapon it carries
local WorkerAnim = {}
WorkerAnim.__index = WorkerAnim

-- made by Roblox; the ids of the standard R6 Animate script
local IDS = {
	idle = 180435571, walk = 180426354, hold = 182393478, sit = 178130996,
	fall = 180436148, wave = 128777973, cheer = 129423030, laugh = 129423131, point = 128853357, dance = 182435998, dance2 = 182491037,
}
local ONCE = { wave = true, cheer = true, laugh = true, point = true } -- short ones: played again after a pause
local PAUSE = 1.1
-- what a worker does with its hands at a machine or over a part: reaching out
local ACTS = { fight = "idle", play = "point", sweep = "point" }

WorkerAnim.Walk = 16 -- the walk animation's own pace, studs a second
WorkerAnim.Ids = IDS

local assets: { [string]: Animation } = {}
local function assetOf(name: string): Animation
	local found = assets[name]
	if not found then
		found = Instance.new("Animation")
		found.AnimationId = `rbxassetid://{(IDS :: any)[name]}`
		assets[name] = found
	end
	return found
end

function WorkerAnim.new(model: Model): any
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return setmetatable({ animator = humanoid and humanoid:FindFirstChildOfClass("Animator"), tracks = {}, name = "", again = 0, holding = false }, WorkerAnim)
end

function WorkerAnim.track(self, name: string): AnimationTrack?
	local track = self.tracks[name]
	if track == nil and self.animator then
		local ok, made = pcall(function()
			return self.animator:LoadAnimation(assetOf(name))
		end)
		track = if ok then made else false
		if track then
			track.Priority = if name == "wave" then Enum.AnimationPriority.Action elseif name == "hold" then Enum.AnimationPriority.Movement elseif name == "idle" then Enum.AnimationPriority.Idle
				else Enum.AnimationPriority.Core
			track.Looped = not ONCE[name]
		end
		self.tracks[name] = track
	end
	return track or nil
end

function WorkerAnim.play(self, act: string, pace: number?)
	local name: string = ACTS[act] or act
	if not (IDS :: any)[name] then
		name = "idle"
	end
	if name == self.name then
		local track = self.tracks[name]
		if track and pace and self.pace ~= pace then
			self.pace = pace
			track:AdjustSpeed(pace)
		end
		-- the short ones start over, with a breath between
		if track and ONCE[name] and not track.IsPlaying and os.clock() > self.again then
			track:Play(0.15)
			self.again = os.clock() + track.Length + PAUSE
		end
		return
	end
	local old = self.tracks[self.name]
	if old then
		old:Stop(0.2)
	end
	self.name, self.pace = name, pace
	local track = self:track(if act == "dance" and math.random() < 0.5 then "dance2" else name)
	self.tracks[name] = track
	if track then
		track:Play(0.2, 1, pace or 1)
		self.again = os.clock() + track.Length + PAUSE
	end
end

function WorkerAnim.hold(self, holding: boolean)
	if self.holding ~= holding then
		self.holding = holding
		local track = self:track("hold")
		if track and holding then
			track:Play(0.1)
		elseif track then
			track:Stop(0.1)
		end
	end
end

return WorkerAnim
