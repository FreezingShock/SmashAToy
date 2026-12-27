-- The day and night sky on this player's screen. A Roblox Sky can only snap from one picture to another, so the
-- sky is two cubes of pictures round the camera: the back one shows the time it is, and the front one, a little
-- smaller, fades in the time that comes next. Times and clock: shared/DaySky.
--
-- The sun is Roblox's own (Nate, 2026-12-26): its picture, where Lighting says the sun is, so it sits at the end of the
-- sun rays and shadows. The cubes would cover the engine's, so it is drawn again on the front cube, and the moon too.
-- They are pictures in the faces themselves: a part of their own is sorted by the camera angle and gets cut by a face.
--
-- Nothing on screen ever changes at once. A cube takes other pictures only while it cannot be seen: the front one
-- while it is clear, the back one while the front hides it. A picture that is late holds the sky as it is.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DaySky = require(Shared:WaitForChild("DaySky"))
local LightLooks = require(Shared:WaitForChild("LightLooks"))
local Atmosphere = require(script.Parent.Atmosphere)
local GodRays = require(script.Parent.GodRays)
local Pace = require(script.Parent.Pace)

local DayNight = {}

local HALF = 485 -- studs to the back cube: past the whole map from any corner, and above -500, where Roblox deletes parts
local INNER = 0.99 -- the front cube, as a share of the back one
-- The back faces overlap by a pixel, so no gap shows at the edges. The front ones only touch: an overlap is drawn twice,
-- which showed as a line through the moon (Studio, 2026-12-26), and behind any gap is the back cube
local LAP = 1.002
local THICK = 0.05
local PIXELS = 1024
local GLOW = { sun = 3, moon = 1.5 } -- at 1 the tone curve leaves white grey; past the bloom's threshold the sun shines
local CLEAR = 0.998 -- "unseen", but still drawn: Roblox may put off loading a picture that is fully clear
local STEP = 1 / 200 -- a smaller change in a fade cannot be seen, and each change redraws the picture
local MOVED = 0.1 -- studs the camera goes before the sky follows
local SETTLE = 0.25 -- seconds between a picture being loaded and being trusted on screen
local SURE = 3 -- seconds until Roblox's word that a picture has arrived will do, though none was seen drawn
local FRESH = 0.1 -- seconds after a change before IsLoaded is believed: it may still speak of the old picture
local LATE, REFUSED = 20, 4 -- seconds until pictures that did not come are asked for again; the second after a failure
local SLUGGISH = 20 -- seconds a device is slow, without a break, before it gets the short list of times
local RISE = 1 -- seconds the sky takes to come up over the usual one
local PATIENCE = 2 -- seconds someone who joins waits for the second picture before the first goes up alone
local CATCH_UP = 0.15 -- of a fade a second, at most, when the sky is behind the clock
local AWAY, UNDER = 3000, -50 -- the space room and the claw's prize chamber have a sky of their own

type Layer = {
	name: string?,
	labels: { [string]: ImageLabel },
	-- The same six pictures, a pixel each on the player's screen. Roblox only loads what is drawn, so a face behind
	-- the camera never would: these say when a picture is there, and keep it ready for when the player turns round
	seeds: { [string]: ImageLabel },
	arrived: { [string]: boolean },
	guis: { SurfaceGui }, asked: number, failed: boolean, loaded: number?, clear: number,
}
type Body = { on: { [string]: { gui: SurfaceGui, label: ImageLabel } }, degrees: number, clear: number }

local folder: Folder? = nil
local place: Instance = Workspace -- where the cubes hang
local parts: { BasePart } = {}
local offsets: { CFrame } = {}
local back: Layer, front: Layer
local sun: Body, moon: Body
local nursery: ScreenGui
local alpha = 0 -- how far the front cube has faded in
local open = false -- the sky has come up
local risen = 0 -- how far, 0 to 1
local waited = 0 -- seconds the first picture has been ready alone
local hung: string? = nil -- the time the real sky shows
local hidden = false
local at: Vector3? = nil
local few = false
local sluggish = 0 -- seconds this device has been slow
local lit: DaySky.Light? = nil
local trying: { back: string, front: string?, alpha: number }? = nil -- Studio's test pictures

