-- A round bomb with fins, a warning light and a worried face.
-- Part 1 is the handle. Front is -Z. See ToolModels for the format.
return {
	{ { 0.45, 0.9, 0.45 }, { 0, 0, 0 }, { 44, 46, 60 }, "Metal" },
	{ { 1.5, 1.5, 1.5 }, { 0, 1.6, 0 }, { 255, 205, 66 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "bomb" },
	{ { 1.5, 1.5, 1.5 }, { 0, 2.35, 0 }, { 255, 205, 66 }, "SmoothPlastic", "Ball", group = "bomb" },
	{ { 1.2, 1.2, 1.2 }, { 0, 0.95, 0 }, { 230, 170, 40 }, "SmoothPlastic", "Ball", group = "bomb" },
	{ { 0.3, 1.56, 1.56 }, { 0, 1.75, 0 }, { 44, 46, 60 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "bomb" },
	{ { 0.4, 0.4, 0.4 }, { 0, 3.12, 0 }, { 255, 60, 60 }, "Neon", "Ball", group = "bomb" },
	{ { 2, 0.75, 0.16 }, { 0, 0.7, 0 }, { 44, 46, 60 }, "Metal", rot = { 0, 45, 0 }, group = "bomb" },
	{ { 2, 0.75, 0.16 }, { 0, 0.7, 0 }, { 44, 46, 60 }, "Metal", rot = { 0, 135, 0 }, group = "bomb" },
	{ { 0.2, 0.3, 0.1 }, { 0.3, 1.35, -0.72 }, { 44, 46, 60 }, "SmoothPlastic", group = "bomb" },
	{ { 0.2, 0.3, 0.1 }, { -0.3, 1.35, -0.72 }, { 44, 46, 60 }, "SmoothPlastic", group = "bomb" },
	{ { 0.5, 0.12, 0.1 }, { 0, 1.08, -0.74 }, { 44, 46, 60 }, "SmoothPlastic", group = "bomb" },
}
