-- The Rainbow Claw pass: the claw of every machine marked "Rainbow" (server/Room) runs slowly through the
-- colors, for everyone near it. Each part keeps how light or dark it is, so the claw's shape stays clear.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local PartAnim = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Models"):WaitForChild("PartAnim"))

local RainbowClaw = {}

local TICK, SCAN = 0.1, 1
local ROUND = 8 -- seconds for all the colors: slow enough that it never flashes
local NEAR = 110 -- studs from the camera
local SPREAD = 0.05 -- of the round, from one part to the next

local claws: { { spot: Vector3, parts: { { part: BasePart, light: number } } } } = {}
local lights: { [BasePart]: number } = setmetatable({} :: any, { __mode = "k" })
local nextTick, nextScan = 0, 0

local function scan()
	table.clear(claws)
	local factories = Workspace:FindFirstChild("Factories")
	for _, plot in if factories then factories:GetChildren() else {} do
		local machine = plot:FindFirstChild("ClawMachine")
		local claw = machine and machine:GetAttribute("Rainbow") and machine:FindFirstChild("Claw")
		local origin = machine and machine:GetAttribute("Origin")
		if claw and origin then
			local parts = {}
			for _, part in claw:GetDescendants() do
				-- lamps that blink have their own colors (ClawIdle)
				if part:IsA("BasePart") and not CollectionService:HasTag(part, PartAnim.Tag) then
					if not lights[part] then
						lights[part] = math.max(0.55, (select(3, part.Color:ToHSV())))
					end
					table.insert(parts, { part = part, light = lights[part] })
				end
			end
			table.insert(claws, { spot = origin.Position, parts = parts })
		end
	end
end

function RainbowClaw.update()
	local now = os.clock()
	if now < nextTick then
		return
	end
	nextTick = now + TICK
	if now >= nextScan then
		nextScan = now + SCAN
		scan()
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	for _, claw in claws do
		if (claw.spot - eye).Magnitude < NEAR then
			for i, one in claw.parts do
				one.part.Color = Color3.fromHSV((now / ROUND + i * SPREAD) % 1, 0.7, one.light)
			end
		end
	end
end

return RainbowClaw