local function paper(part: BasePart, order: number): (SurfaceGui, ImageLabel)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Paper"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(PIXELS, PIXELS)
	gui.ClipsDescendants = true
	gui.LightInfluence = 0
	gui.MaxDistance = 0
	gui.ZOffset = order
	gui.Active = false
	local label = Instance.new("ImageLabel")
	label.Name = "Picture"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.ImageTransparency = CLEAR
	label.Parent = gui
	gui.Parent = part
	return gui, label
end

local function cube(name: string, half: number, lap: number, order: number): Layer
	local layer: Layer = { labels = {}, seeds = {}, arrived = {}, guis = {}, asked = 0, failed = false, clear = CLEAR }
	for face, way in DaySky.Faces do
		-- its front looks back at the camera
		local frame = CFrame.lookAt(way.out * half, Vector3.zero, way.top)
		local part = Instance.new("Part")
		part.Name = `{name}_{face}`
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Transparency = 1
		-- the side that is seen lies half the thickness nearer, where the cube is that much smaller
		local wide = (half - THICK / 2) * 2 * lap
		part.Size = Vector3.new(wide, wide, THICK)
		part.CFrame = frame
		local gui, label = paper(part, order)
		part.Parent = folder
		local seed = Instance.new("ImageLabel")
		seed.Name = part.Name
		seed.Size = UDim2.fromOffset(1, 1)
		seed.Position = UDim2.fromOffset(#parts, 0)
		seed.BackgroundTransparency = 1
		seed.ImageTransparency = CLEAR
		seed.Parent = nursery
		layer.labels[face], layer.seeds[face] = label, seed
		table.insert(layer.guis, gui)
		table.insert(parts, part)
		table.insert(offsets, frame)
	end
	return layer
end

-- the sun or the moon: a picture on each face of the front cube, moved and shown where it is wanted
local function body(name: string, picture: string, degrees: number, glow: number): Body
	local one: Body = { on = {}, degrees = degrees, clear = 1 }
	for face in DaySky.Faces do
		local gui, label = paper((folder :: Folder):FindFirstChild("Front_" .. face) :: BasePart, 2)
		gui.Name = name
		gui.Brightness = glow
		gui.Enabled = false
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Image = picture
		one.on[face] = { gui = gui, label = label }
	end
	return one
end

local function clearness(layer: Layer, value: number)
	if layer.clear ~= value then
		layer.clear = value
		for _, label in layer.labels do
			label.ImageTransparency = value
		end
	end
end

local function fade(value: number)
	-- the ends are exact, what is between only moves in steps that can be seen
	if value ~= alpha and (value == 0 or value == 1 or math.abs((1 - value) - front.clear) >= STEP) then
		clearness(front, if value == 0 then CLEAR else 1 - value)
	end
	alpha = value
end

local function ask(layer: Layer)
	local began = os.clock()
	layer.asked, layer.failed, layer.loaded = began, false, nil
	layer.arrived = {}
	local list = {}
	for _, label in layer.seeds do
		table.insert(list, label)
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list, function(id: string, status: Enum.AssetFetchStatus)
				if layer.asked ~= began then
					return
				elseif status == Enum.AssetFetchStatus.Success then
					layer.arrived[id] = true
				else
					layer.failed = true
				end
			end)
		end)
	end)
end

local function hang(layer: Layer, name: string)
	local pictures, gain = DaySky.pictures(name)
	if layer.name == name or not pictures then
		return
	end
	layer.name = name
	for face, label in layer.labels do
		label.Image = pictures[face]
		layer.seeds[face].Image = pictures[face]
	end
	for _, gui in layer.guis do
		gui.Brightness = gain
	end
	ask(layer)
end

-- whether one face's picture can be shown
local function here(layer: Layer, face: string): boolean
	local seed = layer.seeds[face]
	return seed.IsLoaded or layer.labels[face].IsLoaded or (layer.arrived[seed.Image] and os.clock() - layer.asked > SURE) or false
end

