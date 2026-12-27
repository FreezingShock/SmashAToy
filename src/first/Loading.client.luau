-- The studio's loading screen: the FreezingNexus emblem builds itself out of voxels, FREEZING drops in
-- frozen, the ice over NEXUS shatters, and a small bar shows how far the game really is. It covers
-- everything until the save has arrived (Hud.setState sets the player's "TitleReady"), then lifts
-- like a curtain of ice.
-- It runs from ReplicatedFirst before the game has replicated, so it uses nothing but parts, frames
-- and a font that ships with Roblox: no picture to wait for, on any connection.
-- The art follows the group's icon and cover (art/source/community.py on the community branch).
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LEAST = 2 -- seconds on screen, so NEXUS is seen out of its ice
local MOST = 20 -- lets the player in without a save after this long
local MOST_EMPTY = 45 -- the same while the game itself has not arrived and there is nothing to show
local SLOW = 8 -- seconds until the note says the connection is slow
local CRACK = 1.05 -- when the ice over NEXUS breaks
local TAU = math.pi * 2

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local WHITE = Color3.new(1, 1, 1)
local INK = rgb(12, 14, 46)
local FROST = rgb(200, 244, 255)
-- top row to bottom row of a letter, from the group's cover
local ICE = { rgb(255, 255, 255), rgb(236, 251, 255), rgb(204, 242, 255), rgb(160, 230, 255), rgb(118, 212, 255), rgb(86, 186, 255), rgb(74, 154, 250) }
local DEEP = { rgb(190, 255, 250), rgb(110, 240, 244), rgb(60, 214, 244), rgb(56, 176, 246), rgb(76, 138, 250), rgb(112, 108, 244), rgb(138, 90, 232) }
local SKY = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(10, 22, 74)), ColorSequenceKeypoint.new(0.45, rgb(34, 84, 172)),
	ColorSequenceKeypoint.new(1, rgb(8, 14, 54)) })

-- Roblox's own "Gameplay Paused" box would sit on top of all this while the Arcade streams in. The pause
-- itself stays; client/PauseNote says so in the game's look if one lasts during play.
pcall(function()
	GuiService:SetGameplayPausedNotificationEnabled(false)
end)

local player = Players.LocalPlayer
local still = GuiService.ReducedMotionEnabled
local dice = Random.new(11)

local function make(className: string, props: { [string]: any }): any
	local object = Instance.new(className)
	for key, value in props do
		if key ~= "Parent" then
			(object :: any)[key] = value
		end
	end
	object.Parent = props.Parent
	return object
end
local function frame(props: { [string]: any }): Frame
	props.BorderSizePixel = 0
	return make("Frame", props)
end
local function clear(props: { [string]: any }): Frame
	props.BackgroundTransparency = 1
	return frame(props)
end

-- eases, 0 to 1
local function out(x: number): number
	return 1 - (1 - x) ^ 3
end
local function past(x: number): number -- overshoots, then settles
	return 1 + 2.7 * (x - 1) ^ 3 + 1.7 * (x - 1) ^ 2
end
local function since(t: number, start: number, seconds: number): number
	return math.clamp((t - start) / seconds, 0, 1)
end

-- the backdrop ---------------------------------------------------------------

local gui = make("ScreenGui", { Name = "Loading", DisplayOrder = 100, IgnoreGuiInset = true, ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.None })
-- a button, so that no press reaches the title behind it
local back = make("TextButton", { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
	BorderSizePixel = 0, Text = "", AutoButtonColor = false, Selectable = false, Parent = gui })

-- the sky is cut in columns so that it can lift like a curtain; each has an icy edge below the screen
local COLUMNS = 10
local columns: { Frame } = {}
for i = 1, COLUMNS do
	local column = frame({ Name = "Column", Position = UDim2.fromScale((i - 1) / COLUMNS, 0), Size = UDim2.new(1 / COLUMNS, 1, 1, 0),
		BackgroundColor3 = WHITE, Parent = back })
	make("UIGradient", { Color = SKY, Rotation = 90, Parent = column })
	frame({ Name = "Edge", Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = FROST, Parent = column })
	frame({ Name = "Lip", Position = UDim2.new(0, 0, 1, 10), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = rgb(74, 154, 250), Parent = column })
	columns[i] = column
