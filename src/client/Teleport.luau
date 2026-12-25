-- The voxel teleport. The server says "warp" (it is about to move someone) and "warped" (it has):
-- the body comes apart into cubes of its own colors, voxels close over the screen above every menu and
-- make a picture there, and both run backwards at the new place. Math in Shared/Warp, the pictures in
-- Shared/WarpArt, the cover in VoxelScreen.
-- Dying and coming back uses the same messages, so a respawn looks the same.
-- Other players see the bodies come and go, without the cover.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Warp = require(Shared:WaitForChild("Warp"))
local WarpArt = require(Shared:WaitForChild("WarpArt"))
local Anim = require(script.Parent.Anim)
local Fx = require(script.Parent.Fx)
local Particles = require(script.Parent.Particles)
local Settings = require(script.Parent.Settings)
local VoxelScreen = require(script.Parent.VoxelScreen)

local Teleport = {}

local ORDER = 1000 -- above every other ScreenGui
local CUBES, PHONE_CUBES, OTHERS_CUBES = 150, 80, 45 -- in a body
local SEEN = 130 -- studs: other players' teleports further away are not drawn
local LOST = 6 -- seconds without word from the server before giving the player their view back
local NEAR = 14 -- studs from the landing spot that count as there
local CLICKS = 5 -- on the way out, and again on the way in

-- the arcade's own neon, mixed into the player's colors
local NEON = { Color3.fromRGB(124, 255, 91), Color3.fromRGB(61, 245, 255), Color3.fromRGB(255, 79, 184), Color3.fromRGB(154, 92, 255) }

type Solid = { part: BasePart, pieces: { Warp.Piece }, cubes: { Part }, color: Color3, neon: boolean }
type Body = {
	model: Model, solids: { Solid }, hidden: { [Instance]: number }, -- what LocalTransparencyModifier was before
	gone: number, goal: number, since: number, limit: number,
}

local me = Players.LocalPlayer
local bodies: { [Player]: Body } = {}
local spare: { Part } = {}
local folder: Folder? = nil

-- the cover: "out" closes it, "hold" waits for the new place, "in" opens it
local phase: ("out" | "hold" | "in")? = nil
local share, phaseAt, clicks = 0, 0, 0
local delay = 0 -- before the cover starts to close, to see a fall first
local plain = false -- a fade instead of voxels
local landing: CFrame? = nil
local gui: ScreenGui? = nil
local safe: ScreenGui? = nil -- empty: shows where the camera's own rectangle starts, inside a phone's notch
local sheet: any = nil
local palette: { Color3 } = NEON -- the player's, for the loose cubes
local choice: WarpArt.Choice? = nil -- the picture
local lastArt: string? = nil
local toys: { any }? = nil
local look, closedAt = 0, nil :: number? -- how long the closed picture stays, and since when it is closed

local function phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- the body -------------------------------------------------------------------------

local function takeCube(): Part
	local cube = table.remove(spare)
	if not cube then
		cube = Instance.new("Part")
		cube.Name = "WarpVoxel"
		cube.Anchored, cube.CanCollide, cube.CanTouch, cube.CanQuery, cube.CastShadow = true, false, false, false, false
	end
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "WarpVoxels"
		folder.Parent = Workspace
	end
	cube.Parent = folder
	return cube
end

local function dropCubes(body: Body)
	for _, solid in body.solids do
		for _, cube in solid.cubes do
			cube.Parent = nil
			table.insert(spare, cube)
		end
		table.clear(solid.cubes)
	end
end

-- a part whose look is a picture has no color of its own to read
local function pictured(part: BasePart): boolean
	if part:IsA("MeshPart") then
		return part.TextureID ~= "" or part:FindFirstChildOfClass("SurfaceAppearance") ~= nil
	end
	local mesh = part:FindFirstChildOfClass("SpecialMesh")
	return mesh ~= nil and mesh.TextureId ~= ""
end

local function restore(body: Body)
	for object, value in body.hidden do
		(object :: any).LocalTransparencyModifier = value
	end
	table.clear(body.hidden)
end