-- whether all six pictures are there and have had a moment to reach the screen
local function whole(layer: Layer): boolean
	local now = os.clock()
	if now - layer.asked < FRESH then
		return false
	end
	if not layer.loaded then
		for wanted in layer.labels do
			if not here(layer, wanted) then
				if now - layer.asked > (if layer.failed then REFUSED else LATE) then
					-- nobody sees this layer now, so each missing picture can be put up afresh
					for face, label in layer.labels do
						if not here(layer, face) then
							local image = label.Image
							for _, missing in { label, layer.seeds[face] } do
								missing.Image = ""
								missing.Image = image
							end
						end
					end
					ask(layer)
				end
				return false
			end
		end
		layer.loaded = now
	end
	return now - (layer.loaded :: number) >= SETTLE
end

-- One step toward showing `now` with `following` faded in by `part`
local function turn(now: string, following: string, part: number, reach: number, dt: number)
	if not open then
		hang(back, now)
		hang(front, following)
		local first, second = whole(back), whole(front)
		if first and (second or waited > PATIENCE) then
			open = true
			fade(if second then part else 0)
		end
		waited = if first then waited + dt else 0
		return
	end
	if risen < 1 then
		-- up over the usual sky. The front rises with the back, or it would be there at once
		risen = math.min(1, risen + dt / RISE)
		clearness(back, if risen >= 1 then 0 else 1 - risen)
		clearness(front, math.min(CLEAR, 1 - alpha * risen))
		return
	end
	if back.name == now and front.name == following then
		if whole(front) then
			fade(alpha + math.clamp(part - alpha, -reach, reach))
		end
	elseif alpha == 0 then
		-- the front cannot be seen: it takes what comes next, or, after a jump in time, what it is now
		hang(front, if back.name == now then following else now)
		if front.name == now and whole(front) then
			fade(math.min(1, reach))
		end
	elseif alpha == 1 then
		-- the front hides the back: the back takes the same pictures, and then the front can go
		hang(back, front.name :: string)
		if whole(back) then
			fade(0)
		end
	else
		-- between two pictures and one is not wanted any more: finish the fade toward the one that is, or the nearer
		local up = if front.name == now then true elseif back.name == now then false else alpha >= 0.5
		fade(math.clamp(alpha + (if up then reach else -reach), 0, 1))
	end
end

-- Puts the sun or moon where it is seen looking `toward` it, on each face it touches
local function show(one: Body, toward: Vector3, much: number)
	-- a picture that has not come yet draws nothing, so it needs no waiting
	local clear = if much <= 0 then 1 else math.floor((1 - much) / STEP + 0.5) * STEP
	for face, on in one.on do
		local spot = if clear < 1 and not hidden then DaySky.onFace(face, toward, one.degrees) else nil
		if on.gui.Enabled ~= (spot ~= nil) then
			on.gui.Enabled = spot ~= nil
		end
		if spot then
			local label = on.label
			label.ImageTransparency = clear
			label.Position = UDim2.fromScale(0.5 + spot.x, 0.5 + spot.y)
			label.Size = UDim2.fromScale(spot.long, spot.wide)
			label.Rotation = spot.turn
		end
	end
	one.clear = clear
end

local function hide(on: boolean)
	hidden = on
	for _, layer in { back, front } do
		for _, gui in layer.guis do
			gui.Enabled = not on
		end
	end
	if on then
		show(sun, Vector3.yAxis, 0)
		show(moon, Vector3.yAxis, 0)
		Atmosphere.sun(0)
	end
end

local function far(a: DaySky.Light, b: DaySky.Light): boolean
	return math.abs(a.sun - b.sun) + math.abs(a.shafts - b.shafts) + math.abs(a.shade.R - b.shade.R) + math.abs(a.shade.B - b.shade.B) > 0.004
end

-- The real sky follows once the cubes hide it, so glass and metal show the same time
local function follow()
	local name = back.name
	if risen >= 1 and name and name ~= hung and whole(back) then
		hung = name
		Atmosphere.behind(DaySky.behind(name))
	end
end