end

-- snow rides on the columns, so it leaves with them
type Flake = { object: Frame, x: number, y: number, speed: number, sway: number, turn: number }
local flakes: { Flake } = {}
for i = 1, 26 do
	local big = i <= 5
	local near = dice:NextNumber()
	local size = if big then 26 + near * 16 else 3 + math.floor(near * 3) * 2
	local object = frame({ Name = "Snow", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = if i % 3 == 0 then rgb(118, 212, 255) else WHITE,
		BackgroundTransparency = if big then 1 else 0.55 - near * 0.4, ZIndex = 2, Parent = columns[i % COLUMNS + 1] })
	if big then
		for arm = 0, 2 do
			local bar = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 3), Rotation = arm * 60,
				BackgroundColor3 = FROST, BackgroundTransparency = 0.25, Parent = object })
			for _, along in { 0.16, 0.84 } do
				frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(along, 0.5), Size = UDim2.new(0, 3, 0, size * 0.32),
					BackgroundColor3 = FROST, BackgroundTransparency = 0.25, Parent = bar })
			end
		end
	end
	flakes[i] = { object = object, x = if big then 0.5 else dice:NextNumber(0.1, 0.9), y = dice:NextNumber(), speed = 0.03 + near * 0.06, sway = dice:NextNumber(0, TAU), turn = if big then 30 else 0 }
end

local rays = clear({ Name = "Rays", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), ZIndex = 3, Parent = back })
for i = 0, 5 do
	local ray = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = i * 30,
		BackgroundColor3 = rgb(110, 190, 255), BackgroundTransparency = 0.86, Parent = rays })
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1) }), Parent = ray })
end

-- voxels ---------------------------------------------------------------------

-- The art is built facing +Z with x to the right; these turn it to a camera at -Z, as every other
-- viewport in the game has it.
local TURN = CFrame.Angles(0, math.pi, 0)
local FOV = 20
local FAR = 1 / math.tan(math.rad(FOV / 2)) / 2 -- how far back a camera stands to see one stud of height

local function stage(name: string, z: number): (ViewportFrame, Camera)
	local view = make("ViewportFrame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = z,
		Ambient = rgb(160, 168, 208), LightColor = rgb(150, 146, 134), LightDirection = Vector3.new(0.4, -0.9, 0.8), Parent = back })
	local camera = make("Camera", { FieldOfView = FOV, Parent = view })
	view.CurrentCamera = camera
	return view, camera
end
local function look(camera: Camera, tall: number, yaw: number, pitch: number)
	camera.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, -tall * FAR) * TURN
end
local function voxel(parent: Instance, size: Vector3, color: Color3, neon: boolean?, className: string?): BasePart
	return make(className or "Part", { Anchored = true, CanCollide = false, CastShadow = false, Size = size, Color = color,
		Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic, Parent = parent })
end

-- the burst of ice spikes behind the emblem; nothing in it moves, only the frame turns
local BURST = 46 -- studs across
local burst, burstCamera = stage("Burst", 4)
look(burstCamera, BURST, 0, 0)
for ring, spikes in { { n = 14, long = 22, wide = 2.6, a = rgb(92, 170, 236), b = rgb(70, 142, 216) }, { n = 14, long = 16, wide = 2.4, a = rgb(178, 230, 255), b = rgb(138, 204, 248) } } do
	for i = 1, spikes.n do
		local long = spikes.long * (if i % 2 == 0 then 1 else 0.78)
		local spin = CFrame.Angles(0, 0, (i + ring * 0.5) / spikes.n * TAU)
		for side = -1, 1, 2 do
			-- two wedges back to back make one spike with a lit and a shaded face
			local part = voxel(burst, Vector3.new(0.4, long, spikes.wide), if side == 1 then spikes.a else spikes.b, true, "WedgePart")
			part.CFrame = TURN * spin * CFrame.new(side * spikes.wide / 2, long / 2, ring) * CFrame.Angles(0, -side * math.pi / 2, 0)
		end
	end
