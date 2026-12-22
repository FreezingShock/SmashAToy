-- A shoulder tube with a sight and the rocket's nose showing at the front.
-- Part 1 is the handle. Front is -Z. See ToolModels for the format.
return {
	{ { 0.4, 1.1, 0.5 }, { 0, 0, 0 }, { 44, 46, 60 }, "Plastic" },
	{ { 0.35, 0.8, 0.35 }, { 0, 0.1, -1.1 }, { 44, 46, 60 }, "Plastic" },
	{ { 3.4, 1.05, 1.05 }, { 0, 1.05, -0.2 }, { 86, 150, 110 }, "SmoothPlastic", "Cylinder", rot = { 0, 90, 0 } },
	{ { 0.35, 1.3, 1.3 }, { 0, 1.05, -1.8 }, { 255, 196, 61 }, "Metal", "Cylinder", rot = { 0, 90, 0 } },
	{ { 0.5, 1.4, 1.4 }, { 0, 1.05, 1.55 }, { 44, 46, 60 }, "Metal", "Cylinder", rot = { 0, 90, 0 } },
	{ { 0.3, 1.12, 1.12 }, { 0, 1.05, -0.6 }, { 255, 240, 220 }, "SmoothPlastic", "Cylinder", rot = { 0, 90, 0 } },
	{ { 0.15, 0.5, 0.6 }, { 0.6, 1.6, -0.5 }, { 44, 46, 60 }, "SmoothPlastic" },
	{ { 0.17, 0.25, 0.25 }, { 0.6, 1.65, -0.82 }, { 61, 245, 255 }, "Neon" },
	{ { 0.75, 0.75, 0.75 }, { 0, 1.05, -2 }, { 235, 64, 70 }, "SmoothPlastic", "Ball", group = "nose" },
}
