-- Five sticks strapped together, with a curling fuse.
-- Part 1 is the handle. Front is -Z. See ToolModels for the format.
return {
	{ { 1.7, 0.46, 0.46 }, { 0, 0, 0 }, { 230, 64, 64 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "stick" },
	{ { 1.7, 0.46, 0.46 }, { 0.46, 0, 0 }, { 205, 44, 58 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "stick" },
	{ { 1.7, 0.46, 0.46 }, { -0.46, 0, 0 }, { 230, 64, 64 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "stick" },
	{ { 1.7, 0.46, 0.46 }, { 0.23, 0, 0.4 }, { 205, 44, 58 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "stick" },
	{ { 1.7, 0.46, 0.46 }, { -0.23, 0, 0.4 }, { 230, 64, 64 }, "SmoothPlastic", "Cylinder", rot = { 0, 0, 90 }, group = "stick" },
	{ { 1.5, 0.28, 0.98 }, { 0, 0.35, 0.18 }, { 44, 46, 60 }, "SmoothPlastic", group = "stick" },
	{ { 1.5, 0.28, 0.98 }, { 0, -0.35, 0.18 }, { 44, 46, 60 }, "SmoothPlastic", group = "stick" },
	{ { 0.7, 0.6, 0.12 }, { 0, 0, -0.32 }, { 255, 230, 120 }, "SmoothPlastic", group = "stick" },
	{ { 0.3, 0.12, 0.13 }, { 0, 0.1, -0.34 }, { 44, 46, 60 }, "SmoothPlastic", group = "stick" },
	{ { 0.12, 0.35, 0.13 }, { 0, -0.03, -0.34 }, { 44, 46, 60 }, "SmoothPlastic", group = "stick" },
	{ { 0.12, 0.45, 0.12 }, { 0, 1.05, 0.15 }, { 230, 220, 190 }, "Fabric", group = "stick" },
	{ { 0.12, 0.4, 0.12 }, { 0.1, 1.4, 0.15 }, { 230, 220, 190 }, "Fabric", rot = { 0, 0, -35 }, group = "stick" },
	{ { 0.28, 0.28, 0.28 }, { 0.24, 1.6, 0.15 }, { 255, 220, 90 }, "Neon", "Ball", group = "stick" },
}