end

-- the emblem: a voxel crystal in two orbit rings, wired to six nodes
type Piece = { part: BasePart, home: CFrame, from: Vector3, at: number, set: string, done: boolean? }
local EMBLEM = 43 -- studs of height in view
local emblem, emblemCamera = stage("Emblem", 5)
local pieces: { Piece } = {}
local function piece(set: string, at: number, home: CFrame, size: number, color: Color3, neon: boolean?, from: Vector3?): BasePart
	local part = voxel(emblem, Vector3.one * size, color, neon)
	part.Transparency = 1
	table.insert(pieces, { part = part, home = home, from = from or home.Position.Unit * 9, at = at, set = set })
	return part
end

do
	local CELL, R, TALL = 1.3, 6, 1.35
	local height = math.floor(R * TALL + 0.5)
	local shades = { rgb(150, 236, 255), rgb(40, 190, 255), rgb(20, 116, 232), rgb(72, 66, 208) }
	for x = -R, R do
		for y = -height, height do
			for z = -R, R do
				local m = math.abs(x) + math.abs(y) / TALL + math.abs(z)
				if m > R - 1.01 and m <= R + 0.2 then
					local ridge = x == 0 or z == 0 or y == 0
					-- opposite faces match, so a quarter turn never shows a jump
					local color = if ridge then rgb(214, 236, 255) else shades[(if (x > 0) == (z > 0) then 1 else 2) + (if y < 0 then 2 else 0)]
					piece("core", 0.05 + (y + height) / height * 0.2, CFrame.new(x * CELL, y * CELL, z * CELL), CELL * 0.95, color, false,
						Vector3.new(x * 2, 4, z * 2))
				end
			end
		end
	end
	for side = -1, 1, 2 do
		piece("core", 0.4, CFrame.new(0, side * (height + 1) * CELL, 0) * CFrame.Angles(0.6, 0.6, 0.5), 2, WHITE, true)
	end
end
-- ice shards between the rings
for _, shard in { { 35, 14.5 }, { 145, 14.5 }, { 215, 14.5 }, { 325, 14.5 }, { 0, 13 }, { 180, 13 } } do
	local a, reach = math.rad(shard[1]), 6.5
	while reach < shard[2] do
		local size = math.max(0.6, 2.9 * (1 - (reach - 5) / (shard[2] - 5)))
		piece("still", 0.35 + reach * 0.01, CFrame.new(math.cos(a) * reach, math.sin(a) * reach, -1.6) * CFrame.Angles(0.5, 0.4, a), size,
			if reach > shard[2] - 3 then WHITE else rgb(150, 226, 255), false, Vector3.new(-math.cos(a), -math.sin(a), 0) * 6)
		reach += size * 0.75
	end
end
local RINGS = { ringA = CFrame.Angles(0, 0, math.rad(24)) * CFrame.Angles(math.rad(14), 0, 0), ringB = CFrame.Angles(0, 0, math.rad(-24)) * CFrame.Angles(math.rad(14), 0, 0) }
for name, color in { ringA = rgb(245, 250, 255), ringB = rgb(70, 230, 240) } do
	for i = 1, 56 do
		local a = i / 56 * TAU
		local spot = CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 11.6)
		piece(name, 0.3 + i / 56 * 0.35, spot, if i % 14 == 0 then 1.7 else 0.95, color, i % 14 == 0, Vector3.new(0, 5, 0))
	end
