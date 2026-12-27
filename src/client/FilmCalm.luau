-- The calm room of a film shot (`calm` in shared/FilmShots): round the pad the glow goes out, walls and
-- furniture darken, and signs, name plates, damage numbers and snow disappear, so that only the toy is bright.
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
FilmCalm.Pad = 13 -- studs from the pad's middle that keep their color, up to `Step` above it
FilmCalm.Step = 2.5
FilmCalm.Floor = 30 -- studs: a part wider than this is the floor, not the pad, and darkens
FilmCalm.Sky = 95 -- studs from the pad to the dark sheets that cover the sky
FilmCalm.Sharp = 16 -- studs before and behind the toy that stay sharp

local undo: { () -> () } = {}
local boards: { [LayerCollector]: boolean } = {} -- signs, and whether each was on
local links: { RBXScriptConnection } = {}
local lens: DepthOfFieldEffect? = nil

local function set(thing: any, key: string, value: any)
	local old = thing[key]
	table.insert(undo, function()
		thing[key] = old
	end)
	thing[key] = value
end

local function board(thing: Instance)
	if (thing:IsA("BillboardGui") or thing:IsA("SurfaceGui")) and boards[thing] == nil then
		boards[thing] = thing.Enabled
		thing.Enabled = false
	end
end

-- the toy, its pieces and the people stay as they are
local function kept(): { [Instance]: boolean }
	local out = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			out[player.Character] = true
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
		if (away * Vector3.new(1, 0, 1)).Magnitude < FilmCalm.Pad and away.Y < FilmCalm.Step and math.max(thing.Size.X, thing.Size.Z) < FilmCalm.Floor then
			return
		elseif thing.Material == Enum.Material.Neon or CollectionService:HasTag(thing, "WinterFlake") then
			set(thing, "LocalTransparencyModifier", 1)
		elseif thing.Transparency < 1 then
			set(thing, "Color", thing.Color:Lerp(FilmCalm.Dark, FilmCalm.Share))
		end
	elseif thing:IsA("ParticleEmitter") or thing:IsA("Beam") or thing:IsA("Trail") then
		set(thing, "Enabled", false)
	elseif thing:IsA("Light") then
		local at = thing.Parent
		local spot = if at and at:IsA("BasePart") then at.Position elseif at and at:IsA("Attachment") then at.WorldPosition else pad
		if ((spot - pad) * Vector3.new(1, 0, 1)).Magnitude > FilmCalm.Pad then
			set(thing, "Brightness", thing.Brightness * FilmCalm.Lamps)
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
	-- last change first, so that a thing changed twice ends as it began
	for i = #undo, 1, -1 do
		pcall(undo[i]) -- it may be gone by now
	end
	table.clear(undo)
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
		table.insert(undo, function()
			sheet:Destroy()
		end)
	end
	local blur = Instance.new("DepthOfFieldEffect")
	blur.Name, blur.FarIntensity, blur.NearIntensity, blur.InFocusRadius = "FilmLens", 0.75, 0, FilmCalm.Sharp
	blur.Parent = Lighting
	lens = blur
end

-- Every frame: signs switch themselves on again, and the toy stays the sharp thing. `far` is studs to it.
function FilmCalm.hold(far: number)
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
