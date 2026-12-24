-- The gear upgrades standing in the Arcades: the same things on the same podium as in UPGRADES
-- (GearInfo, Podium), small enough for a table, turning to face you as you come near. Their two
-- prompts, BUY and BUY ALL, buy with your coins.
-- What stands there follows the Level the server writes on the stand (server/GearStands), whoever
-- bought it and wherever, so the menu and the Arcade can't disagree. A level bought in the menu is
-- shown here once the menu shuts. The change is Shared/Morph, like everywhere else.
-- To keep it cheap: far stands are not built, one is built per frame, only near ones turn, and only
-- near ones stand in the detailed cubes of the animation (MorphModel); from afar plain parts look the same.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Builds = require(Shared:WaitForChild("Builds"))
local BuyWords = require(Shared:WaitForChild("BuyWords"))
local Economy = require(Shared:WaitForChild("Economy"))
local GearInfo = require(Shared:WaitForChild("GearInfo"))
local Rules = require(Shared:WaitForChild("Rules"))
local Tiers = require(Shared:WaitForChild("Tiers"))
local UpgradeShow = require(Shared:WaitForChild("UpgradeShow"))

local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local MorphModel = require(script.Parent.MorphModel)
local MorphShow = require(script.Parent.MorphShow)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Podium = require(script.Parent.Podium)
local Ui = require(script.Parent.Ui)
local Unbuilt = require(script.Parent.Unbuilt)

local GearStands = {}

local SCALE = 0.27 -- studs for each stud of machine space: a claw is about four studs tall
local BUILD, BUILD_SLOW, SLACK = 90, 50, 15 -- how near a stand is built, and how much further it is let go
local DETAIL, DETAIL_SLOW, EDGE = 45, 24, 5 -- how near it stands in cubes, and how much further until it stops
local TURN = 26 -- how near you are when it turns to you
local WATCH = 60 -- a change further away than this is not shown
local TURN_STEP = 1 / 30 -- seconds between moves
local STILL = math.rad(0.4) -- turns smaller than this are left out
local SPARKS = 0.42 -- the size of sparks made for a machine

local TAG = "GearStand"

type View = {
	id: string, mine: boolean, level: number, at: CFrame, yaw: number,
	model: Model, ring: Part, standing: MorphModel.Standing,
}

local views: { [Instance]: View } = {}
local state: any = nil
local textDue = false
local lastTurn = 0

local function ownerOf(stand: Instance): number?
	local node = stand.Parent
	while node do
		local owner = node:GetAttribute("Owner")
		if owner ~= nil then
			return owner :: any
		end
		node = node.Parent
	end
	return nil
end

-- machine space for this stand, turned `yaw` about the middle of its podium
local function frameOf(view: View): CFrame
	return view.at * CFrame.Angles(0, view.yaw, 0) * CFrame.new(0, 0, -UpgradeShow.Middle.Z * SCALE)
end

local function budget(view: View): number
	return MorphShow.budget(if view.mine then "stand" else "far")
end

local function paint(view: View)
	view.ring.Color = Podium.glow(GearInfo.tier(view.id, view.level))
end

local function near(view: View, distance: number): boolean
	return distance < (if Pace.light() then DETAIL_SLOW else DETAIL) + (if view.standing.detail() then EDGE else 0)
end

local function build(at: Instance, distance: number)
	local model = Instance.new("Model")
	model.Name = "Look"
	model.Parent = at -- so the prompt's outline goes round it
	local top = at:GetAttribute("At") :: CFrame
	local view: View = {
		id = at:GetAttribute("Id") :: string, mine = ownerOf(at) == Players.LocalPlayer.UserId, level = at:GetAttribute("Level") :: number,
		at = top, yaw = 0, model = model,
		ring = Podium.build(model, top * CFrame.new(0, 0, -UpgradeShow.Middle.Z * SCALE), SCALE),
		standing = MorphModel.new({ name = "GearMorph", parent = model, mover = Workspace, origin = top * CFrame.new(0, 0, -UpgradeShow.Middle.Z * SCALE), scale = SCALE }),
	}
	view.standing.show(GearInfo.parts(view.id, view.level), if near(view, distance) then budget(view) else nil)
	paint(view)
	views[at] = view
	textDue = true
end

local function forget(at: Instance)
	local view = views[at]
	if view then
		views[at] = nil
		view.standing.destroy()
		view.model:Destroy()
	end
end

-- changes ----------------------------------------------------------------------------------------------

local function sparksOf(view: View): (string, Vector3, number) -> ()
	local look = Tiers.get(GearInfo.tier(view.id, view.level))
	return function(name, at, scale)
		Particles.play(name, frameOf(view) * (at * SCALE), { color = Podium.rgb(look.glow), accent = Podium.rgb(look.trim), scale = scale * SPARKS } :: any)
	end
end

local function setPrompts(at: Instance, on: boolean)
	for _, prompt in at:GetDescendants() do
		if prompt:IsA("ProximityPrompt") and prompt.Enabled ~= on then
			prompt.Enabled = on
		end
	end
end