end
local hearts: { BasePart } = {} -- the lit front of each node
do
	local tones = { rgb(216, 238, 255), rgb(90, 220, 255), rgb(70, 150, 255), rgb(160, 130, 255), rgb(80, 240, 220), rgb(150, 200, 255) }
	local spots: { Vector3 } = {}
	for i = 1, 6 do
		local a = (i - 1) / 6 * TAU + math.pi / 2
		spots[i] = Vector3.new(math.cos(a), math.sin(a), 0) * 17
	end
	for i, spot in spots do
		local at = 0.25 + i * 0.05
		for x = -1, 1 do
			for y = -1, 1 do
				for z = 0, 1 do -- the back is never seen
					if math.abs(x) + math.abs(y) + z < 3 and not (x == 0 and y == 0 and z == 0) then
						piece("still", at, CFrame.new(spot + Vector3.new(x, y, z) * 1.66), 1.58, tones[i], false, spot.Unit * 14)
					end
				end
			end
		end
		hearts[i] = piece("still", at + 0.1, CFrame.new(spot + Vector3.new(0, 0, 2.4)), 1.3, WHITE, true, spot.Unit * 14)
		local nextSpot = spots[i % 6 + 1]
		for step = 1, 9 do
			local along = spot:Lerp(nextSpot, 0.17 + (step - 1) / 8 * 0.66)
			piece("still", at + 0.15 + step * 0.02, CFrame.new(along) * CFrame.Angles(0, 0, math.atan2(nextSpot.Y - spot.Y, nextSpot.X - spot.X)), 0.95,
				rgb(130, 170, 255), false, along.Unit * 5)
		end
		for step = 1, 2 do
			piece("still", at + 0.15, CFrame.new(spot * (0.86 - step * 0.09)), 1.25, WHITE, false, spot.Unit * 5)
		end
	end
end

-- the words ------------------------------------------------------------------

-- 5x7 letters, one number a row, its bits from left to right: the same ones as on the cover
local FONT: { [string]: { number } } = {
	F = { 31, 16, 16, 30, 16, 16, 16 }, R = { 30, 17, 17, 30, 20, 18, 17 }, E = { 31, 16, 16, 30, 16, 16, 31 },
	Z = { 31, 1, 2, 4, 8, 16, 31 }, I = { 31, 4, 4, 4, 4, 4, 31 }, N = { 17, 25, 25, 21, 19, 19, 17 },
	G = { 15, 16, 16, 23, 17, 17, 15 }, X = { 17, 17, 10, 4, 10, 17, 17 }, U = { 17, 17, 17, 17, 17, 17, 14 },
	S = { 15, 16, 16, 14, 1, 1, 30 },
}
type Cell = { part: BasePart, home: Vector3, color: Color3, band: number }
type Letter = { cells: { Cell }, at: number, done: boolean? }
local WORDS = Vector2.new(62, 34) -- studs in view: the letters and room for the flying ice
local words, wordsCamera = stage("Words", 7)
look(wordsCamera, WORDS.Y, 0, -0.12)
local letters: { Letter } = {}
local function write(text: string, bottom: number, ramp: { Color3 }, at: number, every: number)
	local left = -(#text * 6 - 1) / 2
	for i = 1, #text do
		local cells: { Cell } = {}
		for row, bits in FONT[text:sub(i, i)] do
			local y = bottom + 7 - row + 0.5
			local run: number? = nil
			for column = 0, 5 do
				local on = column < 5 and bit32.band(bits, 2 ^ (4 - column)) ~= 0
				local x = left + (i - 1) * 6 + column + 0.5
				if on then
					run = run or x
					table.insert(cells, { part = voxel(words, Vector3.new(0.94, 0.94, 1.6), ramp[row]), home = Vector3.new(x, y, 0), color = ramp[row], band = x + y * 0.6 })
				elseif run then
					-- a dark plate behind each run of cells is the outline
					table.insert(cells, { part = voxel(words, Vector3.new(x - run + 0.8, 1.8, 0.6), INK, true), home = Vector3.new((run + x - 1) / 2, y - 0.08, -0.9), color = INK, band = math.huge })
					run = nil
				end
			end
		end
		for _, cell in cells do
			cell.part.Transparency = 1
		end
		table.insert(letters, { cells = cells, at = at + (i - 1) * every })
	end
end
write("FREEZING", 1, ICE, 0.2, 0.065)
local FIRST = #letters -- letters after this one start inside the ice
write("NEXUS", -8, DEEP, CRACK, 0.03)

-- a dusk between the emblem and the words, so the letters stay clear
local dusk = frame({ Name = "Dusk", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = rgb(10, 20, 66), ZIndex = 6, Parent = back })
make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.3),
	NumberSequenceKeypoint.new(0.75, 0.3), NumberSequenceKeypoint.new(1, 1) }), Parent = dusk })

