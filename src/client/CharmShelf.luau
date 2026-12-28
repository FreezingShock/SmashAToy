-- The charms in every cabinet near the player (server/CharmCabinet builds the case and marks what was
-- found): a found one in color, the rest as dark shapes. In your own room a prompt opens the BOOK's page.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Charms = require(Shared:WaitForChild("Charms"))
local CharmShelves = require(Shared:WaitForChild("CharmShelves"))
local PromptStyles = require(Shared:WaitForChild("PromptStyles"))
local Rarity = require(Shared:WaitForChild("Rarity"))

local CharmArt = require(script.Parent.CharmArt)
local Particles = require(script.Parent.Particles)
local Unbuilt = require(script.Parent.Unbuilt)

local CharmShelf = {}

local SHOW_AT, HIDE_AT = 60, 75 -- studs from a cabinet
local LOOK = 0.25 -- seconds between two looks round the rooms
local PER_LOOK = 3 -- charms, about 80 blocks each, stood up in one of them, so walking in never stutters
local FRONT = 9 -- how far in front of the shelves the prompt is offered

type Stand = { charm: CharmArt.Voxels, found: boolean }
type Room = { middle: CFrame, stands: { [string]: Stand }, prompt: ProximityPrompt?, point: BasePart? }

local rooms: { [Instance]: Room } = {}
local open: () -> () = function() end
local holder: Folder
local since = 0

local function clear(plot: Instance)
	local room = rooms[plot]
	if room then
		for _, stand in room.stands do
			stand.charm.model:Destroy()
		end
		if room.point then
			room.point:Destroy()
		end
		rooms[plot] = nil
	end
end

local function offer(room: Room)
	local point = Instance.new("Part")
	point.Name = "PromptPoint"
	point.Anchored, point.CanCollide, point.CanTouch, point.CanQuery, point.Transparency = true, false, false, false, 1
	point.Size, point.CFrame = Vector3.new(0.4, 0.4, 0.4), room.middle * CFrame.new(0, 5, 1.6)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Charms"
	prompt.ObjectText, prompt.ActionText = "Charms", "See them all"
	prompt.HoldDuration, prompt.MaxActivationDistance = 0, FRONT + 3
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Enabled = false
	prompt:SetAttribute("PromptStyle", "collection")
	prompt.Parent = point
	prompt.Triggered:Connect(function()
		open()
	end)
	point.Parent = holder
	prompt:AddTag(PromptStyles.Tag)
	room.prompt, room.point = prompt, point
end

-- stands up what is missing or has changed; returns how many more may be built now
local function fill(room: Room, cabinet: Instance, budget: number): number
	for i, row in Charms.Rows do
		for j, charm in row.charms do
			local found = cabinet:GetAttribute("Charm_" .. charm.id) == true
			local stand = room.stands[charm.id]
			if stand and stand.found == found then
				continue
			elseif budget <= 0 then
				return 0
			end
			budget -= 1
			local at = room.middle * CFrame.new(CharmShelves.slot(i, j))
			if stand then
				stand.charm.model:Destroy()
				if found then
					local trim = Rarity.Info[charm.rarity].trim
					Particles.play("unlock", (at * CFrame.new(0, 0.8, 0.6)).Position, { color = Color3.fromRGB(trim[1], trim[2], trim[3]), scale = 0.5 })
				end
			end
			room.stands[charm.id] = { charm = CharmArt.voxels(holder, charm.id, CharmShelves.CELL, at, not found), found = found }
		end
	end
	return budget
end

function CharmShelf.update(dt: number)
	since += dt
	if since < LOOK then
		return
	end
	since = 0
	local factories = Workspace:FindFirstChild("Factories")
	local camera = Workspace.CurrentCamera
	if not factories or not camera then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local eye = if root then root.Position else camera.CFrame.Position
	local budget = PER_LOOK
	for _, plot in factories:GetChildren() do
		local cabinet = plot:FindFirstChild("Charms")
		local anchor = cabinet and cabinet:FindFirstChild("Middle") :: BasePart?
		local room = rooms[plot]
		if not cabinet or not anchor or not Unbuilt.stands(plot, "charms") then
			clear(plot)
			continue
		end
		local away = (anchor.Position - eye).Magnitude
		if away > HIDE_AT or room and room.middle ~= anchor.CFrame then
			clear(plot)
			continue
		elseif not room then
			if away > SHOW_AT then
				continue
			end
			room = { middle = anchor.CFrame, stands = {} } :: Room
			rooms[plot] = room
		end
		budget = fill(room, cabinet, budget)
		local mine = plot:GetAttribute("Owner") == Players.LocalPlayer.UserId
		if mine and not room.prompt then
			offer(room)
		end
		if room.prompt then
			-- only from in front, so it never takes the key at the Worker Chute or the toy shelves
			local at = room.middle:PointToObjectSpace(eye)
			room.prompt.Enabled = mine and at.Z > 0 and at.Z < FRONT and math.abs(at.X) < CharmShelves.WIDTH / 2
		end
	end
	for plot in rooms do
		if plot.Parent ~= factories then
			clear(plot)
		end
	end
end

-- `show` opens the BOOK on its charms
function CharmShelf.init(show: () -> ())
	open = show
	holder = Instance.new("Folder")
	holder.Name = "CharmView"
	holder.Parent = Workspace
end

return CharmShelf