local function change(at: Instance, view: View, level: number, distance: number)
	local before = view.level
	local lookBefore, tierBefore = GearInfo.look(view.id, before), GearInfo.tier(view.id, before)
	view.standing.finish()
	view.level = level
	local tier = GearInfo.tier(view.id, level)
	local sparks = sparksOf(view)
	local seen = level > before and distance < WATCH and (view.mine or not Pace.light())
	if GearInfo.look(view.id, level) == lookBefore then
		if seen and not Anim.reduced() then
			view.standing.level({ word = `LV {level}`, glow = Podium.glow(tier), style = view.id, sparks = sparks })
		elseif seen then
			sparks("levelup", Vector3.new(0, 1, 5), 0.8)
		end
		return
	end
	paint(view)
	local parts = GearInfo.parts(view.id, level)
	if not seen or Anim.reduced() then
		view.standing.show(parts, if near(view, distance) then budget(view) else nil)
		if seen then
			sparks("levelup", Vector3.new(0, 1, 5), 1.4)
		end
		return
	end
	if view.mine then
		setPrompts(at, false) -- back when it stands again
	end
	view.standing.change(parts, budget(view), {
		glow = Podium.glow(tier),
		-- a new tier says its name; a new bag within one tier says its level
		word = if tier > tierBefore then Tiers.get(tier).name else `LV {level}`,
		grand = if tier > tierBefore then Tiers.get(tier).grand else 1,
		style = view.id, quick = true, sound = if view.mine then Fx.play else nil, sparks = sparks,
		ended = function()
			textDue = true
		end,
	})
end

-- prompts ----------------------------------------------------------------------------------------------

local function writePrompts(at: Instance, view: View)
	local point = at:FindFirstChild("PromptPoint")
	local one, all = point and point:FindFirstChild("GearBuy") :: any, point and point:FindFirstChild("GearBuyAll") :: any
	if not one or not all or not view.mine or not state or not state.upgrades[view.id] then
		return
	end
	local cost = (Economy.Upgrades :: any)[view.id].cost
	local step: Rules.Step = { level = state.upgrades[view.id].level, max = #cost, set = function() end, cost = function(level)
		return cost[level + 1]
	end }
	local _, price = Rules.reach(state.coins, step, "one")
	local count, total = Rules.reach(state.coins, step, "all")
	if view.standing.playing() ~= "change" then
		setPrompts(at, price ~= nil)
	end
	if not price or not total then
		return
	end
	local name = `{GearInfo.name(view.id, step.level)} LV {step.level}`
	one.ObjectText, all.ObjectText = name, name
	one.ActionText = BuyWords.levels(step.level, step.level + 1, step.max)
	local every = BuyWords.upTo(BuyWords.levels(step.level, step.level + count, step.max),
		count > 1 and step.level + count == step.max)
	-- with only one level in reach the two rows would read the same
	all.ActionText = if count > 1 then every else (string.gsub(every, "^BUY ", "BUY ALL: "))
	local can = state.coins >= price
	for prompt, cost in { [one] = price, [all] = total } do
		prompt:SetAttribute("PromptPrice", Ui.number(cost))
		prompt:SetAttribute("PromptAfford", can)
		prompt:SetAttribute("PromptFace", if can then nil else "grey")
	end
end

function GearStands.setState(new: any)
	state = new
	textDue = true
end

-- every frame. `menuOpen` is true while a window covers the Arcade
function GearStands.update(menuOpen: boolean)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local eye = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local range = if Pace.light() then BUILD_SLOW else BUILD
	local now = os.clock()
	local turning = now - lastTurn >= TURN_STEP
	local sinceTurn = now - lastTurn
	if turning then
		lastTurn = now
	end

	local built = false
	for _, at in CollectionService:GetTagged(TAG) do
		local top = at:GetAttribute("At") :: CFrame?
		local level = at:GetAttribute("Level") :: number?
		if not top or not level then
			continue -- still arriving
		end
		local distance = (top.Position - eye).Magnitude
		local view = views[at]
		if not Unbuilt.stands(Unbuilt.plotOf(at), Builds.Gear[at:GetAttribute("Id")] or "bench") then
			if view then
				forget(at)
			end
			continue
		end
		if not view then
			if distance < range and not built then
				built = true
				build(at, distance)
			end
			continue
		elseif distance > BUILD + SLACK then
			forget(at)
			continue
		end

		local mine = ownerOf(at) == Players.LocalPlayer.UserId
		if mine ~= view.mine or top ~= view.at then -- somebody moved in, or the wall moved
			forget(at)
			continue
		end
		-- a change being shown is let finish; whatever was bought meanwhile comes as one
		if level ~= view.level and view.standing.playing() ~= "change" and not (menuOpen and view.mine) then
			change(at, view, level, distance)
			textDue = true
		end

		if turning then
			local goal = 0
			if distance < TURN then
				local own = top:PointToObjectSpace(eye)
				goal = math.atan2(own.X, own.Z)
			end
			local off = (goal - view.yaw + math.pi) % (2 * math.pi) - math.pi
			if math.abs(off) > STILL then
				view.yaw += if Anim.reduced() then off else off * (1 - math.exp(-7 * math.min(sinceTurn, 0.2)))
				view.standing.place(frameOf(view))
			end
		end
		view.standing.update()
		if not built and not view.standing.playing() then
			local detail, want = view.standing.detail(), if near(view, distance) then budget(view) else nil
			-- a device that has caught up gets the finer cubes; one that slows down keeps what stands
			if (detail == nil) ~= (want == nil) or detail and want and want > detail then
				built = true
				view.standing.show(view.standing.parts(), want)
			end
		end
	end

	if textDue then
		textDue = false
		for at, view in views do
			writePrompts(at, view)
		end
	end
end

function GearStands.init()
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(forget)
end

return GearStands