-- the ice over NEXUS
type Chunk = { part: BasePart, home: CFrame, fly: Vector3, spin: Vector3, at: number }
local chunks: { Chunk } = {}
if not still then
	local shades = { rgb(214, 246, 255), rgb(170, 230, 255), rgb(138, 212, 252), rgb(188, 238, 255) }
	for x = -7, 7 do
		for y = -2, 1 do
			local home = Vector3.new(x * 2.05, y * 2.05 - 3.5, 1.4)
			local part = voxel(words, Vector3.new(1.96, 1.96, 2), shades[dice:NextInteger(1, 4)])
			part.Transparency = 1
			table.insert(chunks, { part = part, home = CFrame.new(home), at = 0.45 + (x + 7) * 0.022 + (y + 2) * 0.02,
				fly = Vector3.new(x * 1.7 + dice:NextNumber(-4, 4), dice:NextNumber(6, 20), dice:NextNumber(4, 16)),
				spin = Vector3.new(dice:NextNumber(-7, 7), dice:NextNumber(-7, 7), dice:NextNumber(-7, 7)) })
		end
	end
end

local flash = frame({ Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = FROST, BackgroundTransparency = 1, ZIndex = 8, Parent = back })

-- the progress bar -----------------------------------------------------------

local BAR = 300
local bar = clear({ Name = "Bar", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(BAR, 40), ZIndex = 9, Parent = back })
local barFit = make("UIScale", { Parent = bar })
-- a frame with stepped corners is two boxes crossing
local function stepped(name: string, inset: number, step: number, color: Color3, z: number)
	for i = 0, 1 do
		local dx, dy = inset + i * step, inset + (1 - i) * step
		frame({ Name = name, Position = UDim2.fromOffset(dx, dy), Size = UDim2.new(1, -2 * dx, 0, 18 - 2 * dy), BackgroundColor3 = color, ZIndex = z, Parent = bar })
	end
end
stepped("Outline", -2, 2, INK, 1)
stepped("Rim", 0, 2, rgb(150, 226, 255), 2)
stepped("Groove", 2, 2, rgb(10, 20, 62), 3)
local INNER = BAR - 10
local groove = clear({ Name = "Inner", Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(INNER, 8), ZIndex = 4, ClipsDescendants = true, Parent = bar })
local fill = clear({ Name = "Fill", Size = UDim2.new(0, 0, 1, 0), ClipsDescendants = true, Parent = groove })
local ice = frame({ Name = "Ice", Size = UDim2.fromOffset(INNER, 8), BackgroundColor3 = WHITE, Parent = fill })
make("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(138, 90, 232)), ColorSequenceKeypoint.new(0.4, rgb(76, 138, 250)),
	ColorSequenceKeypoint.new(0.75, rgb(60, 214, 244)), ColorSequenceKeypoint.new(1, rgb(200, 255, 252)) }), Parent = ice })
frame({ Name = "Shine", Size = UDim2.new(0, INNER, 0, 2), BackgroundColor3 = WHITE, BackgroundTransparency = 0.45, ZIndex = 2, Parent = fill })
frame({ Name = "Shade", Position = UDim2.fromOffset(0, 6), Size = UDim2.new(0, INNER, 0, 2), BackgroundColor3 = INK, BackgroundTransparency = 0.7, ZIndex = 2, Parent = fill })
local glint = frame({ Name = "Glint", Size = UDim2.new(0, 34, 1, 0), BackgroundColor3 = WHITE, ZIndex = 3, Parent = fill })
make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1) }), Parent = glint })
for i = 1, 19 do -- cut into twenty voxels
	frame({ Name = "Notch", Position = UDim2.fromOffset(math.floor(i * INNER / 20), 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = INK, BackgroundTransparency = 0.35, ZIndex = 5, Parent = groove })
end
-- the crystal riding the end of the bar
local tip = frame({ Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(15, 15), Rotation = 45, BackgroundColor3 = INK, ZIndex = 6, Parent = bar })
local gem = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(11, 11), BackgroundColor3 = rgb(110, 240, 244), Parent = tip })
frame({ Size = UDim2.fromOffset(6, 6), BackgroundColor3 = WHITE, Parent = gem })

