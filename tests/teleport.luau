-- lune run tests/teleport          (from the game folder)
-- The voxel teleport: the math of the cubes and the cover, then the real server and client going to
-- the player's room: covered before the jump, button mashing, slow loading, refusals, dying.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Mock = require("./mock")
local V, CF = roblox.Vector3, roblox.CFrame

local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

math.randomseed(5)
local server, client, shared = Mock.loadProject(if fs.isFile("default.project.json") then "." else "..")
local Warp = Mock.require(shared:FindFirstChild("Warp"))

-- the math ----------------------------------------------------------------------
do
	local sizes = { V.new(2, 2, 1), V.new(1, 2, 1), V.new(1, 2, 1), V.new(1, 2, 1), V.new(1, 2, 1), V.new(1.2, 1.2, 1.2) }
	for _, limit in { 45, 80, 150 } do
		local cell, total = Warp.voxel(sizes, limit), 0
		for _, size in sizes do
			total += #Warp.split(size, 3, 0, 6, cell, math.random)
		end
		check(total <= limit and total > limit * 0.3, `a body is about {limit} cubes, got {total}`)
	end
	local part = CF.new(4, 3, -2) * CF.Angles(0.3, 1, 0)
	local volume = 0
	for _, piece in Warp.split(V.new(2, 2, 1), 3, 0, 6, 0.5, math.random) do
		local at, size = Warp.piece(piece, part, part.Position, 0)
		volume += size.X * size.Y * size.Z
		check((at.Position - (part * piece.offset).Position).Magnitude < 1e-3, "a whole body has every cube in its place")
		local _, gone = Warp.piece(piece, part, part.Position, 1)
		check(gone.Magnitude < 1e-3, "and nothing is left at the end")
		local last = at.Position
		for step = 1, 100 do
			local now = Warp.piece(piece, part, part.Position, step / 100).Position
			check((now - last).Magnitude < 0.6, "no cube jumps")
			last = now
		end
	end
	check(math.abs(volume - 4) < 1e-3, "the cubes fill the part")

	for _, view in { { 1280, 720 }, { 844, 390 }, { 390, 844 } } do
		local w, h = view[1], view[2]
		local cells, columns, rows = Warp.cells(w, h, if h < 500 then 14 else 16, 16, math.random)
		check(#cells == columns * rows and #cells <= 600, `few enough cells: {#cells}`)
		local far = Warp.farthest(w, h, w / 2, h * 0.6)
		for _, cell in cells do
			local x, y, size, turn = Warp.cell(cell, 1, w / 2, h * 0.6, far)
			check(math.abs(x - cell.x) < 1e-6 and math.abs(y - cell.y) < 1e-6 and size > cell.size and math.abs(turn) < 1e-6, "a finished cell sits square in its place")
			local _, _, none = Warp.cell(cell, 0, w / 2, h * 0.6, far)
			check(none == 0, "none show at the start")
		end
		for x = 1, w, 13 do
			for y = 1, h, 13 do
				local covered = false
				for _, cell in cells do
					covered = covered or (math.abs(cell.x - x) <= cell.size / 2 and math.abs(cell.y - y) <= cell.size / 2)
				end
				check(covered, "no hole in the cover")
			end
		end
	end
end

-- the pictures --------------------------------------------------------------------
local WarpArt = Mock.require(shared:FindFirstChild("WarpArt"))
do
	local toys = {}
	for _, module in shared:FindFirstChild("Toys"):GetChildren() do
		table.insert(toys, Mock.require(module))
	end
	local function good(choice: any, name: string)
		for _, size in { { 29, 16 }, { 31, 14 }, { 16, 35 }, { 16, 16 } } do
			local cells, shades = WarpArt.paint(choice, size[1], size[2]), {}
			check(#cells == size[1] * size[2], name .. " fills the screen")
			local kinds = 0
			for _, c in cells do
				local key = `{c[1] // 1},{c[2] // 1},{c[3] // 1}`
				kinds += if shades[key] then 0 else 1
				shades[key] = true
			end
			check(kinds >= 3, name .. " is a picture, not a blank")
		end
	end
	for _, toy in toys do
		good({ toy = toy, says = "HI", back = 1 }, toy.id)
		good({ toy = toy, says = "OW", flipped = true, back = 1 }, toy.id)
	end
	for _, picture in WarpArt.List do
		good({ picture = picture, back = picture.back }, picture.id)
		check(#(picture.rows or {}) <= 14, picture.id .. " fits a phone")
		for _, row in picture.rows or {} do
			check(#row == 22, picture.id .. " has even rows")
		end
	end
	for _, when in { "travel", "death" } do
		local last, seen, different, picked = nil, {}, 0, nil
		for _ = 1, 400 do
			picked, last = WarpArt.choose(when, toys, last, math.random), last
			local id = if picked.toy then picked.toy.id else picked.picture.id
			check(id ~= last, "never the same picture twice running")
			check(picked.toy or picked.picture.when == when, "death jokes only after dying")
			last = id
			different += if seen[id] then 0 else 1
			seen[id] = true
		end
		check(different > 20, `{when}: plenty of pictures, {different}`)
	end
end

-- the game ----------------------------------------------------------------------
Mock.run(server)
local players = Mock.game:GetService("Players")
local player = Mock.Instance.new("Player")
player.Name, player.DisplayName = "nate", "nate"
rawget(player, "_props").UserId = 42
local gui = Mock.Instance.new("PlayerGui", player)
Mock.Instance.new("Backpack", player)
Mock.localPlayer = player
rawget(players, "_props").LocalPlayer = player
local loadSeconds = 0
rawget(player, "_props").RequestStreamAroundAsync = function()
	if loadSeconds > 0 then
		-- the engine's own yield, on the test's clock
		local thread, ready = coroutine.running(), Mock.now + loadSeconds
		local beat
		beat = Mock.game:GetService("RunService").Heartbeat:Connect(function()
			if Mock.now >= ready then
				beat:Disconnect()
				coroutine.resume(thread)
			end
		end)
		coroutine.yield()
	end
end

local function newBody(): any
	local model = Mock.Instance.new("Model")
	model.Name = "nate"
	local function part(name: string, size: any, at: any, color: any): any
		local p = Mock.Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, CF.new(at), color
		p.Parent = model
		return p
	end
	local skin, shirt = roblox.Color3.fromRGB(240, 190, 140), roblox.Color3.fromRGB(40, 90, 220)
	local root = part("HumanoidRootPart", V.new(2, 2, 1), V.new(0, 3, 0), shirt)
	root.Transparency = 1
	model.PrimaryPart = root
	part("Torso", V.new(2, 2, 1), V.new(0, 3, 0), shirt)
	local head = part("Head", V.new(1.2, 1.2, 1.2), V.new(0, 4.6, 0), skin)
	Mock.Instance.new("Decal", head).Name = "face"
	part("Left Arm", V.new(1, 2, 1), V.new(-1.5, 3, 0), skin)
	part("Right Arm", V.new(1, 2, 1), V.new(1.5, 3, 0), skin)
	part("Left Leg", V.new(1, 2, 1), V.new(-0.5, 1, 0), shirt)
	part("Right Leg", V.new(1, 2, 1), V.new(0.5, 1, 0), shirt)
	Mock.Instance.new("Attachment", root).Name = "RootAttachment"
	Mock.Instance.new("Humanoid", model).Health = 100
	model.Parent = Mock.workspace
	return model
end
local character = newBody()
player.Character = character
player.Parent = players
players.PlayerAdded:Fire(player)
Mock.run(client)
Mock.step(2)

local toServer = Mock.game:GetService("ReplicatedStorage").ToServer
local plot
for _, room in Mock.workspace.Factories:GetChildren() do
	if room:GetAttribute("Owner") == 42 then
		plot = room
	end
end
local hallSpot = CF.new(0, 3, 0)
local function body(): any
	return player.Character.HumanoidRootPart
end
local function home(): boolean
	return (body().Position - plot.Shell.Floor.Position).Magnitude < 90
end
local function screen(): any
	return gui:FindFirstChild("Teleport")
end
local function covered(): boolean
	local g = screen()
	return g ~= nil and g.VoxelBack.Visible and g.VoxelBack.BackgroundTransparency == 0
end
local function clean(): (boolean, string)
	for _, d in player.Character:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and (d.LocalTransparencyModifier or 0) ~= 0 then
			return false, d.Name .. " is still hidden"
		end
	end
	for _, frame in if screen() then screen():GetChildren() else {} do
		if frame.Name ~= "" and frame:IsA("Frame") and string.find(frame.Name, "Voxel") and frame.Visible then
			return false, "the cover is still up"
		end
	end
	local folder = Mock.workspace:FindFirstChild("WarpVoxels")
	if folder and #folder:GetChildren() > 0 then
		return false, "cubes are left over"
	end
	return true, ""
end
local function toHall()
	player.Character:PivotTo(hallSpot)
	Mock.workspace.CurrentCamera.CFrame = CF.new(0, 9, 14)
	Mock.step(0.2)
end
-- steps frame by frame and makes sure the jump is never seen
local function watch(seconds: number, each: ((number) -> ())?): number
	local last, jumps = body().Position, 0
	for frame = 1, math.floor(seconds * 60) do
		if each then
			each(frame)
		end
		Mock.step(1 / 60)
		local now = body().Position
		if (now - last).Magnitude > 20 then
			jumps += 1
			check(covered(), "the jump happens behind the cover")
		end
		last = now
	end
	return jumps
end

toHall()
check(not home(), "starts in the hall")
toServer:FireServer("goRoom")
local cubes, half = 0, false
check(watch(3, function(frame)
	local folder = Mock.workspace:FindFirstChild("WarpVoxels")
	cubes = math.max(cubes, if folder then #folder:GetChildren() else 0)
	half = half or player.Character.Torso.LocalTransparencyModifier == 1
end) == 1, "one trip, one jump")
check(home(), "My room brings the player home")
check(cubes > 60 and cubes <= 150 and half, `the body came apart into cubes: {cubes}`)
check(clean())
for _, other in gui:GetChildren() do
	check(other == screen() or not other:IsA("ScreenGui") or (other.DisplayOrder or 0) < screen().DisplayOrder, "above every menu")
end
for _, d in screen():GetDescendants() do
	check(not d:IsA("GuiObject") or not d:IsA("GuiButton") and not d.Active, "presses go through to the button under it")
end
local frames = #screen():GetChildren()

-- mashing the button, at every moment of the trip
toHall()
watch(5.5, function(frame)
	if frame < 240 and frame % 5 == 0 then
		toServer:FireServer("goRoom")
	end
end)
check(home(), "mashing still ends at home")
check(clean())
for gap = 3, 75, 12 do -- a second press at every stage, opening included
	toHall()
	toServer:FireServer("goRoom")
	Mock.step(gap / 60)
	toServer:FireServer("goRoom")
	watch(1.9)
	check(home(), `a second press after {gap} frames gets home`)
	check(clean())
end
check(#screen():GetChildren() <= frames + 60, "and the frames are used again")

-- a slow phone: the cover waits for the room
toHall()
loadSeconds = 1.6
toServer:FireServer("goRoom")
Mock.step(1.5)
check(covered() and not home(), "covered while the room loads")
watch(3)
check(home(), "then goes")
check(clean())
loadSeconds = 0

-- the body is replaced halfway
toHall()
toServer:FireServer("goRoom")
Mock.step(0.3)
player.Character.Humanoid.Health = 0
Mock.step(8)
check(not home(), "nobody dead is moved")
player.Character.Humanoid.Health = 100
check(clean())

-- dying: covered until the new body stands in its place, then built out of cubes
check(players.RespawnTime == Warp.Respawn, "the respawn is quick enough to wait for behind the cover")
local old = player.Character
old.Humanoid.Health = 0
old.Humanoid.Died:Fire()
Mock.step(Warp.Respawn)
check(covered(), "covered before the new body comes")
old.Parent = nil
local new = newBody()
player.Character = new
player.CharacterAdded:Fire(new)
Mock.step(0.05)
check(covered(), "and while it is being put in its place")
local built = false
watch(3, function()
	built = built or (new.Torso.LocalTransparencyModifier == 1 and not covered())
end)
check(built, "the new body builds up out of cubes")
check(clean())

-- somebody else: cubes in the world, nothing on this screen
local other = Mock.Instance.new("Player")
other.Name = "other"
rawget(other, "_props").UserId = 7
other.Character = newBody()
other.Character:PivotTo(body().CFrame * CF.new(4, 0, 0))
Mock.workspace.CurrentCamera.CFrame = body().CFrame * CF.new(0, 5, 12)
local Teleport = Mock.require(client:FindFirstChild("Teleport"))
Teleport.leave({ who = other })
Mock.step(0.3)
check(other.Character.Head.LocalTransparencyModifier == 1 and other.Character.Head.face.LocalTransparencyModifier == 1, "another player comes apart, face and all")
check(not Teleport.active(), "without covering this screen")
Mock.step(7)
check(other.Character.Head.LocalTransparencyModifier == 0, "and is put back if the server goes quiet")
Teleport.arrive({ who = other, at = other.Character:GetPivot(), ok = true })
Mock.step(0.1)
check(other.Character.Torso.LocalTransparencyModifier == 1, "someone arriving is built up")
Mock.step(1)
check(clean())

-- a phone with a notch: the glass is wider than the camera's rectangle, and all of it is covered
do
	local V2 = roblox.Vector2
	local inner = gui:FindFirstChild("TeleportSafe")
	screen().AbsoluteSize, screen().AbsolutePosition = V2.new(844, 390), V2.new(-47, 0)
	inner.AbsoluteSize, inner.AbsolutePosition = V2.new(750, 369), V2.new(0, 0)
	Mock.workspace.CurrentCamera.ViewportSize = V2.new(750, 369)
	toHall()
	toServer:FireServer("goRoom")
	Mock.step(0.65)
	check(covered(), "closed on a phone")
	local left, right, bottom = math.huge, 0, 0
	for _, frame in screen():GetChildren() do
		if frame.Name == "Voxel" and frame.Visible then
			local x, y, half = frame.Position.X.Offset, frame.Position.Y.Offset, frame.Size.X.Offset / 2
			left, right, bottom = math.min(left, x - half), math.max(right, x + half), math.max(bottom, y + half)
		end
	end
	check(left <= 0 and right >= 844 and bottom >= 390, `voxels reach every edge: {left} to {right}, {bottom} down`)
	Mock.step(2)
	check(clean())
	for _, one in { screen(), inner } do
		one.AbsoluteSize, one.AbsolutePosition = V2.zero, V2.zero
	end
	Mock.workspace.CurrentCamera.ViewportSize = V2.new(1280, 720)
end

-- reduced motion: a plain fade, still hiding the jump
Mock.require(client:FindFirstChild("Anim")).setReducedMotion(true)
toHall()
toServer:FireServer("goRoom")
local seen = 0
check(watch(3, function()
	local folder = Mock.workspace:FindFirstChild("WarpVoxels")
	seen = math.max(seen, if folder then #folder:GetChildren() else 0)
end) == 1 and home() and seen == 0, "reduced motion fades instead")
check(clean())

print(`teleport: {passed} checks passed`)
process.exit(0)
