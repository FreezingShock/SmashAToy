-- The guard on a scripted camera: whatever of the room stands right in front of it is taken out of the
-- picture, on this screen only, until the shot is over. Shots are aimed by hand, and the room changes
-- under them: new stages, new decorations. Those are invisible to raycasts, so parts are tested by their
-- boxes. The thing being filmed goes in `keep`.
--   local lens = Lens.new({ machine })
--   lens.look(camera.CFrame)   -- every frame, after the camera is placed
--   lens.restore()             -- when the shot ends
local Workspace = game:GetService("Workspace")

local Declutter = require(script.Parent.Declutter)
local Sight = require(script.Parent.Sight)

local Lens = {}

local NEAR = 7 -- studs in front of the camera that have to be clear
local AGAIN = 4 -- studs it moves before the parts round it are listed again
-- a little to each side of the middle, and above and below it. A part across one of each covers the view;
-- a pole or a string across the middle does not
local SIDE = { Vector2.new(0.35, 0), Vector2.new(-0.35, 0) }
local TALL = { Vector2.new(0, 0.22), Vector2.new(0, -0.22) }

export type Lens = { look: (CFrame) -> (), restore: () -> () }

function Lens.new(keep: { Instance }): Lens
	local hidden = Declutter.new()
	local solids: { Sight.Solid }? = nil
	local near: { Sight.Solid } = {}
	local from: Vector3? = nil

	local function kept(part: Instance): boolean
		for _, thing in keep do
			if part == thing or part:IsDescendantOf(thing) then
				return true
			end
		end
		return false
	end

	return {
		look = function(view: CFrame)
			local eye = view.Position
			local all = solids or Sight.solids()
			solids = all
			if not from or (eye - from).Magnitude > AGAIN then
				from = eye
				near = {}
				for _, solid in all do
					local x, y, z = solid.x - eye.X, solid.y - eye.Y, solid.z - eye.Z
					local reach = solid.reach + NEAR + AGAIN
					if x * x + y * y + z * z < reach * reach then
						table.insert(near, solid)
					end
				end
			end
			local function across(solid: Sight.Solid, rays: { Vector2 }): boolean
				for _, off in rays do
					local to = eye + (view.LookVector + view.RightVector * off.X + view.UpVector * off.Y) * NEAR
					if Sight.meets(solid, eye, to, 0) then
						return true
					end
				end
				return false
			end
			for _, solid in near do
				local part = solid.part :: BasePart
				if part.Parent and part:IsDescendantOf(Workspace) and not hidden.has(part)
					and across(solid, SIDE) and across(solid, TALL) and not kept(part) then
					hidden.hide(part)
				end
			end
		end,
		restore = function()
			hidden.restore()
			solids, from, near = nil, nil, {}
		end,
	}
end

return Lens
