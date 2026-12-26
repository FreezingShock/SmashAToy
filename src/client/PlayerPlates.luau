-- The name over each player's head, instead of Roblox's: OWNER, the name on a plate in their Arcade's
-- color, then PREMIUM and how often they have been reborn. The same labels as on the leaderboard (Shared/PlayerTag).
-- Sized in studs through NameTags, like the names of the characters.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayerTag = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlayerTag"))

local NameTags = require(script.Parent.NameTags)
local Tag = require(script.Parent.Tag)
local Ui = require(script.Parent.Ui)

local PlayerPlates = {}

local PX, PY = 300, 116 -- the drawing, and its height in studs below
local STUDS = 3.1
local LIFT = 1.1 -- studs from the middle of the head to the plate's bottom edge
local FAR = 90
local OWN = 7 -- studs: your own is put away when the camera is closer than this, first person too

type Plate = { gui: BillboardGui, head: BasePart, lines: number, stop: () -> () }
local plates: { [Player]: Plate } = {}

-- told how tall the tallest plate is, in studs. Roblox keeps one height for everybody's chat bubbles.
PlayerPlates.onTall = function(_studs: number) end
local tallest = -1

local function measure()
	local most = 0
	for _, plate in plates do
		most = math.max(most, plate.lines)
	end
	if most ~= tallest then
		tallest = most
		-- the name's line, and 35 for each line of labels
		PlayerPlates.onTall(if most == 0 then 0 else (42 + (most - 1) * 35) * STUDS / PY)
	end
end

local function remove(player: Player)
	local plate = plates[player]
	if plate then
		plates[player] = nil
		plate.stop()
		plate.gui:Destroy()
		measure()
	end
end

local function build(player: Player, head: BasePart)
	remove(player)
	local gui = Ui.make("BillboardGui", { Name = "PlayerPlate", Size = UDim2.fromScale(STUDS * PX / PY, STUDS), LightInfluence = 0, MaxDistance = FAR,
		StudsOffsetWorldSpace = Vector3.new(0, LIFT + STUDS / 2, 0), ResetOnSpawn = false, Parent = head })
	local page = Ui.clear({ Name = "Page", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PX, PY), Parent = gui })
	-- from the bottom up, so a plate with one label sits as close to the head as one with three
	Ui.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom,
		SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5), Parent = page })
	local scale = Ui.make("UIScale", { Parent = page })
	local function fit()
		if gui.AbsoluteSize.Y > 0 then
			scale.Scale = gui.AbsoluteSize.Y / PY
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()

	local shown = ""
	local function draw()
		local info = PlayerTag.of(player)
		local key = `{info.name}{info.owner}{info.premium}{info.rebirth}{info.color:ToHex()}`
		if key == shown then
			return
		end
		shown = key
		for _, child in page:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local under: Frame? = nil
		for i, spec in PlayerTag.specs(info) do
			local home: Frame = page
			if spec.tag ~= "owner" then
				if not under then
					local line = Ui.clear({ Name = "Under", Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 3, Parent = page })
					Ui.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8), Parent = line })
					under = line
				end
				home = under :: Frame
			end
			Tag.new(home, spec :: any, 17, 30).LayoutOrder = i
		end
		local plate = plates[player]
		if plate then
			plate.lines = 1 + (if info.owner then 1 else 0) + (if under then 1 else 0)
			measure()
		end
		Tag.new(page, { text = info.name, color = info.color, upper = false }, 26, 42).LayoutOrder = 2
	end
	NameTags.add(gui, head)
	plates[player] = { gui = gui, head = head, lines = 0, stop = PlayerTag.changed(player, draw) }
	draw()
end

-- A body far away is unloaded and comes back later, so its pieces are watched for, not waited for.
local function dress(player: Player, character: Model)
	local function piece(child: Instance)
		if player.Character ~= character then
			return
		elseif child:IsA("Humanoid") then
			child.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- Roblox's own name and health
		elseif child.Name == "Head" and child:IsA("BasePart") then
			build(player, child)
		end
	end
	character.ChildAdded:Connect(piece)
	for _, child in character:GetChildren() do
		piece(child)
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character)
		dress(player, character)
	end)
	if player.Character then
		dress(player, player.Character)
	end
end

function PlayerPlates.init()
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(remove)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

local WIDE = 3.6 -- studs across what is drawn of a plate, a little generous
local SPARE = 12 -- pixels clear before a plate comes back, so it does not blink at an edge

-- whether your own plate would be drawn over a billboard behind it
local function over(plate: Plate, covers: (number, number, number, number) -> boolean): boolean
	local camera = Workspace.CurrentCamera
	local foot = plate.head.Position + Vector3.new(0, LIFT, 0)
	local point = camera:WorldToViewportPoint(foot)
	if point.Z <= 0 then
		return false
	end
	local per = camera.ViewportSize.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2) / point.Z -- pixels to a stud
	local more = if plate.gui.Enabled then 0 else SPARE
	local half = WIDE / 2 * per + more
	local high = (42 + (math.max(1, plate.lines) - 1) * 35) * STUDS / PY * per
	return covers(point.X - half, point.X + half, point.Y - high - more, point.Y + more)
end

-- `clear` keeps your own away: a window, the title screen, the claw or the fight camera has the view. `covers`
-- tells whether a box on screen lies over something yours would hide, a build button's billboard.
function PlayerPlates.update(clear: boolean, covers: ((number, number, number, number) -> boolean)?)
	local eye = Workspace.CurrentCamera.CFrame.Position
	for player, plate in plates do
		local head = plate.head
		if not head:IsDescendantOf(Workspace) then
			remove(player)
			continue
		end
		local shown = head.LocalTransparencyModifier < 0.9 -- a teleport takes the body apart, and the name with it
			and not (head.Parent :: Instance):GetAttribute("Hidden") -- the owner's /hide
		if player == Players.LocalPlayer then
			shown = shown and not clear and (head.Position - eye).Magnitude > OWN and not (covers and over(plate, covers))
		end
		if plate.gui.Enabled ~= shown then
			plate.gui.Enabled = shown
		end
	end
end

return PlayerPlates