local function caption(name: string, align: Enum.TextXAlignment, color: Color3): TextLabel
	local label = make("TextLabel", { Name = name, Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 12), BackgroundTransparency = 1, Text = "",
		Font = Enum.Font.Arcade, TextSize = 10, TextWrapped = false, TextColor3 = color, TextXAlignment = align, ZIndex = 4, Parent = bar })
	make("UIStroke", { Color = INK, Thickness = 2, Parent = label })
	return label
end
local note = caption("Note", Enum.TextXAlignment.Left, FROST)
local percent = caption("Percent", Enum.TextXAlignment.Right, WHITE)

-- layout -----------------------------------------------------------------------

local laid = Vector2.zero
local function arrange()
	local size = gui.AbsoluteSize
	local view = Workspace.CurrentCamera
	if size.X <= 1 and view then
		size = view.ViewportSize
	end
	if size.X <= 1 or size == laid then
		return
	end
	laid = size
	local w, h = size.X, size.Y
	local wide = math.min(h * 0.86, w * 0.88) -- how wide FREEZING is
	local cell = wide / 47
	local side = math.min(h * 0.8, w * 1.05)
	-- on a screen held upright the pieces close up round the middle
	local middle = h / 2
	local top = middle - math.min(h * 0.12, side * 0.15)
	local function spot(y: number): UDim2
		return UDim2.fromOffset(w / 2, y)
	end
	emblem.Position, emblem.Size = spot(top), UDim2.fromOffset(side, side)
	burst.Position, burst.Size = spot(top), UDim2.fromOffset(side * 1.12, side * 1.12)
	rays.Position = spot(top)
	for _, ray in rays:GetChildren() do
		(ray :: Frame).Size = UDim2.fromOffset(math.max(w, h) * 1.5, side * 0.16)
	end
	local line = top + side * 0.41
	words.Position, words.Size = spot(line), UDim2.fromOffset(WORDS.X * cell, WORDS.Y * cell)
	dusk.Position, dusk.Size = spot(line), UDim2.new(1, 0, 0, 24 * cell)
	barFit.Scale = math.clamp(math.min(h / 640, w / 380), 0.85, 2.2)
	bar.Position = spot(math.min(h - 26 * barFit.Scale, line + 9.6 * cell + 24 * barFit.Scale))
end
arrange()

gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()
ContextActionService:BindActionAtPriority("Loading", function()
	return Enum.ContextActionResult.Sink
end, false, 3000, Enum.KeyCode.ButtonA)

-- how far the game is ----------------------------------------------------------

-- Each step is something that has really happened. While waiting for the next the bar creeps
-- towards it and never gets there on its own.
local STEPS = { { 0.08, "CONNECTING" }, { 0.35, "LOADING THE ARCADE" }, { 0.65, "STARTING THE GAME" }, { 0.85, "OPENING YOUR SAVE" }, { 1, "READY" } }
local step, stepSince = 1, 0
local function reached(): number
	if player:GetAttribute("TitleReady") == true then
		return 5
	elseif not ReplicatedStorage:FindFirstChild("Shared") then
		return 1
	elseif not game:IsLoaded() then
		return 2
	end
	local screens = player:FindFirstChildOfClass("PlayerGui")
	return if screens and screens:FindFirstChild("FactoryHud") then 4 else 3
end

-- running ----------------------------------------------------------------------

local began = os.clock()
local t = 0 -- the show's own clock: a frozen frame pauses it instead of skipping the reveal
local shown = 0 -- how far the bar is, 0 to 1
local written = -1 -- the percentage on screen
local swept = false
local cracked = false
local skip = false
local slowness = 0 -- seconds a frame, smoothed
local beat: RBXScriptConnection

