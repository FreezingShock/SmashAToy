-- A ray gun: coils round the barrel, a glowing ball held by two prongs at the muzzle.
-- Part 1 is the handle. Front is -Z. See ToolModels for the format.
return {
	{ { 0.45, 1.2, 0.6 }, { 0, 0, 0 }, { 245, 60, 190 }, "SmoothPlastic" },
	{ { 0.5, 0.3, 0.7 }, { 0, -0.65, 0.05 }, { 150, 80, 240 }, "SmoothPlastic" },
	{ { 0.12, 0.45, 0.12 }, { 0, 0.45, -0.5 }, { 150, 80, 240 }, "SmoothPlastic" },
	{ { 0.8, 0.85, 1.7 }, { 0, 1, -0.15 }, { 255, 140, 40 }, "SmoothPlastic" },
	{ { 0.86, 0.2, 1.2 }, { 0, 1.2, -0.1 }, { 255, 210, 70 }, "SmoothPlastic" },
	{ { 0.5, 0.7, 0.7 }, { 0, 1, 0.95 }, { 150, 80, 240 }, "SmoothPlastic" },
	{ { 0.3, 0.55, 0.3 }, { 0, 1.7, 0.2 }, { 90, 190, 255 }, "Neon", group = "cell" },
	{ { 1.6, 0.35, 0.35 }, { 0, 1, -1.6 }, { 215, 220, 232 }, "Metal", "Cylinder", rot = { 0, 90, 0 } },
	{ { 0.18, 0.95, 0.95 }, { 0, 1, -1.2 }, { 245, 60, 190 }, "SmoothPlastic", "Cylinder", rot = { 0, 90, 0 }, group = "coils" },
	{ { 0.18, 0.85, 0.85 }, { 0, 1, -1.6 }, { 245, 60, 190 }, "SmoothPlastic", "Cylinder", rot = { 0, 90, 0 }, group = "coils" },
	{ { 0.18, 0.75, 0.75 }, { 0, 1, -2 }, { 245, 60, 190 }, "SmoothPlastic", "Cylinder", rot = { 0, 90, 0 }, group = "coils" },
	{ { 0.14, 0.14, 0.9 }, { 0, 1.5, -2.5 }, { 255, 196, 61 }, "Metal" },
	{ { 0.14, 0.14, 0.9 }, { 0, 0.5, -2.5 }, { 255, 196, 61 }, "Metal" },
	{ { 0.62, 0.62, 0.62 }, { 0, 1, -2.7 }, { 110, 200, 255 }, "Neon", "Ball", group = "ball" },
}
