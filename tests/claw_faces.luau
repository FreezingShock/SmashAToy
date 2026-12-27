-- lune run tests/claw_faces            (from the game folder)
-- The claw machines are creatures: every one has two eyes that stay in their sockets, lids and stars that wait inside
-- the head, and in the game the eyes follow who stands near, or the light, and turn to stars on a win.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Mock = require("./mock")

local root = if fs.isFile("default.project.json") then "." else ".."
local passed = 0
local function check(condition: any, message: string)
	assert(condition, "FAILED: " .. message)
	passed += 1
end

local V, CF = roblox.Vector3, roblox.CFrame
local server, client, shared = Mock.loadProject(root)
local models = shared:FindFirstChild("Models")
local Catalog, PartAnim = Mock.require(models:FindFirstChild("Catalog")), Mock.require(models:FindFirstChild("PartAnim"))

local function named(parts: { any }, name: string): { any }
	local found = {}
	for _, part in parts do
		if part.name == name then
			table.insert(found, part)
		end
	end
	return found
end

-- how far a part comes forward, sideways and up from where it was drawn
local function moved(part: any, t: number, mood: any): any
	local anim = table.clone(part.anim)
	anim.at = if anim.at then V.new(anim.at[1], anim.at[2], anim.at[3]) else nil
	return PartAnim.frame(anim, t, CF.new(part.pos[1], part.pos[2], part.pos[3]), mood).Position - V.new(part.pos[1], part.pos[2], part.pos[3])
end

local machines = 0
for _, entry in Catalog.List do
	if entry.kind ~= "clawstage" then
		continue
	end
	machines += 1
	local eyes, pupils, lids, stars = named(entry.parts, "Eye"), named(entry.parts, "Pupil"), named(entry.parts, "Lid"), named(entry.parts, "JoyStar")
	check(#eyes == 2 and #pupils == 2 and #lids == 2 and #stars == 4, `{entry.id} has two whole eyes`)
	check(#named(entry.parts, "Tooth") >= 6 and #named(entry.parts, "Hand") == (if string.sub(entry.id, -1) == "1" then 0 else 2), `{entry.id} has teeth, and hands from its second stage`)
	for i, pupil in pupils do
		local eye = eyes[i]
		for _, x in { -40, 0, 40 } do
			for _, y in { -40, 60 } do
				local at = moved(pupil, 0, { gaze = V.new(x, y, 10) })
				local wide, high = eye.size[1], eye.size[2]
				if eye.shape == "Cylinder" then
					wide = math.max(wide, high) -- a round eye: its length is its depth
					high = wide
				end
				check(math.abs(pupil.pos[1] + at.X - eye.pos[1]) <= wide / 2 and math.abs(pupil.pos[2] + at.Y - eye.pos[2]) <= high / 2, `{entry.id}: the pupil stays in its eye`)
			end
		end
		check(moved(pupil, 0, { joy = true }).Z < -1, `{entry.id}: the pupils make room for the stars`)
	end
	local front = eyes[1].pos[3]
	for _, list in { lids, stars } do
		for _, part in list do
			check(part.pos[3] < front and moved(part, 1, nil).Z == 0, `{entry.id}: {part.name} waits inside the head`)
		end
	end
	check(moved(stars[1], 1, { joy = true }).Z > 1 and moved(lids[1], 0, nil).Z > 1 and moved(lids[1], 0, { joy = true }).Z == 0, `{entry.id} blinks, and not while it is happy`)
end
check(machines == 21, "all 21 machines have a face")

-- in the game
local ModelLoader, ClawIdle = Mock.require(models:FindFirstChild("ModelLoader") or shared:FindFirstChild("ModelLoader") or server:FindFirstChild("ModelLoader")), Mock.require(client:FindFirstChild("ClawIdle"))
rawget(Mock.game:GetService("Players"), "_props").LocalPlayer = Mock.Instance.new("Player")
local at = CF.new(300, 0, 300)
local machine = ModelLoader.spawn(Mock.workspace, "claw_rare_2", at)
machine:SetAttribute("Origin", at)
Mock.workspace.CurrentCamera.CFrame = CF.new(300, 10, 340)
local function part(name: string): any
	return machine:FindFirstChild(name, true)
end
local function look(): any
	for _ = 1, 40 do
		Mock.step(0.05)
		ClawIdle.update()
	end
	return at:PointToObjectSpace(part("Pupil").Position)
end
local right = 0
ClawIdle.gaze(machine, at * V.new(30, 18, 20))
right = look().X
ClawIdle.gaze(machine, at * V.new(-30, 18, 20))
check(right - look().X > 0.3, "the eyes follow a point from one side to the other")
local away = look().Z
ClawIdle.cheer(machine, 3)
check(away - look().Z > 1, "a win hides the pupils behind the stars")
look()
check(math.abs(look().Z - away) < 0.01, "and they come back")

print(`OK: {passed} checks passed`)