local function lift()
	beat:Disconnect()
	ContextActionService:UnbindAction("Loading")
	back.Active = false
	local function tween(object: Instance, seconds: number, wait: number, style: Enum.EasingStyle, goal: { [string]: any })
		TweenService:Create(object, TweenInfo.new(seconds, style, Enum.EasingDirection.In, 0, false, wait), goal):Play()
	end
	for _, view in { burst, emblem, words } do
		tween(view, 0.2, 0, Enum.EasingStyle.Quad, { ImageTransparency = 1 })
		if not still then
			tween(view, 0.2, 0, Enum.EasingStyle.Quad, { Size = UDim2.fromOffset(view.Size.X.Offset * 1.25, view.Size.Y.Offset * 1.25) })
		end
	end
	for _, ray in rays:GetChildren() do
		tween(ray, 0.15, 0, Enum.EasingStyle.Quad, { BackgroundTransparency = 1 })
	end
	tween(dusk, 0.15, 0, Enum.EasingStyle.Quad, { BackgroundTransparency = 1 })
	flash.Visible = false
	tween(barFit, 0.18, 0, Enum.EasingStyle.Back, { Scale = 0 })
	for i, column in columns do
		local fromMiddle = math.abs(i - (COLUMNS + 1) / 2) - 0.5
		if still then
			tween(column, 0.25, 0.1, Enum.EasingStyle.Quad, { BackgroundTransparency = 1 })
		else
			tween(column, 0.36, 0.1 + fromMiddle * 0.035, Enum.EasingStyle.Quad, { Position = UDim2.new((i - 1) / COLUMNS, 0, -1, -24) })
		end
	end
	if still then
		for _, flake in flakes do
			flake.object.Visible = false
		end
	end
	task.delay(0.65, function()
		gui:Destroy()
	end)
end

local function drawEmblem()
	local spin = CFrame.Angles(0, if still then 0.5 else 0.5 + t * 0.9, 0)
	local frames: { [string]: CFrame } = {
		still = TURN,
		core = TURN * spin,
		ringA = TURN * RINGS.ringA * CFrame.Angles(0, if still then 0 else t * 1.1, 0),
		ringB = TURN * RINGS.ringB * CFrame.Angles(0, if still then 0 else -t * 1.1, 0),
	}
	for _, p in pieces do
		if p.done and p.set == "still" then
			continue
		end
		local alpha = if still then 1 else since(t, p.at, 0.4)
		if alpha <= 0 then
			continue
		end
		if not p.done then
			p.part.Transparency = 0
			p.done = alpha >= 1
		end
		local home = frames[p.set] * p.home
		p.part.CFrame = if alpha >= 1 then home else home + frames[p.set]:VectorToWorldSpace(p.from) * (1 - past(alpha))
	end
	local pulse = if still then 0 else 1 - out(since(t, CRACK, 0.5))
	if t < CRACK then
		pulse = 0
	end
	look(emblemCamera, EMBLEM * (1 - pulse * 0.04), if still then -0.2 else math.sin(t * 0.8) * 0.28, -0.2)
end

