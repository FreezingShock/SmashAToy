-- Plays the bags on everyone's backs (server BagView): the bar runs to how full the bag is, a cell pops as the fill
-- reaches it, the bar throbs when there is no room left, and turning, bobbing and pulsing pieces move.
-- Only near the camera; on a slow device only your own bag moves by itself, and every bar still fills.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Models = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Models")
local BagModels = require(Models:WaitForChild("BagModels"))
local BagPose = require(Models:WaitForChild("BagPose"))

local Anim = require(script.Parent.Anim)
local Pace = require(script.Parent.Pace)

local BagFills = {}

local NEAR = 70 -- studs from the camera
local TICK, FAR_TICK = 1 / 60, 1 / 20 -- your own bag, and others
local FOLLOW = 9 -- how quickly the bar catches up
local HIDDEN = Vector3.one * 0.05

type Piece = { part: BasePart, joint: any, spec: any, rest: CFrame, size: Vector3, shown: number }
type Worn = { pieces: { Piece }, bar: any, scale: number, frame: CFrame, label: TextLabel?, words: string?, share: number, drawn: number, full: number, nextTick: number }

local worn: { [Instance]: Worn } = {}

local function read(model: Instance): Worn?
	local id, scale, frame = model:GetAttribute("Bag"), model:GetAttribute("Scale"), model:GetAttribute("Frame")
	if not id or not scale or not frame then
		return nil
	end
	local list, bar = BagModels.raw(id)
	local found = 0
	local made: Worn = { pieces = {}, bar = bar, scale = scale, frame = frame, label = nil, words = nil, share = model:GetAttribute("Fill") or 0, drawn = -1, full = 0, nextTick = 0 }
	for _, part in model:GetChildren() do
		local index = part:GetAttribute("Piece")
		local joint = part:FindFirstChild("Joint")
		if not index then
			continue
		elseif not joint then
			return nil -- still arriving
		end
		found += 1
		local spec = list[index]
		if spec.part == "pane" then
			made.label = part:FindFirstChild("Words", true) :: any
			continue
		end
		local rot = spec.rot or { 0, 0, 0 }
		local rest = CFrame.new(spec[2][1], spec[2][2], spec[2][3]) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		table.insert(made.pieces, {
			part = part :: BasePart, joint = joint, spec = spec, rest = rest,
			size = Vector3.new(spec[1][1], spec[1][2], spec[1][3]) * scale, shown = part.Transparency,
		})
	end
	return if made.label and found == model:GetAttribute("Pieces") then made else nil -- a piece left out now would stand still for good
end

local function draw(bag: Worn, share: number, t: number, moves: boolean)
	local changed, scale, bar = share ~= bag.drawn, bag.scale, bag.bar
	bag.drawn = share
	-- a full bar throbs
	local throb = if bag.full > 0 and moves then 1 + 0.07 * bag.full * math.sin(t * 9) else 1
	for _, piece in bag.pieces do
		local spec = piece.spec
		if not (changed and spec.part) and not (moves and (spec.anim or spec.part == "fill" and bag.full > 0)) then
			continue
		end
		local rest, size = piece.rest, piece.size
		if spec.part then
			local now = BagPose.size(spec, bar, share)
			local _, at = BagPose.filled(spec, bar, share)
			local empty = now[1] <= 0
			piece.part.Transparency = if empty then 1 else piece.shown
			size = if empty then HIDDEN else Vector3.new(now[1], now[2] * (if spec.part == "fill" then throb else 1), now[3]) * scale
			rest = CFrame.new(at[1], at[2], at[3]) * rest.Rotation
		end
		if spec.anim and moves then
			if spec.part == "cap" and spec.anim.at then -- what turns on the cap turns about where the cap is
				local anim = table.clone(spec.anim)
				anim.at = { anim.at[1] + bar.way * bar.w * share, anim.at[2], anim.at[3] }
				spec = { anim = anim }
			end
			local grown
			rest, grown = BagPose.moved(spec.anim, t, rest)
			size *= grown
		end
		piece.part.Size = size
		-- never its Transform: the Animator of the character sets that back every frame
		piece.joint.C0 = bag.frame * CFrame.new(rest.Position * scale) * rest.Rotation
	end
end

-- how a bag looks at a share and a moment, at once: for pictures of it
function BagFills.pose(model: Instance, share: number, t: number)
	local bag = worn[model] or read(model)
	if bag then
		worn[model] = bag
		bag.full = if share >= 1 then 1 else 0
		bag.drawn = -1
		draw(bag, share, t, true)
		if bag.label then
			bag.label.Text = model:GetAttribute("Words")
		end
	end
end

function BagFills.update(dt: number)
	for model in worn do
		if not model:IsDescendantOf(game) then
			worn[model] = nil
		end
	end
	local now, clock = os.clock(), Workspace:GetServerTimeNow()
	local eye, light = Workspace.CurrentCamera.CFrame.Position, Pace.light()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local model = character and character:FindFirstChild("BagOnBack")
		local root = character and character.PrimaryPart
		if not model or not root or (root.Position - eye).Magnitude > NEAR then
			continue
		end
		local mine = player == Players.LocalPlayer
		local bag = worn[model] or read(model)
		if not bag then
			continue
		elseif not worn[model] then
			worn[model] = bag
			draw(bag, bag.share, clock, true)
		end
		local since = now - (bag.nextTick - (if mine then TICK else FAR_TICK))
		if now < bag.nextTick then
			continue
		end
		bag.nextTick = now + (if mine then TICK else FAR_TICK)
		local goal = model:GetAttribute("Fill") or 0
		local said = model:GetAttribute("Words")
		if said ~= bag.words and bag.label then
			bag.words = said
			bag.label.Text = said
		end
		if math.abs(goal - bag.share) < 0.002 or Anim.reduced() then
			bag.share = goal
		else
			bag.share += (goal - bag.share) * math.min(1, math.min(math.max(since, dt), 0.2) * FOLLOW) -- a clamp errors on a slow frame
		end
		bag.full = if goal >= 1 and bag.share > 0.98 then 1 else 0
		draw(bag, bag.share, clock, not Anim.reduced() and (mine or not light))
	end
end

return BagFills
