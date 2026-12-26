-- What is overhead lets the camera through: ceilings hide from above, and the low roofs over the shops
-- and the Arcade doorways turn see-through while they are in the way.
local roblox = require("@lune/roblox")
local Arcade = require("./arcade")
local Mock = require("./mock")
local check = Arcade.check
local V, CF = roblox.Vector3, roblox.CFrame

local game = Arcade.start()
game.enter()
Mock.step(1)

local Collection = Mock.game:GetService("CollectionService")
local hall = Mock.workspace:FindFirstChild("Hall", true)
local shop = hall:FindFirstChild("shop-tools")
local roof = shop:FindFirstChild("Roof")
local back = shop:FindFirstChild("BackWall")

local low = Collection:GetTagged("LowRoof")
local open = #low > 0
for _, part in low do
	open = open and not part.CanCollide
end
check(open, "nothing on a low roof stops the camera")
check(roof:HasTag("LowRoof") and shop:FindFirstChild("RoofTrim"):HasTag("LowRoof"), "the shop's roof is one")
check(not back:HasTag("LowRoof") and back.CanCollide, "its walls stay solid")
for i = 1, 6 do
	for _, part in Mock.workspace:FindFirstChild("Plot" .. i, true).Front:GetChildren() do
		if part.Name == "FrontWall" then
			check(part.CanCollide and part.CanQuery and not part:HasTag("LowRoof"), `Plot{i}'s door wall is solid`)
		end
	end
end
check(Mock.workspace:FindFirstChild("Plot1", true).Front:FindFirstChild("Lintel"):HasTag("LowRoof"), "so is a doorway's lintel")

local Roofs = Mock.require(Arcade.client:FindFirstChild("Roofs"))
local camera = Mock.workspace.CurrentCamera
local middle = V.new(roof.Position.X, 0, roof.Position.Z)
local function look(eye: any, at: any)
	camera.CFrame, camera.Focus = CF.lookAt(eye, at), CF.new(at)
	for _ = 1, 20 do
		Roofs.update(1 / 60)
	end
	return roof.LocalTransparencyModifier
end

local inside = middle + V.new(0, 5, 0)
local ghost = look(inside + V.new(0, 18, 14), inside)
check(ghost > 0.5 and ghost < 1, "over a player in the shop, the roof is see-through but still there")
check(look(inside + V.new(0, 4, 12), inside) == 0, "with the camera under it, it is solid")
check(look(middle + V.new(0, 30, 60), middle + V.new(0, 5, 45)) == 0, "it stays solid for a player far outside")
check(look(middle + V.new(0, 14, 36), middle + V.new(0, 5, 20)) > 0.5, "and turns to show the inside to a player looking in")
check(look(middle + V.new(0, 9, 34), middle + V.new(0, 5, 20)) == 0, "but not to an ordinary walking camera")
check(look(middle + V.new(0, 24, -20), middle + V.new(0, 5, 16)) > 0.5, "and turns when it is between them and the camera")
local sign = shop:FindFirstChild("ShopSign")
local function reads()
	return sign:FindFirstChildWhichIsA("SurfaceGui").Enabled
end
look(middle + V.new(0, 14, 36), middle + V.new(0, 5, 20))
check(reads(), "the shop's name stays up while its board is out of the way")
look(V.new(sign.Position.X, sign.Position.Y + 4, sign.Position.Z + 10), V.new(sign.Position.X, sign.Position.Y - 4, sign.Position.Z - 10))
check(not reads(), "and goes when the board is between the camera and the player")
look(inside + V.new(0, 4, 12), inside)
check(reads(), "and comes back")
Arcade.done("roof")