local function drawWords()
	for i, letter in letters do
		if letter.done then
			continue
		end
		local alpha = if still then 1 else since(t, letter.at, if i <= FIRST then 0.3 else 0.26)
		if alpha <= 0 then
			continue
		end
		letter.done = alpha >= 1
		-- FREEZING falls into place; NEXUS jumps out at the player
		local move = if i <= FIRST then Vector3.new(0, (1 - past(alpha)) * 9, 0) else Vector3.new(0, 0, math.sin(alpha * math.pi) * 7)
		for _, cell in letter.cells do
			cell.part.Transparency = 0
			cell.part.CFrame = TURN * CFrame.new(cell.home + move)
			cell.part.Color = if cell.band == math.huge then INK else WHITE:Lerp(cell.color, alpha * alpha)
		end
	end
	for i = #chunks, 1, -1 do
		local chunk = chunks[i]
		local gone = t - CRACK
		if gone > 0.75 then
			chunk.part:Destroy()
			table.remove(chunks, i)
		elseif gone > 0 then
			local turn = chunk.spin * gone
			chunk.part.CFrame = TURN * (chunk.home + chunk.fly * gone + Vector3.new(0, -46 * gone * gone, 0)) * CFrame.Angles(turn.X, turn.Y, turn.Z)
			chunk.part.Transparency = 0.12 + 0.88 * since(gone, 0.4, 0.35)
		else
			local alpha = since(t, chunk.at, 0.22)
			if alpha > 0 then
				-- shakes just before it breaks
				local shake = if gone > -0.16 then math.sin(t * 90 + i) * 0.16 else 0
				chunk.part.Transparency = 0.12
				chunk.part.CFrame = TURN * (chunk.home + Vector3.new(shake, 0, (1 - out(alpha)) * 5))
			end
		end
	end
	-- a shine runs over both words every few seconds
	if not still and t > 1.6 then
		local across = ((t - 1.6) % 2.6) / 0.8
		if across <= 1.1 or not swept then
			swept = across > 1.1
			local at = -34 + across * 68
			for _, letter in letters do
				for _, cell in letter.cells do
					local near = 1 - math.abs(cell.band - at) / 4
					if near > -1 or swept then -- the last pass puts every color back
						cell.part.Color = cell.color:Lerp(WHITE, math.clamp(near, 0, 1) * 0.85)
					end
				end
			end
		end
	end
end

local function drawBar(dt: number)
	local waited = os.clock() - began
	local now = reached()
	if now ~= step then
		step, stepSince = now, waited
	end
	local late = waited >= (if game:IsLoaded() then MOST else MOST_EMPTY)
	local goal = STEPS[step][1]
	if late then
		goal = 1
	elseif step < #STEPS then
		goal += (STEPS[step + 1][1] - goal) * 0.85 * (1 - math.exp(-(waited - stepSince) / 6))
	end
	shown = math.max(shown, math.min(goal, shown + dt / (LEAST - 0.4)))

	local x = shown * INNER
	fill.Size = UDim2.new(0, x, 1, 0)
	tip.Position = UDim2.fromOffset(5 + x, 9)
	if not still then
		glint.Position = UDim2.fromOffset((t * 0.8 % 1) * (x + 68) - 34, 0)
		tip.Rotation = 45 + t * 90
	end
	local count = math.floor(shown * 100 + 0.001)
	if count ~= written then
		written = count
		percent.Text = `{count}%`
	end
	local text = STEPS[if shown >= 1 then #STEPS else math.min(step, #STEPS - 1)][2]
	if shown < 1 and waited > SLOW and waited % 6 < 3 then
		text = "SLOW CONNECTION"
	end
	if note.Text ~= text then
		note.Text = text
	end
end

beat = RunService.RenderStepped:Connect(function(dt: number)
	arrange()
	t += math.min(dt, 0.1)
	slowness += (math.min(dt, 0.2) - slowness) * 0.1
	drawBar(dt)
	drawWords()
	-- a struggling device draws the emblem and the snow every other frame
	skip = slowness > 1 / 35 and not skip
	if not skip then
		drawEmblem()
		if not still then
			burst.Rotation = -t * 5
			rays.Rotation = t * 6
		end
		for _, flake in flakes do
			local y = if still then flake.y else (flake.y + t * flake.speed) % 1
			flake.object.Position = UDim2.fromScale(flake.x + (if still then 0 else math.sin(t + flake.sway) * 0.12), y * 1.1 - 0.05)
			if flake.turn > 0 and not still then
				flake.object.Rotation = t * flake.turn
			end
		end
	end
	if t >= CRACK and not cracked then
		cracked = true
		for _, heart in hearts do
			heart.Size = Vector3.one * 1.9
		end
	end
	if not still then
		flash.BackgroundTransparency = if cracked then 0.45 + 0.55 * out(since(t, CRACK, 0.35)) else 1
	end
	if shown >= 1 and t >= LEAST then
		lift()
	end
end)
