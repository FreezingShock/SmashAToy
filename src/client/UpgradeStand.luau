-- The upgrade stands beside the toy machines (server/UpgradeStand), as they move: the arrow over the
-- player's own one is grey while they save up, and turns green and hops when they can pay for the next step. A
-- stand that was rebuilt with its machine stacks itself up from the floor.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local ToyMachines = require(Shared:WaitForChild("ToyMachines"))
local UpgradeStandModels = require(Shared:WaitForChild("Models"):WaitForChild("UpgradeStandModels"))

local Anim = require(script.Parent.Anim)
local Pace = require(script.Parent.Pace)
local Particles = require(script.Parent.Particles)
local Unbuilt = require(script.Parent.Unbuilt)

local UpgradeStand = {}

local NEAR = 80 -- studs from the camera
local SCAN, LIGHT_TICK = 0.5, 1 / 15
local HOP, BEAT = 0.42, 5 -- studs and speed
local RISE, SPREAD = 0.32, 0.4 -- seconds a part takes to land, and between the lowest and the highest
local DROP = 2.2 -- studs a part falls
local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end
local GREEN, QUIET, GOLD = rgb(UpgradeStandModels.Green), rgb(UpgradeStandModels.Quiet), Color3.fromRGB(255, 205, 64)
local BUTTON, SHORT = rgb(UpgradeStandModels.Button), Color3.fromRGB(62, 58, 92)

type Piece = { part: BasePart, rest: CFrame } -- its place on the stand
type View = { look: string?, arrow: { Piece }, all: { Piece }, rose: number?, lit: string? }
local views: { [Instance]: View } = {}
local state: any = nil
local nextScan, nextMove = 0, 0

local function pieces(root: Instance?, origin: CFrame): { Piece }
	local out = {}
	for _, d in if root then root:GetDescendants() else {} do
		if d:IsA("BasePart") and d.Name ~= "PromptPoint" then
			table.insert(out, { part = d, rest = origin:ToObjectSpace(d.CFrame) })
		end
	end
	return out
end

local function move(list: { Piece }, at: (Piece) -> CFrame)
	local parts, frames = table.create(#list), table.create(#list)
	for i, piece in list do
		parts[i], frames[i] = piece.part, at(piece)
	end
	if #parts > 0 then
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function mine(stand: Instance): boolean
	return stand.Parent ~= nil and stand.Parent:GetAttribute("Owner") == Players.LocalPlayer.UserId
end

function UpgradeStand.setState(s: any)
	state = s
	nextScan = 0 -- a coin can be the one that was missing
end

-- "ready" to buy, "short" of coins or a better claw, or at the "top"
local function standing(stand: Instance): string
	if not state or not mine(stand) then
		return "short"
	end
	local following = ToyMachines.next(state, Economy, stand:GetAttribute("Machine") :: string)
	return if following.top then "top" elseif following.price and state.coins >= following.price then "ready" else "short"
end

local function paint(stand: Instance, view: View)
	local lit = standing(stand)
	if view.lit == lit then
		return
	end
	view.lit = lit
	for _, piece in view.arrow do
		piece.part.Color = if lit == "ready" then GREEN elseif lit == "top" then GOLD else QUIET
		piece.part.Material = if lit == "short" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	end
	local price = stand:FindFirstChild("Price") :: BasePart?
	if price then
		price.Color = if lit == "short" then SHORT else BUTTON
	end
	move(view.arrow, function(piece)
		return (stand:GetAttribute("Origin") :: CFrame) * piece.rest
	end)
end

local function scan()
	for _, stand in CollectionService:GetTagged(ToyMachines.Tag) do
		local origin, look = stand:GetAttribute("Origin") :: CFrame?, stand:GetAttribute("Look") :: string?
		if not origin or not look then
			continue
		end
		local arrow = stand:FindFirstChild("Arrow")
		local view = views[stand]
		local count = 0
		for _, d in if arrow then arrow:GetDescendants() else {} do
			count += if d:IsA("BasePart") then 1 else 0
		end
		-- new parts, or some that streamed in or out: they are read where the server put them
		local fresh = view and view.look ~= look
		if not view or fresh or count ~= #view.arrow or (view.arrow[1] and not view.arrow[1].part.Parent) then
			local made: View = { look = look, arrow = pieces(arrow, origin), all = {} }
			views[stand] = made
			local plot = stand.Parent
			if fresh and not Anim.reduced() and (origin.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude < NEAR
				and plot and Unbuilt.stands(plot, stand:GetAttribute("Machine") :: string) then
				made.all, made.rose = pieces(stand, origin), os.clock()
			end
			view = made
		end
		paint(stand, view)
	end
	for stand in views do
		if not stand:IsDescendantOf(Workspace) then
			views[stand] = nil
		end
	end
end

-- the parts of a rebuilt stand fall into place, the lowest first
local function rise(origin: CFrame, view: View, now: number)
	local age = now - view.rose :: number
	local ended = age >= RISE + SPREAD
	move(view.all, function(piece)
		local t = math.clamp((age - math.clamp(piece.rest.Position.Y / UpgradeStandModels.High, 0, 1) * SPREAD) / RISE, 0, 1)
		return origin * CFrame.new(0, if ended then 0 else (1 - t) ^ 2 * DROP, 0) * piece.rest
	end)
	if ended then
		view.rose = nil
		table.clear(view.all)
		Particles.play("levelup", origin * Vector3.new(0, 4, 1.4), { color = GREEN, scale = 0.6 } :: any)
	end
end

function UpgradeStand.update()
	local now = os.clock()
	if now >= nextScan then
		nextScan = now + SCAN
		scan()
	end
	if Pace.light() and now < nextMove then
		return
	end
	nextMove = now + LIGHT_TICK
	local camera = Workspace.CurrentCamera.CFrame
	for stand, view in views do
		local origin = stand:GetAttribute("Origin") :: CFrame?
		if not origin then
			continue
		elseif view.rose then
			rise(origin, view, now)
			continue
		end
		local off = origin.Position - camera.Position
		if view.lit == "ready" and not Anim.reduced() and off.Magnitude < NEAR and off:Dot(camera.LookVector) > -8 then
			local up = math.abs(math.sin(now * BEAT / 2)) * HOP
			move(view.arrow, function(piece)
				return origin * CFrame.new(0, up, 0) * piece.rest
			end)
		end
	end
end

-- for the tests
function UpgradeStand.lit(stand: Instance): string?
	return views[stand] and views[stand].lit
end

return UpgradeStand
