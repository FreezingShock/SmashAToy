-- lune run tests/final_smash
-- The blow that finishes a toy, through the real client and server: the screen slows and then catches up, the
-- camera cuts to the drops and gives the view back, every drop is lit, and none of it happens to a
-- player who was not attacking or has switched the camera off.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local saves = require("./saves")

local V, CF = roblox.Vector3, roblox.CFrame
local check, load = Arcade.check, Arcade.load
local Tools, Rules, Shot, AttackPose = load("Tools"), load("Rules"), load("CombatShot"), load("AttackPose")

local owned = {}
for _, tool in Tools.List do
	owned[tool.id] = true
end
saves.put(Arcade.USER, { Data = { version = Rules.VERSION, coins = 0, starter = true, tier = 1, won = {}, upgrades = {}, tools = owned,
	pad = { id = "world_tree", mult = 1, removed = 0, size = "colossal" } },
	MetaData = { SessionLoadCount = 0, ProfileCreateTime = 0, MetaTags = {} }, GlobalUpdates = { 0, {} } })
local ToyPad = Mock.require(Arcade.server:FindFirstChild("ToyPad"))
local set, session, worldTree = ToyPad.set, nil, nil
ToyPad.set = function(s, toy, ...)
	session, worldTree = s, toy
	return set(s, toy, ...)
end
local game = Arcade.start()
game.enter()
local character, root, humanoid, backpack = game.character, game.rootPart, game.humanoid, game.backpack
local pad = game.find("PadTop").Position
local Client = Arcade.client
local Cam, Settings, Anim = Mock.require(Client:FindFirstChild("CombatCam")), Mock.require(Client:FindFirstChild("Settings")),
	Mock.require(Client:FindFirstChild("Anim"))
local lens = Mock.workspace.CurrentCamera
local Type = roblox.Enum.CameraType

-- rays are the real ones, unless a check below makes up a wall
local cast = rawget(Mock.workspace, "_props").Raycast
local wall = nil
rawget(Mock.workspace, "_props").Raycast = function(self, from, along, params)
	if wall then
		return wall(from, along)
	end
	return cast(self, from, along, params)
end

-- Roblox's camera, near enough: it turns from wherever the camera looks now, and follows the player
local zoom, drag = 13, 0
local function ownView()
	local way = CF.Angles(0, drag, 0):VectorToWorldSpace(lens.CFrame.LookVector)
	local head = root.Position + V.new(0, 1.5, 0)
	return CF.lookAt(head - way * zoom, head)
end
Mock.game:GetService("RunService"):BindToRenderStep("Roblox", 200, function()
	if lens.CameraType ~= Type.Scriptable then
		lens.CFrame = ownView()
	end
end)
local SlowMo, PileGlow, Voxels = Mock.require(Client:FindFirstChild("SlowMo")), Mock.require(Client:FindFirstChild("PileGlow")),
	Mock.require(Client:FindFirstChild("Voxels"))
local Loose = Mock.require(Arcade.server:FindFirstChild("Loose"))

-- Roblox's camera, near enough: it keeps its place behind the player
local function ownView()
	local head = root.Position + V.new(0, 1.5, 0)
	return CF.lookAt(head - lens.CFrame.LookVector * 13, head)
end
Mock.game:GetService("RunService"):BindToRenderStep("Roblox", 200, function()
	if lens.CameraType ~= Type.Scriptable then
		lens.CFrame = ownView()
	end
end)

local function hold(id: string)
	humanoid:UnequipTools()
	for _, held in character:GetChildren() do
		if held:IsA("Tool") then
			held.Parent = backpack
		end
	end
	if Tools.get(id).bare then
		return Arcade.fists()
	end
	local item = backpack:FindFirstChild(Tools.get(id).name)
	item.Parent = character
	return item
end
local hammer = hold("hammer")
local function stand(size: string?)
	Mock.step(6, 1 / 60)
	ToyPad.set(session, worldTree, 1, 0, nil, size or "tiny")
	root.CFrame = CF.lookAt(pad + V.new(0, 1.8, 16.5), pad + V.new(0, 1.8, 0))
	lens.CameraType, lens.FieldOfView = Type.Custom, 70
	lens.CFrame = CF.lookAt(root.Position + V.new(3, 7, 11), root.Position + V.new(0, 1.5, 0))
	Mock.step(1, 1 / 60)
end
local function swing()
	hammer.Activated:Fire()
	Mock.step(1, 1 / 60)
	hammer.Deactivated:Fire()
	Mock.step(0.2, 1 / 60)
