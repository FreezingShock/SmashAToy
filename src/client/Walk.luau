-- Stopping the player's feet while a screen has the camera, and letting them go again.
local Walk = {}

function Walk.set(humanoid: Humanoid, on: boolean)
	if on then
		local starter = game:GetService("StarterPlayer")
		humanoid.WalkSpeed = starter.CharacterWalkSpeed
		humanoid.JumpPower = starter.CharacterJumpPower
		humanoid.JumpHeight = starter.CharacterJumpHeight
	else
		humanoid.WalkSpeed, humanoid.JumpPower, humanoid.JumpHeight = 0, 0, 0
	end
end

return Walk