-- reads the body as it is now: its parts, their colors and the cubes each one breaks into
local function read(body: Body, limit: number)
	dropCubes(body)
	restore(body)
	body.solids = {}
	local parts = {}
	for _, object in body.model:GetDescendants() do
		if object:IsA("BasePart") and object.Transparency < 0.9 then
			table.insert(parts, object)
		end
	end
	-- the biggest parts get the cubes; small trim past the limit only disappears with the rest
	local bulk: { [BasePart]: number } = {}
	for _, part in parts do
		bulk[part] = part.Size.X * part.Size.Y * part.Size.Z
	end
	table.sort(parts, function(a, b)
		return bulk[a] > bulk[b]
	end)
	local sizes, low, high = {}, math.huge, -math.huge
	for i, part in parts do
		if i <= limit then
			table.insert(sizes, part.Size)
			low = math.min(low, part.Position.Y - part.Size.Y / 2)
			high = math.max(high, part.Position.Y + part.Size.Y / 2)
		end
	end
	local cell = Warp.voxel(sizes, limit)
	for i, part in parts do
		table.insert(body.solids, {
			part = part,
			pieces = if i <= limit then Warp.split(part.Size, part.Position.Y, low, high, cell, math.random) else {},
			cubes = {},
			color = if pictured(part) then NEON[i % #NEON + 1] else part.Color,
			neon = part.Material == Enum.Material.Neon,
		})
	end
end

local function hide(body: Body, part: Instance, on: boolean)
	local function one(object: any)
		if on then
			if body.hidden[object] == nil then
				body.hidden[object] = object.LocalTransparencyModifier
			end
			object.LocalTransparencyModifier = 1
		elseif body.hidden[object] ~= nil then
			object.LocalTransparencyModifier = body.hidden[object]
			body.hidden[object] = nil
		end
	end
	one(part)
	for _, child in part:GetChildren() do
		if child:IsA("Decal") then -- the face
			one(child)
		end
	end
end

local function draw(body: Body)
	local root = body.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local middle = root.Position
	local moved, frames = {}, {}
	for _, solid in body.solids do
		-- a part turns into its cubes when the first of them sets off
		local loose = #solid.pieces == 0 and body.gone > 0.5
		for _, piece in solid.pieces do
			if Warp.flown(piece, body.gone) > 0 then
				loose = true
				break
			end
		end
		hide(body, solid.part, loose)
		for i, piece in solid.pieces do
			local cube = solid.cubes[i]
			local frame, size = Warp.piece(piece, solid.part.CFrame, middle, body.gone)
			local shown = loose and size.X > 0.02
			if shown and not cube then
				cube = takeCube()
				cube.Color = solid.color:Lerp(Color3.new(1, 1, 1), piece.spin.X / 60)
				cube.Material = if solid.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
				solid.cubes[i] = cube
			end
			if cube then
				cube.Transparency = if shown then 0 else 1
				if shown then
					cube.Size = size
					table.insert(moved, cube)
					table.insert(frames, frame)
				end
			end
		end
	end
	if #moved > 0 then
		Workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function finish(who: Player)
	local body = bodies[who]
	if body then
		bodies[who] = nil
		dropCubes(body)
		restore(body)
	end
end

local function bodyOf(who: Player, gone: number, limit: number): Body?
	local model = who.Character
	local body = bodies[who]
	if body and body.model ~= model then
		finish(who)
		body = nil
	end
	if not model or not model:FindFirstChild("HumanoidRootPart") then
		return nil
	end
	if not body then
		body = { model = model, solids = {}, hidden = {}, gone = gone, goal = gone, since = os.clock(), limit = limit }
		bodies[who] = body
		read(body :: Body, limit)
	end
	return body
end

local function moveBody(who: Player, body: Body, dt: number)
	if who.Character ~= body.model or not body.model.Parent then
		finish(who)
		return
	end
	if body.goal == 1 and body.gone == 1 and body.since == math.huge then
		return -- gone for as long as the rebirth area is open; nothing left to draw
	end
	if body.goal == 1 and os.clock() - body.since > LOST then
		body.goal = 0
	end
	local step = dt / Warp.BodySeconds
	body.gone = if body.goal > body.gone then math.min(1, body.gone + step) else math.max(0, body.gone - step)
	if body.gone == 0 and body.goal == 0 then
		finish(who)
	else
		draw(body)
	end
end

local function near(at: Vector3): boolean
	return (Workspace.CurrentCamera.CFrame.Position - at).Magnitude < SEEN
end

-- the cover -------------------------------------------------------------------------

local function makeGui()
	if gui and gui.Parent then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "Teleport"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None -- right under a phone's notch too
	screen.DisplayOrder = ORDER
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = me:WaitForChild("PlayerGui")
	gui = screen
	local inner = Instance.new("ScreenGui")
	inner.Name = "TeleportSafe"
	inner.ResetOnSpawn = false
	inner.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	inner.Parent = screen.Parent
	safe = inner
	sheet = VoxelScreen.new(screen)
end

-- the whole glass. Camera.ViewportSize leaves out the notch, and would leave a bare strip there.
local function glass(): Vector2
	local size = if gui then gui.AbsoluteSize else Vector2.zero
	return if size.X > 0 and size.Y > 0 then size else Workspace.CurrentCamera.ViewportSize
end

-- the player on the screen, in pixels; the middle when they are out of view
local function origin(): (number, number)
	local camera = Workspace.CurrentCamera
	local view = glass()
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local at, seen = camera:WorldToViewportPoint((root :: BasePart).Position)
		if seen then
			-- the camera counts from inside the notch, the cover from the edge of the glass
			local inset = if gui and safe then safe.AbsolutePosition - gui.AbsolutePosition else Vector2.zero
			return at.X + inset.X, at.Y + inset.Y
		end
	end
	return view.X / 2, view.Y / 2
end

-- the body's colors, each as often as the body has it
local function mix(body: Body?): { Color3 }
	local colors = {}
	for _, solid in if body then body.solids else {} do
		for _ = 1, #solid.pieces do
			table.insert(colors, solid.color)
		end
	end
	return if #colors > 0 then colors else NEON
end

-- every toy in the game, read once
local function allToys(): { any }
	if not toys then
		toys = {}
		for _, module in Shared:WaitForChild("Toys"):GetChildren() do
			table.insert(toys :: { any }, require(module) :: any)
		end
	end
	return toys :: { any }
end

local function fit()
	local art = choice :: WarpArt.Choice
	sheet:fit(glass(), if phone() then WarpArt.PhoneRows else WarpArt.Rows, function(columns: number, rows: number)
		return WarpArt.paint(art, columns, rows)
	end)
end

local function newPicture(died: boolean)
	choice, lastArt = WarpArt.choose(if died then "death" else "travel", allToys(), lastArt, math.random)
	fit()
end

local function burst()
	if not plain and gui then
		local x, y = origin()
		Particles.screen("warp", gui, UDim2.fromOffset(x, y), { color = palette[math.random(#palette)], accent = NEON[math.random(#NEON)] })
	end
end

local function enter(next: ("out" | "hold" | "in")?)
	phase, phaseAt, clicks = next, os.clock(), 0
end

local function myCubes(): number
	return math.ceil((if phone() then PHONE_CUBES else CUBES) * math.max(0.5, Settings.get("particles")))
end

local function open()
	local body = bodies[me]
	if body then
		if landing then
			body.gone = 1
			read(body, body.limit) -- a tool may have been swapped meanwhile
		end
		body.goal = 0
	end
	enter("in")
	burst()
end

-- every message ---------------------------------------------------------------------

function Teleport.leave(data: { who: Player, died: boolean? })
	local who = data.who
	if who ~= me then
		local root = who and who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root and near((root :: BasePart).Position) and not Anim.reduced() and Settings.get("particles") > 0 then
			local body = bodyOf(who, 0, OTHERS_CUBES)
			if body then
				body.goal, body.since = 1, os.clock()
			end
		end
		return
	end
	makeGui()
	landing = nil
	if phase == nil then -- pressed again while opening: carry on from here, in the same colors
		plain = Anim.reduced() or Settings.get("particles") <= 0
	end
	local body = if plain then nil else bodyOf(me, 0, myCubes())
	if body then
		body.goal, body.since = 1, os.clock()
	end
	if phase == nil then
		palette = mix(body)
		look = Warp.Look
	else
		look = 0 -- in a hurry
	end
	if not plain and (phase == nil or data.died) then
		newPicture(data.died == true)
	end
	closedAt = nil
	delay = if data.died and share == 0 then Warp.DeathBeat else 0
	enter("out")
	burst()
end

function Teleport.arrive(data: { who: Player, at: CFrame, ok: boolean })
	local who = data.who
	if who ~= me then
		local body = who and bodies[who]
		if not body and who and data.ok and near(data.at.Position) and not Anim.reduced() and Settings.get("particles") > 0 then
			body = bodyOf(who, 1, OTHERS_CUBES)
		end
		if body then
			body.goal = 0
			if data.ok then
				body.gone = 1
			end
		end
		return
	end
	if phase == nil then
		return
	end
	if data.ok then
		-- the jump itself must never show, even after a slow frame
		share = 1
		closedAt = closedAt or os.clock()
		landing = data.at
		if not plain then
			bodyOf(me, 1, myCubes()) -- after a death this is a new body, hidden until it is built
		end
		enter("hold")
	else
		landing = nil
		open()
	end
end

-- The player's own body comes apart, or back together where it now stands, without the cover: the
-- rebirth area has the camera and shows it. Nothing brings it back but `appear`, death or a new body.
function Teleport.vanish()
	local plainly = Anim.reduced() or Settings.get("particles") <= 0
	local body = bodyOf(me, 0, if plainly then 0 else myCubes())
	if body then
		body.goal, body.since = 1, math.huge
	end
end

function Teleport.appear()
	local body = bodies[me]
	if body and body.model == me.Character then
		body.gone, body.goal, body.since = 1, 0, os.clock()
		read(body, body.limit) -- the bag on its back is another one now
	end
end

-- the button was pressed again while the voxels are flying: throw some more
function Teleport.nudge()
	if phase ~= nil then
		look = 0
		burst()
	end
end

function Teleport.active(): boolean
	return phase ~= nil
end

-- the body has reached the new place and there is a floor under it
local function landed(): boolean
	local at = landing
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not at or not root then
		return true
	end
	if (root.Position - at.Position).Magnitude > NEAR then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { me.Character :: Instance }
	return Workspace:Raycast(root.Position, Vector3.new(0, -14, 0), params) ~= nil
end

-- a run of clicks, rising on the way out and falling on the way in
local function click(done: number, pitch: number, climb: number)
	if not plain and clicks < CLICKS and done >= clicks / CLICKS then
		Fx.play("pickup", pitch + climb * clicks)
		clicks += 1
	end
end

function Teleport.update(dt: number)
	makeGui() -- ahead of the first trip, so its size is known by then
	if phase ~= nil then
		local age = os.clock() - phaseAt
		local step = dt / Warp.ScreenSeconds
		if phase == "out" then
			share = if age < delay then share else math.min(1, share + step)
			click(share, 0.8, 0.14)
			if share >= 1 then
				closedAt = closedAt or os.clock()
			end
			if age > LOST then
				open()
			end
		elseif phase == "hold" then
			share = 1
			-- at least two frames, so the camera is already behind the player
			local seen = plain or os.clock() - (closedAt or 0) >= look
			if (age > 0.05 and seen and landed()) or age > Warp.LandMax then
				open()
			end
		else
			share = math.max(0, share - step)
			click(1 - share, 1.5, -0.12)
		end
	end
	for who, body in bodies do
		moveBody(who, body, dt)
	end
	if phase ~= nil then
		if sheet.size ~= glass() and not plain then
			fit() -- the phone was turned
		end
		if plain then
			sheet:fade(share)
		else
			sheet:set(share, origin())
		end
		if phase == "in" and share == 0 then
			phase = nil
		end
	end
end

return Teleport