end
local function barHeight(): number
	local gui = game.player:FindFirstChild("PlayerGui"):FindFirstChild("FinalSmash")
	local bar = gui and gui:FindFirstChild("Bar")
	return if bar and bar.Visible then bar.Size.Y.Scale else 0
end

-- the finishing blow, with a post standing between the camera and the pad
local plot
for _, each in Mock.workspace:FindFirstChild("Factories"):GetChildren() do
	local conveyor = each:FindFirstChild("Conveyor")
	if conveyor and (conveyor:GetAttribute("Frame").Position - pad).Magnitude < 60 then
		plot = each
	end
end
local post = Mock.Instance.new("Part", plot:FindFirstChild("Conveyor"))
post.Size = V.new(40, 40, 0.5) -- broad: a wall stays
post.CFrame = CF.new(pad + V.new(0, 5, 0))
post.LocalTransparencyModifier = 0
post.CanQuery, post.CanCollide = false, false -- as a sign: the camera's own rays pass it
local rail = Mock.Instance.new("Part", plot:FindFirstChild("Conveyor"))
rail.LocalTransparencyModifier = 0
rail.CanQuery, rail.CanCollide = false, false
rail.Size = V.new(0.5, 40, 0.5)
rail.CFrame = CF.new(pad + V.new(8, 3, 0))
stand()
swing()
ToyPad.finish(session)
for _ = 1, 12 do
	Mock.step(0.02, 1 / 60)
	rail.CFrame = CF.new(lens.CFrame.Position:Lerp(pad, 0.5)) -- right in the line of sight
end
check(rail.LocalTransparencyModifier == 1, "a post in the way goes see-through")
check(post.LocalTransparencyModifier == 0, "a wall does not")
Mock.step(0.3, 1 / 60)
check(SlowMo.rate() < 0.5, `the screen slows down, {SlowMo.rate()}`)
local lying = Voxels.stats().pieces
check(lying > 1, "there are drops to show")
check(Cam.look().phase == "final", `the camera cuts to the break, {Cam.look().phase}`)
check(barHeight() > 0.05, "black bars close in")
Loose.step(game.player, root.Position, function(voxels: number, value: number)
	return voxels, value
end, 200)
Mock.step(0.1, 1 / 60)
check(Voxels.stats().pulls == 0 and Voxels.stats().pieces == lying, "a pickup waits until the drops have been seen")
Mock.step(0.6, 1 / 60)
local stats = PileGlow.stats()
check(stats.beams > 0 and stats.beams >= Voxels.stats().pieces - 1, `every drop but the Core stands in light, {stats.beams} of {Voxels.stats().pieces}`)
local folder = Mock.workspace:FindFirstChild("LooseVoxels")
local function heights(): number
	local sum = 0
	for _, part in folder:GetChildren() do
		sum += if part:IsA("BasePart") then part.Position.Y else 0
	end
	return sum
