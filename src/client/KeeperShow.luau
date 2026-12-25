-- A Keeper on the smash pad: its blocks fly in and stack up from the feet when it comes back, and over
-- the empty pad stands how long that will be. Only this screen moves the blocks, like client/React.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Keepers = require(Shared:WaitForChild("Keepers"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local NameTags = require(script.Parent.NameTags)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)

local KeeperShow = {}

local SECONDS = Config.Keepers.Rebuild
local FLY = 0.55 -- seconds one block is on its way
local RING = 11 -- studs from the middle where they start
local FAR = 120
local NAME_NEAR = 24 -- studs from the pad

type Block = { part: BasePart, from: CFrame, home: CFrame, after: number }
type Build = { model: Instance, start: number, blocks: { Block }, parts: { BasePart }, frames: { CFrame }, notes: number }
local builds: { [Instance]: Build } = {}
local state: any = nil
local sign: BillboardGui? = nil
local nameLabel: any, timeLabel: any = nil, nil

local function begin(model: Instance, start: number)
	local floor, body = model:GetAttribute("Floor") :: CFrame?, model:FindFirstChild("Body")
	if not floor or not body then
		return
	end
	local blocks, parts, frames, top = {}, {}, {}, 1
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") then
			top = math.max(top, floor:PointToObjectSpace(part.Position).Y)
		end
	end
	local random = Random.new(7)
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") then
			local own = floor:PointToObjectSpace(part.Position)
			local turn = math.atan2(own.Z, own.X) + random:NextNumber(-0.7, 0.7)
			local out = RING * random:NextNumber(0.6, 1)
			local from = floor * CFrame.new(math.cos(turn) * out, random:NextNumber(0.2, 1), math.sin(turn) * out)
				* CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
			table.insert(blocks, { part = part, from = from, home = part.CFrame, after = own.Y / top * (SECONDS - FLY) })
			table.insert(parts, part)
			table.insert(frames, from)
		end
	end
	if #blocks > 0 then
		builds[model] = { model = model, start = start, blocks = blocks, parts = parts, frames = frames, notes = 0 }
	end
end

local function finish(build: Build)
	for i, block in build.blocks do
		build.frames[i] = block.home
	end
	Workspace:BulkMoveTo(build.parts, build.frames, Enum.BulkMoveMode.FireCFrameChanged)
	builds[build.model] = nil
end

local function step(build: Build, now: number)
	local age = now - build.start
	if age >= SECONDS or not build.model.Parent then
		finish(build)
		return
	end
	for i, block in build.blocks do
		local t = math.clamp((age - block.after) / FLY, 0, 1)
		local along = 1 - (1 - t) ^ 3
		build.frames[i] = block.from:Lerp(block.home, along) + Vector3.new(0, math.sin(t * math.pi) * 2.5, 0)
	end
	Workspace:BulkMoveTo(build.parts, build.frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- a rising row of ticks as it stacks up
	local note = math.floor(age / 0.16)
	if note > build.notes then
		build.notes = note
		Fx.play("coin_tick", 0.8 + note * 0.07, nil, 0.6)
	end
end

-- toys that the server put down a moment ago; an older one already stands
local function look()
	local factories = Workspace:FindFirstChild("Factories")
	local now = Workspace:GetServerTimeNow()
	for _, plot in if factories then factories:GetChildren() else {} do
		local folder = plot:FindFirstChild("Toy")
		local model = folder and folder:FindFirstChildOfClass("Model")
		local start = model and model:GetAttribute("Rebuild")
		if model and start then
			model:SetAttribute("Rebuild", nil) -- on this screen only: it is being shown
			local floor = model:GetAttribute("Floor")
			local near = floor and (floor.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude < FAR
			if near and now - start < SECONDS and not Anim.reduced() then
				begin(model, start)
			end
		end
	end
end

-- the wait, over the player's own empty pad ------------------------------------------------------

local function makeSign(): BillboardGui
	local holder = Instance.new("Part")
	holder.Name = "KeeperSign"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.Transparency = true, false, false, false, 1
	holder.Size = Vector3.one
	holder.Parent = Workspace
	local gui = Instance.new("BillboardGui")
	gui.Name = "Wait"
	gui.Size, gui.MaxDistance, gui.LightInfluence = UDim2.fromScale(9, 3), 70, 0
	gui.Enabled = false
	gui.Parent = holder
	nameLabel = Ui.text({ Name = "Name", Size = UDim2.fromScale(1, 0.4), FontFace = Theme.Fonts.name, TextScaled = true, Text = "", Parent = gui })
	timeLabel = Ui.text({ Name = "Time", Position = UDim2.fromScale(0, 0.4), Size = UDim2.fromScale(1, 0.6), FontFace = Theme.Fonts.value, TextScaled = true,
		TextColor3 = Theme.Colors.gold, Text = "", Parent = gui })
	Theme.outline(nameLabel, nil, 0.12)
	Theme.outline(timeLabel, nil, 0.12)
	return gui
end

-- the player's own name steps aside near the pad, or it stands in front of the seconds
local hidden: BillboardGui? = nil
local function clearName(on: boolean)
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	local plate = head and head:FindFirstChild("PlayerPlate") :: BillboardGui?
	local cover = if on and head and ((head.Position - state.pad) * Vector3.new(1, 0, 1)).Magnitude < NAME_NEAR then plate else nil
	if hidden and hidden ~= cover then
		NameTags.cover(hidden, false)
	end
	if cover then
		NameTags.cover(cover, true)
	end
	hidden = cover
end

local function wait()
	local keeper = state and state.keepers and state.keepers[state.keeperOut] and Keepers.get(state.keeperOut)
	local left = if keeper then math.ceil(state.keeperClock - Workspace:GetServerTimeNow()) else 0
	local on = left > 0 and not state.toy and not state.playing and #state.stash == 0
	if on and not sign then
		sign = makeSign()
	end
	if not sign then
		return
	end
	sign.Enabled = on
	clearName(on)
	if on then
		(sign.Parent :: BasePart).Position = state.pad + Vector3.new(0, 7, 0)
		nameLabel.Text = `{(keeper :: any).name} is rebuilding`
		timeLabel.Text = `{left}s`
	end
end

function KeeperShow.setState(new: any)
	state = new
end

function KeeperShow.init()
	local since = 0
	RunService.RenderStepped:Connect(function(dt: number)
		since += dt
		look()
		local now = Workspace:GetServerTimeNow()
		for _, build in builds do
			step(build, now)
		end
		if since >= 0.25 then
			since = 0
			wait()
		end
	end)
end

-- for the tests: how many are being put together
function KeeperShow.building(): number
	local count = 0
	for _ in builds do
		count += 1
	end
	return count
end

return KeeperShow
