-- The calm room of a film shot (`calm` in shared/FilmShots): everything round the smash pad disappears, the
-- floor and the pad go dark, and signs, name plates, damage numbers and snow stay away, so that only the toy
-- is bright. An Arcade builds itself and its light shafts switch on again meanwhile, so `hold` keeps it so.
-- Changes this screen alone and puts everything back afterwards. Only client/Film.luau uses it, in Studio.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FilmCalm = {}

FilmCalm.Dark = Color3.fromRGB(16, 18, 40) -- what the room fades toward
FilmCalm.Share = 0.7 -- how far
FilmCalm.Lamps = 0.35 -- what is left of a lamp that hangs away from the pad
FilmCalm.Pad = 13 -- studs from the pad's middle where low parts are the pad: dark, not gone
FilmCalm.Step = 2.5 -- studs above the pad's top that still count as low
FilmCalm.Floor = 30 -- studs: a low part wider than this is the floor, and stays, dark
FilmCalm.Sky = 95 -- studs from the pad to the dark sheets that cover the sky
FilmCalm.Effects = { LooseVoxels = true, VoxelGlow = true } -- folders in Workspace that belong to the toy
FilmCalm.Sharp = 16 -- studs before and behind the toy that stay sharp

type Held = { thing: any, key: string, was: any, now: any, make: (any) -> any }

local held: { Held } = {}
local sheets: { Part } = {}
local boards: { [LayerCollector]: boolean } = {} -- signs, and whether each was on
local links: { RBXScriptConnection } = {}
local lens: DepthOfFieldEffect? = nil

-- `make` turns the value the game wants into the film's. The game may want another one later: see `hold`.
local function set(thing: any, key: string, make: (any) -> any)
	local was = thing[key]
	thing[key] = make(was)
	table.insert(held, { thing = thing, key = key, was = was, now = thing[key], make = make })
end

local function gone(): number
	return 1
end
local function out(): boolean
	return false
end
local function dark(color: Color3): Color3
	return color:Lerp(FilmCalm.Dark, FilmCalm.Share)
end
local function low(brightness: number): number
	return brightness * FilmCalm.Lamps
end

local function board(thing: Instance)
	if (thing:IsA("BillboardGui") or thing:IsA("SurfaceGui")) and boards[thing] == nil then
		boards[thing] = thing.Enabled
		thing.Enabled = false
	end
end

-- the toy, its pieces, the weapons' effects and the people stay as they are
local function kept(): { [Instance]: boolean }
	local out = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			out[player.Character] = true
		end
	end
	for _, child in Workspace:GetChildren() do
		-- effects hang on loose parts of their own, and flying pieces have a folder
		if (child:IsA("BasePart") and not child:IsA("Terrain")) or FilmCalm.Effects[child.Name] then
			out[child] = true
		end
	end
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		local toy = plot:FindFirstChild("Toy")
		if toy then
			out[toy] = true
		end
	end
	return out
end

local function dim(thing: Instance, pad: Vector3)
	if thing:IsA("BasePart") then
		local away = thing.Position - pad
		local flat = (away * Vector3.new(1, 0, 1)).Magnitude
		local floor = math.max(thing.Size.X, thing.Size.Z) >= FilmCalm.Floor
		if away.Y < FilmCalm.Step and thing.Size.Y < FilmCalm.Floor / 4 and (floor or flat < FilmCalm.Pad) and thing.Material ~= Enum.Material.Neon then
			set(thing, "Color", dark)
		elseif floor or flat < FilmCalm.Sky * 1.5 then -- the sheets hide what is farther
			set(thing, "LocalTransparencyModifier", gone)
		end
	elseif thing:IsA("Decal") then
		set(thing, "LocalTransparencyModifier", gone)
	elseif thing:IsA("ParticleEmitter") or thing:IsA("Beam") or thing:IsA("Trail") then
		set(thing, "Enabled", out)
	elseif thing:IsA("Light") then
		local at = thing.Parent
		local spot = if at and at:IsA("BasePart") then at.Position elseif at and at:IsA("Attachment") then at.WorldPosition else pad
		if ((spot - pad) * Vector3.new(1, 0, 1)).Magnitude > FilmCalm.Pad then
			set(thing, "Brightness", low)
		end
	end
