--!strict
-- Pure: the Blueprint Table (server/BlueprintTable): how it is repainted, and the small Arcade that turns over it.
-- Every part of the small one wears the stage of the real one, so it shows at a glance what is still Classic.
local Kit = require(script.Parent.Kit)

type Pen = Kit.Pen

local Table = {}

-- the table itself goes with most of the room (ArcadeLooks.table)
Table.Paint = {
	{},
	{ TableTop = { "#0f0a2c", "Black" }, TableEdge = { "#ff3dc8", "Neon" }, TableGlow = { "#ff3dc8", "Neon" }, TableDrawer = { "#1c1446", "Plain" }, TablePost = { "#28e6ff", "Neon" } },
	{ TableTop = { "#8a4a22", "Plain" }, TableEdge = { "#ffbe2e", "Gold" }, TableGlow = { "#ffd36a", "Neon" }, TableDrawer = { "#8f1c38", "Plain" }, TablePost = { "#ffbe2e", "Gold" },
		TableBody = { "#5b1730", "Plain" }, TableHandle = { "#ffbe2e", "Gold" }, TableFoot = { "#dccaa6", "Marble" } },
	{ TableTop = { "#8f8bf5", "Facet" }, TableEdge = { "#8ff5ff", "Neon" }, TableGlow = { "#ff9be8", "Neon" }, TableDrawer = { "#6f6af0", "Facet" }, TablePost = { "#c8f6ff", "Gem" },
		TableBody = { "#4a3fb8", "Facet" }, TableFoot = { "#6a5cd0", "Gem" } },
	{ TableTop = { "#0b0628", "Black" }, TableEdge = { "#5aebff", "Neon" }, TableGlow = { "#c07bff", "Neon" }, TableDrawer = { "#1b1050", "Plain" }, TablePost = { "#ffd36a", "Gold" },
		TableBody = { "#140b3c", "Plain" }, TableFoot = { "#1b1050", "Steel" } },
} :: { [number]: { [string]: any } }

-- the color a part of the small Arcade has at each stage
local HUE = { "#8f86c4", "#ff3dc8", "#ffc23a", "#8ff5ff", "#a45cff" }
local TRIM = { "#5a4fa0", "#28e6ff", "#fff3c4", "#ff9be8", "#5aebff" }

-- `foot` is the middle of the table's top, in the room; `of(part)` the stage of a part (shared/ArcadeStages)
function Table.small(pen: Pen, foot: CFrame, of: (string) -> number)
	local pivot = foot.Position
	local more: Kit.More = { move = "turn", pivot = pivot }
	local function put(x: number, y: number, z: number, sx: number, sy: number, sz: number, part: string, trim: boolean?, clear: number?)
		local stage = of(part)
		pen.put(foot * CFrame.new(x, y + 1.3, z), Vector3.new(sx, sy, sz), (if trim then TRIM else HUE)[stage], if stage == 1 then "Plain" else "Neon",
			{ move = more.move, pivot = pivot, clear = clear or (if stage == 1 then 0.25 else 0.12) })
	end
	put(0, 0, 0, 3.4, 0.1, 3.4, "floor")
	put(0, 0.07, 0, 2.2, 0.03, 0.12, "floor", true)
	put(0, 0.55, -1.66, 3.4, 1, 0.08, "walls", false, 0.35)
	put(-1.66, 0.55, 0.04, 0.08, 1, 3.24, "walls", false, 0.35)
	put(1.66, 0.55, 0.04, 0.08, 1, 3.24, "walls", false, 0.35)
	for _, x in { -1, 1 } do
		put(x * 1.62, 0.6, 1.62, 0.16, 1.2, 0.16, "beams")
		put(x * 1.58, 0.6, -1.58, 0.16, 1.2, 0.16, "beams")
		put(x * 0.6, 1.24, 0, 0.1, 0.1, 3.4, "roof")
	end
	put(0, 1.24, 0, 3.4, 0.1, 0.1, "roof", true)
	put(0, 1.05, 1.66, 1.5, 0.34, 0.1, "signs")
	put(0, 0.12, 0, 1.1, 0.14, 1.1, "smash")
	put(0, 0.42, 0, 0.42, 0.46, 0.42, "smash", true)
	put(-0.95, 0.2, 1.42, 0.8, 0.3, 0.24, "bench")
	put(1.2, 0.3, 1.2, 0.5, 0.5, 0.5, "sell")
	put(1.5, 0.5, 0, 0.18, 0.8, 1.7, "collection")
	put(-1.12, 0.08, 0.3, 0.5, 0.05, 1.5, "decor")
	for i = -1, 1 do
		put(i * 0.85, 0.16, -1.3, 0.5, 0.2, 0.4, "workers")
	end
	-- the light it stands in, from the lens up
	for i = 0, 2 do
		pen.put(foot * CFrame.new(0, 0.3 + i * 0.36, 0), Vector3.new(0.05, 1.7 + i * 0.7, 1.7 + i * 0.7), "#5aebff", "Beam",
			{ shape = "Cylinder", rz = 90, clear = 0.72 + i * 0.07, move = "shimmer", phase = i / 3 })
	end
end

return Table
