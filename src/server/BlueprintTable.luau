-- The Blueprint Table in every Arcade: a drafting table whose card opens the ARCADE part of UPGRADES. The small
-- Arcade that turns over it, each part wearing its stage, is drawn by client/ArcadeShow (ArcadePieces/Table).
local Build = require(script.Parent.Build)

local BlueprintTable = {}

local DARK, STEEL, BLUE = Color3.fromRGB(34, 36, 52), Color3.fromRGB(150, 162, 180), Color3.fromRGB(38, 84, 190)
local CYAN, PAPER, WOOD = Color3.fromRGB(90, 235, 255), Color3.fromRGB(226, 240, 255), Color3.fromRGB(150, 104, 70)

-- `frame` is the middle of its floor, the front towards +Z
function BlueprintTable.build(room: Instance, frame: CFrame): ProximityPrompt
	local model = Build.model(room, "BlueprintTable")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local function block(name: string, x: number, y: number, z: number, at: CFrame, color: Color3, material: Enum.Material?): Part
		local loose = material == Enum.Material.Neon or math.min(x, y, z) < 0.12
		return Build.part(model, { Name = name, Size = Vector3.new(x, y, z), CFrame = frame * at, Color = color,
			Material = material or Enum.Material.SmoothPlastic, CanCollide = not loose, CastShadow = not loose })
	end
	local at = CFrame.new
	block("TableFoot", 5.6, 0.35, 3.6, at(0, 0.175, 0), DARK, Enum.Material.Metal)
	block("TableGlow", 5.2, 0.12, 3.2, at(0, 0.41, 0), CYAN, Enum.Material.Neon)
	block("TableBody", 4.6, 1.75, 2.6, at(0, 1.345, 0), DARK)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			block("TablePost", 0.45, 2.1, 0.45, at(x * 2.45, 1.4, z * 1.45), STEEL, Enum.Material.Metal)
		end
	end
	-- three drawers with a handle each
	for i = -1, 1 do
		block("TableDrawer", 1.3, 1.1, 0.12, at(i * 1.46, 1.45, 1.35), BLUE)
		block("TableHandle", 0.6, 0.14, 0.14, at(i * 1.46, 1.62, 1.46), STEEL, Enum.Material.Metal)
	end
	block("TableTop", 6.4, 0.35, 4.4, at(0, 2.6, 0), WOOD, Enum.Material.WoodPlanks)
	block("TableEdge", 6.5, 0.12, 0.1, at(0, 2.6, 2.24), CYAN, Enum.Material.Neon)
	block("TableEdge", 6.5, 0.12, 0.1, at(0, 2.6, -2.24), CYAN, Enum.Material.Neon)
	-- the drawing: blue paper with white lines, and a roll at each end
	block("TableSheet", 5, 0.06, 3.5, at(0, 2.8, 0), BLUE)
	for i = -2, 2 do
		block("TableLine", 0.05, 0.02, 2.45, at(i * 1, 2.84, 0), PAPER)
	end
	for i = -1, 1 do
		block("TableLine", 4.05, 0.02, 0.05, at(0, 2.852, i * 1.2), PAPER)
	end
	for _, x in { -1, 1 } do
		local roll = block("TableRoll", 3.5, 0.36, 0.36, at(x * 2.62, 2.95, 0) * CFrame.Angles(0, math.pi / 2, 0), PAPER)
		roll.Shape = Enum.PartType.Cylinder
	end
	local lens = block("TableLens", 0.16, 2, 2, at(0, 2.91, 0) * CFrame.Angles(0, 0, math.pi / 2), CYAN, Enum.Material.Neon)
	lens.Shape = Enum.PartType.Cylinder
	local point = block("PromptPoint", 1, 1, 1, at(0, 3.4, 1.8), DARK)
	point.Transparency, point.CanCollide, point.CanQuery, point.CastShadow = 1, false, false, false
	return Build.prompt(point, "Blueprint", "Restyle", "Your Arcade", "blueprint")
end

return BlueprintTable
