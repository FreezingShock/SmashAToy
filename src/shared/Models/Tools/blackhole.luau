-- A dark ball floating in a cradle of prongs, ringed with light.
-- Part 1 is the handle. Front is -Z. See ToolModels for the format.
return {
	{ { 0.45, 1.1, 0.45 }, { 0, 0, 0 }, { 44, 46, 60 }, "Metal" },
	{ { 0.3, 1.3, 1.3 }, { 0, 0.65, 0 }, { 124, 84, 240 }, "Metal", "Cylinder", rot = { 0, 0, 90 } },
	{ { 0.2, 0.7, 0.2 }, { 0.7, 1.1, 0 }, { 150, 105, 255 }, "Metal", rot = { 0, 0, -18 } },
	{ { 0.2, 0.7, 0.2 }, { -0.7, 1.1, 0 }, { 150, 105, 255 }, "Metal", rot = { 0, 0, 18 } },
	{ { 0.2, 0.7, 0.2 }, { 0, 1.1, 0.7 }, { 150, 105, 255 }, "Metal", rot = { 18, 0, 0 } },
	{ { 0.08, 2.1, 2.1 }, { 0, 1.9, 0 }, { 190, 90, 255 }, "Neon", "Cylinder", rot = { 0, 0, 72 }, group = "ring" },
	{ { 0.1, 1.5, 1.5 }, { 0, 1.9, 0 }, { 60, 24, 110 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 72 }, group = "ring" },
	{ { 1.05, 1.05, 1.05 }, { 0, 1.9, 0 }, { 14, 8, 30 }, "SmoothPlastic", "Ball", group = "orb" },
}