end
local before = heights()
Mock.step(0.1, 1 / 60)
check(math.abs(heights() - before) / math.max(1, #folder:GetChildren()) < 1.5, "the drops hang in the air")
local lowest = math.huge
for _ = 1, 100 do
	Mock.step(0.02, 1 / 60)
	if Cam.active() then
		lowest = math.min(lowest, lens.CFrame.Position.Y - pad.Y)
	end
end
check(lowest > 1, `the camera stays off the ground, {lowest}`)
Mock.step(5, 1 / 60)
check(SlowMo.rate() == 1, "back to full speed")
Mock.step(2, 1 / 60)
check(rail.LocalTransparencyModifier == 0, "and the post is back")
check(Voxels.stats().pieces < lying and Voxels.stats().pulls == 0, "and then they have flown to the bag")
check(not Cam.active() and barHeight() == 0, "the view is the player's own again, with no bars")
check((lens.CFrame.Position - ownView().Position).Magnitude < 0.05, "and it is where they left it")
check(PileGlow.stats().beams == 0, "the light sinks away")

-- an everyday toy: a catch in the drops and nothing held up
stand()
swing()
worldTree = Mock.require(Arcade.shared:FindFirstChild("Toys"):FindFirstChild("burger_frog"))
stand()
swing()
ToyPad.finish(session)
Mock.step(0.1, 1 / 60)
check(SlowMo.rate() < 1 and SlowMo.body() == 1 and SlowMo.wait() == 0, "the short one slows only what flies")
check(not Cam.active() or Cam.look().phase ~= "final", "no camera cut")
check(barHeight() == 0 and PileGlow.stats().beams > 0, "no bars, and the drops flash")
Loose.step(game.player, root.Position, function(voxels: number, value: number)
	return voxels, value
end, 200)
Mock.step(0.05, 1 / 60)
check(Voxels.stats().pulls > 0 or Voxels.stats().pieces < 2, "a pickup is not held")
Mock.step(2, 1 / 60)
check(SlowMo.rate() == 1 and PileGlow.stats().beams == 0, "and it is over at once")
local FinalSmash = Mock.require(Client:FindFirstChild("FinalSmash"))
check(FinalSmash.worth({ first = true, rarity = "Common" }), "the first smash gets the whole scene")
check(FinalSmash.worth({ rarity = "Rare" }) and FinalSmash.worth({ rarity = "Divine" }), "so do Rare toys and better")
check(FinalSmash.worth({ rarity = "Common", size = "huge" }) and FinalSmash.worth({ rarity = "Common", size = "colossal" }), "and Huge and Colossal")
check(not FinalSmash.worth({ rarity = "Common" }) and not FinalSmash.worth({ rarity = "Uncommon", size = "tiny" }), "the rest do not")
check(not FinalSmash.worth({ rarity = "Divine", keeper = 30 }), "nor a Keeper, which is smashed over and over")
worldTree = Mock.require(Arcade.shared:FindFirstChild("Toys"):FindFirstChild("world_tree"))

-- a toy finished while the player was not attacking (a worker's doing) is no scene
stand()
Mock.step(20, 0.1)
ToyPad.finish(session)
Mock.step(0.3, 1 / 60)
check(SlowMo.rate() == 1 and not Cam.active() and PileGlow.stats().beams == 0, "nothing for a player who was not attacking")

-- signs round the pad, which answer no ray: the camera looks from where they are not in the way
local function board(at: any, turn: number): any
	local sign = Mock.Instance.new("Part", plot:FindFirstChild("Conveyor"))
	sign.CanQuery, sign.CanCollide = false, false
	sign.Size = V.new(14, 14, 0.5)
	sign.CFrame = CF.new(pad + at) * CF.Angles(0, turn, 0)
	return sign
end
local function hides(sign: any, from: any, to: any): boolean
	for i = 0, 200 do
		local p = sign.CFrame:PointToObjectSpace(from:Lerp(to, i / 200))
		if math.abs(p.X) < sign.Size.X / 2 and math.abs(p.Y) < sign.Size.Y / 2 and math.abs(p.Z) < sign.Size.Z / 2 + (if i == 0 then 1 else 0) then
			return true
		end
	end
	return false
end
for _, way in { -1, 1 } do -- one side, then the other: the player stands toward +Z
	local sign = board(V.new(way * 10, 5, 0), math.pi / 2)
	stand()
	swing()
	ToyPad.finish(session)
	local blocked, behind, shown, moves, last = 0, 0, 0, 0, nil
	for _ = 1, 120 do
		Mock.step(0.02, 1 / 60)
		if Cam.look().phase == "final" then
			shown += 1
			local at = lens.CFrame.Position
			blocked += if hides(sign, at, pad + V.new(0, 1.5, 0)) then 1 else 0
			behind += if at.Z - pad.Z <= 0 then 1 else 0
			moves += if last and (at - last).Magnitude > 5 then 1 else 0
			last = at
		end
	end
	check(shown > 50 and blocked == 0, `the break is never behind a sign on side {way}, {blocked} of {shown}`)
	check(behind == 0, `the view stays on the player's side of the toy, {behind} of {shown} behind it`)
	check(moves == 1, `one cut, and no travel between, {moves}`)
	Mock.step(6, 1 / 60)
	check((lens.CFrame.Position - ownView().Position).Magnitude < 0.05, "and straight back to their own view")
	sign:Destroy()
end

-- with the action camera off: slow motion and light, and their own view
stand()
Settings.set("cinema", 0)
swing()
ToyPad.finish(session)
Mock.step(0.9, 1 / 60)
check(SlowMo.rate() < 0.5 and PileGlow.stats().beams > 0, "slow motion and light without the camera")
check(not Cam.active() and barHeight() == 0, "but no camera and no bars")
Mock.step(6, 1 / 60)
check(SlowMo.rate() == 1 and PileGlow.stats().beams == 0, "and it ends the same")

Arcade.done("final smash")
