-- The pad toy's face. Toys with the shared painted eyes change them; the rest show a mood
-- bubble above their head. It only adds looks: the voxels themselves are never touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Reactions = require(Shared.Reactions)
local VoxelGrid = require(Shared.VoxelGrid)
local Build = require(script.Parent.Build)

local INK = Color3.fromRGB(35, 36, 51)
local WHITE = Color3.fromRGB(255, 255, 255)

local Mood = {}
Mood.__index = Mood

-- `view` is the ToyView on the pad
function Mood.new(view: any)
	local self = setmetatable({
		view = view,
		-- found on a whole toy, so a half-smashed one that is restored still knows where they were
		eyes = Reactions.eyes(VoxelGrid.new(view.toy), view.toy.palette),
		shown = "happy",
		extra = nil :: Instance?,
		token = 0,
		left = 1,
	}, Mood)
	view.folder:SetAttribute("Floor", view.cframe)
	view.folder:SetAttribute("Scale", view.scale) -- studs per voxel, for the client's auto-aim
	local grid = view.grid
	self.left = (grid.count - grid.coreCount) / math.max(1, grid.total - grid.coreTotal)
	view.folder:SetAttribute("Left", self.left)
	return self
end

local function intact(self): boolean
	if not self.eyes then
		return false
	end
	for _, key in self.eyes.keys do
		if not self.view.grid.cells[key] then
			return false
		end
	end
	return true
end

local function paintEyes(self, art: any): Instance
	local view, eyes = self.view, self.eyes
	local grid, scale = view.grid, view.scale
	local face = Instance.new("Model")
	face.Name = "Face"
	-- the toy faces -Z, so the viewer's left is the higher x
	for side, x in { left = eyes.mirror, right = eyes.x } do
		for row, line in art[side] do
			for column = 1, 2 do
				local vx, vy = x + 2 - column, eyes.y + 3 - row
				local own = view.partOf[grid:key(vx, vy, eyes.z)]
				local z = eyes.z
				for near = 0, grid.gz - 1 do
					local record = view.partOf[grid:key(vx, vy, near)]
					if record then
						own, z = record, near
						break
					end
				end
				local letter = string.sub(line, column, column)
				local skin = view.partOf[grid:key(math.max(0, eyes.x - 1), eyes.y + 1, eyes.z)] or own
				Build.part(face, {
					Name = "Eye",
					Size = Vector3.new(scale, scale, 0.08),
					CFrame = view:position(vx, vy, z, 1, 1, 1) * CFrame.new(0, 0, -scale / 2 - 0.02),
					Color = if letter == "k" then INK elseif letter == "w" then WHITE else skin.part.Color,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
				})
			end
		end
	end
	face.Parent = view.folder
	return face
end

local function dot(parent: Instance, x: number, y: number, w: number, h: number, color: Color3)
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromScale(x / 9, y / 8)
	frame.Size = UDim2.fromScale(w / 9, h / 8)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
end

local function bubble(self, art: any, mood: string): Instance
	local view = self.view
	local anchor = Build.part(view.folder, {
		Name = "Bubble",
		Size = Vector3.new(0.1, 0.1, 0.1),
		CFrame = view.cframe * CFrame.new(0, view.grid.gy * view.scale + 1.8, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromScale(2.7, 2.4)
	board.LightInfluence = 0
	board.MaxDistance = 80
	board.Parent = anchor
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = if mood == "panic" then Color3.fromRGB(255, 120, 130) else Color3.fromRGB(255, 236, 205)
	back.BorderSizePixel = 0
	back.Parent = board
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = back
	for side, x in { left = 1.5, right = 5.5 } do
		for row, line in art[side] do
			for column = 1, 2 do
				local letter = string.sub(line, column, column)
				if letter ~= "." then
					dot(back, x + column - 1, row, 1, 1, if letter == "k" then INK else WHITE)
				end
			end
		end
	end
	if mood == "panic" then
		dot(back, 3.5, 5, 2, 2, INK) -- a round "oh no" mouth
	else
		dot(back, 3, 5.5, 3, 0.8, INK)
	end
	return anchor
end

local function show(self, mood: string)
	local needsBubble = mood ~= "happy" and not intact(self)
	local stale = self.extra and self.extra.Name == "Face" and not intact(self)
	if mood == self.shown and not stale then
		return
	end
	if self.extra then
		self.extra:Destroy()
		self.extra = nil
	end
	self.shown = mood
	local art = Reactions.Art[mood]
	if art and self.view.folder.Parent then
		self.extra = if needsBubble then bubble(self, art, mood) else paintEyes(self, art)
	end
end

-- the face it settles into between hits, also used for a restored half-smashed toy
function Mood.rest(self)
	show(self, Reactions.mood(self.left))
end

-- after a hit: wince, then settle into a mood that depends on how much toy is left
function Mood.hit(self, left: number)
	self.left = left
	self.token += 1
	local token = self.token
	self.view.folder:SetAttribute("Left", left)
	show(self, "ouch")
	task.delay(Config.WinceTime, function()
		if token == self.token then
			self:rest()
		end
	end)
end

return Mood
