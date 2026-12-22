-- Easing curves and frame-by-frame tweens for the claw machine's scenes.
local RunService = game:GetService("RunService")

local Motion = {}

function Motion.smooth(t: number): number
	return t * t * (3 - 2 * t)
end

function Motion.into(t: number): number
	return t * t
end

function Motion.out(t: number): number
	return 1 - (1 - t) ^ 3
end

-- overshoots, then settles
function Motion.back(t: number): number
	local u = t - 1
	return 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2
end

function Motion.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- the share of the way to cover this frame so motion looks the same at any frame rate
function Motion.follow(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- calls `step` with 0 to 1 every frame for `seconds`; returns when done
function Motion.over(seconds: number, step: (number) -> ())
	local start = os.clock()
	while true do
		local t = math.min(1, (os.clock() - start) / math.max(seconds, 1e-3))
		step(t)
		if t >= 1 then
			return
		end
		RunService.RenderStepped:Wait()
	end
end

return Motion