end

function FilmCalm.active(): boolean
	return #links > 0
end

function FilmCalm.off()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	for _, one in held do
		one.thing[one.key] = one.was
	end
	table.clear(held)
	for _, sheet in sheets do
		sheet:Destroy()
	end
	table.clear(sheets)
	for sign, was in boards do
		sign.Enabled = was
	end
	table.clear(boards)
	if lens then
		lens:Destroy()
		lens = nil
	end
end

function FilmCalm.on(pad: Vector3)
	assert(RunService:IsStudio(), "Studio only")
	FilmCalm.off()
	local screens = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local keep = kept()
	local function walk(thing: Instance)
		for _, child in thing:GetChildren() do
			board(child)
			if not keep[child] then
				dim(child, pad)
				walk(child)
			else
				for _, inside in child:GetDescendants() do
					board(inside) -- a mood bubble, a name plate
					if thing == Workspace and inside:IsA("ParticleEmitter") and inside.Enabled and child:IsA("BasePart") then
						set(inside, "Enabled", out) -- snow and dust fall all the time; an effect waits for its hit
					end
				end
			end
		end
	end
	walk(Workspace)
	for _, root in { Workspace, screens } :: { any } do
		if root == screens then
			for _, inside in root:GetDescendants() do
				board(inside)
			end
		end
		table.insert(links, root.DescendantAdded:Connect(board))
	end
	-- what the rooms get while the shot runs: parts that load late, a thing the Arcade builds
	local factories = Workspace:FindFirstChild("Factories")
	if factories then
		table.insert(links, factories.DescendantAdded:Connect(function(thing)
			local at: Instance? = thing
			while at and at ~= factories do
				if keep[at] then
					return
				end
				at = at.Parent
			end
			dim(thing, pad)
		end))
	end
	-- dark sheets round and over everything: the sky is the brightest thing behind a toy seen from below
	local far, tall = FilmCalm.Sky, FilmCalm.Sky * 1.2
	for _, side in { { far, 0 }, { -far, 0 }, { 0, far }, { 0, -far }, { 0, 0 } } do
		local lid = side[1] == 0 and side[2] == 0
		local sheet = Instance.new("Part")
		sheet.Name, sheet.Anchored, sheet.CastShadow, sheet.CanCollide, sheet.CanQuery, sheet.CanTouch = "FilmSky", true, false, false, false, false
		sheet.Material, sheet.Color = Enum.Material.SmoothPlastic, FilmCalm.Dark
		sheet.Size = if lid then Vector3.new(far * 2, 1, far * 2) else Vector3.new(if side[1] == 0 then far * 2 else 1, tall, if side[2] == 0 then far * 2 else 1)
		sheet.Position = pad + Vector3.new(side[1], if lid then tall else tall / 2, side[2])
		sheet.Parent = Workspace
		table.insert(sheets, sheet)
	end
	local blur = Instance.new("DepthOfFieldEffect")
	blur.Name, blur.FarIntensity, blur.NearIntensity, blur.InFocusRadius = "FilmLens", 0.75, 0, FilmCalm.Sharp
	blur.Parent = Lighting
	lens = blur
end

-- Every frame, after the game has drawn its own: what it gave back goes again, and the toy stays the sharp
-- thing. `far` is studs to it.
function FilmCalm.hold(far: number)
	for _, one in held do
		local value = one.thing[one.key]
		if value ~= one.now then
			one.was = value
			one.thing[one.key] = one.make(value)
			one.now = one.thing[one.key]
		end
	end
	for sign in boards do
		if sign.Enabled then
			boards[sign] = true
			sign.Enabled = false
		end
	end
	if lens then
		lens.FocusDistance = far
	end
end

return FilmCalm