-- takes the sky down: the usual one is behind it
local function lower()
	open, risen, waited, alpha = false, 0, 0, 0
	for _, layer in { back, front } do
		clearness(layer, CLEAR)
		layer.name = nil
		for face, label in layer.labels do
			label.Image, layer.seeds[face].Image = "", ""
		end
	end
	show(sun, Vector3.yAxis, 0)
	show(moon, Vector3.yAxis, 0)
	Atmosphere.sun(0)
	if hung then
		hung = nil
		Atmosphere.behind(nil)
	end
end

-- `world` and `screen` hold the cubes and the loading pixels: Studio's edit view (tools/studio-preview) has no player
function DayNight.init(world: Instance?, screen: Instance?)
	if not DaySky.enabled then
		return
	end
	few = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local home = Instance.new("Folder")
	home.Name = "DaySky"
	folder = home
	nursery = Instance.new("ScreenGui")
	nursery.Name = "DaySkyPictures"
	nursery.ResetOnSpawn = false
	nursery.DisplayOrder = -100
	back = cube("Back", HALF, LAP, 0)
	front = cube("Front", HALF * INNER, 1, 1)
	sun = body("Sun", LightLooks.Sun.picture, LightLooks.Sun.degrees, GLOW.sun)
	moon = body("Moon", DaySky.picture("moon_glow") or "", DaySky.MoonDegrees, GLOW.moon)
	place = world or Workspace
	home.Parent = place
	nursery.Parent = screen or (Players.LocalPlayer :: Player):WaitForChild("PlayerGui")
end

-- `hurry` makes a jump in time fade that much faster, for the same preview
function DayNight.update(dt: number, hurry: number?)
	if not folder or not (trying or DaySky.ready()) then
		return
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local off = eye.Magnitude > AWAY or eye.Y < UNDER
	if off ~= hidden then
		hide(off)
	end
	local hour, speed = DaySky.read(Workspace)

	-- the light leans a little with the hour, in steps too small to see
	local light = DaySky.light(hour)
	if not lit or far(light, lit) then
		lit = light
		Atmosphere.day(light)
		GodRays.day(light.shafts)
	end
	if off then
		return
	end

	if not at or (eye - at).Magnitude > MOVED then
		at = eye
		local frames = table.create(#parts)
		for i, offset in offsets do
			frames[i] = offset + eye
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local test = trying
	if test then
		turn(test.back, test.front or test.back, test.alpha, 1, dt)
	else
		sluggish = if Pace.light() then sluggish + dt else 0
		few = few or sluggish > SLUGGISH
		local now, following, part = DaySky.at(hour, if few then DaySky.Fewer else DaySky.Times)
		-- a test that runs the clock faster needs faster fades
		turn(now.name, following.name, part, math.max(CATCH_UP * (hurry or 1), speed / DaySky.Length * 24 * 3) * math.min(dt, 0.1), dt)
	end
	follow()

	-- the sun stands where the light comes from, all day; the moon goes across the night
	local day = DaySky.sunlit(hour)
	local toMoon, night = DaySky.moon(hour)
	local shown = if test then 0 else risen
	show(sun, Lighting:GetSunDirection(), day * shown)
	show(moon, toMoon, night * shown)
	Atmosphere.sun(day * shown)
end

-- For Studio (client command `sky`): what is up now, and pictures of one time held still, such as the
-- pack's named test faces: DayNight.try({ back = "test", front = "test", alpha = 0.5 }); false ends it
function DayNight.try(what: any): any
	if type(what) == "table" and what.back then
		lower()
		trying = { back = what.back, front = what.front, alpha = what.alpha or 0 }
	elseif what == false then
		trying = nil
		lower()
	end
	if type(what) == "table" and what.shift then
		DaySky.Shift = what.shift -- on this screen: the winter light with 0, or with the hour's lean at 1
	end
	local hour, speed = DaySky.read(Workspace)
	if type(what) == "table" and what.cubes ~= nil then
		folder.Parent = if what.cubes then place else nil -- to see the real sky behind them
	end
	return { hour = hour, speed = speed, back = back.name, front = front.name, faded = alpha, open = open, hidden = hidden, fewer = few, ready = DaySky.ready() }
end

return DayNight
