-- A marble gun: a see-through hopper of marbles feeding a wide brass mouth.
-- Part 1 is the handle. Front is -Z. See ToolModels for the format.
return {
	{ { 0.45, 1.2, 0.6 }, { 0, 0, 0 }, { 44, 46, 60 }, "Plastic" },
	{ { 0.12, 0.45, 0.12 }, { 0, 0.4, -0.5 }, { 255, 196, 61 }, "Metal" },
	{ { 0.95, 0.95, 2 }, { 0, 1, -0.2 }, { 61, 200, 235 }, "SmoothPlastic" },
	{ { 1, 0.2, 1.5 }, { 0, 0.75, -0.2 }, { 38, 130, 210 }, "SmoothPlastic" },
	{ { 0.8, 1.1, 0.6 }, { 0, 0.85, 1.05 }, { 38, 130, 210 }, "SmoothPlastic" },
	{ { 0.9, 0.9, 0.9 }, { 0, 1, -1.5 }, { 215, 220, 232 }, "Metal", "Cylinder", rot = { 0, 90, 0 }, group = "barrel" },
	{ { 0.45, 1.25, 1.25 }, { 0, 1, -2 }, { 255, 196, 61 }, "Metal", "Cylinder", rot = { 0, 90, 0 }, group = "barrel" },
	{ { 0.1, 0.85, 0.85 }, { 0, 1, -2.2 }, { 44, 46, 60 }, "SmoothPlastic", "Cylinder", rot = { 0, 90, 0 }, group = "barrel" },
	{ { 0.5, 0.35, 0.5 }, { 0, 1.6, 0 }, { 255, 196, 61 }, "Metal" },
	{ { 1.35, 1.35, 1.35 }, { 0, 2.25, 0 }, { 200, 240, 255 }, "Glass", "Ball" },
	{ { 0.42, 0.42, 0.42 }, { 0.25, 2, -0.15 }, { 255, 79, 216 }, "Neon", "Ball", group = "marbles" },
	{ { 0.42, 0.42, 0.42 }, { -0.25, 2.05, 0.15 }, { 124, 255, 91 }, "Neon", "Ball", group = "marbles" },
	{ { 0.42, 0.42, 0.42 }, { 0, 2.4, 0.05 }, { 255, 221, 51 }, "Neon", "Ball", group = "marbles" },
}
